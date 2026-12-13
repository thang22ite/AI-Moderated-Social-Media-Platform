package repository

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"

	"instagram_clone/core/moderation"
)

var (
	ErrSelfBlock        = errors.New("không thể tự khóa tài khoản của chính mình")
	ErrCannotBlockAdmin = errors.New("không thể khóa tài khoản quản trị viên")
	ErrUserNotFound     = errors.New("không tìm thấy người dùng")
	ErrReportNotFound   = errors.New("không tìm thấy báo cáo")
)

type DashboardStats struct {
	TotalUsers     int64 `json:"total_users"`
	TotalPosts     int64 `json:"total_posts"`
	TotalComments  int64 `json:"total_comments"`
	TotalReports   int64 `json:"total_reports"`
	BlockedContent int64 `json:"blocked_content"`
}

type AdminUser struct {
	ID        uuid.UUID `json:"id"`
	Email     string    `json:"email"`
	Username  string    `json:"username"`
	FullName  string    `json:"full_name"`
	AvatarURL string    `json:"avatar_url"`
	Role      string    `json:"role"`
	IsBlocked bool      `json:"is_blocked"`
	CreatedAt time.Time `json:"created_at"`
}

type ModerationComment struct {
	ID               uuid.UUID `json:"id"`
	PostID           uuid.UUID `json:"post_id"`
	UserID           uuid.UUID `json:"user_id"`
	Username         string    `json:"username"`
	AvatarURL        string    `json:"avatar_url"`
	Content          string    `json:"content"`
	ToxicityScore    int       `json:"toxicity_score"`
	ModerationStatus string    `json:"moderation_status"`
	ModerationReason string    `json:"moderation_reason"`
	CreatedAt        time.Time `json:"created_at"`
}

type ModerationStatusCounts struct {
	Total        int `json:"total"`
	Pending      int `json:"pending"`
	ManualReview int `json:"manual_review"`
	Blocked      int `json:"blocked"`
	Approved     int `json:"approved"`
}

type ModerationSummary struct {
	Posts    ModerationStatusCounts `json:"posts"`
	Comments ModerationStatusCounts `json:"comments"`
	Stories  ModerationStatusCounts `json:"stories"`
}

type ReportItem struct {
	ID               uuid.UUID  `json:"id"`
	ReporterID       *uuid.UUID `json:"reporter_id,omitempty"`
	ReporterUsername string     `json:"reporter_username"`
	ReporterAvatar   string     `json:"reporter_avatar"`
	TargetType       string     `json:"target_type"`
	TargetID         uuid.UUID  `json:"target_id"`
	Reason           string     `json:"reason"`
	Description      string     `json:"description"`
	Status           string     `json:"status"`
	CreatedAt        time.Time  `json:"created_at"`
	ResolvedAt       *time.Time `json:"resolved_at,omitempty"`
}

type AdminRepository struct {
	db *sql.DB
}

func NewAdminRepository(db *sql.DB) *AdminRepository {
	return &AdminRepository{db: db}
}

func (r *AdminRepository) GetDashboardStats(ctx context.Context) (*DashboardStats, error) {
	stats := &DashboardStats{}

	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM profiles`).Scan(&stats.TotalUsers); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM posts`).Scan(&stats.TotalPosts); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM comments`).Scan(&stats.TotalComments); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM reports WHERE status = 'pending'`).Scan(&stats.TotalReports); err != nil {
		return nil, err
	}

	var blockedPosts, blockedComments, blockedStories int64
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM posts WHERE is_blocked = TRUE`).Scan(&blockedPosts); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM comments WHERE is_blocked = TRUE`).Scan(&blockedComments); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM stories WHERE is_blocked = TRUE`).Scan(&blockedStories); err != nil {
		return nil, err
	}
	stats.BlockedContent = blockedPosts + blockedComments + blockedStories

	return stats, nil
}

type DailyMetric struct {
	Name    string `json:"name"`
	Users   int64  `json:"users"`
	Posts   int64  `json:"posts"`
	Blocked int64  `json:"blocked"`
}

type ModerationSlice struct {
	Name  string `json:"name"`
	Value int64  `json:"value"`
	Color string `json:"color"`
}

type DashboardCharts struct {
	WeeklyData     []DailyMetric     `json:"weekly_data"`
	ModerationData []ModerationSlice `json:"moderation_data"`
}

func (r *AdminRepository) GetDashboardCharts(ctx context.Context) (*DashboardCharts, error) {
	charts := &DashboardCharts{
		WeeklyData: make([]DailyMetric, 0, 7),
	}

	now := time.Now()
	dayNames := []string{"Chủ nhật", "Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7"}
	for i := 6; i >= 0; i-- {
		targetDay := now.AddDate(0, 0, -i)
		startOfDay := time.Date(targetDay.Year(), targetDay.Month(), targetDay.Day(), 0, 0, 0, 0, targetDay.Location())
		endOfDay := startOfDay.AddDate(0, 0, 1)
		weekdayName := dayNames[targetDay.Weekday()]

		var uCount, pCount, bCount int64
		if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM profiles WHERE created_at >= $1 AND created_at < $2`, startOfDay, endOfDay).Scan(&uCount); err != nil {
			return nil, err
		}
		if err := r.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM posts WHERE created_at >= $1 AND created_at < $2`, startOfDay, endOfDay).Scan(&pCount); err != nil {
			return nil, err
		}
		if err := r.db.QueryRowContext(ctx, `SELECT (SELECT COUNT(*) FROM posts WHERE is_blocked = TRUE AND created_at >= $1 AND created_at < $2) + (SELECT COUNT(*) FROM comments WHERE is_blocked = TRUE AND created_at >= $1 AND created_at < $2)`, startOfDay, endOfDay).Scan(&bCount); err != nil {
			return nil, err
		}

		charts.WeeklyData = append(charts.WeeklyData, DailyMetric{
			Name:    weekdayName,
			Users:   uCount,
			Posts:   pCount,
			Blocked: bCount,
		})
	}

	var approvedCount, reviewCount, blockedCount int64
	if err := r.db.QueryRowContext(ctx, `SELECT (SELECT COUNT(*) FROM comments WHERE moderation_status = 'approved') + (SELECT COUNT(*) FROM posts WHERE moderation_status = 'approved')`).Scan(&approvedCount); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT (SELECT COUNT(*) FROM comments WHERE moderation_status = 'manual_review') + (SELECT COUNT(*) FROM posts WHERE moderation_status = 'manual_review')`).Scan(&reviewCount); err != nil {
		return nil, err
	}
	if err := r.db.QueryRowContext(ctx, `SELECT (SELECT COUNT(*) FROM comments WHERE is_blocked = TRUE) + (SELECT COUNT(*) FROM posts WHERE is_blocked = TRUE)`).Scan(&blockedCount); err != nil {
		return nil, err
	}

	charts.ModerationData = []ModerationSlice{
		{Name: "Đã duyệt", Value: approvedCount, Color: "#4caf50"},
		{Name: "Cần duyệt tay", Value: reviewCount, Color: "#ff9800"},
		{Name: "Bị chặn", Value: blockedCount, Color: "#f44336"},
	}

	return charts, nil
}

func (r *AdminRepository) ListUsers(ctx context.Context, search string, limit, offset int) ([]*AdminUser, int64, error) {
	whereClause := " WHERE 1=1"
	args := []interface{}{}
	argIdx := 1

	if search != "" {
		whereClause += fmt.Sprintf(" AND (username ILIKE $%d OR full_name ILIKE $%d OR email ILIKE $%d)", argIdx, argIdx, argIdx)
		args = append(args, "%"+search+"%")
		argIdx++
	}

	var total int64
	if err := r.db.QueryRowContext(ctx, "SELECT COUNT(*) FROM profiles"+whereClause, args...).Scan(&total); err != nil {
		return nil, 0, err
	}

	baseQuery := `
		SELECT id, email, username, full_name, avatar_url, role, is_blocked, created_at
		FROM profiles` + whereClause + fmt.Sprintf(" ORDER BY created_at DESC LIMIT $%d OFFSET $%d", argIdx, argIdx+1)
	queryArgs := append(append([]interface{}{}, args...), limit, offset)

	rows, err := r.db.QueryContext(ctx, baseQuery, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	users := make([]*AdminUser, 0)
	for rows.Next() {
		var u AdminUser
		var username, fullName, avatar sql.NullString
		if err := rows.Scan(&u.ID, &u.Email, &username, &fullName, &avatar, &u.Role, &u.IsBlocked, &u.CreatedAt); err != nil {
			return nil, 0, err
		}
		u.Username = username.String
		u.FullName = fullName.String
		u.AvatarURL = avatar.String
		users = append(users, &u)
	}
	return users, total, nil
}

func (r *AdminRepository) LogModeration(ctx context.Context, moderatorID *uuid.UUID, targetType string, targetID uuid.UUID, action, reason string, score int) {
	_, _ = r.db.ExecContext(ctx, `
		INSERT INTO moderation_logs (id, moderator_id, target_type, target_id, action, reason, score, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
	`, uuid.New(), moderatorID, targetType, targetID, action, reason, score)
}

func (r *AdminRepository) SetUserBlocked(ctx context.Context, moderatorID *uuid.UUID, userID uuid.UUID, blocked bool) error {
	if moderatorID != nil && *moderatorID == userID {
		return ErrSelfBlock
	}

	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	var targetRole string
	if err := tx.QueryRowContext(ctx, `SELECT COALESCE(role, 'user') FROM profiles WHERE id = $1`, userID).Scan(&targetRole); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return ErrUserNotFound
		}
		return err
	}
	if targetRole == "admin" {
		return ErrCannotBlockAdmin
	}

	_, err = tx.ExecContext(ctx, `UPDATE users SET is_blocked = $2, updated_at = NOW() WHERE id = $1`, userID, blocked)
	if err != nil {
		return err
	}
	_, err = tx.ExecContext(ctx, `UPDATE profiles SET is_blocked = $2, updated_at = NOW() WHERE id = $1`, userID, blocked)
	if err != nil {
		return err
	}
	if blocked {
		_, _ = tx.ExecContext(ctx, `UPDATE refresh_tokens SET revoked = TRUE WHERE user_id = $1`, userID)
	}

	if err := tx.Commit(); err != nil {
		return err
	}

	action := "unblock"
	if blocked {
		action = "block"
	}
	r.LogModeration(ctx, moderatorID, "user", userID, action, "Admin set user blocked", 0)
	return nil
}

func (r *AdminRepository) queryModerationCounts(ctx context.Context, table string) (ModerationStatusCounts, error) {
	var summary ModerationStatusCounts
	rows, err := r.db.QueryContext(ctx, fmt.Sprintf(`
		SELECT COALESCE(moderation_status, 'approved') as status, COUNT(*)
		FROM %s
		GROUP BY moderation_status
	`, table))
	if err != nil {
		return summary, err
	}
	defer rows.Close()

	for rows.Next() {
		var status string
		var count int
		if err := rows.Scan(&status, &count); err != nil {
			return summary, err
		}
		summary.Total += count
		switch status {
		case "pending":
			summary.Pending = count
		case "manual_review":
			summary.ManualReview = count
		case "blocked":
			summary.Blocked = count
		case "approved":
			summary.Approved = count
		}
	}
	return summary, rows.Err()
}

func (r *AdminRepository) GetModerationSummary(ctx context.Context) (*ModerationSummary, error) {
	var s ModerationSummary
	var err error

	if s.Posts, err = r.queryModerationCounts(ctx, "posts"); err != nil {
		return nil, err
	}
	if s.Comments, err = r.queryModerationCounts(ctx, "comments"); err != nil {
		return nil, err
	}
	if s.Stories, err = r.queryModerationCounts(ctx, "stories"); err != nil {
		return nil, err
	}

	return &s, nil
}

func (r *AdminRepository) ListCommentsModeration(ctx context.Context, status, search string, limit, offset int) ([]*ModerationComment, int64, error) {
	whereClause := " WHERE 1=1"
	args := []interface{}{}
	argIdx := 1

	if status != "" && status != "all" {
		whereClause += fmt.Sprintf(" AND c.moderation_status = $%d", argIdx)
		args = append(args, status)
		argIdx++
	}
	if search != "" {
		whereClause += fmt.Sprintf(" AND (c.content ILIKE $%d OR pr.username ILIKE $%d)", argIdx, argIdx)
		args = append(args, "%"+search+"%")
		argIdx++
	}

	var total int64
	if err := r.db.QueryRowContext(ctx, "SELECT COUNT(*) FROM comments c LEFT JOIN profiles pr ON pr.id = c.user_id"+whereClause, args...).Scan(&total); err != nil {
		return nil, 0, err
	}

	baseQuery := `
		SELECT c.id, c.post_id, c.user_id, COALESCE(pr.username, 'anonymous') as username,
		       COALESCE(pr.avatar_url, '') as avatar_url,
		       c.content, c.toxicity_score, COALESCE(c.moderation_status, 'approved') as moderation_status,
		       c.moderation_reason, c.created_at
		FROM comments c
		LEFT JOIN profiles pr ON pr.id = c.user_id` + whereClause + fmt.Sprintf(" ORDER BY c.created_at DESC LIMIT $%d OFFSET $%d", argIdx, argIdx+1)
	queryArgs := append(append([]interface{}{}, args...), limit, offset)

	rows, err := r.db.QueryContext(ctx, baseQuery, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	comments := make([]*ModerationComment, 0)
	for rows.Next() {
		var c ModerationComment
		var reason sql.NullString
		if err := rows.Scan(
			&c.ID, &c.PostID, &c.UserID, &c.Username, &c.AvatarURL,
			&c.Content, &c.ToxicityScore, &c.ModerationStatus, &reason, &c.CreatedAt,
		); err != nil {
			return nil, 0, err
		}
		c.ModerationReason = reason.String
		comments = append(comments, &c)
	}
	return comments, total, nil
}

func (r *AdminRepository) UpdateCommentAction(ctx context.Context, moderatorID *uuid.UUID, commentID uuid.UUID, action string) error {
	isBlocked := action == "block"
	status := "approved"
	reason := "Admin đã duyệt thủ công"
	if isBlocked {
		status = "blocked"
		reason = "Admin đã chặn thủ công"
	}

	res, err := r.db.ExecContext(ctx, `
		UPDATE comments
		SET is_blocked = $2, moderation_status = $3, moderation_reason = $4, moderated_at = NOW()
		WHERE id = $1
	`, commentID, isBlocked, status, reason)
	if err != nil {
		return err
	}
	if affected, _ := res.RowsAffected(); affected == 0 {
		return sql.ErrNoRows
	}
	r.LogModeration(ctx, moderatorID, "comment", commentID, action, reason, 0)
	return nil
}

func (r *AdminRepository) ListReports(ctx context.Context, status, search string, limit, offset int) ([]*ReportItem, int64, error) {
	whereClause := " WHERE 1=1"
	args := []interface{}{}
	argIdx := 1

	if status != "" && status != "all" {
		whereClause += fmt.Sprintf(" AND r.status = $%d", argIdx)
		args = append(args, status)
		argIdx++
	}
	if search != "" {
		whereClause += fmt.Sprintf(" AND (r.reason ILIKE $%d OR r.description ILIKE $%d OR pr.username ILIKE $%d)", argIdx, argIdx, argIdx)
		args = append(args, "%"+search+"%")
		argIdx++
	}

	var total int64
	if err := r.db.QueryRowContext(ctx, "SELECT COUNT(*) FROM reports r LEFT JOIN profiles pr ON pr.id = r.reporter_id"+whereClause, args...).Scan(&total); err != nil {
		return nil, 0, err
	}

	baseQuery := `
		SELECT r.id, r.reporter_id, COALESCE(pr.username, 'anonymous') as reporter_username,
		       COALESCE(pr.avatar_url, '') as reporter_avatar,
		       r.target_type, r.target_id, r.reason, r.description, r.status, r.created_at, r.resolved_at
		FROM reports r
		LEFT JOIN profiles pr ON pr.id = r.reporter_id` + whereClause + fmt.Sprintf(" ORDER BY r.created_at DESC LIMIT $%d OFFSET $%d", argIdx, argIdx+1)
	queryArgs := append(append([]interface{}{}, args...), limit, offset)

	rows, err := r.db.QueryContext(ctx, baseQuery, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	reports := make([]*ReportItem, 0)
	for rows.Next() {
		var rpt ReportItem
		var desc sql.NullString
		if err := rows.Scan(
			&rpt.ID, &rpt.ReporterID, &rpt.ReporterUsername, &rpt.ReporterAvatar,
			&rpt.TargetType, &rpt.TargetID, &rpt.Reason, &desc, &rpt.Status, &rpt.CreatedAt, &rpt.ResolvedAt,
		); err != nil {
			return nil, 0, err
		}
		rpt.Description = desc.String
		reports = append(reports, &rpt)
	}
	return reports, total, nil
}

// ResolveReportWithAction updates a report's status and optionally deletes/blocks the reported target in a transaction.
// When a user is blocked as part of resolving the report, their user ID is returned so callers can invalidate active sessions.
func (r *AdminRepository) ResolveReportWithAction(ctx context.Context, moderatorID *uuid.UUID, reportID uuid.UUID, status string, deleteTarget bool) (*uuid.UUID, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	var targetType string
	var targetID uuid.UUID
	err = tx.QueryRowContext(ctx, `SELECT target_type, target_id FROM reports WHERE id = $1`, reportID).Scan(&targetType, &targetID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrReportNotFound
		}
		return nil, err
	}

	var blockedUserID *uuid.UUID
	var deletedMedia string
	if status == "approved" && deleteTarget {
		switch targetType {
		case "post":
			_ = tx.QueryRowContext(ctx, `DELETE FROM posts WHERE id = $1 RETURNING COALESCE(media, '')`, targetID).Scan(&deletedMedia)
		case "comment":
			_, _ = tx.ExecContext(ctx, `DELETE FROM comments WHERE id = $1`, targetID)
		case "story":
			_ = tx.QueryRowContext(ctx, `DELETE FROM stories WHERE id = $1 RETURNING COALESCE(content_url, '')`, targetID).Scan(&deletedMedia)
		case "user":
			if moderatorID != nil && targetID == *moderatorID {
				return nil, ErrSelfBlock
			}
			var targetRole string
			err = tx.QueryRowContext(ctx, `SELECT COALESCE(role, 'user') FROM users WHERE id = $1`, targetID).Scan(&targetRole)
			if err != nil {
				if errors.Is(err, sql.ErrNoRows) {
					return nil, ErrUserNotFound
				}
				return nil, err
			}
			if targetRole == "admin" {
				return nil, ErrCannotBlockAdmin
			}
			if _, err = tx.ExecContext(ctx, `UPDATE users SET is_blocked = TRUE, updated_at = NOW() WHERE id = $1`, targetID); err != nil {
				return nil, err
			}
			if _, err = tx.ExecContext(ctx, `UPDATE profiles SET is_blocked = TRUE, updated_at = NOW() WHERE id = $1`, targetID); err != nil {
				return nil, err
			}
			if _, err = tx.ExecContext(ctx, `UPDATE refresh_tokens SET revoked = TRUE WHERE user_id = $1`, targetID); err != nil {
				return nil, err
			}
			idCopy := targetID
			blockedUserID = &idCopy
		}
	}

	_, err = tx.ExecContext(ctx, `
		UPDATE reports SET status = $2, resolved_at = NOW() WHERE id = $1
	`, reportID, status)
	if err != nil {
		return nil, err
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}

	if deletedMedia != "" {
		moderation.RemoveUploadedMediaFiles(deletedMedia)
	}
	r.LogModeration(ctx, moderatorID, "report", reportID, status, fmt.Sprintf("Report resolved: status=%s, delete_target=%v", status, deleteTarget), 0)
	return blockedUserID, nil
}

func (r *AdminRepository) GetPendingComments(ctx context.Context) ([]*ModerationComment, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT id, post_id, user_id, content, COALESCE(toxicity_score, 0), COALESCE(moderation_status, 'pending'), COALESCE(moderation_reason, ''), created_at
		FROM comments
		WHERE moderation_status IN ('pending', 'manual_review')
		ORDER BY created_at ASC
		LIMIT 100
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	comments := make([]*ModerationComment, 0)
	for rows.Next() {
		var c ModerationComment
		var reason sql.NullString
		if err := rows.Scan(&c.ID, &c.PostID, &c.UserID, &c.Content, &c.ToxicityScore, &c.ModerationStatus, &reason, &c.CreatedAt); err != nil {
			return nil, err
		}
		c.ModerationReason = reason.String
		comments = append(comments, &c)
	}
	return comments, nil
}

func (r *AdminRepository) UpdateCommentModeration(ctx context.Context, commentID uuid.UUID, isBlocked bool, score int, status, reason string) error {
	_, err := r.db.ExecContext(ctx, `
		UPDATE comments
		SET is_blocked = $2, toxicity_score = $3, moderation_status = $4, moderation_reason = $5, moderated_at = NOW()
		WHERE id = $1
	`, commentID, isBlocked, score, status, reason)
	return err
}

func (r *AdminRepository) CreateReport(ctx context.Context, reporterID *uuid.UUID, targetType string, targetID uuid.UUID, reason, description string) (*ReportItem, error) {
	rpt := &ReportItem{
		ID:          uuid.New(),
		ReporterID:  reporterID,
		TargetType:  targetType,
		TargetID:    targetID,
		Reason:      reason,
		Description: description,
		Status:      "pending",
		CreatedAt:   time.Now(),
	}
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO reports (id, reporter_id, target_type, target_id, reason, description, status, created_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
	`, rpt.ID, rpt.ReporterID, rpt.TargetType, rpt.TargetID, rpt.Reason, rpt.Description, rpt.Status, rpt.CreatedAt)
	return rpt, err
}

type AdminPost struct {
	ID               uuid.UUID `json:"id"`
	UserID           uuid.UUID `json:"user_id"`
	Username         string    `json:"username"`
	Caption          string    `json:"caption"`
	Media            string    `json:"media"`
	MediaURL         string    `json:"media_url"`
	MediaType        string    `json:"media_type"`
	VideoURL         string    `json:"video_url,omitempty"`
	IsBlocked        bool      `json:"is_blocked"`
	ModerationScore  int       `json:"moderation_score"`
	ModerationStatus string    `json:"moderation_status"`
	ModerationReason string    `json:"moderation_reason"`
	LikesCount       int64     `json:"likes_count"`
	CommentsCount    int64     `json:"comments_count"`
	CreatedAt        time.Time `json:"created_at"`
}

func extractMediaMeta(raw string) (previewURL string, mediaType string, videoURL string) {
	trimmed := strings.TrimSpace(raw)
	mediaType = "image"
	if trimmed == "" {
		return "", mediaType, ""
	}
	isVideoExt := func(u string) bool {
		low := strings.ToLower(u)
		return strings.HasSuffix(low, ".mp4") || strings.HasSuffix(low, ".mov") || strings.HasSuffix(low, ".avi") || strings.HasSuffix(low, ".webm")
	}
	if strings.HasPrefix(trimmed, "[") || strings.HasPrefix(trimmed, "{") {
		var items []map[string]interface{}
		if strings.HasPrefix(trimmed, "{") {
			var single map[string]interface{}
			if err := json.Unmarshal([]byte(trimmed), &single); err == nil {
				items = []map[string]interface{}{single}
			}
		} else {
			_ = json.Unmarshal([]byte(trimmed), &items)
		}
		if len(items) > 0 {
			item := items[0]
			u, _ := item["url"].(string)
			ff, _ := item["first_frame_url"].(string)
			if ff == "" {
				ff, _ = item["firstFrameUrl"].(string)
			}
			t, _ := item["type"].(string)
			isVid := strings.Contains(strings.ToLower(t), "video") || ff != "" || isVideoExt(u)
			if isVid {
				mediaType = "video"
				videoURL = u
				if ff != "" {
					previewURL = ff
				} else {
					previewURL = u
				}
			} else {
				previewURL = u
			}
			return previewURL, mediaType, videoURL
		}
	}
	if isVideoExt(trimmed) {
		return trimmed, "video", trimmed
	}
	return trimmed, "image", ""
}

func (r *AdminRepository) ListPosts(ctx context.Context, status, search string, limit, offset int) ([]*AdminPost, int64, error) {
	whereClause := " WHERE 1=1"
	args := []interface{}{}
	argIdx := 1

	if status != "" && status != "all" {
		whereClause += fmt.Sprintf(" AND p.moderation_status = $%d", argIdx)
		args = append(args, status)
		argIdx++
	}
	if search != "" {
		whereClause += fmt.Sprintf(" AND (p.caption ILIKE $%d OR pr.username ILIKE $%d)", argIdx, argIdx)
		args = append(args, "%"+search+"%")
		argIdx++
	}

	var total int64
	if err := r.db.QueryRowContext(ctx, "SELECT COUNT(*) FROM posts p LEFT JOIN profiles pr ON p.user_id = pr.id"+whereClause, args...).Scan(&total); err != nil {
		return nil, 0, err
	}

	baseQuery := `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'anonymous') as username,
		       COALESCE(p.caption, '') as caption, COALESCE(p.media, '') as media,
		       COALESCE(p.is_blocked, false) as is_blocked,
		       COALESCE(p.moderation_score, 0) as moderation_score,
		       COALESCE(p.moderation_status, 'approved') as moderation_status,
		       COALESCE(p.moderation_reason, '') as moderation_reason,
		       p.created_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) as comments_count
		FROM posts p
		LEFT JOIN profiles pr ON p.user_id = pr.id` + whereClause + fmt.Sprintf(" ORDER BY p.created_at DESC LIMIT $%d OFFSET $%d", argIdx, argIdx+1)
	queryArgs := append(append([]interface{}{}, args...), limit, offset)

	rows, err := r.db.QueryContext(ctx, baseQuery, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	posts := make([]*AdminPost, 0)
	for rows.Next() {
		var p AdminPost
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.Caption, &p.Media,
			&p.IsBlocked, &p.ModerationScore, &p.ModerationStatus, &p.ModerationReason,
			&p.CreatedAt, &p.LikesCount, &p.CommentsCount,
		); err != nil {
			return nil, 0, err
		}
		p.MediaURL, p.MediaType, p.VideoURL = extractMediaMeta(p.Media)
		posts = append(posts, &p)
	}
	return posts, total, nil
}

func (r *AdminRepository) DeletePost(ctx context.Context, moderatorID *uuid.UUID, postID uuid.UUID) error {
	var media string
	err := r.db.QueryRowContext(ctx, `DELETE FROM posts WHERE id = $1 RETURNING COALESCE(media, '')`, postID).Scan(&media)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err == nil {
		moderation.RemoveUploadedMediaFiles(media)
		r.LogModeration(ctx, moderatorID, "post", postID, "delete", "Admin deleted post", 0)
	}
	return err
}

func (r *AdminRepository) UpdatePostAction(ctx context.Context, moderatorID *uuid.UUID, postID uuid.UUID, action string) error {
	isBlocked := action == "block"
	status := "approved"
	reason := "Admin đã duyệt thủ công"
	score := 0
	if isBlocked {
		status = "blocked"
		reason = "Admin đã chặn thủ công"
		score = 100
	}
	return r.UpdatePostModeration(ctx, moderatorID, postID, isBlocked, status, reason, score)
}

func (r *AdminRepository) UpdatePostModeration(ctx context.Context, moderatorID *uuid.UUID, postID uuid.UUID, isBlocked bool, status, reason string, score int) error {
	res, err := r.db.ExecContext(ctx, `
		UPDATE posts
		SET is_blocked = $2, moderation_status = $3, moderation_reason = $4, moderation_score = $5, moderated_at = NOW()
		WHERE id = $1
	`, postID, isBlocked, status, reason, score)
	if err != nil {
		return err
	}
	if affected, _ := res.RowsAffected(); affected == 0 {
		return sql.ErrNoRows
	}
	r.LogModeration(ctx, moderatorID, "post", postID, status, reason, score)
	return nil
}

func (r *AdminRepository) GetPendingPosts(ctx context.Context) ([]*AdminPost, error) {
	query := `
		SELECT p.id, p.user_id, COALESCE(pr.username, 'anonymous') as username,
		       COALESCE(p.caption, '') as caption, COALESCE(p.media, '') as media,
		       COALESCE(p.is_blocked, false) as is_blocked,
		       COALESCE(p.moderation_score, 0) as moderation_score,
		       COALESCE(p.moderation_status, 'pending') as moderation_status,
		       COALESCE(p.moderation_reason, '') as moderation_reason,
		       p.created_at,
		       (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) as likes_count,
		       (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) as comments_count
		FROM posts p
		LEFT JOIN profiles pr ON p.user_id = pr.id
		WHERE p.moderation_status IN ('pending', 'manual_review')
		ORDER BY p.created_at ASC
		LIMIT 100
	`
	rows, err := r.db.QueryContext(ctx, query)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	posts := make([]*AdminPost, 0)
	for rows.Next() {
		var p AdminPost
		if err := rows.Scan(
			&p.ID, &p.UserID, &p.Username, &p.Caption, &p.Media,
			&p.IsBlocked, &p.ModerationScore, &p.ModerationStatus, &p.ModerationReason,
			&p.CreatedAt, &p.LikesCount, &p.CommentsCount,
		); err != nil {
			return nil, err
		}
		posts = append(posts, &p)
	}
	return posts, nil
}

type AdminStory struct {
	ID               uuid.UUID `json:"id"`
	UserID           uuid.UUID `json:"user_id"`
	Username         string    `json:"username"`
	ContentType      string    `json:"content_type"`
	ContentURL       string    `json:"content_url"`
	Duration         int       `json:"duration"`
	IsBlocked        bool      `json:"is_blocked"`
	ModerationScore  int       `json:"moderation_score"`
	ModerationStatus string    `json:"moderation_status"`
	ModerationReason string    `json:"moderation_reason"`
	CreatedAt        time.Time `json:"created_at"`
	ExpiresAt        time.Time `json:"expires_at"`
}

func (r *AdminRepository) ListStories(ctx context.Context, status, search string, limit, offset int) ([]*AdminStory, int64, error) {
	whereClause := " WHERE 1=1"
	args := []interface{}{}
	argIdx := 1

	if status != "" && status != "all" {
		whereClause += fmt.Sprintf(" AND s.moderation_status = $%d", argIdx)
		args = append(args, status)
		argIdx++
	}
	if search != "" {
		whereClause += fmt.Sprintf(" AND (pr.username ILIKE $%d OR s.content_url ILIKE $%d)", argIdx, argIdx)
		args = append(args, "%"+search+"%")
		argIdx++
	}

	var total int64
	if err := r.db.QueryRowContext(ctx, "SELECT COUNT(*) FROM stories s LEFT JOIN profiles pr ON s.user_id = pr.id"+whereClause, args...).Scan(&total); err != nil {
		return nil, 0, err
	}

	baseQuery := `
		SELECT s.id, s.user_id, COALESCE(pr.username, 'anonymous') as username,
		       s.content_type, s.content_url, COALESCE(s.duration, 5) as duration,
		       COALESCE(s.is_blocked, false) as is_blocked,
		       COALESCE(s.moderation_score, 0) as moderation_score,
		       COALESCE(s.moderation_status, 'approved') as moderation_status,
		       COALESCE(s.moderation_reason, '') as moderation_reason,
		       s.created_at, s.expires_at
		FROM stories s
		LEFT JOIN profiles pr ON s.user_id = pr.id` + whereClause + fmt.Sprintf(" ORDER BY s.created_at DESC LIMIT $%d OFFSET $%d", argIdx, argIdx+1)
	queryArgs := append(append([]interface{}{}, args...), limit, offset)

	rows, err := r.db.QueryContext(ctx, baseQuery, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	stories := make([]*AdminStory, 0)
	for rows.Next() {
		var s AdminStory
		if err := rows.Scan(
			&s.ID, &s.UserID, &s.Username, &s.ContentType, &s.ContentURL, &s.Duration,
			&s.IsBlocked, &s.ModerationScore, &s.ModerationStatus, &s.ModerationReason,
			&s.CreatedAt, &s.ExpiresAt,
		); err != nil {
			return nil, 0, err
		}
		stories = append(stories, &s)
	}
	return stories, total, nil
}

func (r *AdminRepository) DeleteStory(ctx context.Context, moderatorID *uuid.UUID, storyID uuid.UUID) error {
	var contentURL string
	err := r.db.QueryRowContext(ctx, `DELETE FROM stories WHERE id = $1 RETURNING COALESCE(content_url, '')`, storyID).Scan(&contentURL)
	if errors.Is(err, sql.ErrNoRows) {
		return nil
	}
	if err == nil {
		moderation.RemoveUploadedMediaFiles(contentURL)
		r.LogModeration(ctx, moderatorID, "story", storyID, "delete", "Admin deleted story", 0)
	}
	return err
}

func (r *AdminRepository) UpdateStoryAction(ctx context.Context, moderatorID *uuid.UUID, storyID uuid.UUID, action string) error {
	isBlocked := action == "block"
	status := "approved"
	reason := "Admin đã duyệt thủ công"
	score := 0
	if isBlocked {
		status = "blocked"
		reason = "Admin đã chặn thủ công"
		score = 100
	}
	return r.UpdateStoryModeration(ctx, moderatorID, storyID, isBlocked, status, reason, score)
}

func (r *AdminRepository) UpdateStoryModeration(ctx context.Context, moderatorID *uuid.UUID, storyID uuid.UUID, isBlocked bool, status, reason string, score int) error {
	res, err := r.db.ExecContext(ctx, `
		UPDATE stories
		SET is_blocked = $2, moderation_status = $3, moderation_reason = $4, moderation_score = $5, moderated_at = NOW()
		WHERE id = $1
	`, storyID, isBlocked, status, reason, score)
	if err != nil {
		return err
	}
	if affected, _ := res.RowsAffected(); affected == 0 {
		return sql.ErrNoRows
	}
	r.LogModeration(ctx, moderatorID, "story", storyID, status, reason, score)
	return nil
}

func (r *AdminRepository) GetPendingStories(ctx context.Context) ([]*AdminStory, error) {
	query := `
		SELECT s.id, s.user_id, COALESCE(pr.username, 'anonymous') as username,
		       s.content_type, s.content_url, COALESCE(s.duration, 5) as duration,
		       COALESCE(s.is_blocked, false) as is_blocked,
		       COALESCE(s.moderation_score, 0) as moderation_score,
		       COALESCE(s.moderation_status, 'pending') as moderation_status,
		       COALESCE(s.moderation_reason, '') as moderation_reason,
		       s.created_at, s.expires_at
		FROM stories s
		LEFT JOIN profiles pr ON s.user_id = pr.id
		WHERE s.moderation_status IN ('pending', 'manual_review')
		ORDER BY s.created_at ASC
		LIMIT 100
	`
	rows, err := r.db.QueryContext(ctx, query)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	stories := make([]*AdminStory, 0)
	for rows.Next() {
		var s AdminStory
		if err := rows.Scan(
			&s.ID, &s.UserID, &s.Username, &s.ContentType, &s.ContentURL, &s.Duration,
			&s.IsBlocked, &s.ModerationScore, &s.ModerationStatus, &s.ModerationReason,
			&s.CreatedAt, &s.ExpiresAt,
		); err != nil {
			return nil, err
		}
		stories = append(stories, &s)
	}
	return stories, nil
}

func (r *AdminRepository) DeleteComment(ctx context.Context, moderatorID *uuid.UUID, commentID uuid.UUID) error {
	res, err := r.db.ExecContext(ctx, `DELETE FROM comments WHERE id = $1`, commentID)
	if err != nil {
		return err
	}
	if affected, _ := res.RowsAffected(); affected == 0 {
		return sql.ErrNoRows
	}
	r.LogModeration(ctx, moderatorID, "comment", commentID, "delete", "Admin deleted comment", 0)
	return nil
}

