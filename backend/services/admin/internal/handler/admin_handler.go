package handler

import (
	"database/sql"
	"errors"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/config"
	"instagram_clone/core/errcode"
	"instagram_clone/core/middleware"
	"instagram_clone/core/response"
	"instagram_clone/services/admin/internal/repository"
	"instagram_clone/services/admin/internal/service"
)

func parsePagination(c *gin.Context) (int, int) {
	return config.ParsePagination(c, 50, 100)
}

func getModeratorID(c *gin.Context) *uuid.UUID {
	if uid, ok := middleware.GetCurrentUserID(c); ok && uid != uuid.Nil {
		return &uid
	}
	return nil
}

func buildModerationActionResponse(action string, includeScore bool) gin.H {
	isBlocked := action == "block"
	status := "approved"
	reason := "Admin đã duyệt thủ công"
	score := 0
	if isBlocked {
		status = "blocked"
		reason = "Admin đã chặn thủ công"
		score = 100
	}
	res := gin.H{
		"action":            action,
		"is_blocked":        isBlocked,
		"moderation_status": status,
		"moderation_reason": reason,
	}
	if includeScore {
		res["moderation_score"] = score
	}
	return res
}

type AdminHandler struct {
	svc *service.AdminService
}

func NewAdminHandler(svc *service.AdminService) *AdminHandler {
	return &AdminHandler{svc: svc}
}

type UserBlockRequest struct {
	Blocked bool `json:"blocked"`
}

type CommentActionRequest struct {
	Action string `json:"action" binding:"required"` // "approve" or "block"
}

type ResolveReportRequest struct {
	Status       string `json:"status" binding:"required"` // "approved" or "rejected"
	DeleteTarget bool   `json:"delete_target"`
}

type CreateReportRequest struct {
	TargetType  string `json:"target_type" binding:"required"`
	TargetID    string `json:"target_id" binding:"required"`
	Reason      string `json:"reason" binding:"required"`
	Description string `json:"description"`
}

func (h *AdminHandler) GetDashboardStats(c *gin.Context) {
	stats, err := h.svc.GetDashboardStats(c.Request.Context())
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, stats)
}

func (h *AdminHandler) GetDashboardCharts(c *gin.Context) {
	charts, err := h.svc.GetDashboardCharts(c.Request.Context())
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, charts)
}

func (h *AdminHandler) ListUsers(c *gin.Context) {
	search := c.Query("search")
	limit, offset := parsePagination(c)

	users, total, err := h.svc.ListUsers(c.Request.Context(), search, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": users,
		"count": len(users),
		"total": total,
	})
}

func (h *AdminHandler) SetUserBlocked(c *gin.Context) {
	targetID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}

	var req UserBlockRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	if err := h.svc.SetUserBlocked(c.Request.Context(), getModeratorID(c), targetID, req.Blocked); err != nil {
		switch {
		case errors.Is(err, repository.ErrSelfBlock), errors.Is(err, repository.ErrCannotBlockAdmin):
			response.ErrorResponse(c, errcode.ErrForbidden, err.Error())
		case errors.Is(err, repository.ErrUserNotFound):
			response.ErrorResponse(c, errcode.ErrUserNotFound, err.Error())
		default:
			response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		}
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"blocked": req.Blocked})
}

func (h *AdminHandler) GetModerationSummary(c *gin.Context) {
	summary, err := h.svc.GetModerationSummary(c.Request.Context())
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, summary)
}

func (h *AdminHandler) ListCommentsModeration(c *gin.Context) {
	status := c.Query("status")
	search := c.Query("search")
	limit, offset := parsePagination(c)

	comments, total, err := h.svc.ListCommentsModeration(c.Request.Context(), status, search, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": comments,
		"count": len(comments),
		"total": total,
	})
}

func (h *AdminHandler) UpdateCommentAction(c *gin.Context) {
	commentID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Comment ID không hợp lệ")
		return
	}

	var req CommentActionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if req.Action != "approve" && req.Action != "block" {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Action phải là 'approve' hoặc 'block'")
		return
	}

	if err := h.svc.UpdateCommentAction(c.Request.Context(), getModeratorID(c), commentID, req.Action); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Không tìm thấy bình luận")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, buildModerationActionResponse(req.Action, false))
}

func (h *AdminHandler) DeleteComment(c *gin.Context) {
	commentID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Comment ID không hợp lệ")
		return
	}

	if err := h.svc.DeleteComment(c.Request.Context(), getModeratorID(c), commentID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *AdminHandler) ListReports(c *gin.Context) {
	status := c.Query("status")
	if status != "" && status != "all" && status != "pending" && status != "approved" && status != "rejected" {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Trạng thái báo cáo không hợp lệ")
		return
	}
	search := c.Query("search")
	limit, offset := parsePagination(c)

	reports, total, err := h.svc.ListReports(c.Request.Context(), status, search, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": reports,
		"count": len(reports),
		"total": total,
	})
}

func (h *AdminHandler) ResolveReport(c *gin.Context) {
	reportID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Report ID không hợp lệ")
		return
	}

	var req ResolveReportRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if req.Status != "approved" && req.Status != "rejected" {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Status phải là 'approved' hoặc 'rejected'")
		return
	}

	if err := h.svc.ResolveReport(c.Request.Context(), getModeratorID(c), reportID, req.Status, req.DeleteTarget); err != nil {
		switch {
		case errors.Is(err, repository.ErrReportNotFound):
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Không tìm thấy báo cáo")
		case errors.Is(err, repository.ErrUserNotFound):
			response.ErrorResponse(c, errcode.ErrUserNotFound, err.Error())
		case errors.Is(err, repository.ErrSelfBlock), errors.Is(err, repository.ErrCannotBlockAdmin):
			response.ErrorResponse(c, errcode.ErrForbidden, err.Error())
		default:
			response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		}
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"status":         req.Status,
		"target_deleted": req.DeleteTarget && req.Status == "approved",
	})
}

func (h *AdminHandler) BatchModerateComments(c *gin.Context) {
	res, err := h.svc.BatchModerateComments(c.Request.Context())
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Lỗi lấy danh sách bình luận chờ duyệt")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AdminHandler) BatchModeratePosts(c *gin.Context) {
	res, err := h.svc.BatchModeratePosts(c.Request.Context(), getModeratorID(c))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Lỗi lấy danh sách bài viết chờ duyệt")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AdminHandler) BatchModerateStories(c *gin.Context) {
	res, err := h.svc.BatchModerateStories(c.Request.Context(), getModeratorID(c))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Lỗi lấy danh sách story chờ duyệt")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AdminHandler) CreateReport(c *gin.Context) {
	var req CreateReportRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	switch req.TargetType {
	case "post", "comment", "story", "user":
	default:
		response.ErrorResponse(c, errcode.ErrParamInvalid, "target_type phải là 'post', 'comment', 'story' hoặc 'user'")
		return
	}

	targetID, err := uuid.Parse(req.TargetID)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Target ID không hợp lệ")
		return
	}

	report, err := h.svc.CreateReport(c.Request.Context(), getModeratorID(c), req.TargetType, targetID, req.Reason, req.Description)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, report)
}

func (h *AdminHandler) ListPosts(c *gin.Context) {
	status := c.Query("status")
	search := c.Query("search")
	limit, offset := parsePagination(c)

	posts, total, err := h.svc.ListPosts(c.Request.Context(), status, search, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": posts,
		"count": len(posts),
		"total": total,
	})
}

func (h *AdminHandler) DeletePost(c *gin.Context) {
	postID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	if err := h.svc.DeletePost(c.Request.Context(), getModeratorID(c), postID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *AdminHandler) UpdatePostAction(c *gin.Context) {
	postID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	var req CommentActionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if req.Action != "approve" && req.Action != "block" {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Action phải là 'approve' hoặc 'block'")
		return
	}

	if err := h.svc.UpdatePostAction(c.Request.Context(), getModeratorID(c), postID, req.Action); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, buildModerationActionResponse(req.Action, true))
}

func (h *AdminHandler) ListStories(c *gin.Context) {
	status := c.Query("status")
	search := c.Query("search")
	limit, offset := parsePagination(c)

	stories, total, err := h.svc.ListStories(c.Request.Context(), status, search, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": stories,
		"count": len(stories),
		"total": total,
	})
}

func (h *AdminHandler) DeleteStory(c *gin.Context) {
	storyID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Story ID không hợp lệ")
		return
	}

	if err := h.svc.DeleteStory(c.Request.Context(), getModeratorID(c), storyID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *AdminHandler) UpdateStoryAction(c *gin.Context) {
	storyID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Story ID không hợp lệ")
		return
	}

	var req CommentActionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if req.Action != "approve" && req.Action != "block" {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Action phải là 'approve' hoặc 'block'")
		return
	}

	if err := h.svc.UpdateStoryAction(c.Request.Context(), getModeratorID(c), storyID, req.Action); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, buildModerationActionResponse(req.Action, true))
}
