package handler

import (
	"errors"
	"log"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/cache"
	"instagram_clone/core/errcode"
	"instagram_clone/core/middleware"
	"instagram_clone/core/response"
	"instagram_clone/services/identity/internal/service"
)

type AuthHandler struct {
	authService *service.AuthService
	redis       *cache.Client
}

func NewAuthHandler(authService *service.AuthService, redis *cache.Client) *AuthHandler {
	return &AuthHandler{authService: authService, redis: redis}
}

type RegisterRequest struct {
	Email     string `json:"email" binding:"required,email"`
	Password  string `json:"password" binding:"required,min=6"`
	Username  string `json:"username" binding:"required,min=3,max=30"`
	FullName  string `json:"full_name"`
	AvatarURL string `json:"avatar_url"`
	PushToken string `json:"push_token"`
}

type LoginRequest struct {
	Email    string `json:"email" binding:"required,email"`
	Password string `json:"password" binding:"required"`
}

type RefreshRequest struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

type UpdateProfileRequest struct {
	Username  *string `json:"username"`
	FullName  *string `json:"full_name"`
	Bio       *string `json:"bio"`
	AvatarURL *string `json:"avatar_url"`
	PushToken *string `json:"push_token"`
}

func (h *AuthHandler) Register(c *gin.Context) {
	var req RegisterRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	res, err := h.authService.Register(c.Request.Context(), req.Email, req.Password, req.Username, req.FullName, req.AvatarURL, req.PushToken)
	if err != nil {
		if errors.Is(err, service.ErrUserExists) {
			response.ErrorResponse(c, errcode.ErrUserAlreadyExists, "Email đã được sử dụng")
			return
		}
		if errors.Is(err, service.ErrUsernameExists) {
			response.ErrorResponse(c, errcode.ErrUserAlreadyExists, "Username đã được sử dụng")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AuthHandler) Login(c *gin.Context) {
	var req LoginRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	res, err := h.authService.Login(c.Request.Context(), req.Email, req.Password)
	if err != nil {
		if errors.Is(err, service.ErrInvalidPassword) {
			response.ErrorResponse(c, errcode.ErrInvalidCredentials, "Email hoặc mật khẩu không đúng")
			return
		}
		if errors.Is(err, service.ErrUserBlocked) {
			response.ErrorResponse(c, errcode.ErrUserBlocked, "Tài khoản của bạn đã bị khóa")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AuthHandler) Refresh(c *gin.Context) {
	var req RefreshRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	res, err := h.authService.Refresh(c.Request.Context(), req.RefreshToken)
	if err != nil {
		if errors.Is(err, service.ErrUserBlocked) {
			response.ErrorResponse(c, errcode.ErrUserBlocked, "Tài khoản của bạn đã bị khóa")
			return
		}
		if errors.Is(err, service.ErrUserNotFound) {
			response.ErrorResponse(c, errcode.ErrUserNotFound, "Không tìm thấy người dùng")
			return
		}
		if errors.Is(err, service.ErrTokenInvalid) {
			response.ErrorResponse(c, errcode.ErrExpiredToken, "Phiên đăng nhập đã hết hạn")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

type LogoutRequest struct {
	RefreshToken string `json:"refresh_token" binding:"required"`
}

func (h *AuthHandler) Logout(c *gin.Context) {
	var req LogoutRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	claims, ok := middleware.GetClaims(c)
	if !ok || claims == nil || claims.UserID == uuid.Nil {
		response.ErrorResponse(c, errcode.ErrInvalidToken, "")
		return
	}
	if err := h.authService.Logout(c.Request.Context(), claims.UserID, req.RefreshToken); err != nil {
		log.Print("identity logout: refresh revocation failed")
		// Keep the access token usable for a retry until SQL succeeds.
		response.ErrorResponse(c, errcode.ErrInternalServer, "")
		return
	}
	if h.redis != nil && claims.ExpiresAt != nil {
		_, access, _ := strings.Cut(c.GetHeader("Authorization"), " ")
		ttl := remainingSeconds(claims.ExpiresAt.Time, time.Now())
		if ttl > 0 && access != "" {
			if err := h.redis.SetEX("blacklist:token:"+cache.HashToken(access), "1", ttl); err != nil {
				log.Print("identity logout: access revocation failed")
				response.ErrorResponse(c, errcode.ErrInternalServer, "")
				return
			}
		}
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"logged_out": true})
}

func remainingSeconds(expiry, now time.Time) int {
	remaining := expiry.Sub(now)
	if remaining <= 0 {
		return 0
	}
	return int((remaining-1)/time.Second) + 1
}

func (h *AuthHandler) GetProfile(c *gin.Context) {
	idStr := c.Param("id")
	viewerID, _ := middleware.GetCurrentUserID(c)

	var targetID uuid.UUID
	var err error
	if idStr == "me" {
		if viewerID == uuid.Nil {
			response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
			return
		}
		targetID = viewerID
	} else {
		targetID, err = uuid.Parse(idStr)
		if err != nil {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
			return
		}
	}

	res, err := h.authService.GetProfile(c.Request.Context(), targetID, viewerID)
	if err != nil {
		if errors.Is(err, service.ErrUserNotFound) {
			response.ErrorResponse(c, errcode.ErrUserNotFound, "Không tìm thấy người dùng")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AuthHandler) UpdateProfile(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	var req UpdateProfileRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	res, err := h.authService.UpdateProfile(c.Request.Context(), currentUserID, req.Username, req.FullName, req.Bio, req.AvatarURL, req.PushToken)
	if err != nil {
		if errors.Is(err, service.ErrUsernameExists) {
			response.ErrorResponse(c, errcode.ErrUserAlreadyExists, "Username đã được sử dụng")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, res)
}

func (h *AuthHandler) FollowToggle(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	targetIDStr := c.Param("id")
	targetID, err := uuid.Parse(targetIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Target ID không hợp lệ")
		return
	}

	isFollowing, err := h.authService.FollowToggle(c.Request.Context(), currentUserID, targetID)
	if err != nil {
		if errors.Is(err, service.ErrCannotFollowSelf) {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "Bạn không thể theo dõi chính mình")
			return
		}
		if errors.Is(err, service.ErrUserNotFound) {
			response.ErrorResponse(c, errcode.ErrUserNotFound, "Không tìm thấy người dùng")
			return
		}
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	msg := "Đã hủy theo dõi"
	if isFollowing {
		msg = "Đã theo dõi thành công"
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"is_following": isFollowing,
		"message":      msg,
	})
}

func (h *AuthHandler) SearchUsers(c *gin.Context) {
	query := c.Query("q")
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	offset, _ := strconv.Atoi(c.DefaultQuery("offset", "0"))
	if offset < 0 {
		offset = 0
	}

	rawExclude := c.Query("exclude_ids")
	if rawExclude == "" {
		rawExclude = c.Query("exclude_user_ids")
	}
	var excludeIDs []uuid.UUID
	for _, part := range strings.Split(rawExclude, ",") {
		trimmed := strings.TrimSpace(part)
		if trimmed == "" {
			continue
		}
		if id, err := uuid.Parse(trimmed); err == nil {
			excludeIDs = append(excludeIDs, id)
		}
	}

	profiles, err := h.authService.SearchUsers(c.Request.Context(), query, limit, offset, excludeIDs)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": profiles,
		"count": len(profiles),
	})
}

func (h *AuthHandler) GetFollowers(c *gin.Context) {
	idStr := c.Param("id")
	targetID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}

	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "30"))
	offset, _ := strconv.Atoi(c.DefaultQuery("offset", "0"))
	if offset < 0 {
		offset = 0
	}

	followers, err := h.authService.GetFollowers(c.Request.Context(), targetID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": followers,
		"count": len(followers),
	})
}

func (h *AuthHandler) GetFollowing(c *gin.Context) {
	idStr := c.Param("id")
	targetID, err := uuid.Parse(idStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}

	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "30"))
	offset, _ := strconv.Atoi(c.DefaultQuery("offset", "0"))
	if offset < 0 {
		offset = 0
	}

	following, err := h.authService.GetFollowing(c.Request.Context(), targetID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": following,
		"count": len(following),
	})
}

func (h *AuthHandler) RemoveFollower(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	followerIDStr := c.Param("follower_id")
	followerID, err := uuid.Parse(followerIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Follower ID không hợp lệ")
		return
	}

	if err := h.authService.RemoveFollower(c.Request.Context(), currentUserID, followerID); err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"removed": true})
}

func (h *AuthHandler) GetSuggestedUsers(c *gin.Context) {
	viewerID, _ := middleware.GetCurrentUserID(c)
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "10"))
	offset, _ := strconv.Atoi(c.DefaultQuery("offset", "0"))
	if offset < 0 {
		offset = 0
	}

	users, err := h.authService.GetSuggestedUsers(c.Request.Context(), viewerID, limit, offset)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi hệ thống, vui lòng thử lại")
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"items": users,
		"count": len(users),
	})
}
