package handler

import (
	"errors"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/config"
	"instagram_clone/core/errcode"
	"instagram_clone/core/middleware"
	"instagram_clone/core/response"
	"instagram_clone/services/post/internal/service"
)

type PostHandler struct {
	postService *service.PostService
}

func NewPostHandler(postService *service.PostService) *PostHandler {
	return &PostHandler{postService: postService}
}

func parsePagination(c *gin.Context, defaultLimit int) (int, int) {
	return config.ParsePagination(c, defaultLimit, 100)
}

type CreatePostRequest struct {
	Caption string `json:"caption"`
	Media   string `json:"media" binding:"required"`
}

type CreateCommentRequest struct {
	Content            string     `json:"content" binding:"required"`
	RepliedToCommentID *uuid.UUID `json:"replied_to_comment_id"`
}

type CreateStoryRequest struct {
	ContentType string `json:"content_type" binding:"required"`
	ContentURL  string `json:"content_url" binding:"required"`
	Duration    int    `json:"duration"`
}

func (h *PostHandler) CreatePost(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	var req CreatePostRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	post, err := h.postService.CreatePost(c.Request.Context(), currentUserID, req.Caption, req.Media)
	if err != nil {
		if errors.Is(err, service.ErrPostBlocked) {
			response.ErrorResponse(c, errcode.ErrMediaBlockedByAI, "Nội dung bài viết hoặc hình ảnh đã bị chặn bởi AI kiểm duyệt nội dung")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, post)
}

func (h *PostHandler) GetPost(c *gin.Context) {
	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	viewerID, _ := middleware.GetCurrentUserID(c)

	post, err := h.postService.GetPost(c.Request.Context(), postID, viewerID)
	if err != nil {
		if errors.Is(err, service.ErrPostNotFound) {
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Bài viết không tồn tại")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, post)
}

func (h *PostHandler) ListFeed(c *gin.Context) {
	viewerID, _ := middleware.GetCurrentUserID(c)
	limit, offset := parsePagination(c, 20)
	onlyReels := c.Query("only_reels") == "true"

	posts, hasMore, err := h.postService.ListFeed(c.Request.Context(), viewerID, limit, offset, onlyReels)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items":    posts,
		"count":    len(posts),
		"has_more": hasMore,
	})
}


func (h *PostHandler) ToggleLike(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	isLiked, likesCount, err := h.postService.ToggleLike(c.Request.Context(), currentUserID, postID)
	if err != nil {
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Bài viết không tồn tại hoặc đã bị khóa")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"is_liked":    isLiked,
		"likes_count": likesCount,
	})
}

func (h *PostHandler) CreateComment(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	var req CreateCommentRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	comment, err := h.postService.CreateComment(c.Request.Context(), postID, currentUserID, req.Content, req.RepliedToCommentID)
	if err != nil {
		if errors.Is(err, service.ErrCommentBlocked) {
			response.ErrorResponse(c, errcode.ErrCommentBlockedByAI, "Bình luận của bạn đã bị AI chặn do chứa ngôn từ độc hại vi phạm tiêu chuẩn cộng đồng")
			return
		}
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Bài viết không tồn tại hoặc đã bị khóa")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, comment)
}

func (h *PostHandler) ListComments(c *gin.Context) {
	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	limit, offset := parsePagination(c, 30)

	comments, err := h.postService.ListComments(c.Request.Context(), postID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": comments,
		"count": len(comments),
	})
}

func (h *PostHandler) ListCommentReplies(c *gin.Context) {
	idStr := c.Param("comment_id")
	commentID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Comment ID không hợp lệ")
		return
	}

	limit, offset := parsePagination(c, 30)

	replies, err := h.postService.ListCommentReplies(c.Request.Context(), commentID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": replies,
		"count": len(replies),
	})
}

func (h *PostHandler) CreateStory(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	var req CreateStoryRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	story, err := h.postService.CreateStory(c.Request.Context(), currentUserID, req.ContentType, req.ContentURL, req.Duration)
	if err != nil {
		if errors.Is(err, service.ErrStoryBlocked) {
			response.ErrorResponse(c, errcode.ErrMediaBlockedByAI, "Story đã bị chặn bởi AI kiểm duyệt nội dung")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, story)
}

func (h *PostHandler) ListStories(c *gin.Context) {
	viewerID, _ := middleware.GetCurrentUserID(c)
	if c.Query("grouped") == "true" {
		groups, err := h.postService.ListGroupedStories(c.Request.Context(), viewerID)
		if err != nil {
			response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
			return
		}
		response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
			"items": groups,
			"count": len(groups),
		})
		return
	}
	var authorID uuid.UUID
	if userIDStr := c.Query("user_id"); userIDStr != "" {
		if parsed, err := uuid.Parse(userIDStr); err == nil {
			authorID = parsed
		}
	}
	stories, err := h.postService.ListStories(c.Request.Context(), viewerID, authorID)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": stories,
		"count": len(stories),
	})
}

func (h *PostHandler) ListArchivedStories(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	limit, offset := parsePagination(c, 30)

	stories, err := h.postService.ListArchivedStories(c.Request.Context(), currentUserID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": stories,
		"count": len(stories),
	})
}

func (h *PostHandler) ListRecommendedPosts(c *gin.Context) {
	viewerID, _ := middleware.GetCurrentUserID(c)
	limit, offset := parsePagination(c, 20)

	posts, err := h.postService.ListRecommendedPosts(c.Request.Context(), viewerID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": posts,
		"count": len(posts),
	})
}

func (h *PostHandler) RecordStoryView(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	storyID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Story ID không hợp lệ")
		return
	}

	err = h.postService.RecordStoryView(c.Request.Context(), storyID, currentUserID)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"viewed": true})
}

func (h *PostHandler) DeleteStory(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	storyID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Story ID không hợp lệ")
		return
	}

	if err := h.postService.DeleteStory(c.Request.Context(), storyID, currentUserID); err != nil {
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrForbidden, "Bạn không có quyền hoặc story không tồn tại")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

type UpdatePostRequest struct {
	Caption string `json:"caption" binding:"required"`
}

func (h *PostHandler) ListUserPosts(c *gin.Context) {
	idStr := c.Param("user_id")
	targetUserID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}

	viewerID, _ := middleware.GetCurrentUserID(c)
	limit, offset := parsePagination(c, 20)

	posts, err := h.postService.ListUserPosts(c.Request.Context(), targetUserID, viewerID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": posts,
		"count": len(posts),
	})
}


func (h *PostHandler) DeletePost(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	if err := h.postService.DeletePost(c.Request.Context(), postID, currentUserID); err != nil {
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrForbidden, "Bạn không có quyền hoặc bài viết không tồn tại")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *PostHandler) UpdatePost(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	var req UpdatePostRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	post, err := h.postService.UpdatePost(c.Request.Context(), postID, currentUserID, req.Caption)
	if err != nil {
		if errors.Is(err, service.ErrPostBlocked) {
			response.ErrorResponse(c, errcode.ErrMediaBlockedByAI, "Nội dung bài viết đã bị chặn bởi AI kiểm duyệt nội dung")
			return
		}
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrForbidden, "Bạn không có quyền hoặc bài viết không tồn tại")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, post)
}

func (h *PostHandler) DeleteComment(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	commentIDStr := c.Param("comment_id")
	commentID, err := uuid.Parse(commentIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Comment ID không hợp lệ")
		return
	}

	if err := h.postService.DeleteComment(c.Request.Context(), commentID, currentUserID); err != nil {
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrForbidden, "Bạn không có quyền hoặc bình luận không tồn tại")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *PostHandler) ListPostLikers(c *gin.Context) {
	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	limit, offset := parsePagination(c, 30)

	likers, err := h.postService.ListPostLikers(c.Request.Context(), postID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": likers,
		"count": len(likers),
	})
}

func (h *PostHandler) ListPostLikersInFollowings(c *gin.Context) {
	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	viewerID, ok := middleware.GetCurrentUserID(c)
	if !ok || viewerID == uuid.Nil {
		response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
			"items": []interface{}{},
			"count": 0,
		})
		return
	}

	limit, offset := parsePagination(c, 3)

	likers, err := h.postService.ListPostLikersInFollowings(c.Request.Context(), postID, viewerID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": likers,
		"count": len(likers),
	})
}

func (h *PostHandler) SearchPosts(c *gin.Context) {
	viewerID, _ := middleware.GetCurrentUserID(c)
	query := c.Query("q")
	limit, offset := parsePagination(c, 20)

	posts, err := h.postService.SearchPosts(c.Request.Context(), query, viewerID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": posts,
		"count": len(posts),
	})
}


func (h *PostHandler) ToggleSavePost(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	idStr := c.Param("id")
	postID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Post ID không hợp lệ")
		return
	}

	isSaved, err := h.postService.ToggleSavePost(c.Request.Context(), currentUserID, postID)
	if err != nil {
		if errors.Is(err, service.ErrNotFoundOrUnauthorized) {
			response.ErrorResponse(c, errcode.ErrPostNotFound, "Bài viết không tồn tại hoặc đã bị khóa")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"is_saved": isSaved,
	})
}

func (h *PostHandler) ListSavedPosts(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	limit, offset := parsePagination(c, 20)

	posts, err := h.postService.ListSavedPosts(c.Request.Context(), currentUserID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": posts,
		"count": len(posts),
	})
}

// ─── NOTIFICATIONS ─────────────────────────────────────────────────────────

func (h *PostHandler) ListNotifications(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	limit, offset := parsePagination(c, 20)

	notifs, err := h.postService.ListNotifications(c.Request.Context(), currentUserID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	unreadCount, _ := h.postService.GetUnreadNotificationsCount(c.Request.Context(), currentUserID)

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items":        notifs,
		"count":        len(notifs),
		"unread_count": unreadCount,
	})
}

func (h *PostHandler) MarkNotificationRead(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	notifID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "ID thông báo không hợp lệ")
		return
	}

	if err := h.postService.MarkNotificationRead(c.Request.Context(), notifID, currentUserID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"marked_read": true})
}

func (h *PostHandler) MarkAllNotificationsRead(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	if err := h.postService.MarkAllNotificationsRead(c.Request.Context(), currentUserID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"all_marked_read": true})
}

func (h *PostHandler) GetUnreadNotificationsCount(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	count, err := h.postService.GetUnreadNotificationsCount(c.Request.Context(), currentUserID)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"unread_count": count})
}


