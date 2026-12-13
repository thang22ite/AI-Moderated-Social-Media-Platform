package service

import (
	"context"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/cache"
	"instagram_clone/core/moderation"
	"instagram_clone/services/admin/internal/repository"
)

// BatchModerateResult summarizes the outcome of a batch AI moderation run.
type BatchModerateResult struct {
	TotalProcessed int `json:"total_processed"`
	ApprovedCount  int `json:"approved_count"`
	BlockedCount   int `json:"blocked_count"`
	ReviewCount    int `json:"review_count"`
}

// AdminService encapsulates administrative business logic, AI batch moderation, and user blacklisting.
type AdminService struct {
	repo     *repository.AdminRepository
	aiClient *moderation.Client
	redis    *cache.Client
}

// NewAdminService constructs an AdminService with its repository, AI client, and optional Redis cache.
func NewAdminService(repo *repository.AdminRepository, aiURL string, redis *cache.Client) *AdminService {
	return &AdminService{
		repo:     repo,
		aiClient: moderation.NewClient(aiURL, 10*time.Second),
		redis:    redis,
	}
}

func (s *AdminService) GetDashboardStats(ctx context.Context) (*repository.DashboardStats, error) {
	return s.repo.GetDashboardStats(ctx)
}

func (s *AdminService) GetDashboardCharts(ctx context.Context) (*repository.DashboardCharts, error) {
	return s.repo.GetDashboardCharts(ctx)
}

func (s *AdminService) GetModerationSummary(ctx context.Context) (*repository.ModerationSummary, error) {
	return s.repo.GetModerationSummary(ctx)
}

func (s *AdminService) ListUsers(ctx context.Context, search string, limit, offset int) ([]*repository.AdminUser, int64, error) {
	return s.repo.ListUsers(ctx, search, limit, offset)
}

func (s *AdminService) SetUserBlocked(ctx context.Context, moderatorID *uuid.UUID, targetID uuid.UUID, blocked bool) error {
	if err := s.repo.SetUserBlocked(ctx, moderatorID, targetID, blocked); err != nil {
		return err
	}
	if s.redis != nil {
		key := "blacklist:user:" + targetID.String()
		if blocked {
			_ = s.redis.SetEX(key, "1", 15*60)
		} else {
			_ = s.redis.Del(key)
		}
	}
	return nil
}

func (s *AdminService) ListCommentsModeration(ctx context.Context, status, search string, limit, offset int) ([]*repository.ModerationComment, int64, error) {
	return s.repo.ListCommentsModeration(ctx, status, search, limit, offset)
}

func (s *AdminService) UpdateCommentAction(ctx context.Context, moderatorID *uuid.UUID, commentID uuid.UUID, action string) error {
	return s.repo.UpdateCommentAction(ctx, moderatorID, commentID, action)
}

func (s *AdminService) DeleteComment(ctx context.Context, moderatorID *uuid.UUID, commentID uuid.UUID) error {
	return s.repo.DeleteComment(ctx, moderatorID, commentID)
}

func (s *AdminService) ListReports(ctx context.Context, status, search string, limit, offset int) ([]*repository.ReportItem, int64, error) {
	return s.repo.ListReports(ctx, status, search, limit, offset)
}

func (s *AdminService) ResolveReport(ctx context.Context, moderatorID *uuid.UUID, reportID uuid.UUID, status string, deleteTarget bool) error {
	blockedUserID, err := s.repo.ResolveReportWithAction(ctx, moderatorID, reportID, status, deleteTarget)
	if err != nil {
		return err
	}
	if blockedUserID != nil && s.redis != nil {
		_ = s.redis.SetEX("blacklist:user:"+blockedUserID.String(), "1", 15*60)
	}
	return nil
}

func (s *AdminService) CreateReport(ctx context.Context, reporterID *uuid.UUID, targetType string, targetID uuid.UUID, reason, description string) (*repository.ReportItem, error) {
	return s.repo.CreateReport(ctx, reporterID, targetType, targetID, reason, description)
}

func (s *AdminService) ListPosts(ctx context.Context, status, search string, limit, offset int) ([]*repository.AdminPost, int64, error) {
	return s.repo.ListPosts(ctx, status, search, limit, offset)
}

func (s *AdminService) DeletePost(ctx context.Context, moderatorID *uuid.UUID, postID uuid.UUID) error {
	return s.repo.DeletePost(ctx, moderatorID, postID)
}

func (s *AdminService) UpdatePostAction(ctx context.Context, moderatorID *uuid.UUID, postID uuid.UUID, action string) error {
	return s.repo.UpdatePostAction(ctx, moderatorID, postID, action)
}

func (s *AdminService) ListStories(ctx context.Context, status, search string, limit, offset int) ([]*repository.AdminStory, int64, error) {
	return s.repo.ListStories(ctx, status, search, limit, offset)
}

func (s *AdminService) DeleteStory(ctx context.Context, moderatorID *uuid.UUID, storyID uuid.UUID) error {
	return s.repo.DeleteStory(ctx, moderatorID, storyID)
}

func (s *AdminService) UpdateStoryAction(ctx context.Context, moderatorID *uuid.UUID, storyID uuid.UUID, action string) error {
	return s.repo.UpdateStoryAction(ctx, moderatorID, storyID, action)
}

func (s *AdminService) BatchModerateComments(ctx context.Context) (*BatchModerateResult, error) {
	pending, err := s.repo.GetPendingComments(ctx)
	if err != nil {
		return nil, err
	}

	var approved, blocked, review int
	for _, comment := range pending {
		textRes := s.aiClient.CheckText(comment.Content)
		if !textRes.Reachable {
			continue
		}

		isBlocked := textRes.ModerationStatus == "blocked"
		if err := s.repo.UpdateCommentModeration(ctx, comment.ID, isBlocked, textRes.ToxicityScore, textRes.ModerationStatus, textRes.ModerationReason); err != nil {
			continue
		}

		switch textRes.ModerationStatus {
		case "approved":
			approved++
		case "blocked":
			blocked++
		default:
			review++
		}
	}

	return &BatchModerateResult{
		TotalProcessed: len(pending),
		ApprovedCount:  approved,
		BlockedCount:   blocked,
		ReviewCount:    review,
	}, nil
}

func (s *AdminService) BatchModeratePosts(ctx context.Context, moderatorID *uuid.UUID) (*BatchModerateResult, error) {
	pending, err := s.repo.GetPendingPosts(ctx)
	if err != nil {
		return nil, err
	}

	var approved, blocked, review int
	for _, post := range pending {
		textRes := s.aiClient.CheckText(post.Caption)
		_, mediaURLs := moderation.NormalizeMediaInput(post.Media)
		mediaRes, _ := s.aiClient.CheckMediaList(mediaURLs, "image")
		if !textRes.Reachable || !mediaRes.Reachable {
			continue
		}
		agg := moderation.Aggregate(textRes, mediaRes)

		if err := s.repo.UpdatePostModeration(ctx, moderatorID, post.ID, agg.IsBlocked, agg.Status, agg.Reason, agg.Score); err != nil {
			continue
		}

		switch agg.Status {
		case "approved":
			approved++
		case "blocked":
			blocked++
		default:
			review++
		}
	}

	return &BatchModerateResult{
		TotalProcessed: len(pending),
		ApprovedCount:  approved,
		BlockedCount:   blocked,
		ReviewCount:    review,
	}, nil
}

func (s *AdminService) BatchModerateStories(ctx context.Context, moderatorID *uuid.UUID) (*BatchModerateResult, error) {
	pending, err := s.repo.GetPendingStories(ctx)
	if err != nil {
		return nil, err
	}

	var approved, blocked, review int
	for _, story := range pending {
		mediaRes := s.aiClient.CheckMedia(story.ContentURL, story.ContentType)
		if !mediaRes.Reachable {
			continue
		}
		agg := moderation.Aggregate(moderation.TextResult{
			ToxicityScore:    0,
			ModerationStatus: "approved",
			ModerationReason: "An toàn",
			Reachable:        true,
		}, mediaRes)

		if err := s.repo.UpdateStoryModeration(ctx, moderatorID, story.ID, agg.IsBlocked, agg.Status, agg.Reason, agg.Score); err != nil {
			continue
		}

		switch agg.Status {
		case "approved":
			approved++
		case "blocked":
			blocked++
		default:
			review++
		}
	}

	return &BatchModerateResult{
		TotalProcessed: len(pending),
		ApprovedCount:  approved,
		BlockedCount:   blocked,
		ReviewCount:    review,
	}, nil
}
