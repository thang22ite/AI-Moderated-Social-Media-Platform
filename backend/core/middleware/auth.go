package middleware

import (
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/errcode"
	"instagram_clone/core/response"
	"instagram_clone/core/token"
)

const (
	CtxUserIDKey = "current_user_id"
	CtxEmailKey  = "current_user_email"
	CtxRoleKey   = "current_user_role"
	CtxClaimsKey = "current_user_claims"
)

// AuthMiddleware authenticates incoming requests using JWT Access Token.
func AuthMiddleware(tokenManager *token.TokenManager) gin.HandlerFunc {
	return func(c *gin.Context) {
		authHeader := c.GetHeader("Authorization")
		if authHeader == "" {
			response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu cung cấp Authorization Header")
			c.Abort()
			return
		}

		parts := strings.SplitN(authHeader, " ", 2)
		if len(parts) != 2 || strings.ToLower(parts[0]) != "bearer" {
			response.ErrorResponse(c, errcode.ErrInvalidToken, "Định dạng token phải là 'Bearer <token>'")
			c.Abort()
			return
		}

		claims, err := tokenManager.ValidateAccessToken(parts[1])
		if err != nil {
			if err == token.ErrTokenExpired {
				response.ErrorResponse(c, errcode.ErrExpiredToken, "Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại")
			} else {
				response.ErrorResponse(c, errcode.ErrInvalidToken, "Token không hợp lệ hoặc đã bị thay đổi")
			}
			c.Abort()
			return
		}

		// Inject user metadata into gin.Context
		c.Set(CtxUserIDKey, claims.UserID)
		c.Set(CtxEmailKey, claims.Email)
		c.Set(CtxRoleKey, claims.Role)
		c.Set(CtxClaimsKey, claims)

		c.Next()
	}
}

// OptionalAuthMiddleware parses JWT Access Token if present, but does not abort if missing.
func OptionalAuthMiddleware(tokenManager *token.TokenManager) gin.HandlerFunc {
	return func(c *gin.Context) {
		authHeader := c.GetHeader("Authorization")
		if authHeader != "" {
			parts := strings.SplitN(authHeader, " ", 2)
			if len(parts) == 2 && strings.ToLower(parts[0]) == "bearer" {
				if claims, err := tokenManager.ValidateAccessToken(parts[1]); err == nil {
					c.Set(CtxUserIDKey, claims.UserID)
					c.Set(CtxEmailKey, claims.Email)
					c.Set(CtxRoleKey, claims.Role)
					c.Set(CtxClaimsKey, claims)
				}
			}
		}
		c.Next()
	}
}

// RequireAdmin ensures the authenticated user possesses the 'admin' or 'moderator' role.
func RequireAdmin() gin.HandlerFunc {
	return func(c *gin.Context) {
		roleVal, exists := c.Get(CtxRoleKey)
		role, _ := roleVal.(string)
		if !exists || (role != "admin" && role != "moderator") {
			response.ErrorResponse(c, errcode.ErrForbidden, "Chỉ quản trị viên mới có quyền truy cập chức năng này")
			c.Abort()
			return
		}
		c.Next()
	}
}

// GetClaims retrieves the parsed CustomClaims from the gin Context.
func GetClaims(c *gin.Context) (*token.CustomClaims, bool) {
	val, exists := c.Get(CtxClaimsKey)
	if !exists {
		return nil, false
	}
	claims, ok := val.(*token.CustomClaims)
	return claims, ok
}

// GetCurrentUserID retrieves the current user's UUID from the gin Context.
func GetCurrentUserID(c *gin.Context) (uuid.UUID, bool) {
	val, exists := c.Get(CtxUserIDKey)
	if !exists {
		return uuid.Nil, false
	}
	id, ok := val.(uuid.UUID)
	return id, ok
}

// CORSMiddleware enables CORS for frontend web and admin dashboard.
func CORSMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		if origin != "" {
			c.Writer.Header().Set("Access-Control-Allow-Origin", origin)
			c.Writer.Header().Set("Access-Control-Allow-Credentials", "true")
			c.Writer.Header().Set("Vary", "Origin")
		} else {
			c.Writer.Header().Set("Access-Control-Allow-Origin", "*")
		}
		c.Writer.Header().Set("Access-Control-Allow-Headers", "Content-Type, Content-Length, Accept-Encoding, X-CSRF-Token, Authorization, accept, origin, Cache-Control, X-Requested-With")
		c.Writer.Header().Set("Access-Control-Allow-Methods", "POST, OPTIONS, GET, PUT, DELETE, PATCH")

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}

		c.Next()
	}
}
