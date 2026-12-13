package service

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/moderation"
	"instagram_clone/services/post/internal/repository"
)

var (
	ErrCommentBlocked         = errors.New("comment was blocked by AI moderation")
	ErrPostBlocked            = errors.New("post was blocked by AI content moderation")
	ErrStoryBlocked           = errors.New("story was blocked by AI content moderation")
	ErrPostNotFound           = errors.New("post not found")
	ErrNotFoundOrUnauthorized = repository.ErrNotFoundOrUnauthorized
)

type PostService struct {
	repo     *repository.PostRepository
	aiClient *moderation.Client
}

func NewPostService(repo *repository.PostRepository, aiURL string) *PostService {
	return &PostService{
		repo:     repo,
		aiClient: moderation.NewClient(aiURL, 5*time.Second),
	}
}

func (s *PostService) CreatePost(ctx context.Context, userID uuid.UUID, caption, media string) (*repository.Post, error) {
	normalizedMedia, mediaURLs := moderation.NormalizeMediaInput(media)
	aiText := s.aiClient.CheckText(caption)
	aiMedia, mediaType := s.aiClient.CheckMediaList(mediaURLs, "image")
	agg := moderation.Aggregate(aiText, aiMedia)

	post, err := s.repo.CreatePost(ctx, userID, caption, normalizedMedia, agg.IsBlocked, agg.Score, agg.Status, agg.Reason)
	if err != nil {
		return nil, err
	}

	if agg.IsBlocked {
		post.MediaType = mediaType
		return post, ErrPostBlocked
	}

	if detailedPost, err := s.repo.GetPostByID(ctx, post.ID, userID); err == nil && detailedPost != nil {
		return withPostMediaType(detailedPost), nil
	}

	return withPostMediaType(post), nil
}

func (s *PostService) GetPost(ctx context.Context, id, viewerID uuid.UUID) (*repository.Post, error) {
	post, err := s.repo.GetPostByID(ctx, id, viewerID)
	if err != nil {
		return nil, err
	}
	if post == nil || post.IsBlocked || post.AuthorBlocked {
		return nil, ErrPostNotFound
	}
	return withPostMediaType(post), nil
}

func (s *PostService) ListFeed(ctx context.Context, viewerID uuid.UUID, limit, offset int, onlyReels bool) ([]*repository.Post, bool, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	posts, err := s.repo.ListFeedPosts(ctx, viewerID, limit+1, offset, onlyReels)
	if err != nil {
		return nil, false, err
	}
	hasMore := len(posts) > limit
	if hasMore {
		posts = posts[:limit]
	}
	return withPostsMediaType(posts), hasMore, nil
}

func (s *PostService) ToggleLike(ctx context.Context, userID, postID uuid.UUID) (bool, int64, error) {
	return s.repo.ToggleLike(ctx, userID, postID)
}

func (s *PostService) CreateComment(ctx context.Context, postID, userID uuid.UUID, content string, repliedToCommentID *uuid.UUID) (*repository.Comment, error) {
	// 1. Call AI Moderation Service
	aiResult := s.aiClient.CheckText(content)

	isBlocked := aiResult.ModerationStatus == "blocked" || aiResult.ToxicityScore >= moderation.BlockScoreThreshold

	// 2. Save Comment to Database
	comment, err := s.repo.CreateComment(
		ctx, postID, userID, content, repliedToCommentID,
		isBlocked, aiResult.ToxicityScore, aiResult.Labels,
		aiResult.ModerationStatus, aiResult.ModerationReason,
	)
	if err != nil {
		return nil, err
	}

	// 3. If blocked, return error with details
	if isBlocked {
		return comment, ErrCommentBlocked
	}

	return comment, nil
}

func (s *PostService) ListComments(ctx context.Context, postID uuid.UUID, limit, offset int) ([]*repository.Comment, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	return s.repo.ListCommentsByPostID(ctx, postID, limit, offset)
}

func (s *PostService) ListCommentReplies(ctx context.Context, commentID uuid.UUID, limit, offset int) ([]*repository.Comment, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	return s.repo.ListRepliesByCommentID(ctx, commentID, limit, offset)
}

func (s *PostService) CreateStory(ctx context.Context, userID uuid.UUID, contentType, contentURL string, duration int) (*repository.Story, error) {
	contentURL = moderation.NormalizeMediaPath(contentURL)
	mediaType := moderation.DetectMediaType(contentURL, contentType)
	aiMedia := s.aiClient.CheckMedia(contentURL, mediaType)
	isBlocked := aiMedia.ModerationStatus == "blocked" || aiMedia.ModerationScore >= moderation.BlockScoreThreshold
	modStatus := aiMedia.ModerationStatus
	if isBlocked {
		modStatus = "blocked"
	}

	story, err := s.repo.CreateStory(ctx, userID, mediaType, contentURL, duration, isBlocked, modStatus, aiMedia.ModerationScore, aiMedia.ModerationReason)
	if err != nil {
		return nil, err
	}

	if isBlocked {
		return story, ErrStoryBlocked
	}
	return story, nil
}

type StoryGroup struct {
	UserID    uuid.UUID           `json:"user_id"`
	Username  string              `json:"username"`
	AvatarURL string              `json:"avatar_url"`
	IsMe      bool                `json:"is_me"`
	HasUnseen bool                `json:"has_unseen"`
	Stories   []*repository.Story `json:"stories"`
}

func (s *PostService) ListStories(ctx context.Context, viewerID, authorID uuid.UUID) ([]*repository.Story, error) {
	return s.repo.ListActiveStories(ctx, viewerID, authorID)
}

func (s *PostService) ListGroupedStories(ctx context.Context, viewerID uuid.UUID) ([]*StoryGroup, error) {
	stories, err := s.repo.ListActiveStories(ctx, viewerID, uuid.Nil)
	if err != nil {
		return nil, err
	}

	groupMap := make(map[uuid.UUID]*StoryGroup)
	order := make([]uuid.UUID, 0)
	for _, st := range stories {
		grp, exists := groupMap[st.UserID]
		if !exists {
			grp = &StoryGroup{
				UserID:    st.UserID,
				Username:  st.Username,
				AvatarURL: st.AvatarURL,
				IsMe:      viewerID != uuid.Nil && st.UserID == viewerID,
				HasUnseen: false,
				Stories:   make([]*repository.Story, 0, 4),
			}
			groupMap[st.UserID] = grp
			order = append(order, st.UserID)
		}
		if !st.IsSeen {
			grp.HasUnseen = true
		}
		grp.Stories = append(grp.Stories, st)
	}

	var meGroup *StoryGroup
	unseenGroups := make([]*StoryGroup, 0, len(order))
	seenGroups := make([]*StoryGroup, 0, len(order))
	for _, uid := range order {
		grp := groupMap[uid]
		if grp.IsMe {
			meGroup = grp
			continue
		}
		if grp.HasUnseen {
			unseenGroups = append(unseenGroups, grp)
		} else {
			seenGroups = append(seenGroups, grp)
		}
	}

	result := make([]*StoryGroup, 0, len(order))
	if meGroup != nil {
		result = append(result, meGroup)
	}
	result = append(result, unseenGroups...)
	result = append(result, seenGroups...)
	return result, nil
}

func (s *PostService) ListArchivedStories(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Story, error) {
	return s.repo.ListArchivedStories(ctx, userID, limit, offset)
}

func (s *PostService) ListRecommendedPosts(ctx context.Context, viewerID uuid.UUID, limit, offset int) ([]*repository.Post, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	posts, err := s.repo.ListRecommendedPosts(ctx, viewerID, limit, offset)
	return withPostsMediaType(posts), err
}

func (s *PostService) RecordStoryView(ctx context.Context, storyID, viewerID uuid.UUID) error {
	return s.repo.RecordStoryView(ctx, storyID, viewerID)
}

func (s *PostService) DeleteStory(ctx context.Context, storyID, userID uuid.UUID) error {
	return s.repo.DeleteStory(ctx, storyID, userID)
}

func (s *PostService) ListUserPosts(ctx context.Context, userID, viewerID uuid.UUID, limit, offset int) ([]*repository.Post, error) {
	posts, err := s.repo.ListPostsByUserID(ctx, userID, viewerID, limit, offset)
	return withPostsMediaType(posts), err
}

func (s *PostService) DeletePost(ctx context.Context, postID, userID uuid.UUID) error {
	return s.repo.DeletePost(ctx, postID, userID)
}

func (s *PostService) UpdatePost(ctx context.Context, postID, userID uuid.UUID, caption string) (*repository.Post, error) {
	existing, err := s.repo.GetPostByID(ctx, postID, userID)
	if err != nil {
		return nil, err
	}
	if existing == nil || existing.UserID != userID {
		return nil, ErrNotFoundOrUnauthorized
	}

	aiText := moderation.TextResult{
		ModerationStatus: "approved",
		ToxicityScore:    0,
		ModerationReason: "An toàn",
		Reachable:        true,
	}
	if strings.TrimSpace(caption) != "" {
		aiText = s.aiClient.CheckText(caption)
	}

	_, mediaURLs := moderation.NormalizeMediaInput(existing.Media)
	aiMedia, _ := s.aiClient.CheckMediaList(mediaURLs, "image")
	agg := moderation.Aggregate(aiText, aiMedia)

	isBlocked := agg.IsBlocked || existing.IsBlocked
	score := agg.Score
	status := agg.Status
	reason := agg.Reason
	if existing.IsBlocked && !agg.IsBlocked {
		status = existing.ModerationStatus
		reason = existing.ModerationReason
		if existing.ModerationScore > score {
			score = existing.ModerationScore
		}
	}

	post, err := s.repo.UpdatePost(ctx, postID, userID, caption, isBlocked, score, status, reason)
	if err != nil {
		return nil, err
	}
	if isBlocked {
		return withPostMediaType(post), ErrPostBlocked
	}
	return withPostMediaType(post), nil
}

func (s *PostService) DeleteComment(ctx context.Context, commentID, userID uuid.UUID) error {
	return s.repo.DeleteComment(ctx, commentID, userID)
}

func (s *PostService) ListPostLikers(ctx context.Context, postID uuid.UUID, limit, offset int) ([]*repository.PostLiker, error) {
	return s.repo.ListPostLikers(ctx, postID, limit, offset)
}

func (s *PostService) ListPostLikersInFollowings(ctx context.Context, postID, viewerID uuid.UUID, limit, offset int) ([]*repository.PostLiker, error) {
	return s.repo.ListPostLikersInFollowings(ctx, postID, viewerID, limit, offset)
}

func (s *PostService) SearchPosts(ctx context.Context, query string, viewerID uuid.UUID, limit, offset int) ([]*repository.Post, error) {
	posts, err := s.repo.SearchPosts(ctx, query, viewerID, limit, offset)
	return withPostsMediaType(posts), err
}

func (s *PostService) ToggleSavePost(ctx context.Context, userID, postID uuid.UUID) (bool, error) {
	return s.repo.ToggleSavePost(ctx, userID, postID)
}

func (s *PostService) ListSavedPosts(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Post, error) {
	posts, err := s.repo.ListSavedPosts(ctx, userID, limit, offset)
	return withPostsMediaType(posts), err
}

func (s *PostService) ListNotifications(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Notification, error) {
	return s.repo.ListNotifications(ctx, userID, limit, offset)
}

func (s *PostService) MarkNotificationRead(ctx context.Context, notifID, userID uuid.UUID) error {
	return s.repo.MarkNotificationRead(ctx, notifID, userID)
}

func (s *PostService) MarkAllNotificationsRead(ctx context.Context, userID uuid.UUID) error {
	return s.repo.MarkAllNotificationsRead(ctx, userID)
}

func (s *PostService) GetUnreadNotificationsCount(ctx context.Context, userID uuid.UUID) (int64, error) {
	return s.repo.GetUnreadNotificationsCount(ctx, userID)
}

func withPostMediaType(p *repository.Post) *repository.Post {
	if p != nil && p.MediaType == "" {
		_, urls := moderation.NormalizeMediaInput(p.Media)
		p.MediaURLs = urls
		resolved := "image"
		for _, u := range urls {
			if moderation.DetectMediaType(u, "image") == "video" {
				resolved = "video"
				break
			}
		}
		p.MediaType = resolved
	}
	return p
}

func withPostsMediaType(posts []*repository.Post) []*repository.Post {
	for _, p := range posts {
		withPostMediaType(p)
	}
	return posts
}

