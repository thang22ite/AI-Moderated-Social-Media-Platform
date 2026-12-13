package service

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/moderation"
	"instagram_clone/core/token"
	"instagram_clone/services/identity/internal/repository"
)

var (
	ErrUserExists        = errors.New("user already exists")
	ErrUsernameExists    = errors.New("username already exists")
	ErrInvalidPassword   = errors.New("invalid email or password")
	ErrUserBlocked       = errors.New("user account is blocked")
	ErrTokenInvalid      = errors.New("refresh token is invalid or expired")
	ErrUserNotFound      = errors.New("user profile not found")
	ErrCannotFollowSelf  = errors.New("cannot follow yourself")
)

type AuthService struct {
	repo         *repository.IdentityRepository
	tokenManager *token.TokenManager
	refreshTTL   time.Duration
}

func NewAuthService(repo *repository.IdentityRepository, tm *token.TokenManager, refreshDays int) *AuthService {
	if refreshDays <= 0 {
		refreshDays = 7
	}
	return &AuthService{
		repo:         repo,
		tokenManager: tm,
		refreshTTL:   time.Duration(refreshDays) * 24 * time.Hour,
	}
}

type AuthResponse struct {
	AccessToken  string              `json:"access_token"`
	RefreshToken string              `json:"refresh_token"`
	User         *repository.Profile `json:"user"`
}

type ProfileDetailResponse struct {
	Profile        *repository.Profile `json:"profile"`
	FollowersCount int64               `json:"followers_count"`
	FollowingCount int64               `json:"following_count"`
	PostsCount     int64               `json:"posts_count"`
	IsFollowing    bool                `json:"is_following"`
}

func (s *AuthService) Register(ctx context.Context, email, password, username, fullName, avatarURL, pushToken string) (*AuthResponse, error) {
	email = strings.ToLower(strings.TrimSpace(email))
	username = strings.TrimSpace(username)
	existing, err := s.repo.GetUserByEmail(ctx, email)
	if err != nil {
		return nil, err
	}
	if existing != nil {
		return nil, ErrUserExists
	}

	usernameTaken, err := s.repo.UsernameExists(ctx, username)
	if err != nil {
		return nil, err
	}
	if usernameTaken {
		return nil, ErrUsernameExists
	}

	hashedPassword, err := token.HashPassword(password)
	if err != nil {
		return nil, err
	}

	user, profile, err := s.repo.CreateUserWithProfile(ctx, email, hashedPassword, username, fullName, moderation.NormalizeMediaPath(avatarURL), pushToken)
	if err != nil {
		return nil, err
	}

	access, refresh, err := s.tokenManager.GenerateTokenPair(user.ID, user.Email, user.Role)
	if err != nil {
		return nil, err
	}

	// Save refresh token to DB
	if err := s.repo.SaveRefreshToken(ctx, user.ID, refresh, time.Now().Add(s.refreshTTL)); err != nil {
		return nil, err
	}

	return &AuthResponse{
		AccessToken:  access,
		RefreshToken: refresh,
		User:         profile,
	}, nil
}

func (s *AuthService) Login(ctx context.Context, email, password string) (*AuthResponse, error) {
	email = strings.ToLower(strings.TrimSpace(email))
	user, err := s.repo.GetUserByEmail(ctx, email)
	if err != nil {
		return nil, err
	}
	if user == nil {
		return nil, ErrInvalidPassword
	}

	if user.IsBlocked {
		return nil, ErrUserBlocked
	}

	if !token.CheckPasswordHash(password, user.PasswordHash) {
		return nil, ErrInvalidPassword
	}

	profile, err := s.repo.GetProfileByID(ctx, user.ID)
	if err != nil {
		return nil, err
	}

	access, refresh, err := s.tokenManager.GenerateTokenPair(user.ID, user.Email, user.Role)
	if err != nil {
		return nil, err
	}

	if err := s.repo.SaveRefreshToken(ctx, user.ID, refresh, time.Now().Add(s.refreshTTL)); err != nil {
		return nil, err
	}

	return &AuthResponse{
		AccessToken:  access,
		RefreshToken: refresh,
		User:         profile,
	}, nil
}

func (s *AuthService) Refresh(ctx context.Context, refreshTokenStr string) (*AuthResponse, error) {
	claims, err := s.tokenManager.ValidateRefreshToken(refreshTokenStr)
	if err != nil {
		return nil, ErrTokenInvalid
	}

	var newAccess, newRefresh string
	profile, err := s.repo.RotateRefreshToken(ctx, refreshTokenStr, claims.UserID, func(p *repository.Profile) (string, time.Time, error) {
		var genErr error
		newAccess, newRefresh, genErr = s.tokenManager.GenerateTokenPair(p.ID, p.Email, p.Role)
		if genErr != nil {
			return "", time.Time{}, genErr
		}
		return newRefresh, time.Now().Add(s.refreshTTL), nil
	})
	if err != nil {
		if errors.Is(err, repository.ErrRefreshTokenNotFound) {
			return nil, ErrTokenInvalid
		}
		if errors.Is(err, repository.ErrRefreshUserNotFound) {
			return nil, ErrUserNotFound
		}
		if errors.Is(err, repository.ErrRefreshUserBlocked) {
			return nil, ErrUserBlocked
		}
		return nil, err
	}

	return &AuthResponse{
		AccessToken:  newAccess,
		RefreshToken: newRefresh,
		User:         profile,
	}, nil
}

func (s *AuthService) Logout(ctx context.Context, userID uuid.UUID, refreshTokenStr string) error {
	return s.repo.RevokeRefreshToken(ctx, userID, refreshTokenStr)
}

func (s *AuthService) GetProfile(ctx context.Context, targetID, viewerID uuid.UUID) (*ProfileDetailResponse, error) {
	profile, err := s.repo.GetProfileByID(ctx, targetID)
	if err != nil {
		return nil, err
	}
	if profile == nil || (profile.IsBlocked && viewerID != targetID) {
		return nil, ErrUserNotFound
	}
	if viewerID != targetID {
		profile.Email = ""
		profile.PushToken = ""
	}

	followersCount, err := s.repo.GetFollowersCount(ctx, targetID)
	if err != nil {
		return nil, err
	}
	followingCount, err := s.repo.GetFollowingCount(ctx, targetID)
	if err != nil {
		return nil, err
	}
	postsCount, err := s.repo.GetPostsCount(ctx, targetID)
	if err != nil {
		return nil, err
	}

	var isFollowing bool
	if viewerID != uuid.Nil && viewerID != targetID {
		isFollowing, err = s.repo.IsFollowing(ctx, viewerID, targetID)
		if err != nil {
			return nil, err
		}
	}

	return &ProfileDetailResponse{
		Profile:        profile,
		FollowersCount: followersCount,
		FollowingCount: followingCount,
		PostsCount:     postsCount,
		IsFollowing:    isFollowing,
	}, nil
}

func (s *AuthService) UpdateProfile(ctx context.Context, userID uuid.UUID, username, fullName, bio, avatarURL, pushToken *string) (*repository.Profile, error) {
	if username != nil {
		trimmed := strings.TrimSpace(*username)
		if trimmed != "" {
			taken, err := s.repo.UsernameExistsExcluding(ctx, trimmed, userID)
			if err != nil {
				return nil, err
			}
			if taken {
				return nil, ErrUsernameExists
			}
		}
		username = &trimmed
	}
	if avatarURL != nil {
		normalized := moderation.NormalizeMediaPath(*avatarURL)
		avatarURL = &normalized
	}
	return s.repo.UpdateProfile(ctx, userID, username, fullName, bio, avatarURL, pushToken)
}

func (s *AuthService) FollowToggle(ctx context.Context, subscriberID, targetID uuid.UUID) (bool, error) {
	if subscriberID == targetID {
		return false, ErrCannotFollowSelf
	}

	targetProfile, err := s.repo.GetProfileByID(ctx, targetID)
	if err != nil {
		return false, err
	}
	if targetProfile == nil || targetProfile.IsBlocked {
		return false, ErrUserNotFound
	}

	isFollowing, err := s.repo.IsFollowing(ctx, subscriberID, targetID)
	if err != nil {
		return false, err
	}

	if isFollowing {
		err = s.repo.UnfollowUser(ctx, subscriberID, targetID)
		return false, err
	}

	err = s.repo.FollowUser(ctx, subscriberID, targetID)
	return true, err
}

func (s *AuthService) SearchUsers(ctx context.Context, query string, limit, offset int, excludeIDs []uuid.UUID) ([]*repository.Profile, error) {
	return s.repo.SearchUsers(ctx, query, limit, offset, excludeIDs)
}

func (s *AuthService) GetFollowers(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Profile, error) {
	return s.repo.GetFollowers(ctx, userID, limit, offset)
}

func (s *AuthService) GetFollowing(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Profile, error) {
	return s.repo.GetFollowing(ctx, userID, limit, offset)
}

func (s *AuthService) RemoveFollower(ctx context.Context, userID, followerID uuid.UUID) error {
	return s.repo.RemoveFollower(ctx, userID, followerID)
}

func (s *AuthService) GetSuggestedUsers(ctx context.Context, viewerID uuid.UUID, limit, offset int) ([]*repository.Profile, error) {
	return s.repo.GetSuggestedUsers(ctx, viewerID, limit, offset)
}
