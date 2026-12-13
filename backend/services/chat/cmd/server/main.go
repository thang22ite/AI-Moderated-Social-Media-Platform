package main

import (
	"database/sql"
	"log"

	"github.com/gin-gonic/gin"
	_ "github.com/jackc/pgx/v5/stdlib"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/middleware"
	"instagram_clone/core/token"
	"instagram_clone/services/chat/internal/handler"
	"instagram_clone/services/chat/internal/repository"
	"instagram_clone/services/chat/internal/service"
	appws "instagram_clone/services/chat/internal/websocket"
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
	httpPort := config.GetEnv("CHAT_HTTP_PORT", "8003")

	db, err := config.OpenPostgresPool(dbHost, dbPort, dbUser, dbPass, dbName, dbSSL)
	if err != nil {
		log.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()
	log.Println("Chat Service connected to PostgreSQL.")

	hub := appws.NewHub()
	go hub.Run()

	tm := token.NewTokenManager(accessSecret, refreshSecret, accessMinutes, refreshDays)
	redisClient := cache.NewRedisClient(config.GetEnv("REDIS_HOST", ""), config.GetEnv("REDIS_PORT", "6379"), config.GetEnv("REDIS_PASSWORD", ""))
	repo := repository.NewChatRepository(db)
	chatSvc := service.NewChatService(repo, hub)
	chatHdl := handler.NewChatHandler(chatSvc, tm, redisClient)
	r := newRouter(chatHdl, tm, redisClient, db)

	log.Printf("Chat Service is running on HTTP/WS port :%s", httpPort)
	if err := r.Run(":" + httpPort); err != nil {
		log.Fatalf("Failed to run HTTP server: %v", err)
	}
}

func newRouter(chatHdl *handler.ChatHandler, tm *token.TokenManager, redisClient *cache.Client, db *sql.DB) *gin.Engine {
	r := middleware.WebSocketRouter()
	r.Use(middleware.CORSMiddleware())
	r.Use(middleware.TokenRevocationMiddleware(tm, redisClient, db))

	// WebSocket endpoint
	r.GET("/ws/chat", chatHdl.HandleWebSocket)
	r.GET("/ws/chat/", middleware.RedirectChatSocket)

	api := r.Group("/api/v1/chats")
	api.Use(middleware.AuthMiddleware(tm))
	{
		api.GET("/conversations", chatHdl.ListConversations)
		api.POST("/conversations", chatHdl.CreateConversation)
		api.GET("/conversations/:id", chatHdl.GetConversation)
		api.PUT("/conversations/:id", chatHdl.UpdateConversation)
		api.DELETE("/conversations/:id", chatHdl.DeleteConversation)
		api.GET("/conversations/:id/messages", chatHdl.ListMessages)
		api.GET("/conversations/:id/messages/search", chatHdl.SearchMessages)
		api.GET("/conversations/:id/media", chatHdl.GetChatMedia)
		api.GET("/messages/:message_id", chatHdl.GetMessageByID)
		api.POST("/conversations/:id/messages", chatHdl.SendMessage)
		api.PUT("/conversations/:id/messages/:message_id", chatHdl.EditMessage)
		api.PUT("/messages/:message_id", chatHdl.EditMessage)
		api.DELETE("/conversations/:id/messages/:message_id", chatHdl.DeleteMessage)
		api.DELETE("/messages/:message_id", chatHdl.DeleteMessage)
		api.POST("/conversations/:id/read", chatHdl.MarkAsRead)
		api.POST("/messages/:message_id/read", chatHdl.MarkMessageRead)
		api.POST("/messages/:message_id/reactions", chatHdl.AddReaction)
		api.DELETE("/messages/:message_id/reactions", chatHdl.RemoveReaction)
		api.GET("/conversations/:id/participants", chatHdl.ListParticipants)
		api.POST("/conversations/:id/participants", chatHdl.AddParticipants)
		api.PUT("/conversations/:id/participants/:user_id/nickname", chatHdl.UpdateNickname)
		api.DELETE("/conversations/:id/participants/:user_id", chatHdl.RemoveParticipant)
		api.PUT("/conversations/:id/leader", chatHdl.UpdateLeader)
		api.POST("/conversations/:id/typing", chatHdl.SetTyping)
		api.POST("/conversations/:id/call", chatHdl.SendCallSignal)
		api.POST("/share-post", chatHdl.SharePost)
	}

	return r
}
