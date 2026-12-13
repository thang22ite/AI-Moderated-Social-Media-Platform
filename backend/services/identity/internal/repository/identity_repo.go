package repository

import (
	"context"
	"database/sql"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/cache"
)

type User struct {
	ID           uuid.UUID
	Email        string
	PasswordHash string
	Role         string
	IsBlocked    bool
	CreatedAt    time.Time
	UpdatedAt    time.Time
}

type Profile struct {
	ID        uuid.UUID `json:"id"`
	Email     string    `json:"email,omitempty"`
	Username  string    `json:"username"`
	FullName  string    `json:"full_name"`
	AvatarURL string    `json:"avatar_url"`
	Bio       string    `json:"bio"`
	PushToken string    `json:"push_token,omitempty"`
	Role      string    `json:"role"`
	IsBlocked bool      `json:"is_blocked"`
	CreatedAt time.Time `json:"created_at"`
}

type IdentityRepository struct {
	db *sql.DB
}

func NewIdentityRepository(db *sql.DB) *IdentityRepository {
	return &IdentityRepository{db: db}
}

func (r *IdentityRepository) CreateUserWithProfile(ctx context.Context, email, passwordHash, username, fullName, avatarURL, pushToken string) (*User, *Profile, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, nil, err
	}
	defer tx.Rollback()

	userID := uuid.New()
	now := time.Now()

	user := &User{
		ID:           userID,
		Email:        email,
		PasswordHash: passwordHash,
		Role:         "user",
		IsBlocked:    false,
		CreatedAt:    now,
		UpdatedAt:    now,
	}

	_, err = tx.ExecContext(ctx, `
		INSERT INTO users (id, email, password_hash, role, is_blocked, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7)
	`, user.ID, user.Email, user.PasswordHash, user.Role, user.IsBlocked, user.CreatedAt, user.UpdatedAt)
	if err != nil {
		return nil, nil, err
	}

	profile := &Profile{
		ID:        userID,
		Email:     email,
		Username:  username,
		FullName:  fullName,
		AvatarURL: avatarURL,
		Bio:       "",
		PushToken: pushToken,
		Role:      "user",
		IsBlocked: false,
		CreatedAt: now,
	}

	_, err = tx.ExecContext(ctx, `
		INSERT INTO profiles (id, email, username, full_name, avatar_url, bio, push_token, role, is_blocked, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
	`, profile.ID, profile.Email, profile.Username, profile.FullName, profile.AvatarURL, profile.Bio, profile.PushToken, profile.Role, profile.IsBlocked, profile.CreatedAt, now)
	if err != nil {
		return nil, nil, err
	}

	if err := tx.Commit(); err != nil {
		return nil, nil, err
	}

	return user, profile, nil
}

func (r *IdentityRepository) GetUserByEmail(ctx context.Context, email string) (*User, error) {
	row := r.db.QueryRowContext(ctx, `
		SELECT id, email, password_hash, role, is_blocked, created_at, updated_at
		FROM users WHERE LOWER(email) = LOWER($1) LIMIT 1
	`, email)

	var u User
	if err := row.Scan(&u.ID, &u.Email, &u.PasswordHash, &u.Role, &u.IsBlocked, &u.CreatedAt, &u.UpdatedAt); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return &u, nil
}

// UsernameExists checks whether a username is already taken in profiles.
func (r *IdentityRepository) UsernameExists(ctx context.Context, username string) (bool, error) {
	var exists bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (SELECT 1 FROM profiles WHERE LOWER(username) = LOWER($1))
	`, username).Scan(&exists)
	return exists, err
}

// UsernameExistsExcluding checks whether a username is taken by another user.
func (r *IdentityRepository) UsernameExistsExcluding(ctx context.Context, username string, excludeID uuid.UUID) (bool, error) {
	var exists bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (SELECT 1 FROM profiles WHERE LOWER(username) = LOWER($1) AND id <> $2)
	`, username, excludeID).Scan(&exists)
	return exists, err
}

func (r *IdentityRepository) GetProfileByID(ctx context.Context, id uuid.UUID) (*Profile, error) {
	row := r.db.QueryRowContext(ctx, `
		SELECT id, email, username, full_name, avatar_url, bio, push_token, role, is_blocked, created_at
		FROM profiles WHERE id = $1 LIMIT 1
	`, id)

	var p Profile
	var username, fullName, avatarURL, bio, pushToken sql.NullString
	if err := row.Scan(&p.ID, &p.Email, &username, &fullName, &avatarURL, &bio, &pushToken, &p.Role, &p.IsBlocked, &p.CreatedAt); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	p.Username = username.String
	p.FullName = fullName.String
	p.AvatarURL = avatarURL.String
	p.Bio = bio.String
	p.PushToken = pushToken.String
	return &p, nil
}

func (r *IdentityRepository) UpdateProfile(ctx context.Context, id uuid.UUID, username, fullName, bio, avatarURL, pushToken *string) (*Profile, error) {
	_, err := r.db.ExecContext(ctx, `
		UPDATE profiles
		SET username = COALESCE(NULLIF($2, ''), username),
		    full_name = COALESCE($3, full_name),
		    bio = COALESCE($4, bio),
		    avatar_url = COALESCE(NULLIF($5, ''), avatar_url),
		    push_token = COALESCE($6, push_token),
		    updated_at = NOW()
		WHERE id = $1
	`, id, username, fullName, bio, avatarURL, pushToken)
	if err != nil {
		return nil, err
	}
	return r.GetProfileByID(ctx, id)
}

func (r *IdentityRepository) SaveRefreshToken(ctx context.Context, userID uuid.UUID, token string, expiresAt time.Time) error {
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO refresh_tokens (id, user_id, token, expires_at)
		VALUES ($1, $2, $3, $4)
	`, uuid.New(), userID, cache.HashToken(token), expiresAt)
	return err
}

func (r *IdentityRepository) RevokeRefreshToken(ctx context.Context, userID uuid.UUID, token string) error {
	_, err := r.db.ExecContext(ctx, `
		UPDATE refresh_tokens SET revoked = TRUE WHERE token = $1 AND user_id = $2 AND revoked = FALSE
	`, cache.HashToken(token), userID)
	return err
}

var (
	ErrRefreshTokenNotFound = errors.New("refresh token not found or revoked")
	ErrRefreshUserNotFound  = errors.New("user profile not found")
	ErrRefreshUserBlocked   = errors.New("user account is blocked")
)

// RotateRefreshToken atomically verifies and revokes the old refresh token, loads the profile, and stores the new hashed refresh token.
func (r *IdentityRepository) RotateRefreshToken(
	ctx context.Context,
	oldToken string,
	expectedUserID uuid.UUID,
	generateNew func(profile *Profile) (newRefreshToken string, expiresAt time.Time, err error),
) (*Profile, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	oldHash := cache.HashToken(oldToken)
	var userID uuid.UUID
	err = tx.QueryRowContext(ctx, `
		SELECT user_id FROM refresh_tokens
		WHERE token = $1 AND revoked = FALSE AND expires_at > NOW()
		LIMIT 1
		FOR UPDATE
	`, oldHash).Scan(&userID)
	if errors.Is(err, sql.ErrNoRows) {
		return nil, ErrRefreshTokenNotFound
	}
	if err != nil {
		return nil, err
	}
	if userID != expectedUserID {
		return nil, ErrRefreshTokenNotFound
	}

	res, err := tx.ExecContext(ctx, `
		UPDATE refresh_tokens SET revoked = TRUE WHERE token = $1 AND revoked = FALSE
	`, oldHash)
	if err != nil {
		return nil, err
	}
	affected, err := res.RowsAffected()
	if err != nil {
		return nil, err
	}
	if affected == 0 {
		return nil, ErrRefreshTokenNotFound
	}

	var p Profile
	var username, fullName, avatarURL, bio, pushToken sql.NullString
	err = tx.QueryRowContext(ctx, `
		SELECT id, email, username, full_name, avatar_url, bio, push_token, role, is_blocked, created_at
		FROM profiles WHERE id = $1 LIMIT 1
	`, expectedUserID).Scan(&p.ID, &p.Email, &username, &fullName, &avatarURL, &bio, &pushToken, &p.Role, &p.IsBlocked, &p.CreatedAt)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrRefreshUserNotFound
		}
		return nil, err
	}
	p.Username = username.String
	p.FullName = fullName.String
	p.AvatarURL = avatarURL.String
	p.Bio = bio.String
	p.PushToken = pushToken.String

	if p.IsBlocked {
		return nil, ErrRefreshUserBlocked
	}

	newRefresh, expiresAt, err := generateNew(&p)
	if err != nil {
		return nil, err
	}

	if _, err := tx.ExecContext(ctx, `
		INSERT INTO refresh_tokens (id, user_id, token, expires_at)
		VALUES ($1, $2, $3, $4)
	`, uuid.New(), p.ID, cache.HashToken(newRefresh), expiresAt); err != nil {
		return nil, err
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}
	return &p, nil
}

func (r *IdentityRepository) FollowUser(ctx context.Context, subscriberID, subscribedToID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO subscriptions (id, subscriber_id, subscribed_to_id)
		VALUES ($1, $2, $3)
		ON CONFLICT (subscriber_id, subscribed_to_id) DO NOTHING
	`, uuid.New(), subscriberID, subscribedToID)
	if err == nil && subscriberID != subscribedToID {
		var subscriberName string
		_ = r.db.QueryRowContext(ctx, `SELECT username FROM profiles WHERE id = $1`, subscriberID).Scan(&subscriberName)
		if subscriberName == "" {
			subscriberName = "Ai đó"
		}
		_, _ = r.db.ExecContext(ctx, `
			INSERT INTO notifications (id, recipient_id, sender_id, type, target_type, target_id, title, body, is_read, created_at)
			VALUES ($1, $2, $3, 'follow', 'user', $4, $5, '', FALSE, NOW())
		`, uuid.New(), subscribedToID, subscriberID, subscriberID, subscriberName+" đã bắt đầu theo dõi bạn.")
	}
	return err
}

func (r *IdentityRepository) UnfollowUser(ctx context.Context, subscriberID, subscribedToID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		DELETE FROM subscriptions
		WHERE subscriber_id = $1 AND subscribed_to_id = $2
	`, subscriberID, subscribedToID)
	return err
}

func (r *IdentityRepository) IsFollowing(ctx context.Context, subscriberID, subscribedToID uuid.UUID) (bool, error) {
	var exists bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM subscriptions
			WHERE subscriber_id = $1 AND subscribed_to_id = $2
		)
	`, subscriberID, subscribedToID).Scan(&exists)
	return exists, err
}

func (r *IdentityRepository) GetFollowersCount(ctx context.Context, userID uuid.UUID) (int64, error) {
	var count int64
	err := r.db.QueryRowContext(ctx, `
		SELECT COUNT(*)
		FROM subscriptions s
		JOIN profiles p ON p.id = s.subscriber_id
		WHERE s.subscribed_to_id = $1 AND p.is_blocked = FALSE
	`, userID).Scan(&count)
	return count, err
}

func (r *IdentityRepository) GetFollowingCount(ctx context.Context, userID uuid.UUID) (int64, error) {
	var count int64
	err := r.db.QueryRowContext(ctx, `
		SELECT COUNT(*)
		FROM subscriptions s
		JOIN profiles p ON p.id = s.subscribed_to_id
		WHERE s.subscriber_id = $1 AND p.is_blocked = FALSE
	`, userID).Scan(&count)
	return count, err
}

func (r *IdentityRepository) GetPostsCount(ctx context.Context, userID uuid.UUID) (int64, error) {
	var count int64
	err := r.db.QueryRowContext(ctx, `
		SELECT COUNT(*) FROM posts WHERE user_id = $1 AND is_blocked = FALSE
	`, userID).Scan(&count)
	return count, err
}

func (r *IdentityRepository) SearchUsers(ctx context.Context, query string, limit, offset int, excludeIDs []uuid.UUID) ([]*Profile, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	pattern := "%" + query + "%"
	var rows *sql.Rows
	var err error
	if len(excludeIDs) > 0 {
		idStrs := make([]string, len(excludeIDs))
		for i, id := range excludeIDs {
			idStrs[i] = id.String()
		}
		rows, err = r.db.QueryContext(ctx, `
			SELECT id, username, full_name, avatar_url, bio, role, is_blocked, created_at
			FROM profiles
			WHERE (username ILIKE $1 OR full_name ILIKE $1)
			  AND is_blocked = FALSE
			  AND NOT (id = ANY(string_to_array($4, ',')::uuid[]))
			ORDER BY created_at DESC
			LIMIT $2 OFFSET $3
		`, pattern, limit, offset, strings.Join(idStrs, ","))
	} else {
		rows, err = r.db.QueryContext(ctx, `
			SELECT id, username, full_name, avatar_url, bio, role, is_blocked, created_at
			FROM profiles
			WHERE (username ILIKE $1 OR full_name ILIKE $1) AND is_blocked = FALSE
			ORDER BY created_at DESC
			LIMIT $2 OFFSET $3
		`, pattern, limit, offset)
	}
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	profiles := make([]*Profile, 0)
	for rows.Next() {
		var p Profile
		var username, fullName, avatarURL, bio sql.NullString
		if err := rows.Scan(&p.ID, &username, &fullName, &avatarURL, &bio, &p.Role, &p.IsBlocked, &p.CreatedAt); err != nil {
			return nil, err
		}
		p.Username = username.String
		p.FullName = fullName.String
		p.AvatarURL = avatarURL.String
		p.Bio = bio.String
		profiles = append(profiles, &p)
	}
	return profiles, nil
}

func (r *IdentityRepository) GetFollowers(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Profile, error) {
	if limit <= 0 || limit > 50 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.username, p.full_name, p.avatar_url, p.bio, p.role, p.is_blocked, p.created_at
		FROM subscriptions s
		JOIN profiles p ON p.id = s.subscriber_id
		WHERE s.subscribed_to_id = $1 AND p.is_blocked = FALSE
		ORDER BY s.created_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	profiles := make([]*Profile, 0)
	for rows.Next() {
		var p Profile
		var username, fullName, avatarURL, bio sql.NullString
		if err := rows.Scan(&p.ID, &username, &fullName, &avatarURL, &bio, &p.Role, &p.IsBlocked, &p.CreatedAt); err != nil {
			return nil, err
		}
		p.Username = username.String
		p.FullName = fullName.String
		p.AvatarURL = avatarURL.String
		p.Bio = bio.String
		profiles = append(profiles, &p)
	}
	return profiles, nil
}

func (r *IdentityRepository) GetFollowing(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Profile, error) {
	if limit <= 0 || limit > 50 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.username, p.full_name, p.avatar_url, p.bio, p.role, p.is_blocked, p.created_at
		FROM subscriptions s
		JOIN profiles p ON p.id = s.subscribed_to_id
		WHERE s.subscriber_id = $1 AND p.is_blocked = FALSE
		ORDER BY s.created_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	profiles := make([]*Profile, 0)
	for rows.Next() {
		var p Profile
		var username, fullName, avatarURL, bio sql.NullString
		if err := rows.Scan(&p.ID, &username, &fullName, &avatarURL, &bio, &p.Role, &p.IsBlocked, &p.CreatedAt); err != nil {
			return nil, err
		}
		p.Username = username.String
		p.FullName = fullName.String
		p.AvatarURL = avatarURL.String
		p.Bio = bio.String
		profiles = append(profiles, &p)
	}
	return profiles, nil
}

func (r *IdentityRepository) RemoveFollower(ctx context.Context, userID, followerID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		DELETE FROM subscriptions
		WHERE subscriber_id = $1 AND subscribed_to_id = $2
	`, followerID, userID)
	return err
}

func (r *IdentityRepository) GetSuggestedUsers(ctx context.Context, viewerID uuid.UUID, limit, offset int) ([]*Profile, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	if offset < 0 {
		offset = 0
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT id, username, full_name, avatar_url, bio, role, is_blocked, created_at
		FROM profiles
		WHERE is_blocked = FALSE
		  AND ($1 = '00000000-0000-0000-0000-000000000000'::uuid
		       OR (id <> $1 AND id NOT IN (SELECT subscribed_to_id FROM subscriptions WHERE subscriber_id = $1)))
		ORDER BY created_at DESC
		LIMIT $2 OFFSET $3
	`, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	profiles := make([]*Profile, 0)
	for rows.Next() {
		var p Profile
		var username, fullName, avatarURL, bio sql.NullString
		if err := rows.Scan(&p.ID, &username, &fullName, &avatarURL, &bio, &p.Role, &p.IsBlocked, &p.CreatedAt); err != nil {
			return nil, err
		}
		p.Username = username.String
		p.FullName = fullName.String
		p.AvatarURL = avatarURL.String
		p.Bio = bio.String
		profiles = append(profiles, &p)
	}
	return profiles, nil
}
