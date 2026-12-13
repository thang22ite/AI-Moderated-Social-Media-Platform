package main

import (
	"log"

	"github.com/gin-gonic/gin"
	_ "github.com/jackc/pgx/v5/stdlib"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/middleware"
	"instagram_clone/core/token"
	"instagram_clone/services/admin/internal/handler"
	"instagram_clone/services/admin/internal/repository"
	"instagram_clone/services/admin/internal/service"
)

func main() {
	dbHost := config.GetEnv("POSTGRES_HOST", "localhost")
	dbPort := config.GetEnv("POSTGRES_PORT", "5432")
	dbUser := config.GetEnv("POSTGRES_USER", "postgres")
	dbPass := config.GetEnv("POSTGRES_PASSWORD", "postgres")
	dbName := config.GetEnv("POSTGRES_DB", "instagram_db")
	dbSSL := config.GetEnv("POSTGRES_SSLMODE", "disable")

	accessSecret := config.GetEnv("JWT_ACCESS_SECRET", "super_secret_jwt_access_key")
	refreshSecret := config.GetEnv("JWT_REFRESH_SECRET", "")
	accessMinutes := config.GetEnvInt("JWT_ACCESS_DURATION_MINUTES", 15)
	refreshDays := config.GetEnvInt("JWT_REFRESH_DURATION_DAYS", 7)
	httpPort := config.GetEnv("ADMIN_HTTP_PORT", "8005")

	db, err := config.OpenPostgresPool(dbHost, dbPort, dbUser, dbPass, dbName, dbSSL)
	if err != nil {
		log.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()
	log.Println("Admin Service connected to PostgreSQL.")

	aiServiceURL := config.GetEnv("AI_SERVICE_URL", "http://localhost:5000")
	tm := token.NewTokenManager(accessSecret, refreshSecret, accessMinutes, refreshDays)
	redisClient := cache.NewRedisClient(config.GetEnv("REDIS_HOST", ""), config.GetEnv("REDIS_PORT", "6379"), config.GetEnv("REDIS_PASSWORD", ""))
	repo := repository.NewAdminRepository(db)
	svc := service.NewAdminService(repo, aiServiceURL, redisClient)
	adminHdl := handler.NewAdminHandler(svc)

	r := gin.Default()
	r.Use(middleware.CORSMiddleware())
	r.Use(middleware.TokenRevocationMiddleware(tm, redisClient, db))

	// User endpoint to create reports (requires user auth)
	userApi := r.Group("/api/v1")
	userApi.Use(middleware.AuthMiddleware(tm))
	{
		userApi.POST("/reports", adminHdl.CreateReport)
	}

	api := r.Group("/api/v1/admin")
	// Require Admin Authentication
	api.Use(middleware.AuthMiddleware(tm))
	api.Use(middleware.RequireAdmin())
	{
		api.GET("/dashboard/stats", adminHdl.GetDashboardStats)
		api.GET("/dashboard/charts", adminHdl.GetDashboardCharts)
		api.GET("/moderation/summary", adminHdl.GetModerationSummary)
		api.GET("/users", adminHdl.ListUsers)
		api.PUT("/users/:id/block", adminHdl.SetUserBlocked)
		api.GET("/comments/moderation", adminHdl.ListCommentsModeration)
		api.POST("/comments/batch-moderate", adminHdl.BatchModerateComments)
		api.PUT("/comments/:id/action", adminHdl.UpdateCommentAction)
		api.DELETE("/comments/:id", adminHdl.DeleteComment)
		api.GET("/reports", adminHdl.ListReports)
		api.PUT("/reports/:id/resolve", adminHdl.ResolveReport)

		// Posts & Stories Moderation
		api.GET("/posts", adminHdl.ListPosts)
		api.POST("/posts/batch-moderate", adminHdl.BatchModeratePosts)
		api.DELETE("/posts/:id", adminHdl.DeletePost)
		api.PUT("/posts/:id/action", adminHdl.UpdatePostAction)

		api.GET("/stories", adminHdl.ListStories)
		api.POST("/stories/batch-moderate", adminHdl.BatchModerateStories)
		api.DELETE("/stories/:id", adminHdl.DeleteStory)
		api.PUT("/stories/:id/action", adminHdl.UpdateStoryAction)
	}

	log.Printf("Admin Service is running on HTTP port :%s", httpPort)
	if err := r.Run(":" + httpPort); err != nil {
		log.Fatalf("Failed to run HTTP server: %v", err)
	}
}
