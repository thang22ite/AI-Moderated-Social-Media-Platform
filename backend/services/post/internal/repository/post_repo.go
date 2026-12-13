package repository

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/moderation"
)

var ErrNotFoundOrUnauthorized = errors.New("not found or unauthorized")

type Post struct {
	ID               uuid.UUID `json:"id"`
	UserID           uuid.UUID `json:"user_id"`
	Username         string    `json:"username"`
	AvatarURL        string    `json:"avatar_url"`
	Caption          string    `json:"caption"`
	Media            string    `json:"media"`
	MediaURLs        []string  `json:"media_urls"`
	MediaType        string    `json:"media_type"`
	IsBlocked        bool      `json:"is_blocked"`
	AuthorBlocked    bool      `json:"-"`
	ModerationScore  int       `json:"moderation_score"`
	ModerationStatus string    `json:"moderation_status"`
	ModerationReason string    `json:"moderation_reason"`
	CreatedAt        time.Time `json:"created_at"`
	UpdatedAt        time.Time `json:"updated_at"`
	LikesCount       int64     `json:"likes_count"`
	CommentsCount    int64     `json:"comments_count"`
	IsLiked          bool      `json:"is_liked"`
	IsSaved          bool      `json:"is_saved"`
}

type PostLiker struct {
	ID        uuid.UUID `json:"id"`
	Username  string    `json:"username"`
	FullName  string    `json:"full_name"`
	AvatarURL string    `json:"avatar_url"`
}

type Comment struct {
	ID                  uuid.UUID  `json:"id"`
	PostID              uuid.UUID  `json:"post_id"`
	UserID              uuid.UUID  `json:"user_id"`
	Username            string     `json:"username"`
	AvatarURL           string     `json:"avatar_url"`
	Content             string     `json:"content"`
	RepliedToCommentID  *uuid.UUID `json:"replied_to_comment_id,omitempty"`
	IsBlocked           bool       `json:"is_blocked"`
	ToxicityScore       int        `json:"toxicity_score"`
	ModerationStatus    string     `json:"moderation_status"`
	ModerationReason    string     `json:"moderation_reason"`
	CreatedAt           time.Time  `json:"created_at"`
}

type Story struct {
	ID               uuid.UUID `json:"id"`
	UserID           uuid.UUID `json:"user_id"`
	Username         string    `json:"username"`
	AvatarURL        string    `json:"avatar_url"`
	ContentType      string    `json:"content_type"`
	ContentURL       string    `json:"content_url"`
	Duration         int       `json:"duration"`
	IsBlocked        bool      `json:"is_blocked"`
	ModerationScore  int       `json:"moderation_score"`
	ModerationStatus string    `json:"moderation_status"`
	ModerationReason string    `json:"moderation_reason"`
	CreatedAt        time.Time `json:"created_at"`
	ExpiresAt        time.Time `json:"expires_at"`
	ViewsCount       int64     `json:"views_count"`
	IsSeen           bool      `json:"is_seen"`
}

type PostRepository struct {
	db *sql.DB
}

func NewPostRepository(db *sql.DB) *PostRepository {
	return &PostRepository{db: db}
}

func (r *PostRepository) CreatePost(ctx context.Context, userID uuid.UUID, caption, media string, isBlocked bool, modScore int, modStatus, modReason string) (*Post, error) {
	postID := uuid.New()
	now := time.Now()

	p := &Post{
		ID:               postID,
		UserID:           userID,
		Caption:          caption,
		Media:            media,
		IsBlocked:        isBlocked,
		ModerationScore:  modScore,
		ModerationStatus: modStatus,
		ModerationReason: modReason,
		CreatedAt:        now,
		UpdatedAt:        now,
	}

	_, err := r.db.ExecContext(ctx, `
		INSERT INTO posts (id, user_id, caption, media, is_blocked, moderation_score, moderation_status, moderation_reason, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
	`, p.ID, p.UserID, p.Caption, p.Media, p.IsBlocked, p.ModerationScore, p.ModerationStatus, p.ModerationReason, p.CreatedAt, p.UpdatedAt)

	return p, err
}

func (r *PostRepository) GetPostByID(ctx context.Context, id uuid.UUID, viewerID uuid.UUID) (*Post, error) {
	row := r.db.QueryRowContext(ctx, `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, COALESCE(pr.is_blocked, FALSE), p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $2) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $2) as is_saved
		FROM posts p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.id = $1 LIMIT 1
	`, id, viewerID)

	var p Post
	var caption, media, modReason sql.NullString
	err := row.Scan(
		&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.AuthorBlocked, &p.ModerationScore,
		&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
		&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
	)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	p.Caption = caption.String
	p.Media = media.String
	p.ModerationReason = modReason.String
	return &p, nil
}

func (r *PostRepository) ListFeedPosts(ctx context.Context, viewerID uuid.UUID, limit, offset int, onlyReels bool) ([]*Post, error) {
	reelsClause := ""
	if onlyReels {
		reelsClause = " AND (p.media ILIKE '%.mp4%' OR p.media ILIKE '%.mov%' OR p.media ILIKE '%.webm%')"
	}
	query := fmt.Sprintf(`
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $1) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $1) as is_saved
		FROM posts p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.is_blocked = FALSE
		  AND COALESCE(pr.is_blocked, FALSE) = FALSE
		  %s
		  AND (
		      p.user_id = $1
		      OR p.user_id IN (SELECT subscribed_to_id FROM subscriptions WHERE subscriber_id = $1)
		      OR NOT EXISTS (SELECT 1 FROM subscriptions WHERE subscriber_id = $1)
		  )
		ORDER BY p.created_at DESC
		LIMIT $2 OFFSET $3
	`, reelsClause)
	rows, err := r.db.QueryContext(ctx, query, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*Post, 0)
	for rows.Next() {
		var p Post
		var caption, media, modReason sql.NullString
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.ModerationScore,
			&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
			&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
		); err != nil {
			return nil, err
		}
		p.Caption = caption.String
		p.Media = media.String
		p.ModerationReason = modReason.String
		posts = append(posts, &p)
	}
	return posts, nil
}


func (r *PostRepository) ToggleLike(ctx context.Context, userID, postID uuid.UUID) (bool, int64, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return false, 0, err
	}
	defer tx.Rollback()

	var postOwnerID uuid.UUID
	err = tx.QueryRowContext(ctx, `SELECT user_id FROM posts WHERE id = $1 AND is_blocked = FALSE`, postID).Scan(&postOwnerID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return false, 0, ErrNotFoundOrUnauthorized
		}
		return false, 0, err
	}

	var exists bool
	err = tx.QueryRowContext(ctx, `
		SELECT EXISTS (SELECT 1 FROM likes WHERE user_id = $1 AND post_id = $2)
	`, userID, postID).Scan(&exists)
	if err != nil {
		return false, 0, err
	}

	var isLiked bool
	if exists {
		_, err = tx.ExecContext(ctx, `DELETE FROM likes WHERE user_id = $1 AND post_id = $2`, userID, postID)
		if err != nil {
			return false, 0, err
		}
		isLiked = false
	} else {
		_, err = tx.ExecContext(ctx, `
			INSERT INTO likes (id, user_id, post_id, created_at)
			VALUES ($1, $2, $3, NOW())
		`, uuid.New(), userID, postID)
		if err != nil {
			return false, 0, err
		}
		isLiked = true

		if postOwnerID != userID {
			var likerName string
			_ = tx.QueryRowContext(ctx, `SELECT username FROM profiles WHERE id = $1`, userID).Scan(&likerName)
			if likerName == "" {
				likerName = "Ai đó"
			}
			_, _ = tx.ExecContext(ctx, `
				INSERT INTO notifications (id, recipient_id, sender_id, type, target_type, target_id, title, body, is_read, created_at)
				VALUES ($1, $2, $3, 'like', 'post', $4, $5, '', FALSE, NOW())
			`, uuid.New(), postOwnerID, userID, postID, likerName+" đã thích bài viết của bạn.")
		}
	}

	var likesCount int64
	if err := tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM likes WHERE post_id = $1`, postID).Scan(&likesCount); err != nil {
		return false, 0, err
	}
	if err := tx.Commit(); err != nil {
		return false, 0, err
	}
	return isLiked, likesCount, nil
}

func (r *PostRepository) CreateComment(ctx context.Context, postID, userID uuid.UUID, content string, repliedToCommentID *uuid.UUID, isBlocked bool, toxicityScore int, labels []string, status, reason string) (*Comment, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	var postOwnerID uuid.UUID
	err = tx.QueryRowContext(ctx, `SELECT user_id FROM posts WHERE id = $1 AND is_blocked = FALSE`, postID).Scan(&postOwnerID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrNotFoundOrUnauthorized
		}
		return nil, err
	}

	if repliedToCommentID != nil {
		var exists bool
		if err := tx.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM comments WHERE id = $1 AND post_id = $2)`, *repliedToCommentID, postID).Scan(&exists); err != nil {
			return nil, err
		}
		if !exists {
			return nil, ErrNotFoundOrUnauthorized
		}
	}

	commentID := uuid.New()
	now := time.Now()

	c := &Comment{
		ID:                 commentID,
		PostID:             postID,
		UserID:             userID,
		Content:            content,
		RepliedToCommentID: repliedToCommentID,
		IsBlocked:          isBlocked,
		ToxicityScore:      toxicityScore,
		ModerationStatus:   status,
		ModerationReason:   reason,
		CreatedAt:          now,
	}

	_, err = tx.ExecContext(ctx, `
		INSERT INTO comments (id, post_id, user_id, content, replied_to_comment_id, is_blocked, toxicity_score, moderation_labels, moderation_status, moderation_reason, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE(string_to_array(NULLIF($8, ''), ','), '{}'::text[]), $9, $10, $11)
	`, c.ID, c.PostID, c.UserID, c.Content, c.RepliedToCommentID, c.IsBlocked, c.ToxicityScore, strings.Join(labels, ","), c.ModerationStatus, c.ModerationReason, c.CreatedAt)
	if err != nil {
		return nil, err
	}

	if !isBlocked && postOwnerID != userID {
		var commenterName string
		_ = tx.QueryRowContext(ctx, `SELECT username FROM profiles WHERE id = $1`, userID).Scan(&commenterName)
		if commenterName == "" {
			commenterName = "Ai đó"
		}
		_, _ = tx.ExecContext(ctx, `
			INSERT INTO notifications (id, recipient_id, sender_id, type, target_type, target_id, title, body, is_read, created_at)
			VALUES ($1, $2, $3, 'comment', 'post', $4, $5, $6, FALSE, NOW())
		`, uuid.New(), postOwnerID, userID, postID, commenterName+" đã bình luận về bài viết của bạn.", content)
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}
	return c, nil
}

func (r *PostRepository) ListCommentsByPostID(ctx context.Context, postID uuid.UUID, limit, offset int) ([]*Comment, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT c.id, c.post_id, c.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       c.content, c.replied_to_comment_id, c.is_blocked, c.toxicity_score, c.moderation_status, c.moderation_reason, c.created_at
		FROM comments c
		LEFT JOIN profiles pr ON pr.id = c.user_id
		WHERE c.post_id = $1 AND c.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY c.created_at ASC
		LIMIT $2 OFFSET $3
	`, postID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	comments := make([]*Comment, 0)
	for rows.Next() {
		var c Comment
		var reason sql.NullString
		if err := rows.Scan(
			&c.ID, &c.PostID, &c.UserID, &c.Username, &c.AvatarURL, &c.Content, &c.RepliedToCommentID,
			&c.IsBlocked, &c.ToxicityScore, &c.ModerationStatus, &reason, &c.CreatedAt,
		); err != nil {
			return nil, err
		}
		c.ModerationReason = reason.String
		comments = append(comments, &c)
	}
	return comments, nil
}

func (r *PostRepository) ListRepliesByCommentID(ctx context.Context, commentID uuid.UUID, limit, offset int) ([]*Comment, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT c.id, c.post_id, c.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       c.content, c.replied_to_comment_id, c.is_blocked, c.toxicity_score, c.moderation_status, c.moderation_reason, c.created_at
		FROM comments c
		LEFT JOIN profiles pr ON pr.id = c.user_id
		WHERE c.replied_to_comment_id = $1 AND c.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY c.created_at ASC
		LIMIT $2 OFFSET $3
	`, commentID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	comments := make([]*Comment, 0)
	for rows.Next() {
		var c Comment
		var reason sql.NullString
		if err := rows.Scan(
			&c.ID, &c.PostID, &c.UserID, &c.Username, &c.AvatarURL, &c.Content, &c.RepliedToCommentID,
			&c.IsBlocked, &c.ToxicityScore, &c.ModerationStatus, &reason, &c.CreatedAt,
		); err != nil {
			return nil, err
		}
		c.ModerationReason = reason.String
		comments = append(comments, &c)
	}
	return comments, nil
}

func (r *PostRepository) CreateStory(ctx context.Context, userID uuid.UUID, contentType, contentURL string, duration int, isBlocked bool, modStatus string, modScore int, modReason string) (*Story, error) {
	storyID := uuid.New()
	now := time.Now()
	expires := now.Add(24 * time.Hour)

	s := &Story{
		ID:               storyID,
		UserID:           userID,
		ContentType:      contentType,
		ContentURL:       contentURL,
		Duration:         duration,
		IsBlocked:        isBlocked,
		ModerationStatus: modStatus,
		ModerationScore:  modScore,
		ModerationReason: modReason,
		CreatedAt:        now,
		ExpiresAt:        expires,
	}

	_, err := r.db.ExecContext(ctx, `
		INSERT INTO stories (id, user_id, content_type, content_url, duration, is_blocked, moderation_status, moderation_score, moderation_reason, created_at, expires_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
	`, s.ID, s.UserID, s.ContentType, s.ContentURL, s.Duration, s.IsBlocked, s.ModerationStatus, s.ModerationScore, s.ModerationReason, s.CreatedAt, s.ExpiresAt)

	return s, err
}

func (r *PostRepository) ListActiveStories(ctx context.Context, viewerID, authorID uuid.UUID) ([]*Story, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT s.id, s.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       s.content_type, s.content_url, s.duration, s.is_blocked, s.moderation_status, s.created_at, s.expires_at,
		       (SELECT COUNT(*) FROM story_views sv WHERE sv.story_id = s.id) as views_count,
		       EXISTS(SELECT 1 FROM story_views sv WHERE sv.story_id = s.id AND sv.viewer_id = $1) as is_seen
		FROM stories s
		LEFT JOIN profiles pr ON pr.id = s.user_id
		WHERE s.expires_at > NOW() AND s.is_blocked = FALSE
		  AND COALESCE(pr.is_blocked, FALSE) = FALSE
		  AND ($2 = '00000000-0000-0000-0000-000000000000'::uuid OR s.user_id = $2)
		  AND (
		      $2 <> '00000000-0000-0000-0000-000000000000'::uuid
		      OR $1 = '00000000-0000-0000-0000-000000000000'::uuid
		      OR s.user_id = $1
		      OR s.user_id IN (SELECT subscribed_to_id FROM subscriptions WHERE subscriber_id = $1)
		      OR NOT EXISTS (SELECT 1 FROM subscriptions WHERE subscriber_id = $1)
		  )
		ORDER BY s.created_at ASC
	`, viewerID, authorID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	stories := make([]*Story, 0)
	for rows.Next() {
		var s Story
		if err := rows.Scan(
			&s.ID, &s.UserID, &s.Username, &s.AvatarURL, &s.ContentType, &s.ContentURL, &s.Duration,
			&s.IsBlocked, &s.ModerationStatus, &s.CreatedAt, &s.ExpiresAt, &s.ViewsCount, &s.IsSeen,
		); err != nil {
			return nil, err
		}
		stories = append(stories, &s)
	}
	return stories, nil
}

func (r *PostRepository) ListArchivedStories(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Story, error) {
	if limit <= 0 || limit > 50 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT s.id, s.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       s.content_type, s.content_url, s.duration, s.is_blocked, s.moderation_status, s.created_at, s.expires_at,
		       (SELECT COUNT(*) FROM story_views sv WHERE sv.story_id = s.id) as views_count,
		       TRUE as is_seen
		FROM stories s
		LEFT JOIN profiles pr ON pr.id = s.user_id
		WHERE s.user_id = $1 AND s.expires_at <= NOW() AND s.is_blocked = FALSE
		ORDER BY s.created_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	stories := make([]*Story, 0)
	for rows.Next() {
		var s Story
		if err := rows.Scan(
			&s.ID, &s.UserID, &s.Username, &s.AvatarURL, &s.ContentType, &s.ContentURL, &s.Duration,
			&s.IsBlocked, &s.ModerationStatus, &s.CreatedAt, &s.ExpiresAt, &s.ViewsCount, &s.IsSeen,
		); err != nil {
			return nil, err
		}
		stories = append(stories, &s)
	}
	return stories, nil
}

func (r *PostRepository) ListRecommendedPosts(ctx context.Context, viewerID uuid.UUID, limit, offset int) ([]*Post, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $1) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $1) as is_saved
		FROM posts p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.is_blocked = FALSE
		  AND COALESCE(pr.is_blocked, FALSE) = FALSE
		  AND (
		      $1 = '00000000-0000-0000-0000-000000000000'::uuid
		      OR (p.user_id <> $1 AND p.user_id NOT IN (SELECT subscribed_to_id FROM subscriptions WHERE subscriber_id = $1))
		  )
		ORDER BY likes_count DESC, p.created_at DESC
		LIMIT $2 OFFSET $3
	`, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*Post, 0)
	for rows.Next() {
		var p Post
		var caption, media, modReason sql.NullString
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.ModerationScore,
			&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
			&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
		); err != nil {
			return nil, err
		}
		p.Caption = caption.String
		p.Media = media.String
		p.ModerationReason = modReason.String
		posts = append(posts, &p)
	}
	return posts, nil
}

func (r *PostRepository) RecordStoryView(ctx context.Context, storyID, viewerID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO story_views (id, story_id, viewer_id, viewed_at)
		SELECT $1, s.id, $3, NOW()
		FROM stories s
		WHERE s.id = $2 AND s.is_blocked = FALSE AND s.expires_at > NOW()
		ON CONFLICT (story_id, viewer_id) DO NOTHING
	`, uuid.New(), storyID, viewerID)
	return err
}

func (r *PostRepository) ListPostsByUserID(ctx context.Context, userID, viewerID uuid.UUID, limit, offset int) ([]*Post, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $2) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $2) as is_saved
		FROM posts p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.user_id = $1 AND p.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY p.created_at DESC
		LIMIT $3 OFFSET $4
	`, userID, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*Post, 0)
	for rows.Next() {
		var p Post
		var caption, media, modReason sql.NullString
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.ModerationScore,
			&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
			&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
		); err != nil {
			return nil, err
		}
		p.Caption = caption.String
		p.Media = media.String
		p.ModerationReason = modReason.String
		posts = append(posts, &p)
	}
	return posts, nil
}


func (r *PostRepository) DeletePost(ctx context.Context, postID, userID uuid.UUID) error {
	var media string
	err := r.db.QueryRowContext(ctx, `
		DELETE FROM posts WHERE id = $1 AND user_id = $2 RETURNING COALESCE(media, '')
	`, postID, userID).Scan(&media)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return ErrNotFoundOrUnauthorized
		}
		return err
	}
	moderation.RemoveUploadedMediaFiles(media)
	return nil
}

func (r *PostRepository) UpdatePost(ctx context.Context, postID, userID uuid.UUID, caption string, isBlocked bool, score int, status, reason string) (*Post, error) {
	res, err := r.db.ExecContext(ctx, `
		UPDATE posts
		SET caption = $3,
		    is_blocked = $4,
		    moderation_score = $5,
		    moderation_status = $6,
		    moderation_reason = $7,
		    updated_at = NOW()
		WHERE id = $1 AND user_id = $2
	`, postID, userID, caption, isBlocked, score, status, reason)
	if err != nil {
		return nil, err
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		return nil, ErrNotFoundOrUnauthorized
	}
	return r.GetPostByID(ctx, postID, userID)
}

func (r *PostRepository) DeleteComment(ctx context.Context, commentID, userID uuid.UUID) error {
	res, err := r.db.ExecContext(ctx, `
		DELETE FROM comments 
		WHERE id = $1 AND (user_id = $2 OR post_id IN (SELECT id FROM posts WHERE user_id = $2))
	`, commentID, userID)
	if err != nil {
		return err
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		return ErrNotFoundOrUnauthorized
	}
	return nil
}

func (r *PostRepository) DeleteStory(ctx context.Context, storyID, userID uuid.UUID) error {
	var contentURL string
	err := r.db.QueryRowContext(ctx, `
		DELETE FROM stories WHERE id = $1 AND user_id = $2 RETURNING COALESCE(content_url, '')
	`, storyID, userID).Scan(&contentURL)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return ErrNotFoundOrUnauthorized
		}
		return err
	}
	moderation.RemoveUploadedMediaFiles(contentURL)
	return nil
}

func (r *PostRepository) ListPostLikers(ctx context.Context, postID uuid.UUID, limit, offset int) ([]*PostLiker, error) {
	if limit <= 0 || limit > 50 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT pr.id, COALESCE(pr.username, 'user'), COALESCE(pr.full_name, ''), COALESCE(pr.avatar_url, '')
		FROM likes l
		LEFT JOIN profiles pr ON pr.id = l.user_id
		WHERE l.post_id = $1 AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY l.created_at DESC
		LIMIT $2 OFFSET $3
	`, postID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	likers := make([]*PostLiker, 0)
	for rows.Next() {
		var pl PostLiker
		var avatar, fullName sql.NullString
		if err := rows.Scan(&pl.ID, &pl.Username, &fullName, &avatar); err != nil {
			return nil, err
		}
		pl.FullName = fullName.String
		pl.AvatarURL = avatar.String
		likers = append(likers, &pl)
	}
	return likers, nil
}

func (r *PostRepository) ListPostLikersInFollowings(ctx context.Context, postID, viewerID uuid.UUID, limit, offset int) ([]*PostLiker, error) {
	if limit <= 0 || limit > 20 {
		limit = 3
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT pr.id, COALESCE(pr.username, 'user'), COALESCE(pr.full_name, ''), COALESCE(pr.avatar_url, '')
		FROM likes l
		JOIN subscriptions s ON s.subscribed_to_id = l.user_id AND s.subscriber_id = $2
		LEFT JOIN profiles pr ON pr.id = l.user_id
		WHERE l.post_id = $1 AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY l.created_at DESC
		LIMIT $3 OFFSET $4
	`, postID, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	likers := make([]*PostLiker, 0)
	for rows.Next() {
		var pl PostLiker
		var avatar, fullName sql.NullString
		if err := rows.Scan(&pl.ID, &pl.Username, &fullName, &avatar); err != nil {
			return nil, err
		}
		pl.FullName = fullName.String
		pl.AvatarURL = avatar.String
		likers = append(likers, &pl)
	}
	return likers, nil
}

func (r *PostRepository) SearchPosts(ctx context.Context, query string, viewerID uuid.UUID, limit, offset int) ([]*Post, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	pattern := "%" + query + "%"
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $2) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $2) as is_saved
		FROM posts p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.caption ILIKE $1 AND p.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY p.created_at DESC
		LIMIT $3 OFFSET $4
	`, pattern, viewerID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*Post, 0)
	for rows.Next() {
		var p Post
		var caption, media, modReason sql.NullString
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.ModerationScore,
			&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
			&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
		); err != nil {
			return nil, err
		}
		p.Caption = caption.String
		p.Media = media.String
		p.ModerationReason = modReason.String
		posts = append(posts, &p)
	}
	return posts, nil
}


func (r *PostRepository) ToggleSavePost(ctx context.Context, userID, postID uuid.UUID) (bool, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return false, err
	}
	defer tx.Rollback()

	var postExists bool
	err = tx.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM posts WHERE id = $1 AND is_blocked = FALSE)`, postID).Scan(&postExists)
	if err != nil {
		return false, err
	}
	if !postExists {
		return false, ErrNotFoundOrUnauthorized
	}

	var exists bool
	err = tx.QueryRowContext(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM saved_posts
			WHERE user_id = $1 AND post_id = $2
		)
	`, userID, postID).Scan(&exists)
	if err != nil {
		return false, err
	}

	if exists {
		if _, err := tx.ExecContext(ctx, `
			DELETE FROM saved_posts
			WHERE user_id = $1 AND post_id = $2
		`, userID, postID); err != nil {
			return false, err
		}
		if err := tx.Commit(); err != nil {
			return false, err
		}
		return false, nil
	}

	if _, err := tx.ExecContext(ctx, `
		INSERT INTO saved_posts (id, user_id, post_id, created_at)
		VALUES ($1, $2, $3, NOW())
	`, uuid.New(), userID, postID); err != nil {
		return false, err
	}
	if err := tx.Commit(); err != nil {
		return false, err
	}
	return true, nil
}

func (r *PostRepository) ListSavedPosts(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Post, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'user'), COALESCE(pr.avatar_url, ''),
		       p.caption, p.media, p.is_blocked, p.moderation_score,
		       p.moderation_status, p.moderation_reason, p.created_at, p.updated_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id AND c.is_blocked = FALSE) as comments_count,
		       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $1) as is_liked,
		       EXISTS(SELECT 1 FROM saved_posts sp WHERE sp.post_id = p.id AND sp.user_id = $1) as is_saved
		FROM saved_posts sp
		JOIN posts p ON p.id = sp.post_id
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE sp.user_id = $1 AND p.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		ORDER BY sp.created_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*Post, 0)
	for rows.Next() {
		var p Post
		var caption, media, modReason sql.NullString
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.AvatarURL, &caption, &media, &p.IsBlocked, &p.ModerationScore,
			&p.ModerationStatus, &modReason, &p.CreatedAt, &p.UpdatedAt,
			&p.LikesCount, &p.CommentsCount, &p.IsLiked, &p.IsSaved,
		); err != nil {
			return nil, err
		}
		p.Caption = caption.String
		p.Media = media.String
		p.ModerationReason = modReason.String
		posts = append(posts, &p)
	}
	return posts, nil
}

// ─── NOTIFICATIONS ─────────────────────────────────────────────────────────

type Notification struct {
	ID             uuid.UUID  `json:"id"`
	RecipientID    uuid.UUID  `json:"recipient_id"`
	SenderID       *uuid.UUID `json:"sender_id,omitempty"`
	SenderUsername string     `json:"sender_username,omitempty"`
	SenderAvatar   string     `json:"sender_avatar,omitempty"`
	Type           string     `json:"type"`
	TargetType     string     `json:"target_type,omitempty"`
	TargetID       *uuid.UUID `json:"target_id,omitempty"`
	Title          string     `json:"title"`
	Body           string     `json:"body"`
	IsRead         bool       `json:"is_read"`
	CreatedAt      time.Time  `json:"created_at"`
}

func (r *PostRepository) ListNotifications(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Notification, error) {
	if limit <= 0 || limit > 50 {
		limit = 20
	}
	if offset < 0 {
		offset = 0
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT n.id, n.recipient_id, n.sender_id, COALESCE(pr.username, ''), COALESCE(pr.avatar_url, ''),
		       n.type, COALESCE(n.target_type, ''), n.target_id, COALESCE(n.title, ''), COALESCE(n.body, ''), n.is_read, n.created_at
		FROM notifications n
		LEFT JOIN profiles pr ON pr.id = n.sender_id
		WHERE n.recipient_id = $1
		ORDER BY n.created_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	notifs := make([]*Notification, 0)
	for rows.Next() {
		var n Notification
		if err := rows.Scan(
			&n.ID, &n.RecipientID, &n.SenderID, &n.SenderUsername, &n.SenderAvatar,
			&n.Type, &n.TargetType, &n.TargetID, &n.Title, &n.Body, &n.IsRead, &n.CreatedAt,
		); err != nil {
			return nil, err
		}
		notifs = append(notifs, &n)
	}
	return notifs, nil
}

func (r *PostRepository) MarkNotificationRead(ctx context.Context, notifID, userID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		UPDATE notifications SET is_read = TRUE WHERE id = $1 AND recipient_id = $2
	`, notifID, userID)
	return err
}

func (r *PostRepository) MarkAllNotificationsRead(ctx context.Context, userID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		UPDATE notifications SET is_read = TRUE WHERE recipient_id = $1
	`, userID)
	return err
}

func (r *PostRepository) GetUnreadNotificationsCount(ctx context.Context, userID uuid.UUID) (int64, error) {
	var count int64
	err := r.db.QueryRowContext(ctx, `
		SELECT COUNT(*) FROM notifications WHERE recipient_id = $1 AND is_read = FALSE
	`, userID).Scan(&count)
	return count, err
}

func (r *PostRepository) CleanupExpiredStories(ctx context.Context, olderThanHours int) (int64, error) {
	res, err := r.db.ExecContext(ctx, `
		DELETE FROM stories
		WHERE expires_at < NOW() - ($1 || ' hours')::INTERVAL
	`, olderThanHours)
	if err != nil {
		return 0, err
	}
	return res.RowsAffected()
}


