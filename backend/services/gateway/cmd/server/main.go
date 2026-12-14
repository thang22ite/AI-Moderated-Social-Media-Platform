package main

import (
	"context"
	"crypto/rand"
	"fmt"
	"log"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/gin-gonic/gin"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/errcode"
	"instagram_clone/core/middleware"
	"instagram_clone/core/response"
	"instagram_clone/core/token"
)

func main() {
	gatewayPort := config.GetEnv("GATEWAY_PORT", "8000")
	identityURL := config.GetEnv("IDENTITY_SERVICE_URL", "http://localhost:8001")
	postURL := config.GetEnv("POST_SERVICE_URL", "http://localhost:8002")
	chatURL := config.GetEnv("CHAT_SERVICE_URL", "http://localhost:8003")
	adminURL := config.GetEnv("ADMIN_SERVICE_URL", "http://localhost:8005")
	aiURL := config.GetEnv("AI_SERVICE_URL", "http://localhost:5000")
	accessSecret := config.GetEnv("JWT_ACCESS_SECRET", "super_secret_jwt_access_key")
	refreshSecret := config.GetEnv("JWT_REFRESH_SECRET", "")
	accessMinutes := config.GetEnvInt("JWT_ACCESS_DURATION_MINUTES", 15)
	refreshDays := config.GetEnvInt("JWT_REFRESH_DURATION_DAYS", 7)
	tm := token.NewTokenManager(accessSecret, refreshSecret, accessMinutes, refreshDays)
	redisClient := cache.NewRedisClient(config.GetEnv("REDIS_HOST", ""), config.GetEnv("REDIS_PORT", "6379"), config.GetEnv("REDIS_PASSWORD", ""))

	r := middleware.WebSocketRouter()
	_ = r.SetTrustedProxies(nil)
	r.Use(middleware.CORSMiddleware())
	r.Use(middleware.RateLimitMiddleware(redisClient, "rl:api", 300, 60))
	r.Use(middleware.TokenRevocationMiddleware(tm, redisClient, nil))

	// Health Check
	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{
			"status":  "healthy",
			"gateway": "Instagram Clone API Gateway",
		})
	})

	// Storage directory for uploaded media
	uploadDir := config.GetEnv("UPLOAD_DIR", "./uploads")
	if err := os.MkdirAll(uploadDir, 0755); err != nil {
		log.Printf("Warning: Failed to create upload directory %s: %v", uploadDir, err)
	}

	// Serve Static Media Files with security headers
	mediaGroup := r.Group("/media")
	mediaGroup.Use(func(c *gin.Context) {
		c.Header("X-Content-Type-Options", "nosniff")
		c.Header("Content-Security-Policy", "default-src 'none'")
		c.Next()
	})
	mediaGroup.Static("", uploadDir)

	// Direct Media Upload Endpoint (requires valid JWT access token)
	r.POST("/api/v1/storage/upload", middleware.AuthMiddleware(tm), func(c *gin.Context) {
		if !accountActive(c, identityURL) {
			return
		}
		file, err := c.FormFile("file")
		if err != nil {
			// Try "media" key as fallback
			file, err = c.FormFile("media")
		}
		if err != nil {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "Không tìm thấy file tải lên (form-data: file hoặc media)")
			return
		}

		// Validate extension
		ext := strings.ToLower(filepath.Ext(file.Filename))
		allowedExts := map[string]bool{
			".jpg": true, ".jpeg": true, ".png": true, ".gif": true, ".webp": true,
			".mp4": true, ".mov": true, ".avi": true, ".webm": true,
			".m4a": true, ".aac": true, ".mp3": true, ".wav": true, ".ogg": true,
			".pdf": true,
		}
		if !allowedExts[ext] {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "Định dạng file không được hỗ trợ (chỉ chấp nhận ảnh, video, âm thanh hoặc PDF)")
			return
		}

		// Enforce maximum file size (50MB)
		const maxUploadSize = 50 * 1024 * 1024
		if file.Size > maxUploadSize {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "Kích thước tệp vượt quá giới hạn tối đa cho phép (50MB)")
			return
		}

		// Verify content using magic bytes
		srcFile, err := file.Open()
		if err != nil {
			response.ErrorResponse(c, errcode.ErrParamInvalid, "Không thể đọc nội dung tệp tải lên")
			return
		}
		buf := make([]byte, 512)
		n, _ := srcFile.Read(buf)
		_ = srcFile.Close()
		if n > 0 {
			detectedType := http.DetectContentType(buf[:n])
			// http.DetectContentType returns application/octet-stream for formats like .mov, .avi, .m4a, .aac
			octetAllowedExts := map[string]bool{".mov": true, ".avi": true, ".m4a": true, ".aac": true}
			isValidOctet := detectedType == "application/octet-stream" && octetAllowedExts[ext]
			if !strings.HasPrefix(detectedType, "image/") &&
				!strings.HasPrefix(detectedType, "video/") &&
				!strings.HasPrefix(detectedType, "audio/") &&
				detectedType != "application/pdf" &&
				!isValidOctet {
				response.ErrorResponse(c, errcode.ErrParamInvalid, "Nội dung tệp tải lên không hợp lệ hoặc chứa mã độc")
				return
			}
		}

		// Generate unique filename: <timestamp>_<random><ext>
		randBytes := make([]byte, 8)
		_, _ = rand.Read(randBytes)
		newFilename := fmt.Sprintf("%d_%x%s", time.Now().UnixMilli(), randBytes, ext)
		savePath := filepath.Join(uploadDir, newFilename)

		if err := c.SaveUploadedFile(file, savePath); err != nil {
			response.ErrorResponse(c, errcode.ErrInternalServer, "Không thể lưu file trên máy chủ")
			return
		}

		mediaURL := fmt.Sprintf("/media/%s", newFilename)
		response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
			"url":      mediaURL,
			"filename": newFilename,
			"size":     file.Size,
		})
	})

	// Proxy to Identity Service (stricter rate limit on auth endpoints)
	r.Any("/api/v1/auth/*path", middleware.RateLimitMiddleware(redisClient, "rl:auth", 30, 60), createReverseProxy(identityURL))
	r.Any("/api/v1/users/*path", createReverseProxy(identityURL))
	r.Any("/api/v1/users", createReverseProxy(identityURL))

	registerPostRoutes(r, tm, postURL, chatURL)
	r.Any("/api/v1/stories/*path", createReverseProxy(postURL))
	r.Any("/api/v1/stories", createReverseProxy(postURL))
	r.Any("/api/v1/notifications/*path", createReverseProxy(postURL))
	r.Any("/api/v1/notifications", createReverseProxy(postURL))

	// Proxy to Chat Service (including WebSocket /ws/chat)
	r.Any("/api/v1/chats/*path", createReverseProxy(chatURL))
	r.Any("/api/v1/chats", createReverseProxy(chatURL))
	r.Any("/ws/chat", createReverseProxy(chatURL))
	r.Any("/ws/chat/", middleware.RedirectChatSocket)

	// Proxy to Admin Service & Reports
	adminAuth := middleware.AuthMiddleware(tm)
	adminRole := middleware.RequireAdmin()
	r.Any("/api/v1/admin/*path", adminAuth, adminRole, createReverseProxy(adminURL))
	r.Any("/api/v1/admin", adminAuth, adminRole, createReverseProxy(adminURL))
	r.Any("/api/v1/reports/*path", adminAuth, createReverseProxy(adminURL))
	r.POST("/api/v1/reports", adminAuth, createReverseProxy(adminURL))

	// Proxy to AI Service (read-only metrics/health public; other AI endpoints require Admin)
	aiAuth := middleware.AuthMiddleware(tm)
	aiAdmin := middleware.RequireAdmin()
	r.Any("/api/v1/ai/*path", func(c *gin.Context) {
		subPath := c.Param("path")
		isPublicRead := c.Request.Method == http.MethodGet && (subPath == "/metrics" || subPath == "/health")
		if !isPublicRead {
			aiAuth(c)
			if c.IsAborted() {
				return
			}
			aiAdmin(c)
			if c.IsAborted() || !accountActive(c, identityURL) {
				return
			}
		}
		c.Request.URL.Path = strings.TrimPrefix(c.Request.URL.Path, "/api/v1/ai")
		if c.Request.URL.Path == "" {
			c.Request.URL.Path = "/"
		}
		createReverseProxy(aiURL)(c)
	})

	log.Printf("=== API Gateway is listening on HTTP port :%s ===", gatewayPort)
	log.Printf("  -> Serving Static Media at /media => %s", uploadDir)
	log.Printf("  -> Upload API at POST /api/v1/storage/upload")
	log.Printf("  -> Forwarding /api/v1/auth & /users  => %s", identityURL)
	log.Printf("  -> Forwarding /api/v1/posts & /stories => %s", postURL)
	log.Printf("  -> Forwarding /api/v1/chats & /ws     => %s", chatURL)
	log.Printf("  -> Forwarding /api/v1/admin           => %s", adminURL)
	log.Printf("  -> Forwarding /api/v1/ai              => %s", aiURL)

	if err := r.Run(":" + gatewayPort); err != nil {
		log.Fatalf("Failed to run API Gateway: %v", err)
	}
}

// Upload and protected AI requests have no downstream Go service to check the account.
func accountActive(c *gin.Context, identityURL string) bool {
	ctx, cancel := context.WithTimeout(c.Request.Context(), 5*time.Second)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, strings.TrimRight(identityURL, "/")+"/api/v1/users/me", nil)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "")
		return false
	}
	req.Header.Set("Authorization", c.GetHeader("Authorization"))
	resp, err := http.DefaultTransport.RoundTrip(req)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrInternalServer, "")
		return false
	}
	defer resp.Body.Close()
	switch resp.StatusCode {
	case http.StatusOK:
		return true
	case http.StatusForbidden:
		response.ErrorResponse(c, errcode.ErrUserBlocked, "")
	case http.StatusUnauthorized:
		response.ErrorResponse(c, errcode.ErrInvalidToken, "")
	default:
		response.ErrorResponse(c, errcode.ErrInternalServer, "")
	}
	return false
}

func registerPostRoutes(r *gin.Engine, tm *token.TokenManager, postURL, chatURL string) {
	postProxy := createReverseProxy(postURL)
	chatProxy := createReverseProxy(chatURL)
	auth := middleware.AuthMiddleware(tm)
	// Gin cannot register both a POST catch-all and a parameter route under /posts.
	r.Any("/api/v1/posts/*path", func(c *gin.Context) {
		path := c.Param("path")
		postID, action, found := strings.Cut(strings.TrimPrefix(path, "/"), "/")
		if c.Request.Method != http.MethodPost || !found || postID == "" || action != "share" {
			postProxy(c)
			return
		}
		auth(c)
		if c.IsAborted() {
			return
		}
		c.Request.URL.Path = "/api/v1/chats/share-post"
		c.Request.URL.RawPath = ""
		q := c.Request.URL.Query()
		q.Set("post_id", postID)
		c.Request.URL.RawQuery = q.Encode()
		chatProxy(c)
	})
	r.Any("/api/v1/posts", postProxy)
}

// createReverseProxy creates a reverse proxy handler forwarding to target backend URL.
func createReverseProxy(target string) gin.HandlerFunc {
	remote, err := url.Parse(target)
	if err != nil {
		log.Fatalf("Invalid target URL for proxy %s: %v", target, err)
	}

	proxy := httputil.NewSingleHostReverseProxy(remote)
	// Gateway middleware owns CORS. ReverseProxy otherwise appends the
	// service's allow headers to the ones already written by Gin.
	proxy.ModifyResponse = func(res *http.Response) error {
		res.Header.Del("Access-Control-Allow-Origin")
		res.Header.Del("Access-Control-Allow-Credentials")
		res.Header.Del("Access-Control-Allow-Headers")
		res.Header.Del("Access-Control-Allow-Methods")
		return nil
	}

	return func(c *gin.Context) {
		c.Request.Host = remote.Host
		c.Request.URL.Host = remote.Host
		c.Request.URL.Scheme = remote.Scheme
		proxy.ServeHTTP(c.Writer, c.Request)
	}
}
