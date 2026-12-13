package handler

import (
	"context"
	"database/sql"
	"errors"
	"log"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	gorillaws "github.com/gorilla/websocket"

	"instagram_clone/core/cache"
	"instagram_clone/core/config"
	"instagram_clone/core/errcode"
	"instagram_clone/core/middleware"
	"instagram_clone/core/response"
	"instagram_clone/core/token"
	"instagram_clone/services/chat/internal/service"
	appws "instagram_clone/services/chat/internal/websocket"
)

var upgrader = gorillaws.Upgrader{
	CheckOrigin: func(r *http.Request) bool {
		return true // Allow cross-origin WebSocket connections
	},
}

type ChatHandler struct {
	chatService  *service.ChatService
	tokenManager *token.TokenManager
	redis        *cache.Client
}

func NewChatHandler(chatService *service.ChatService, tm *token.TokenManager, redis *cache.Client) *ChatHandler {
	return &ChatHandler{
		chatService:  chatService,
		tokenManager: tm,
		redis:        redis,
	}
}

func respondChatError(c *gin.Context, err error) {
	if errors.Is(err, service.ErrUnauthorizedChat) ||
		errors.Is(err, service.ErrUnauthorizedLeader) ||
		errors.Is(err, service.ErrMessageNotFoundOrUnauthorized) {
		response.ErrorResponse(c, errcode.ErrForbidden, err.Error())
		return
	}
	if errors.Is(err, service.ErrInvalidChatOperation) {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if errors.Is(err, service.ErrRecipientNotFound) ||
		errors.Is(err, service.ErrUserUnavailable) {
		response.ErrorResponse(c, errcode.ErrUserNotFound, "Không tìm thấy người dùng")
		return
	}
	if errors.Is(err, service.ErrPostNotFoundOrBlocked) {
		response.ErrorResponse(c, errcode.ErrPostNotFound, "Không tìm thấy bài viết")
		return
	}
	if errors.Is(err, sql.ErrNoRows) {
		response.ErrorResponse(c, errcode.ErrConversationNotFound, "Không tìm thấy dữ liệu hội thoại")
		return
	}
	response.ErrorResponse(c, errcode.ErrInternalServer, "Đã xảy ra lỗi, vui lòng thử lại")
}

func parsePagination(c *gin.Context, defaultLimit int) (int, int) {
	return config.ParsePagination(c, defaultLimit, 100)
}

func normalizeMessageType(raw string) (string, bool) {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "", "text":
		return "text", true
	case "image":
		return "image", true
	case "video":
		return "video", true
	case "voice", "audio":
		return "voice", true
	case "post_share":
		return "post_share", true
	default:
		return "", false
	}
}

type CreateConvoRequest struct {
	Type           string      `json:"type" binding:"required"` // "one-on-one", "direct" or "group"
	Name           string      `json:"name"`
	AvatarURL      string      `json:"avatar_url"`
	ParticipantIDs []uuid.UUID `json:"participant_ids" binding:"required"`
}

type SendMessageRequest struct {
	Content        string     `json:"content" binding:"required"`
	Type           string     `json:"type"` // "text", "image", "video", "voice", "post_share"
	AttachmentURL  string     `json:"attachment_url"`
	ReplyMessageID *uuid.UUID `json:"reply_message_id"`
}

type ReactionRequest struct {
	ConversationID *uuid.UUID `json:"conversation_id"`
	Emoji          string     `json:"emoji" binding:"required"`
}

type SharePostRequest struct {
	PostID       *uuid.UUID  `json:"post_id"`
	RecipientID  uuid.UUID   `json:"recipient_id"`
	RecipientIDs []uuid.UUID `json:"recipient_ids"`
	Message      string      `json:"message"`
}

type TypingRequest struct {
	IsTyping bool `json:"is_typing"`
}

func (h *ChatHandler) ListConversations(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	limit, offset := parsePagination(c, 50)
	convos, err := h.chatService.ListConversations(c.Request.Context(), currentUserID, limit, offset)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, convos)
}

func (h *ChatHandler) CreateConversation(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	var req CreateConvoRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	convo, err := h.chatService.CreateConversation(c.Request.Context(), req.Type, req.Name, req.AvatarURL, currentUserID, req.ParticipantIDs)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, convo)
}

func (h *ChatHandler) ListMessages(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	limit, offset := parsePagination(c, 50)

	msgs, err := h.chatService.ListMessages(c.Request.Context(), convoID, currentUserID, limit, offset)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, msgs)
}

func (h *ChatHandler) SendMessage(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	var req SendMessageRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	msgType, validType := normalizeMessageType(req.Type)
	if !validType {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Loại tin nhắn không hợp lệ")
		return
	}

	msg, err := h.chatService.SendMessage(c.Request.Context(), convoID, currentUserID, "", msgType, req.Content, req.AttachmentURL, nil, req.ReplyMessageID)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, msg)
}

func (h *ChatHandler) AddReaction(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	msgIDStr := c.Param("message_id")
	msgID, err := uuid.Parse(msgIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}

	var req ReactionRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	var convoID uuid.UUID
	if req.ConversationID != nil {
		convoID = *req.ConversationID
	}

	err = h.chatService.AddReaction(c.Request.Context(), convoID, msgID, currentUserID, req.Emoji)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"reacted": true})
}

func (h *ChatHandler) DeleteMessage(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	msgIDStr := c.Param("message_id")
	msgID, err := uuid.Parse(msgIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}

	if err := h.chatService.DeleteMessage(c.Request.Context(), msgID, currentUserID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

func (h *ChatHandler) DeleteConversation(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	if err := h.chatService.DeleteConversation(c.Request.Context(), convoID, currentUserID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"deleted": true})
}

type UpdateConvoRequest struct {
	Name      string `json:"name"`
	AvatarURL string `json:"avatar_url"`
}

func (h *ChatHandler) UpdateConversation(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	var req UpdateConvoRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	if err := h.chatService.UpdateConversation(c.Request.Context(), convoID, currentUserID, req.Name, req.AvatarURL); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"updated": true})
}

type MarkReadRequest struct {
	MessageID uuid.UUID `json:"message_id" binding:"required"`
}

func (h *ChatHandler) MarkAsRead(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	var req MarkReadRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	if err := h.chatService.UpdateLastRead(c.Request.Context(), &convoID, currentUserID, req.MessageID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"read": true})
}

func (h *ChatHandler) MarkMessageRead(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	msgIDStr := c.Param("message_id")
	msgID, err := uuid.Parse(msgIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}

	if err := h.chatService.UpdateLastRead(c.Request.Context(), nil, currentUserID, msgID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"read": true})
}

func (h *ChatHandler) ListParticipants(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	participants, err := h.chatService.GetParticipants(c.Request.Context(), convoID, currentUserID)
	if err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, participants)
}

func (h *ChatHandler) AddParticipants(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	var req struct {
		UserIDs []uuid.UUID `json:"user_ids" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	if err := h.chatService.AddParticipants(c.Request.Context(), convoID, currentUserID, req.UserIDs); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"added": true})
}

func (h *ChatHandler) RemoveParticipant(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	targetUserIDStr := c.Param("user_id")
	targetUserID, err := uuid.Parse(targetUserIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}

	if err := h.chatService.RemoveParticipant(c.Request.Context(), convoID, currentUserID, targetUserID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"removed": true})
}

type UpdateLeaderRequest struct {
	LeaderID string `json:"leader_id" binding:"required"`
}

func (h *ChatHandler) UpdateLeader(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}

	var req UpdateLeaderRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Vui lòng cung cấp leader_id")
		return
	}

	newLeaderID, err := uuid.Parse(req.LeaderID)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Leader ID không hợp lệ")
		return
	}

	if err := h.chatService.UpdateLeader(c.Request.Context(), convoID, currentUserID, newLeaderID); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"updated": true, "leader_id": newLeaderID})
}

// HandleWebSocket upgrades HTTP to WebSocket and connects client to Hub.
func (h *ChatHandler) HandleWebSocket(c *gin.Context) {
	tokenStr := c.Query("token")
	if tokenStr == "" {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Missing token parameter"})
		return
	}

	claims, err := h.tokenManager.ValidateAccessToken(tokenStr)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid or expired token"})
		return
	}

	if h.redis != nil {
		if revoked, err := h.redis.Exists("blacklist:token:" + cache.HashToken(tokenStr)); err == nil && revoked {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Token has been revoked"})
			return
		}
	}

	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		log.Printf("Failed to upgrade websocket: %v", err)
		return
	}

	client := &appws.Client{
		UserID: claims.UserID,
		Conn:   conn,
		Send:   make(chan []byte, 256),
		Hub:    h.chatService.GetHub(),
		OnTyping: func(senderID uuid.UUID, convoID uuid.UUID, isTyping bool) {
			_ = h.chatService.BroadcastTyping(context.Background(), convoID, senderID, isTyping)
		},
		OnCallSignal: func(senderID uuid.UUID, convoID uuid.UUID, event string, payload map[string]interface{}) {
			_ = h.chatService.BroadcastCallSignal(context.Background(), convoID, senderID, event, payload)
		},
	}

	// Queue the handshake on this connection before the hub can route other events.
	client.Send <- []byte(`{"status":"connected"}`)
	client.Hub.RegisterClient(client)

	// Start read/write pumps concurrently
	go client.WritePump()
	go client.ReadPump()
}

func (h *ChatHandler) SetTyping(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	convoIDStr := c.Param("id")
	convoID, err := uuid.Parse(convoIDStr)
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Mã cuộc trò chuyện không hợp lệ")
		return
	}

	var req TypingRequest
	_ = c.ShouldBindJSON(&req)

	if err := h.chatService.BroadcastTyping(c.Request.Context(), convoID, currentUserID, req.IsTyping); err != nil {
		respondChatError(c, err)
		return
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"status": "ok"})
}

func (h *ChatHandler) SharePost(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}

	var req SharePostRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}

	var postID uuid.UUID
	if req.PostID != nil && *req.PostID != uuid.Nil {
		postID = *req.PostID
	} else if pIDStr := c.Query("post_id"); pIDStr != "" {
		parsed, err := uuid.Parse(pIDStr)
		if err == nil {
			postID = parsed
		}
	}

	if postID == uuid.Nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Thiếu post_id hợp lệ")
		return
	}

	fromUsername := currentUserID.String()

	recipients := make([]uuid.UUID, 0, len(req.RecipientIDs)+1)
	seen := make(map[uuid.UUID]bool)
	for _, rid := range req.RecipientIDs {
		if rid != uuid.Nil && !seen[rid] {
			seen[rid] = true
			recipients = append(recipients, rid)
		}
	}
	if req.RecipientID != uuid.Nil && !seen[req.RecipientID] {
		recipients = append(recipients, req.RecipientID)
	}
	if len(recipients) == 0 {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Thiếu recipient_id hợp lệ")
		return
	}

	if len(recipients) == 1 {
		msg, convo, err := h.chatService.SharePost(c.Request.Context(), currentUserID, fromUsername, postID, recipients[0], req.Message)
		if err != nil {
			respondChatError(c, err)
			return
		}

		response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
			"conversation_id": convo.ID,
			"message":         msg,
		})
		return
	}

	type shareResult struct {
		RecipientID    uuid.UUID   `json:"recipient_id"`
		ConversationID uuid.UUID   `json:"conversation_id"`
		Message        interface{} `json:"message"`
	}
	results := make([]shareResult, 0, len(recipients))
	for _, rid := range recipients {
		msg, convo, err := h.chatService.SharePost(c.Request.Context(), currentUserID, fromUsername, postID, rid, req.Message)
		if err != nil {
			if len(results) == 0 {
				respondChatError(c, err)
				return
			}
			continue
		}
		results = append(results, shareResult{
			RecipientID:    rid,
			ConversationID: convo.ID,
			Message:        msg,
		})
	}

	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{
		"conversation_id": results[0].ConversationID,
		"message":         results[0].Message,
		"results":         results,
		"count":           len(results),
	})
}

func (h *ChatHandler) GetConversation(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	convoID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}
	convo, err := h.chatService.GetConversationByID(c.Request.Context(), convoID, currentUserID)
	if err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, convo)
}

func (h *ChatHandler) EditMessage(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	msgID, err := uuid.Parse(c.Param("message_id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}
	var req struct {
		Content string `json:"content" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	msg, err := h.chatService.EditMessage(c.Request.Context(), msgID, currentUserID, req.Content)
	if err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, msg)
}

func (h *ChatHandler) RemoveReaction(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	msgID, err := uuid.Parse(c.Param("message_id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}
	var convoID uuid.UUID
	if cid := c.Query("conversation_id"); cid != "" {
		if parsed, err := uuid.Parse(cid); err == nil {
			convoID = parsed
		}
	}
	if err := h.chatService.RemoveReaction(c.Request.Context(), convoID, msgID, currentUserID); err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"removed": true})
}

func (h *ChatHandler) SearchMessages(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	convoID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}
	q := c.Query("q")
	limit, offset := parsePagination(c, 30)
	msgs, err := h.chatService.SearchMessages(c.Request.Context(), convoID, currentUserID, q, limit, offset)
	if err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, msgs)
}

func (h *ChatHandler) GetChatMedia(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	convoID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}
	mediaType := c.Query("type")
	limit, offset := parsePagination(c, 50)
	msgs, err := h.chatService.GetChatMedia(c.Request.Context(), convoID, currentUserID, mediaType, limit, offset)
	if err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, msgs)
}

func (h *ChatHandler) UpdateNickname(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	convoID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}
	targetUserID, err := uuid.Parse(c.Param("user_id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "User ID không hợp lệ")
		return
	}
	var req struct {
		Nickname string `json:"nickname"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if err := h.chatService.UpdateNickname(c.Request.Context(), convoID, currentUserID, targetUserID, req.Nickname); err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"updated": true})
}

func (h *ChatHandler) SendCallSignal(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	convoID, err := uuid.Parse(c.Param("id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Conversation ID không hợp lệ")
		return
	}
	var req struct {
		SignalEvent string                 `json:"signal_event" binding:"required"`
		Payload     map[string]interface{} `json:"payload"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, err.Error())
		return
	}
	if err := h.chatService.BroadcastCallSignal(c.Request.Context(), convoID, currentUserID, req.SignalEvent, req.Payload); err != nil {
		respondChatError(c, err)
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, gin.H{"sent": true})
}

func (h *ChatHandler) GetMessageByID(c *gin.Context) {
	currentUserID, ok := middleware.GetCurrentUserID(c)
	if !ok {
		response.ErrorResponse(c, errcode.ErrMissingToken, "Yêu cầu đăng nhập")
		return
	}
	msgID, err := uuid.Parse(c.Param("message_id"))
	if err != nil {
		response.ErrorResponse(c, errcode.ErrParamInvalid, "Message ID không hợp lệ")
		return
	}
	msg, err := h.chatService.GetMessageByID(c.Request.Context(), msgID, currentUserID)
	if err != nil {
		if errors.Is(err, service.ErrUnauthorizedChat) {
			response.ErrorResponse(c, errcode.ErrForbidden, err.Error())
			return
		}
		response.ErrorResponse(c, errcode.ErrConversationNotFound, "Không tìm thấy tin nhắn")
		return
	}
	response.SuccessResponse(c, errcode.ErrCodeSuccess, msg)
}
