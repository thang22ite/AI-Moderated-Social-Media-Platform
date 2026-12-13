package main

import (
	"log"

	"github.com/gin-gonic/gin"
	_ "github.com/jackc/pgx/v5/stdlib"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/middleware"
	"instagram_clone/core/token"
	"instagram_clone/services/post/internal/handler"
	"instagram_clone/services/post/internal/repository"
	"instagram_clone/services/post/internal/service"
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
	aiURL := config.GetEnv("AI_SERVICE_URL", "http://localhost:5000")
	httpPort := config.GetEnv("POST_HTTP_PORT", "8002")

	db, err := config.OpenPostgresPool(dbHost, dbPort, dbUser, dbPass, dbName, dbSSL)
	if err != nil {
		log.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()
	log.Println("Post Service connected to PostgreSQL.")

	tm := token.NewTokenManager(accessSecret, refreshSecret, accessMinutes, refreshDays)
	redisClient := cache.NewRedisClient(config.GetEnv("REDIS_HOST", ""), config.GetEnv("REDIS_PORT", "6379"), config.GetEnv("REDIS_PASSWORD", ""))
	repo := repository.NewPostRepository(db)
	postSvc := service.NewPostService(repo, aiURL)
	postHdl := handler.NewPostHandler(postSvc)

	r := gin.Default()
	r.Use(middleware.CORSMiddleware())
	r.Use(middleware.TokenRevocationMiddleware(tm, redisClient, db))

	api := r.Group("/api/v1")
	{
		posts := api.Group("/posts")
		posts.Use(middleware.OptionalAuthMiddleware(tm))
		{
			posts.GET("/feed", postHdl.ListFeed)
			posts.GET("/recommended", postHdl.ListRecommendedPosts)
			posts.GET("/search", postHdl.SearchPosts)
			posts.GET("/user/:user_id", postHdl.ListUserPosts)
			posts.GET("/saved", middleware.AuthMiddleware(tm), postHdl.ListSavedPosts)
			posts.GET("/:id", postHdl.GetPost)
			posts.GET("/:id/likes", postHdl.ListPostLikers)
			posts.GET("/:id/likers-in-followings", postHdl.ListPostLikersInFollowings)
			posts.GET("/:id/comments", postHdl.ListComments)
			posts.GET("/comments/:comment_id/replies", postHdl.ListCommentReplies)

			// Authenticated post actions
			authPosts := posts.Group("")
			authPosts.Use(middleware.AuthMiddleware(tm))
			{
				authPosts.POST("", postHdl.CreatePost)
				authPosts.PUT("/:id", postHdl.UpdatePost)
				authPosts.DELETE("/:id", postHdl.DeletePost)
				authPosts.POST("/:id/like", postHdl.ToggleLike)
				authPosts.POST("/:id/save", postHdl.ToggleSavePost)
				authPosts.POST("/:id/comments", postHdl.CreateComment)
				authPosts.DELETE("/:id/comments/:comment_id", postHdl.DeleteComment)
				authPosts.DELETE("/comments/:comment_id", postHdl.DeleteComment)
			}
		}

		stories := api.Group("/stories")
		stories.Use(middleware.AuthMiddleware(tm))
		{
			stories.GET("/feed", postHdl.ListStories)
			stories.GET("/archived", postHdl.ListArchivedStories)
			stories.POST("", postHdl.CreateStory)
			stories.POST("/:id/view", postHdl.RecordStoryView)
			stories.DELETE("/:id", postHdl.DeleteStory)
		}

		notifications := api.Group("/notifications")
		notifications.Use(middleware.AuthMiddleware(tm))
		{
			notifications.GET("", postHdl.ListNotifications)
			notifications.GET("/unread-count", postHdl.GetUnreadNotificationsCount)
			notifications.PUT("/read-all", postHdl.MarkAllNotificationsRead)
			notifications.PUT("/:id/read", postHdl.MarkNotificationRead)
		}
	}

	log.Printf("Post Service is running on HTTP port :%s (AI: %s)", httpPort, aiURL)
	if err := r.Run(":" + httpPort); err != nil {
		log.Fatalf("Failed to run HTTP server: %v", err)
	}
}
