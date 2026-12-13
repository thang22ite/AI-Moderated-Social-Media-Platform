package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/gorilla/websocket"

	"instagram_clone/core/token"
	"instagram_clone/services/chat/internal/handler"
	"instagram_clone/services/chat/internal/service"
	appws "instagram_clone/services/chat/internal/websocket"
)

func TestChatSocketConfirmsEachConnection(t *testing.T) {
	tm := token.NewTokenManager("chat-test-access", "chat-test-refresh", 5, 1)
	access, _, err := tm.GenerateTokenPair(uuid.New(), "socket@example.test", "user")
	if err != nil {
		t.Fatal(err)
	}
	hub := appws.NewHub()
	go hub.Run()
	chat := handler.NewChatHandler(service.NewChatService(nil, hub), tm, nil)
	server := httptest.NewServer(newRouter(chat, tm, nil, nil))
	defer server.Close()
	endpoint := "ws" + strings.TrimPrefix(server.URL, "http") + "/ws/chat?token=" + access + "&token=ignored"
	for i := 0; i < 5; i++ {
		conn, _, err := websocket.DefaultDialer.Dial(endpoint, nil)
		if err != nil {
			t.Fatal("WebSocket handshake failed")
		}
		conn.SetReadDeadline(time.Now().Add(3 * time.Second))
		var first struct{ Status string }
		err = conn.ReadJSON(&first)
		conn.Close()
		if err != nil || first.Status != "connected" {
			t.Fatalf("connection %d missing initial confirmation", i+1)
		}
	}
}

func TestMessageRoutes(t *testing.T) {
	tm := token.NewTokenManager("chat-test-access", "chat-test-refresh", 5, 1)
	id := uuid.New()
	access, _, err := tm.GenerateTokenPair(id, "user@example.test", "user")
	if err != nil {
		t.Fatal(err)
	}
	// These cases must terminate in middleware or validation before calling the service.
	router := newRouter(handler.NewChatHandler(nil, tm, nil), tm, nil, nil)

	for _, tc := range []struct {
		name, method, suffix, wantMessage string
		auth                              bool
		wantStatus                        int
	}{
		{"read requires JWT", "POST", id.String() + "/read", "", false, http.StatusUnauthorized},
		{"add reaction requires JWT", "POST", id.String() + "/reactions", "", false, http.StatusUnauthorized},
		{"remove reaction requires JWT", "DELETE", id.String() + "/reactions", "", false, http.StatusUnauthorized},
		{"read validates ID", "POST", "bad-id/read", "Message ID không hợp lệ", true, http.StatusBadRequest},
		{"add reaction validates ID", "POST", "bad-id/reactions", "Message ID không hợp lệ", true, http.StatusBadRequest},
		{"remove reaction validates ID", "DELETE", "bad-id/reactions", "Message ID không hợp lệ", true, http.StatusBadRequest},
		{"valid reaction ID reaches body validation", "POST", id.String() + "/reactions", "EOF", true, http.StatusBadRequest},
	} {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(tc.method, "/api/v1/chats/messages/"+tc.suffix, nil)
			if tc.auth {
				req.Header.Set("Authorization", "Bearer "+access)
			}
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			if rec.Code != tc.wantStatus || !strings.Contains(rec.Body.String(), tc.wantMessage) {
				t.Errorf("status = %d, body = %s; want %d containing %q", rec.Code, rec.Body.String(), tc.wantStatus, tc.wantMessage)
			}
		})
	}
}

func TestConversationReadRequiresMessageID(t *testing.T) {
	tm := token.NewTokenManager("chat-test-access", "chat-test-refresh", 5, 1)
	access, _, err := tm.GenerateTokenPair(uuid.New(), "user@example.test", "user")
	if err != nil {
		t.Fatal(err)
	}
	router := newRouter(handler.NewChatHandler(nil, tm, nil), tm, nil, nil)
	for _, body := range []string{`{}`, `{"message_id":"invalid"}`} {
		req := httptest.NewRequest(http.MethodPost, "/api/v1/chats/conversations/"+uuid.NewString()+"/read", strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+access)
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Errorf("body %s: got %d, want 400", body, rec.Code)
		}
	}
}
