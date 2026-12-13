package repository

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
)

var (
	ErrMessageNotFoundOrUnauthorized = errors.New("tin nhắn không tồn tại hoặc bạn không có quyền xóa")
	ErrUserUnavailable               = errors.New("người dùng không tồn tại hoặc đã bị khóa")
)

type ConversationParticipant struct {
	ID        uuid.UUID `json:"id"`
	Username  string    `json:"username"`
	FullName  string    `json:"full_name"`
	AvatarURL string    `json:"avatar_url"`
}

type Conversation struct {
	ID                  uuid.UUID                `json:"id"`
	Type                string                   `json:"type"`
	Name                string                   `json:"name"`
	AvatarURL           string                   `json:"avatar_url"`
	LeaderID            *uuid.UUID               `json:"leader_id,omitempty"`
	LastMessage         string                   `json:"last_message"`
	UnreadMessagesCount int                      `json:"unread_messages_count"`
	Participant         *ConversationParticipant `json:"participant,omitempty"`
	CreatedAt           time.Time                `json:"created_at"`
	UpdatedAt           time.Time                `json:"updated_at"`
}

type MessageReaction struct {
	UserID uuid.UUID `json:"user_id"`
	Emoji  string    `json:"emoji"`
}

type Message struct {
	ID             uuid.UUID         `json:"id"`
	ConversationID uuid.UUID         `json:"conversation_id"`
	FromID         uuid.UUID         `json:"from_id"`
	FromUsername   string            `json:"from_username"`
	Type           string            `json:"type"`
	Message        string            `json:"message"`
	AttachmentURL  string            `json:"attachment_url,omitempty"`
	SharedPostID   *uuid.UUID        `json:"shared_post_id,omitempty"`
	ReplyMessageID *uuid.UUID        `json:"reply_message_id,omitempty"`
	Reactions      []MessageReaction `json:"reactions"`
	CreatedAt      time.Time         `json:"created_at"`
}

type Participant struct {
	ID             uuid.UUID `json:"id"`
	ConversationID uuid.UUID `json:"conversation_id"`
	UserID         uuid.UUID `json:"user_id"`
	Username       string    `json:"username"`
	FullName       string    `json:"full_name"`
	AvatarURL      string    `json:"avatar_url"`
	Nickname       string    `json:"nickname"`
	CreatedAt      time.Time `json:"created_at"`
}

type ChatRepository struct {
	db *sql.DB
}

func NewChatRepository(db *sql.DB) *ChatRepository {
	return &ChatRepository{db: db}
}

func (r *ChatRepository) CreateConversation(ctx context.Context, convoType, name, avatarURL string, leaderID uuid.UUID, participantIDs []uuid.UUID) (*Conversation, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	for _, pID := range participantIDs {
		var active bool
		if err := tx.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM profiles WHERE id = $1 AND is_blocked = FALSE)`, pID).Scan(&active); err != nil {
			return nil, err
		}
		if !active {
			return nil, ErrUserUnavailable
		}
	}

	convoID := uuid.New()
	now := time.Now()

	if convoType == "direct" {
		convoType = "one-on-one"
	}

	// Check if a direct 1-1 conversation already exists between these 2 users
	if convoType == "one-on-one" && len(participantIDs) >= 2 {
		var existing Conversation
		var leaderIDVal *uuid.UUID
		var avatarVal, nameVal sql.NullString
		err := tx.QueryRowContext(ctx, `
			SELECT c.id, c.type, c.name, c.avatar_url, c.leader_id, c.created_at, c.updated_at
			FROM conversations c
			JOIN participants p1 ON p1.conversation_id = c.id AND p1.user_id = $1
			JOIN participants p2 ON p2.conversation_id = c.id AND p2.user_id = $2
			WHERE c.type = 'one-on-one'
			LIMIT 1
		`, participantIDs[0], participantIDs[1]).Scan(
			&existing.ID, &existing.Type, &nameVal, &avatarVal, &leaderIDVal, &existing.CreatedAt, &existing.UpdatedAt,
		)
		if err == nil {
			existing.Name = nameVal.String
			existing.AvatarURL = avatarVal.String
			existing.LeaderID = leaderIDVal
			return &existing, nil
		}
	}

	c := &Conversation{
		ID:        convoID,
		Type:      convoType,
		Name:      name,
		AvatarURL: avatarURL,
		LeaderID:  &leaderID,
		CreatedAt: now,
		UpdatedAt: now,
	}

	_, err = tx.ExecContext(ctx, `
		INSERT INTO conversations (id, type, name, avatar_url, leader_id, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7)
	`, c.ID, c.Type, c.Name, c.AvatarURL, c.LeaderID, c.CreatedAt, c.UpdatedAt)
	if err != nil {
		return nil, err
	}

	for _, pID := range participantIDs {
		_, err = tx.ExecContext(ctx, `
			INSERT INTO participants (id, conversation_id, user_id, created_at)
			VALUES ($1, $2, $3, NOW())
		`, uuid.New(), convoID, pID)
		if err != nil {
			return nil, err
		}
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}

	return c, nil
}

func (r *ChatRepository) ListConversations(ctx context.Context, userID uuid.UUID, limit, offset int) ([]*Conversation, error) {
	if limit <= 0 || limit > 100 {
		limit = 50
	}
	if offset < 0 {
		offset = 0
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT c.id, c.type,
		       CASE 
		           WHEN c.type::text = 'one-on-one' THEN COALESCE(NULLIF(other_pr.username, ''), NULLIF(c.name, ''), 'User')
		           ELSE COALESCE(NULLIF(c.name, ''), 'Nhóm chat')
		       END as name,
		       CASE 
		           WHEN c.type::text = 'one-on-one' THEN COALESCE(other_pr.avatar_url, c.avatar_url, '')
		           ELSE COALESCE(c.avatar_url, '')
		       END as avatar_url,
		       c.leader_id, c.created_at, c.updated_at,
		       COALESCE((
		           SELECT m.message
		           FROM messages m
		           WHERE m.conversation_id = c.id AND COALESCE(m.is_deleted, 0) = 0
		           ORDER BY m.created_at DESC
		           LIMIT 1
		       ), '') as last_message,
		       COALESCE((
		           SELECT COUNT(*)
		           FROM messages m
		           WHERE m.conversation_id = c.id
		             AND m.from_id <> $1
		             AND COALESCE(m.is_deleted, 0) = 0
		             AND m.created_at > COALESCE(
		                 (SELECT m2.created_at FROM messages m2 WHERE m2.id = p.last_read_message_id),
		                 '1970-01-01'::timestamptz
		             )
		       ), 0) as unread_messages_count,
		       other_pr.id, COALESCE(other_pr.username, ''), COALESCE(other_pr.full_name, ''), COALESCE(other_pr.avatar_url, '')
		FROM conversations c
		JOIN participants p ON c.id = p.conversation_id
		LEFT JOIN participants other_p ON other_p.conversation_id = c.id AND other_p.user_id <> $1 AND c.type::text = 'one-on-one'
		LEFT JOIN profiles other_pr ON other_pr.id = other_p.user_id
		WHERE p.user_id = $1
		  AND (c.type::text <> 'one-on-one' OR COALESCE(other_pr.is_blocked, FALSE) = FALSE)
		ORDER BY c.updated_at DESC
		LIMIT $2 OFFSET $3
	`, userID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var convos []*Conversation
	for rows.Next() {
		var c Conversation
		var avatar sql.NullString
		var otherID uuid.NullUUID
		var otherUsername, otherFullName, otherAvatar string
		if err := rows.Scan(
			&c.ID, &c.Type, &c.Name, &avatar, &c.LeaderID, &c.CreatedAt, &c.UpdatedAt,
			&c.LastMessage, &c.UnreadMessagesCount,
			&otherID, &otherUsername, &otherFullName, &otherAvatar,
		); err != nil {
			return nil, err
		}
		c.AvatarURL = avatar.String
		if c.Type == "group" {
			c.Participant = &ConversationParticipant{
				ID:        c.ID,
				Username:  c.Name,
				FullName:  c.Name,
				AvatarURL: c.AvatarURL,
			}
		} else if otherID.Valid {
			c.Participant = &ConversationParticipant{
				ID:        otherID.UUID,
				Username:  otherUsername,
				FullName:  otherFullName,
				AvatarURL: otherAvatar,
			}
		}
		convos = append(convos, &c)
	}
	return convos, nil
}

func (r *ChatRepository) GetParticipantIDs(ctx context.Context, convoID uuid.UUID) ([]uuid.UUID, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT user_id FROM participants WHERE conversation_id = $1
	`, convoID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var ids []uuid.UUID
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		ids = append(ids, id)
	}
	return ids, nil
}

func (r *ChatRepository) GetUsernameByID(ctx context.Context, userID uuid.UUID) (string, error) {
	var username sql.NullString
	err := r.db.QueryRowContext(ctx, `SELECT username FROM profiles WHERE id = $1`, userID).Scan(&username)
	if err != nil {
		return "", err
	}
	return username.String, nil
}

func (r *ChatRepository) CreateMessage(ctx context.Context, convoID, fromID uuid.UUID, fromUsername, msgType, content, attachmentURL string, sharedPostID, replyID *uuid.UUID) (*Message, error) {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	if replyID != nil {
		var replyValid bool
		if err := tx.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM messages WHERE id = $1 AND conversation_id = $2 AND is_deleted = 0)`, *replyID, convoID).Scan(&replyValid); err != nil {
			return nil, err
		}
		if !replyValid {
			return nil, sql.ErrNoRows
		}
	}

	msgID := uuid.New()
	now := time.Now()

	m := &Message{
		ID:             msgID,
		ConversationID: convoID,
		FromID:         fromID,
		FromUsername:   fromUsername,
		Type:           msgType,
		Message:        content,
		AttachmentURL:  attachmentURL,
		SharedPostID:   sharedPostID,
		ReplyMessageID: replyID,
		Reactions:      []MessageReaction{},
		CreatedAt:      now,
	}

	_, err = tx.ExecContext(ctx, `
		INSERT INTO messages (id, conversation_id, from_id, from_username, type, message, reply_message_attachment_url, shared_post_id, reply_message_id, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, NULLIF($7, ''), $8, $9, $10, $10)
	`, m.ID, m.ConversationID, m.FromID, m.FromUsername, m.Type, m.Message, m.AttachmentURL, m.SharedPostID, m.ReplyMessageID, m.CreatedAt)
	if err != nil {
		return nil, err
	}

	if _, err := tx.ExecContext(ctx, `UPDATE conversations SET updated_at = NOW() WHERE id = $1`, convoID); err != nil {
		return nil, err
	}

	if err := tx.Commit(); err != nil {
		return nil, err
	}
	return m, nil
}

func (r *ChatRepository) attachReactions(ctx context.Context, msgs []*Message) error {
	if len(msgs) == 0 {
		return nil
	}
	msgMap := make(map[uuid.UUID]*Message, len(msgs))
	ids := make([]string, len(msgs))
	for i, m := range msgs {
		if m.Reactions == nil {
			m.Reactions = []MessageReaction{}
		}
		msgMap[m.ID] = m
		ids[i] = m.ID.String()
	}

	rows, err := r.db.QueryContext(ctx, `
		SELECT message_id, user_id, emoji
		FROM message_reactions
		WHERE message_id = ANY($1::uuid[])
		ORDER BY created_at ASC
	`, "{"+strings.Join(ids, ",")+"}")
	if err != nil {
		return err
	}
	defer rows.Close()

	for rows.Next() {
		var msgID, userID uuid.UUID
		var emoji string
		if err := rows.Scan(&msgID, &userID, &emoji); err != nil {
			return err
		}
		if m, ok := msgMap[msgID]; ok {
			m.Reactions = append(m.Reactions, MessageReaction{UserID: userID, Emoji: emoji})
		}
	}
	return rows.Err()
}

func (r *ChatRepository) ListMessages(ctx context.Context, convoID uuid.UUID, limit, offset int) ([]*Message, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT id, conversation_id, from_id, from_username, type, message, COALESCE(reply_message_attachment_url, ''), shared_post_id, reply_message_id, created_at
		FROM messages
		WHERE conversation_id = $1 AND is_deleted = 0
		ORDER BY created_at ASC
		LIMIT $2 OFFSET $3
	`, convoID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	msgs := make([]*Message, 0)
	for rows.Next() {
		var m Message
		var uname sql.NullString
		if err := rows.Scan(&m.ID, &m.ConversationID, &m.FromID, &uname, &m.Type, &m.Message, &m.AttachmentURL, &m.SharedPostID, &m.ReplyMessageID, &m.CreatedAt); err != nil {
			return nil, err
		}
		m.FromUsername = uname.String
		m.Reactions = []MessageReaction{}
		msgs = append(msgs, &m)
	}
	if err := r.attachReactions(ctx, msgs); err != nil {
		return nil, err
	}
	return msgs, nil
}

func (r *ChatRepository) AddReaction(ctx context.Context, messageID, userID uuid.UUID, emoji string) error {
	_, err := r.db.ExecContext(ctx, `
		INSERT INTO message_reactions (id, message_id, user_id, emoji, created_at)
		VALUES ($1, $2, $3, $4, NOW())
		ON CONFLICT (message_id, user_id) DO UPDATE
		SET emoji = EXCLUDED.emoji, created_at = NOW()
	`, uuid.New(), messageID, userID, emoji)
	return err
}

func (r *ChatRepository) UpdateLastRead(ctx context.Context, convoID *uuid.UUID, userID, messageID uuid.UUID) (uuid.UUID, error) {
	var updatedConversation uuid.UUID
	err := r.db.QueryRowContext(ctx, `
		UPDATE participants AS p SET last_read_message_id = m.id
		FROM messages AS m
		WHERE m.id = $3 AND m.conversation_id = p.conversation_id
		  AND p.user_id = $2 AND ($1::uuid IS NULL OR p.conversation_id = $1)
		RETURNING p.conversation_id
	`, convoID, userID, messageID).Scan(&updatedConversation)
	return updatedConversation, err
}

func (r *ChatRepository) DeleteMessage(ctx context.Context, messageID, userID uuid.UUID) (uuid.UUID, error) {
	var convoID uuid.UUID
	err := r.db.QueryRowContext(ctx, `
		UPDATE messages SET is_deleted = 1, updated_at = NOW()
		WHERE id = $1 AND from_id = $2 AND is_deleted = 0
		RETURNING conversation_id
	`, messageID, userID).Scan(&convoID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return uuid.Nil, ErrMessageNotFoundOrUnauthorized
		}
		return uuid.Nil, err
	}
	return convoID, nil
}

func (r *ChatRepository) DeleteConversation(ctx context.Context, convoID, userID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		DELETE FROM participants WHERE conversation_id = $1 AND user_id = $2
	`, convoID, userID)
	return err
}

func (r *ChatRepository) UpdateConversation(ctx context.Context, convoID uuid.UUID, name, avatarURL string) error {
	_, err := r.db.ExecContext(ctx, `
		UPDATE conversations
		SET name = CASE WHEN $2 <> '' THEN $2 ELSE name END,
		    avatar_url = CASE WHEN $3 <> '' THEN $3 ELSE avatar_url END,
		    updated_at = NOW()
		WHERE id = $1
	`, convoID, name, avatarURL)
	return err
}

func (r *ChatRepository) GetConversationIDByMessageID(ctx context.Context, messageID uuid.UUID) (uuid.UUID, error) {
	var convoID uuid.UUID
	err := r.db.QueryRowContext(ctx, `SELECT conversation_id FROM messages WHERE id = $1`, messageID).Scan(&convoID)
	return convoID, err
}

func (r *ChatRepository) IsParticipant(ctx context.Context, convoID, userID uuid.UUID) (bool, error) {
	var exists bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM participants
			WHERE conversation_id = $1 AND user_id = $2
		)
	`, convoID, userID).Scan(&exists)
	return exists, err
}

func (r *ChatRepository) GetParticipants(ctx context.Context, convoID uuid.UUID) ([]*Participant, error) {
	rows, err := r.db.QueryContext(ctx, `
		SELECT p.id, p.conversation_id, p.user_id,
		       COALESCE(pr.username, 'user'), COALESCE(pr.full_name, ''), COALESCE(pr.avatar_url, ''),
		       COALESCE(p.nickname, ''), p.created_at
		FROM participants p
		LEFT JOIN profiles pr ON pr.id = p.user_id
		WHERE p.conversation_id = $1
		ORDER BY p.created_at ASC
	`, convoID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	list := make([]*Participant, 0)
	for rows.Next() {
		var pt Participant
		if err := rows.Scan(
			&pt.ID, &pt.ConversationID, &pt.UserID,
			&pt.Username, &pt.FullName, &pt.AvatarURL,
			&pt.Nickname, &pt.CreatedAt,
		); err != nil {
			return nil, err
		}
		list = append(list, &pt)
	}
	return list, nil
}

func (r *ChatRepository) AddParticipants(ctx context.Context, convoID uuid.UUID, userIDs []uuid.UUID) error {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	for _, uID := range userIDs {
		var active bool
		if err := tx.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM profiles WHERE id = $1 AND is_blocked = FALSE)`, uID).Scan(&active); err != nil {
			return err
		}
		if !active {
			return ErrUserUnavailable
		}
		_, err := tx.ExecContext(ctx, `
			INSERT INTO participants (id, conversation_id, user_id, created_at)
			VALUES ($1, $2, $3, NOW())
			ON CONFLICT (conversation_id, user_id) DO NOTHING
		`, uuid.New(), convoID, uID)
		if err != nil {
			return err
		}
	}
	return tx.Commit()
}

func (r *ChatRepository) RemoveParticipant(ctx context.Context, convoID, userID uuid.UUID) error {
	tx, err := r.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()

	if _, err := tx.ExecContext(ctx, `
		DELETE FROM participants WHERE conversation_id = $1 AND user_id = $2
	`, convoID, userID); err != nil {
		return err
	}

	var leaderID *uuid.UUID
	if err := tx.QueryRowContext(ctx, `SELECT leader_id FROM conversations WHERE id = $1`, convoID).Scan(&leaderID); err == nil && leaderID != nil && *leaderID == userID {
		var nextLeader uuid.UUID
		err := tx.QueryRowContext(ctx, `
			SELECT user_id FROM participants WHERE conversation_id = $1 ORDER BY created_at ASC LIMIT 1
		`, convoID).Scan(&nextLeader)
		if err == nil {
			_, _ = tx.ExecContext(ctx, `UPDATE conversations SET leader_id = $2, updated_at = NOW() WHERE id = $1`, convoID, nextLeader)
		} else if errors.Is(err, sql.ErrNoRows) {
			_, _ = tx.ExecContext(ctx, `UPDATE conversations SET leader_id = NULL, updated_at = NOW() WHERE id = $1`, convoID)
		}
	}

	return tx.Commit()
}

func (r *ChatRepository) GetConversationLeaderID(ctx context.Context, convoID uuid.UUID) (*uuid.UUID, error) {
	var leaderID *uuid.UUID
	err := r.db.QueryRowContext(ctx, `SELECT leader_id FROM conversations WHERE id = $1`, convoID).Scan(&leaderID)
	return leaderID, err
}

func (r *ChatRepository) UpdateLeader(ctx context.Context, convoID, newLeaderID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `UPDATE conversations SET leader_id = $2, updated_at = NOW() WHERE id = $1`, convoID, newLeaderID)
	return err
}

func (r *ChatRepository) GetConversationByID(ctx context.Context, convoID uuid.UUID) (*Conversation, error) {
	var c Conversation
	var avatar sql.NullString
	err := r.db.QueryRowContext(ctx, `
		SELECT id, type, name, avatar_url, leader_id, created_at, updated_at
		FROM conversations
		WHERE id = $1 LIMIT 1
	`, convoID).Scan(&c.ID, &c.Type, &c.Name, &avatar, &c.LeaderID, &c.CreatedAt, &c.UpdatedAt)
	if err != nil {
		return nil, err
	}
	c.AvatarURL = avatar.String
	return &c, nil
}

func (r *ChatRepository) EditMessage(ctx context.Context, messageID, userID uuid.UUID, newContent string) (*Message, error) {
	var m Message
	var uname sql.NullString
	err := r.db.QueryRowContext(ctx, `
		UPDATE messages
		SET message = $3, is_edited = 1, updated_at = NOW()
		WHERE id = $1 AND from_id = $2 AND is_deleted = 0
		RETURNING id, conversation_id, from_id, from_username, type, message, reply_message_id, created_at
	`, messageID, userID, newContent).Scan(&m.ID, &m.ConversationID, &m.FromID, &uname, &m.Type, &m.Message, &m.ReplyMessageID, &m.CreatedAt)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrMessageNotFoundOrUnauthorized
		}
		return nil, err
	}
	m.FromUsername = uname.String
	return &m, nil
}

func (r *ChatRepository) RemoveReaction(ctx context.Context, messageID, userID uuid.UUID) error {
	_, err := r.db.ExecContext(ctx, `
		DELETE FROM message_reactions
		WHERE message_id = $1 AND user_id = $2
	`, messageID, userID)
	return err
}

func (r *ChatRepository) SearchMessages(ctx context.Context, convoID uuid.UUID, query string, limit, offset int) ([]*Message, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	rows, err := r.db.QueryContext(ctx, `
		SELECT id, conversation_id, from_id, from_username, type, message, reply_message_id, created_at
		FROM messages
		WHERE conversation_id = $1 AND is_deleted = 0 AND message ILIKE $2
		ORDER BY created_at DESC
		LIMIT $3 OFFSET $4
	`, convoID, "%"+query+"%", limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	msgs := make([]*Message, 0)
	for rows.Next() {
		var m Message
		var uname sql.NullString
		if err := rows.Scan(&m.ID, &m.ConversationID, &m.FromID, &uname, &m.Type, &m.Message, &m.ReplyMessageID, &m.CreatedAt); err != nil {
			return nil, err
		}
		m.FromUsername = uname.String
		msgs = append(msgs, &m)
	}
	return msgs, nil
}

func (r *ChatRepository) GetChatMedia(ctx context.Context, convoID uuid.UUID, mediaType string, limit, offset int) ([]*Message, error) {
	if limit <= 0 || limit > 100 {
		limit = 50
	}
	typeFilter := "(type IN ('image', 'video', 'voice') OR type::text = 'file' OR message_type = 'file')"
	switch mediaType {
	case "media":
		typeFilter = "type IN ('image', 'video', 'voice')"
	case "file":
		typeFilter = "(type::text = 'file' OR message_type = 'file')"
	}
	query := fmt.Sprintf(`
		SELECT id, conversation_id, from_id, from_username, type, message, reply_message_id, created_at
		FROM messages
		WHERE conversation_id = $1 AND is_deleted = 0 AND %s
		ORDER BY created_at DESC
		LIMIT $2 OFFSET $3
	`, typeFilter)
	rows, err := r.db.QueryContext(ctx, query, convoID, limit, offset)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	msgs := make([]*Message, 0)
	for rows.Next() {
		var m Message
		var uname sql.NullString
		if err := rows.Scan(&m.ID, &m.ConversationID, &m.FromID, &uname, &m.Type, &m.Message, &m.ReplyMessageID, &m.CreatedAt); err != nil {
			return nil, err
		}
		m.FromUsername = uname.String
		msgs = append(msgs, &m)
	}
	return msgs, nil
}

func (r *ChatRepository) UpdateNickname(ctx context.Context, convoID, targetUserID uuid.UUID, nickname string) error {
	res, err := r.db.ExecContext(ctx, `
		UPDATE participants
		SET nickname = $3
		WHERE conversation_id = $1 AND user_id = $2
	`, convoID, targetUserID, nickname)
	if err != nil {
		return err
	}
	if affected, _ := res.RowsAffected(); affected == 0 {
		return sql.ErrNoRows
	}
	return nil
}

func (r *ChatRepository) GetMessageByID(ctx context.Context, messageID uuid.UUID) (*Message, error) {
	var m Message
	var uname sql.NullString
	err := r.db.QueryRowContext(ctx, `
		SELECT id, conversation_id, from_id, from_username, type, message, reply_message_id, created_at
		FROM messages
		WHERE id = $1 AND is_deleted = 0
	`, messageID).Scan(&m.ID, &m.ConversationID, &m.FromID, &uname, &m.Type, &m.Message, &m.ReplyMessageID, &m.CreatedAt)
	if err != nil {
		return nil, err
	}
	m.FromUsername = uname.String
	return &m, nil
}

// IsPostShareable verifies that a post exists, is not blocked, and its author is not blocked.
func (r *ChatRepository) IsPostShareable(ctx context.Context, postID uuid.UUID) (bool, error) {
	var ok bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM posts p
			LEFT JOIN profiles pr ON pr.id = p.user_id
			WHERE p.id = $1 AND p.is_blocked = FALSE AND COALESCE(pr.is_blocked, FALSE) = FALSE
		)
	`, postID).Scan(&ok)
	return ok, err
}

// IsUserActive verifies that a target user exists and is not blocked.
func (r *ChatRepository) IsUserActive(ctx context.Context, userID uuid.UUID) (bool, error) {
	var ok bool
	err := r.db.QueryRowContext(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM profiles
			WHERE id = $1 AND is_blocked = FALSE
		)
	`, userID).Scan(&ok)
	return ok, err
}
