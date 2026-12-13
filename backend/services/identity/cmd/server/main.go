package main

import (
	"log"

	"github.com/gin-gonic/gin"
	_ "github.com/jackc/pgx/v5/stdlib"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/middleware"
	"instagram_clone/core/token"
	"instagram_clone/services/identity/internal/handler"
	"instagram_clone/services/identity/internal/repository"
	"instagram_clone/services/identity/internal/service"
)

func main() {
	dbHost := config.GetEnv("POSTGRES_HOST", "localhost")
	dbPort := config.GetEnv("POSTGRES_PORT", "5432")
	dbUser := config.GetEnv("POSTGRES_USER", "postgres")
	dbPass := config.GetEnv("POSTGRES_PASSWORD", "postgres")
	dbName := config.GetEnv("POSTGRES_DB", "instagram_db")
	dbSSL := config.GetEnv("POSTGRES_SSLMODE", "disable")

	accessSecret := config.GetEnv("JWT_ACCESS_SECRET", "super_secret_jwt_access_key")
	refreshSecret := config.GetEnv("JWT_REFRESH_SECRET", "super_secret_jwt_refresh_key")
	accessMinutes := config.GetEnvInt("JWT_ACCESS_DURATION_MINUTES", 15)
	refreshDays := config.GetEnvInt("JWT_REFRESH_DURATION_DAYS", 7)
	httpPort := config.GetEnv("IDENTITY_HTTP_PORT", "8001")

	// 1. Database Connection
	db, err := config.OpenPostgresPool(dbHost, dbPort, dbUser, dbPass, dbName, dbSSL)
	if err != nil {
		log.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()
	log.Println("Connected to PostgreSQL successfully.")

	// 2. Token Manager, Redis & Repositories
	tm := token.NewTokenManager(accessSecret, refreshSecret, accessMinutes, refreshDays)
	redisClient := cache.NewRedisClient(config.GetEnv("REDIS_HOST", ""), config.GetEnv("REDIS_PORT", "6379"), config.GetEnv("REDIS_PASSWORD", ""))
	repo := repository.NewIdentityRepository(db)
	authSvc := service.NewAuthService(repo, tm, refreshDays)
	authHdl := handler.NewAuthHandler(authSvc, redisClient)

	// 3. Router Setup
	r := gin.Default()
	r.Use(middleware.CORSMiddleware())
	r.Use(middleware.TokenRevocationMiddleware(tm, redisClient, db))

	api := r.Group("/api/v1")
	{
		auth := api.Group("/auth")
		{
			auth.POST("/register", authHdl.Register)
			auth.POST("/login", authHdl.Login)
			auth.POST("/refresh", authHdl.Refresh)
			auth.POST("/logout", middleware.AuthMiddleware(tm), authHdl.Logout)
		}

		users := api.Group("/users")
		users.Use(middleware.OptionalAuthMiddleware(tm))
		{
			users.GET("/search", authHdl.SearchUsers)
			users.GET("/suggested", authHdl.GetSuggestedUsers)
			users.GET("/:id", authHdl.GetProfile)
			users.GET("/:id/followers", authHdl.GetFollowers)
			users.GET("/:id/following", authHdl.GetFollowing)

			authUsers := users.Group("")
			authUsers.Use(middleware.AuthMiddleware(tm))
			{
				authUsers.PUT("/me", authHdl.UpdateProfile)
				authUsers.POST("/:id/follow", authHdl.FollowToggle)
				authUsers.DELETE("/followers/:follower_id", authHdl.RemoveFollower)
			}
		}
	}

	log.Printf("Identity Service is running on HTTP port :%s", httpPort)
	if err := r.Run(":" + httpPort); err != nil {
		log.Fatalf("Failed to run HTTP server: %v", err)
	}
}
