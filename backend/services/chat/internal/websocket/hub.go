package websocket

import (
	"encoding/json"
	"log"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/gorilla/websocket"
)

type Client struct {
	UserID       uuid.UUID
	Conn         *websocket.Conn
	Send         chan []byte
	Hub          *Hub
	OnTyping     func(senderID uuid.UUID, convoID uuid.UUID, isTyping bool)
	OnCallSignal func(senderID uuid.UUID, convoID uuid.UUID, event string, payload map[string]interface{})
}

type Hub struct {
	clients    map[uuid.UUID]*Client
	register   chan *Client
	unregister chan *Client
	mu         sync.RWMutex
}

func NewHub() *Hub {
	return &Hub{
		clients:    make(map[uuid.UUID]*Client),
		register:   make(chan *Client),
		unregister: make(chan *Client),
	}
}

func (h *Hub) Run() {
	for {
		select {
		case client := <-h.register:
			h.mu.Lock()
			if old, exists := h.clients[client.UserID]; exists && old != client {
				close(old.Send)
				_ = old.Conn.Close()
			}
			h.clients[client.UserID] = client
			h.mu.Unlock()
			log.Printf("WS Client registered: %s", client.UserID)

		case client := <-h.unregister:
			h.mu.Lock()
			if existing, ok := h.clients[client.UserID]; ok && existing == client {
				delete(h.clients, client.UserID)
				close(client.Send)
			}
			h.mu.Unlock()
			log.Printf("WS Client unregistered: %s", client.UserID)
		}
	}
}

// SendToUser sends a message directly to a specific user if online.
func (h *Hub) SendToUser(targetUserID uuid.UUID, msg interface{}) {
	data, err := json.Marshal(msg)
	if err != nil {
		return
	}

	h.mu.RLock()
	defer h.mu.RUnlock()

	if client, exists := h.clients[targetUserID]; exists {
		select {
		case client.Send <- data:
		default:
			log.Printf("Buffer full for user %s, skipping message", targetUserID)
		}
	}
}

// BroadcastToUsers sends a message to a list of users (e.g., group chat participants).
func (h *Hub) BroadcastToUsers(userIDs []uuid.UUID, msg interface{}) {
	for _, uid := range userIDs {
		h.SendToUser(uid, msg)
	}
}

func (h *Hub) RegisterClient(c *Client) {
	h.register <- c
}

func (h *Hub) UnregisterClient(c *Client) {
	h.unregister <- c
}

const (
	writeWait      = 10 * time.Second
	pongWait       = 60 * time.Second
	pingPeriod     = (pongWait * 9) / 10
	maxMessageSize = 512 * 1024
)

// ReadPump pumps messages from websocket connection to hub.
func (c *Client) ReadPump() {
	defer func() {
		c.Hub.UnregisterClient(c)
		c.Conn.Close()
	}()
	c.Conn.SetReadLimit(maxMessageSize)
	_ = c.Conn.SetReadDeadline(time.Now().Add(pongWait))
	c.Conn.SetPongHandler(func(string) error {
		_ = c.Conn.SetReadDeadline(time.Now().Add(pongWait))
		return nil
	})
	for {
		_, rawMsg, err := c.Conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseAbnormalClosure) {
				log.Printf("WS read error: %v", err)
			}
			break
		}

		var inbound struct {
			Event          string                 `json:"event"`
			Type           string                 `json:"type"`
			SignalEvent    string                 `json:"signal_event"`
			ConversationID uuid.UUID              `json:"conversation_id"`
			IsTyping       bool                   `json:"is_typing"`
			Payload        map[string]interface{} `json:"payload"`
		}
		if err := json.Unmarshal(rawMsg, &inbound); err == nil {
			evt := inbound.Event
			if evt == "" {
				evt = inbound.Type
			}
			if (evt == "typing" || evt == "user_typing") && inbound.ConversationID != uuid.Nil {
				if c.OnTyping != nil {
					c.OnTyping(c.UserID, inbound.ConversationID, inbound.IsTyping)
				}
			} else if evt == "call_signal" && inbound.ConversationID != uuid.Nil {
				if c.OnCallSignal != nil {
					c.OnCallSignal(c.UserID, inbound.ConversationID, inbound.SignalEvent, inbound.Payload)
				}
			}
		}
	}
}

// WritePump pumps messages from hub to websocket connection.
func (c *Client) WritePump() {
	ticker := time.NewTicker(pingPeriod)
	defer func() {
		ticker.Stop()
		c.Conn.Close()
	}()
	for {
		select {
		case message, ok := <-c.Send:
			_ = c.Conn.SetWriteDeadline(time.Now().Add(writeWait))
			if !ok {
				_ = c.Conn.WriteMessage(websocket.CloseMessage, []byte{})
				return
			}
			w, err := c.Conn.NextWriter(websocket.TextMessage)
			if err != nil {
				return
			}
			w.Write(message)
			if err := w.Close(); err != nil {
				return
			}
		case <-ticker.C:
			_ = c.Conn.SetWriteDeadline(time.Now().Add(writeWait))
			if err := c.Conn.WriteMessage(websocket.PingMessage, nil); err != nil {
				return
			}
		}
	}
}
