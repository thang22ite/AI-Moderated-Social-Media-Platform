package middleware

import (
	"database/sql"
	"fmt"
	"strings"
	"sync"
	"time"

	"github.com/gin-gonic/gin"

	"instagram_clone/core/cache"
	"instagram_clone/core/errcode"
	"instagram_clone/core/response"
	"instagram_clone/core/token"
)

type localWindow struct {
	count     int64
	expiresAt time.Time
}

// RateLimitMiddleware limits requests per client IP using Redis, falling back to an in-memory window if Redis is unavailable.
func RateLimitMiddleware(redis *cache.Client, keyPrefix string, maxRequests int, windowSeconds int) gin.HandlerFunc {
	var mu sync.Mutex
	localCounters := make(map[string]*localWindow)

	go func() {
		ticker := time.NewTicker(1 * time.Minute)
		defer ticker.Stop()
		for range ticker.C {
			now := time.Now()
			mu.Lock()
			for k, w := range localCounters {
				if now.After(w.expiresAt) {
					delete(localCounters, k)
				}
			}
			mu.Unlock()
		}
	}()

	return func(c *gin.Context) {
		ip := c.ClientIP()
		if ip == "" {
			ip = "unknown"
		}
		key := fmt.Sprintf("%s:%s", keyPrefix, ip)

		var count int64
		var err error
		if redis != nil {
			count, err = redis.IncrWithExpire(key, windowSeconds)
		}
		if redis == nil || err != nil {
			now := time.Now()
			mu.Lock()
			w, exists := localCounters[key]
			if !exists || now.After(w.expiresAt) {
				w = &localWindow{
					count:     0,
					expiresAt: now.Add(time.Duration(windowSeconds) * time.Second),
				}
				localCounters[key] = w
			}
			w.count++
			count = w.count
			mu.Unlock()
		}

		if count > int64(maxRequests) {
			response.ErrorResponse(c, errcode.ErrTooManyRequests, "Quá nhiều yêu cầu, vui lòng thử lại sau")
			c.Abort()
			return
		}
		c.Next()
	}
}

// TokenRevocationMiddleware checks token revocations and the committed account state.
// The gateway has no pool and delegates account checks to the upstream service.
func TokenRevocationMiddleware(tm *token.TokenManager, redis *cache.Client, db *sql.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		if tm == nil || (redis == nil && db == nil) {
			c.Next()
			return
		}

		rawToken := ""
		authHeader := c.GetHeader("Authorization")
		if c.FullPath() == "/ws/chat" {
			// Match the credential used by HandleWebSocket even when a header is present.
			rawToken = c.Query("token")
		} else if authHeader != "" {
			parts := strings.SplitN(authHeader, " ", 2)
			if len(parts) == 2 && strings.ToLower(parts[0]) == "bearer" {
				rawToken = parts[1]
			}
		}

		if rawToken == "" {
			c.Next()
			return
		}
		if redis != nil {
			if revoked, err := redis.Exists("blacklist:token:" + cache.HashToken(rawToken)); err == nil && revoked {
				response.ErrorResponse(c, errcode.ErrInvalidToken, "Phiên đăng nhập đã bị thu hồi, vui lòng đăng nhập lại")
				c.Abort()
				return
			}
		}

		if db != nil {
			claims, err := tm.ValidateAccessToken(rawToken)
			if err != nil {
				// Required and optional routes handle invalid tokens differently.
				c.Next()
				return
			}
			var blocked bool
			err = db.QueryRowContext(c.Request.Context(), "SELECT is_blocked FROM users WHERE id = $1", claims.UserID).Scan(&blocked)
			switch {
			case err == sql.ErrNoRows:
				response.ErrorResponse(c, errcode.ErrInvalidToken, "")
				c.Abort()
				return
			case err != nil:
				response.ErrorResponse(c, errcode.ErrInternalServer, "")
				c.Abort()
				return
			case blocked:
				response.ErrorResponse(c, errcode.ErrUserBlocked, "Tài khoản của bạn đã bị khóa bởi quản trị viên")
				c.Abort()
				return
			}
		}

		c.Next()
	}
}
