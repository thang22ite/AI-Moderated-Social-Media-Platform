package service

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"

	"instagram_clone/core/moderation"
	"instagram_clone/services/chat/internal/repository"
	"instagram_clone/services/chat/internal/websocket"
)

var (
	ErrUnauthorizedChat              = errors.New("bạn không phải là thành viên của cuộc trò chuyện này")
	ErrUnauthorizedLeader            = errors.New("chỉ trưởng nhóm mới có quyền thực hiện thao tác này")
	ErrPostNotFoundOrBlocked         = errors.New("bài viết không tồn tại hoặc đã bị khóa")
	ErrRecipientNotFound             = errors.New("người nhận không tồn tại hoặc đã bị khóa")
	ErrInvalidChatOperation          = errors.New("thao tác nhóm chat không hợp lệ")
	ErrUserUnavailable               = repository.ErrUserUnavailable
	ErrMessageNotFoundOrUnauthorized = repository.ErrMessageNotFoundOrUnauthorized
)

type ChatService struct {
	repo *repository.ChatRepository
	hub  *websocket.Hub
}

func NewChatService(repo *repository.ChatRepository, hub *websocket.Hub) *ChatService {
	return &ChatService{
		repo: repo,
		hub:  hub,
	}
}

func (s *ChatService) CreateConversation(ctx context.Context, convoType, name, avatarURL string, leaderID uuid.UUID, participantIDs []uuid.UUID) (*repository.Conversation, error) {
	if convoType != "one-on-one" && convoType != "group" {
		return nil, ErrInvalidChatOperation
	}
	// Ensure leader is in participant list and deduplicate
	seen := make(map[uuid.UUID]struct{}, len(participantIDs)+1)
	uniqueIDs := make([]uuid.UUID, 0, len(participantIDs)+1)
	seen[leaderID] = struct{}{}
	uniqueIDs = append(uniqueIDs, leaderID)
	for _, pID := range participantIDs {
		if _, ok := seen[pID]; !ok {
			seen[pID] = struct{}{}
			uniqueIDs = append(uniqueIDs, pID)
		}
	}
	if convoType == "one-on-one" && len(uniqueIDs) != 2 {
		return nil, ErrInvalidChatOperation
	}

	return s.repo.CreateConversation(ctx, convoType, name, moderation.NormalizeMediaPath(avatarURL), leaderID, uniqueIDs)
}

func (s *ChatService) ListConversations(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*repository.Conversation, error) {
	return s.repo.ListConversations(ctx, userID, limit, offset)
}

func (s *ChatService) SendMessage(ctx context.Context, convoID, fromID uuid.UUID, fromUsername, msgType, content, attachmentURL string, sharedPostID, replyID *uuid.UUID) (*repository.Message, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, fromID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}

	if fromUsername == "" || fromUsername == fromID.String() {
		if uname, err := s.repo.GetUsernameByID(ctx, fromID); err == nil && uname != "" {
			fromUsername = uname
		}
	}

	msg, err := s.repo.CreateMessage(ctx, convoID, fromID, fromUsername, msgType, content, moderation.NormalizeMediaPath(attachmentURL), sharedPostID, replyID)
	if err != nil {
		return nil, err
	}

	// Broadcast to all participants via WebSocket
	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":   "new_message",
		"message": msg,
	})

	return msg, nil
}

func (s *ChatService) ListMessages(ctx context.Context, convoID, userID uuid.UUID, limit, offset int) ([]*repository.Message, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}

	if limit <= 0 || limit > 100 {
		limit = 50
	}
	if offset < 0 {
		offset = 0
	}
	return s.repo.ListMessages(ctx, convoID, limit, offset)
}

func (s *ChatService) AddReaction(ctx context.Context, _ uuid.UUID, messageID, userID uuid.UUID, emoji string) error {
	convoID, err := s.repo.GetConversationIDByMessageID(ctx, messageID)
	if err != nil {
		return err
	}

	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	if err := s.repo.AddReaction(ctx, messageID, userID, emoji); err != nil {
		return err
	}

	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":      "message_reaction",
		"message_id": messageID,
		"user_id":    userID,
		"emoji":      emoji,
	})

	return nil
}

func (s *ChatService) UpdateLastRead(ctx context.Context, convoID *uuid.UUID, userID, messageID uuid.UUID) error {
	updatedConversation, err := s.repo.UpdateLastRead(ctx, convoID, userID, messageID)
	if errors.Is(err, sql.ErrNoRows) {
		return ErrUnauthorizedChat
	}
	if err != nil {
		return err
	}
	participants, _ := s.repo.GetParticipantIDs(ctx, updatedConversation)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":           "read_receipt",
		"conversation_id": updatedConversation,
		"user_id":         userID,
		"message_id":      messageID,
	})
	return nil
}

func (s *ChatService) DeleteMessage(ctx context.Context, messageID, userID uuid.UUID) error {
	convoID, err := s.repo.DeleteMessage(ctx, messageID, userID)
	if err != nil {
		return err
	}
	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":           "message_deleted",
		"conversation_id": convoID,
		"message_id":      messageID,
	})
	return nil
}

func (s *ChatService) DeleteConversation(ctx context.Context, convoID, userID uuid.UUID) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}
	return s.repo.DeleteConversation(ctx, convoID, userID)
}

func (s *ChatService) UpdateConversation(ctx context.Context, convoID, userID uuid.UUID, name, avatarURL string) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	// For group conversations, only the leader can update
	convo, err := s.repo.GetConversationByID(ctx, convoID)
	if err != nil {
		return err
	}
	if convo.Type == "group" {
		if convo.LeaderID == nil || *convo.LeaderID != userID {
			return ErrUnauthorizedLeader
		}
	}

	return s.repo.UpdateConversation(ctx, convoID, name, moderation.NormalizeMediaPath(avatarURL))
}

func (s *ChatService) GetParticipants(ctx context.Context, convoID, userID uuid.UUID) ([]*repository.Participant, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}
	return s.repo.GetParticipants(ctx, convoID)
}

func (s *ChatService) AddParticipants(ctx context.Context, convoID, requesterID uuid.UUID, userIDs []uuid.UUID) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, requesterID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	// Only the leader can add participants to a group conversation
	convo, err := s.repo.GetConversationByID(ctx, convoID)
	if err != nil {
		return err
	}
	if convo.Type != "group" {
		return fmt.Errorf("%w: chỉ có thể thêm thành viên vào nhóm chat", ErrInvalidChatOperation)
	}
	if convo.LeaderID == nil || *convo.LeaderID != requesterID {
		return ErrUnauthorizedLeader
	}

	return s.repo.AddParticipants(ctx, convoID, userIDs)
}

func (s *ChatService) RemoveParticipant(ctx context.Context, convoID, requesterID, targetUserID uuid.UUID) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, requesterID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	// If requester is removing someone else, requester must be the group leader
	if requesterID != targetUserID {
		leaderID, err := s.repo.GetConversationLeaderID(ctx, convoID)
		if err != nil {
			return err
		}
		if leaderID == nil || *leaderID != requesterID {
			return ErrUnauthorizedLeader
		}
	}

	return s.repo.RemoveParticipant(ctx, convoID, targetUserID)
}

func (s *ChatService) UpdateLeader(ctx context.Context, convoID, requesterID, newLeaderID uuid.UUID) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, requesterID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	leaderID, err := s.repo.GetConversationLeaderID(ctx, convoID)
	if err != nil {
		return err
	}
	if leaderID != nil && *leaderID != requesterID {
		return ErrUnauthorizedLeader
	}

	isNewPart, err := s.repo.IsParticipant(ctx, convoID, newLeaderID)
	if err != nil {
		return err
	}
	if !isNewPart {
		return fmt.Errorf("%w: thành viên được chỉ định không thuộc cuộc trò chuyện", ErrInvalidChatOperation)
	}

	if err := s.repo.UpdateLeader(ctx, convoID, newLeaderID); err != nil {
		return err
	}

	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":           "leader_updated",
		"conversation_id": convoID,
		"new_leader_id":   newLeaderID,
	})

	return nil
}

func (s *ChatService) GetHub() *websocket.Hub {
	return s.hub
}

func (s *ChatService) GetParticipantIDs(ctx context.Context, convoID uuid.UUID) ([]uuid.UUID, error) {
	return s.repo.GetParticipantIDs(ctx, convoID)
}

func (s *ChatService) SharePost(ctx context.Context, fromID uuid.UUID, fromUsername string, postID, recipientID uuid.UUID, message string) (*repository.Message, *repository.Conversation, error) {
	postOK, err := s.repo.IsPostShareable(ctx, postID)
	if err != nil {
		return nil, nil, err
	}
	if !postOK {
		return nil, nil, ErrPostNotFoundOrBlocked
	}

	recipientOK, err := s.repo.IsUserActive(ctx, recipientID)
	if err != nil {
		return nil, nil, err
	}
	if !recipientOK {
		return nil, nil, ErrRecipientNotFound
	}

	convo, err := s.repo.CreateConversation(ctx, "one-on-one", "", "", fromID, []uuid.UUID{fromID, recipientID})
	if err != nil {
		return nil, nil, err
	}

	postMsg, err := s.SendMessage(ctx, convo.ID, fromID, fromUsername, "post_share", postID.String(), "", &postID, nil)
	if err != nil {
		return nil, nil, err
	}

	if strings.TrimSpace(message) != "" {
		_, _ = s.SendMessage(ctx, convo.ID, fromID, fromUsername, "text", message, "", nil, nil)
	}

	return postMsg, convo, nil
}

func (s *ChatService) GetConversationByID(ctx context.Context, convoID, userID uuid.UUID) (*repository.Conversation, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}
	return s.repo.GetConversationByID(ctx, convoID)
}

func (s *ChatService) EditMessage(ctx context.Context, messageID, userID uuid.UUID, newContent string) (*repository.Message, error) {
	msg, err := s.repo.EditMessage(ctx, messageID, userID, newContent)
	if err != nil {
		return nil, err
	}
	participants, _ := s.repo.GetParticipantIDs(ctx, msg.ConversationID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":   "message_updated",
		"message": msg,
	})
	return msg, nil
}

func (s *ChatService) RemoveReaction(ctx context.Context, _ uuid.UUID, messageID, userID uuid.UUID) error {
	convoID, err := s.repo.GetConversationIDByMessageID(ctx, messageID)
	if err != nil {
		return err
	}

	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}

	if err := s.repo.RemoveReaction(ctx, messageID, userID); err != nil {
		return err
	}

	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":      "message_reaction_removed",
		"message_id": messageID,
		"user_id":    userID,
	})
	return nil
}

func (s *ChatService) SearchMessages(ctx context.Context, convoID, userID uuid.UUID, query string, limit, offset int) ([]*repository.Message, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}
	return s.repo.SearchMessages(ctx, convoID, query, limit, offset)
}

func (s *ChatService) GetChatMedia(ctx context.Context, convoID, userID uuid.UUID, mediaType string, limit, offset int) ([]*repository.Message, error) {
	isPart, err := s.repo.IsParticipant(ctx, convoID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}
	return s.repo.GetChatMedia(ctx, convoID, mediaType, limit, offset)
}

func (s *ChatService) UpdateNickname(ctx context.Context, convoID, requesterID, targetUserID uuid.UUID, nickname string) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, requesterID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}
	return s.repo.UpdateNickname(ctx, convoID, targetUserID, nickname)
}

func (s *ChatService) GetMessageByID(ctx context.Context, messageID, userID uuid.UUID) (*repository.Message, error) {
	msg, err := s.repo.GetMessageByID(ctx, messageID)
	if err != nil {
		return nil, err
	}
	isPart, err := s.repo.IsParticipant(ctx, msg.ConversationID, userID)
	if err != nil {
		return nil, err
	}
	if !isPart {
		return nil, ErrUnauthorizedChat
	}
	return msg, nil
}

func (s *ChatService) BroadcastCallSignal(ctx context.Context, convoID, senderID uuid.UUID, event string, payload map[string]interface{}) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, senderID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}
	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":           "call_signal",
		"signal_event":    event,
		"conversation_id": convoID,
		"sender_id":       senderID,
		"payload":         payload,
	})
	return nil
}

func (s *ChatService) BroadcastTyping(ctx context.Context, convoID, senderID uuid.UUID, isTyping bool) error {
	isPart, err := s.repo.IsParticipant(ctx, convoID, senderID)
	if err != nil {
		return err
	}
	if !isPart {
		return ErrUnauthorizedChat
	}
	participants, _ := s.repo.GetParticipantIDs(ctx, convoID)
	s.hub.BroadcastToUsers(participants, map[string]interface{}{
		"event":           "user_typing",
		"conversation_id": convoID,
		"user_id":         senderID,
		"is_typing":       isTyping,
	})
	return nil
}
