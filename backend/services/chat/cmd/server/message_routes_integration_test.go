package main

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"

	"github.com/google/uuid"

	"instagram_clone/core/token"
	"instagram_clone/services/chat/internal/handler"
	"instagram_clone/services/chat/internal/repository"
	"instagram_clone/services/chat/internal/service"
	appws "instagram_clone/services/chat/internal/websocket"
)

// CHAT_TEST_POSTGRES_DSN must point to a disposable database initialized with the project schema.
func TestMessageRoutesPostgres(t *testing.T) {
	dsn := os.Getenv("CHAT_TEST_POSTGRES_DSN")
	if dsn == "" {
		t.Skip("CHAT_TEST_POSTGRES_DSN is required for PostgreSQL integration")
	}
	db, err := sql.Open("pgx", dsn)
	if err != nil {
		t.Fatal(err)
	}
	defer db.Close()
	exec := func(query string, args ...any) {
		t.Helper()
		if _, err := db.Exec(query, args...); err != nil {
			t.Fatal(err)
		}
	}
	user, conversation, message := uuid.New(), uuid.New(), uuid.New()
	email := user.String() + "@example.test"
	exec("INSERT INTO users (id, email, password_hash) VALUES ($1, $2, 'fixture')", user, email)
	defer func() {
		if _, err := db.Exec("DELETE FROM users WHERE id = $1", user); err != nil {
			t.Error(err)
		}
	}()
	exec("INSERT INTO profiles (id, email) VALUES ($1, $2)", user, email)
	exec("INSERT INTO conversations (id, name) VALUES ($1, 'fixture')", conversation)
	defer func() {
		if _, err := db.Exec("DELETE FROM conversations WHERE id = $1", conversation); err != nil {
			t.Error(err)
		}
	}()
	exec("INSERT INTO participants (conversation_id, user_id) VALUES ($1, $2)", conversation, user)
	exec("INSERT INTO messages (id, conversation_id, from_id, message) VALUES ($1, $2, $3, 'fixture')", message, conversation, user)

	tm := token.NewTokenManager("chat-test-access", "chat-test-refresh", 5, 1)
	access, _, err := tm.GenerateTokenPair(user, email, "user")
	if err != nil {
		t.Fatal(err)
	}
	hub := appws.NewHub()
	go hub.Run()
	observer := &appws.Client{UserID: user, Send: make(chan []byte, 8)}
	hub.RegisterClient(observer)
	defer hub.UnregisterClient(observer)
	svc := service.NewChatService(repository.NewChatRepository(db), hub)
	router := newRouter(handler.NewChatHandler(svc, tm, nil), tm, nil, db)
	t.Run("block applies to existing HTTP and WebSocket credentials", func(t *testing.T) {
		exec("UPDATE users SET is_blocked=true WHERE id=$1", user)
		defer exec("UPDATE users SET is_blocked=false WHERE id=$1", user)
		for _, path := range []string{"/api/v1/chats/conversations", "/ws/chat?token=" + access} {
			req := httptest.NewRequest(http.MethodGet, path, nil)
			req.Header.Set("Authorization", "Bearer "+access)
			if req.URL.Path == "/ws/chat" {
				req.Header.Set("Authorization", "Bearer invalid")
			}
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			var body struct{ Code int }
			if rec.Code != 403 || json.Unmarshal(rec.Body.Bytes(), &body) != nil || body.Code != 30005 {
				t.Fatalf("%s: expected blocked account, got HTTP %d", req.URL.Path, rec.Code)
			}
		}
	})
	request := func(method, path, body, wantField string) {
		t.Helper()
		req := httptest.NewRequest(method, "/api/v1/chats/messages/"+message.String()+path, strings.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+access)
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), wantField) {
			t.Fatalf("%s %s returned %d: %s", method, path, rec.Code, rec.Body.String())
		}
	}

	request("POST", "/read", "", `"read":true`)
	assertReceipt := func(t *testing.T, wantMessage uuid.UUID) {
		t.Helper()
		select {
		case raw := <-observer.Send:
			var receipt struct {
				Event          string
				ConversationID uuid.UUID `json:"conversation_id"`
				UserID         uuid.UUID `json:"user_id"`
				MessageID      uuid.UUID `json:"message_id"`
			}
			if err := json.Unmarshal(raw, &receipt); err != nil || receipt.Event != "read_receipt" ||
				receipt.ConversationID != conversation || receipt.UserID != user || receipt.MessageID != wantMessage {
				t.Fatalf("unexpected receipt: %s (%v)", raw, err)
			}
		default:
			t.Fatal("missing read receipt")
		}
	}
	assertReceipt(t, message)
	var readID uuid.UUID
	if err := db.QueryRow("SELECT last_read_message_id FROM participants WHERE conversation_id = $1 AND user_id = $2", conversation, user).Scan(&readID); err != nil || readID != message {
		t.Fatalf("last_read_message_id = %v, want %v (error: %v)", readID, message, err)
	}
	{
		other, foreignMessage, nextMessage := uuid.New(), uuid.New(), uuid.New()
		exec("INSERT INTO conversations (id, name) VALUES ($1, 'read fixture')", other)
		defer exec("DELETE FROM conversations WHERE id = $1", other)
		exec("INSERT INTO messages (id, conversation_id, from_id, message) VALUES ($1, $2, $3, 'fixture'), ($4, $5, $3, 'next')", foreignMessage, other, user, nextMessage, conversation)
		conversationPath := "/conversations/" + conversation.String() + "/read"
		body := func(id uuid.UUID) string { return `{"message_id":"` + id.String() + `"}` }
		for _, tc := range []struct {
			path, body string
			status     int
		}{
			{conversationPath, body(nextMessage), http.StatusOK},
			{conversationPath, body(foreignMessage), http.StatusForbidden},
			{"/messages/" + foreignMessage.String() + "/read", "", http.StatusForbidden},
			{"/conversations/" + uuid.Nil.String() + "/read", body(message), http.StatusForbidden},
		} {
			req := httptest.NewRequest(http.MethodPost, "/api/v1/chats"+tc.path, strings.NewReader(tc.body))
			req.Header.Set("Authorization", "Bearer "+access)
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			if rec.Code != tc.status {
				t.Fatalf("read returned %d, want %d: %s", rec.Code, tc.status, rec.Body.String())
			}
			if err := db.QueryRow("SELECT last_read_message_id FROM participants WHERE conversation_id = $1 AND user_id = $2", conversation, user).Scan(&readID); err != nil || readID != nextMessage {
				t.Fatalf("last_read_message_id = %v, want %v (error: %v)", readID, nextMessage, err)
			}
			if tc.status == http.StatusOK {
				assertReceipt(t, nextMessage)
			} else if len(observer.Send) != 0 {
				t.Fatal("rejected read emitted a receipt")
			}
		}
	}
	request("POST", "/reactions", `{"emoji":"👍"}`, `"reacted":true`)
	var emoji string
	if err := db.QueryRow("SELECT emoji FROM message_reactions WHERE message_id = $1 AND user_id = $2", message, user).Scan(&emoji); err != nil || emoji != "👍" {
		t.Fatalf("reaction = %q (error: %v)", emoji, err)
	}
	request("DELETE", "/reactions", "", `"removed":true`)
	var count int
	if err := db.QueryRow("SELECT count(*) FROM message_reactions WHERE message_id = $1 AND user_id = $2", message, user).Scan(&count); err != nil || count != 0 {
		t.Fatalf("reaction count after deletion = %d (error: %v)", count, err)
	}

	recipient, post := uuid.New(), uuid.New()
	recipientEmail := recipient.String() + "@example.test"
	exec("INSERT INTO users (id, email, password_hash) VALUES ($1, $2, 'fixture')", recipient, recipientEmail)
	defer func() {
		if _, err := db.Exec("DELETE FROM users WHERE id = $1", recipient); err != nil {
			t.Error(err)
		}
	}()
	exec("INSERT INTO profiles (id, email) VALUES ($1, $2)", recipient, recipientEmail)
	// Sender and recipient already share a group with a third participant.
	third, group := uuid.New(), uuid.New()
	thirdEmail := third.String() + "@example.test"
	exec("INSERT INTO users (id, email, password_hash) VALUES ($1, $2, 'fixture')", third, thirdEmail)
	defer exec("DELETE FROM users WHERE id = $1", third)
	exec("INSERT INTO profiles (id, email) VALUES ($1, $2)", third, thirdEmail)
	exec("INSERT INTO conversations (id, type, name) VALUES ($1, 'group', 'shared group')", group)
	defer exec("DELETE FROM conversations WHERE id = $1", group)
	exec("INSERT INTO participants (conversation_id, user_id) VALUES ($1,$2), ($1,$3), ($1,$4)", group, user, recipient, third)
	exec("INSERT INTO posts (id, user_id) VALUES ($1, $2)", post, user)
	shareBody := strings.NewReader(`{"recipient_id":"` + recipient.String() + `"}`)
	req := httptest.NewRequest("POST", "/api/v1/chats/share-post?post_id="+post.String(), shareBody)
	req.Header.Set("Authorization", "Bearer "+access)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	var share struct {
		Data struct {
			ConversationID uuid.UUID `json:"conversation_id"`
			Message        struct {
				ID uuid.UUID `json:"id"`
			} `json:"message"`
		} `json:"data"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &share); err != nil {
		t.Fatal(err)
	}
	if share.Data.ConversationID != uuid.Nil {
		defer func() {
			if _, err := db.Exec("DELETE FROM conversations WHERE id = $1", share.Data.ConversationID); err != nil {
				t.Error(err)
			}
		}()
	}
	if rec.Code != http.StatusOK || share.Data.ConversationID == uuid.Nil || share.Data.Message.ID == uuid.Nil {
		t.Fatalf("share returned %d: %s", rec.Code, rec.Body.String())
	}
	var directPair bool
	if err := db.QueryRow(`
		SELECT c.type = 'one-on-one' AND count(*) = 2 AND bool_and(p.user_id IN ($2, $3))
		FROM conversations c JOIN participants p ON p.conversation_id = c.id
		WHERE c.id = $1 GROUP BY c.type
	`, share.Data.ConversationID, user, recipient).Scan(&directPair); err != nil || !directPair {
		t.Fatalf("expected a direct chat with only sender and recipient (error: %v)", err)
	}
	if err := db.QueryRow("SELECT count(*) FROM messages WHERE conversation_id = $1", group).Scan(&count); err != nil || count != 0 {
		t.Fatalf("shared group has %d messages, want 0 (error: %v)", count, err)
	}
	var sharedPostID uuid.UUID
	if err := db.QueryRow("SELECT shared_post_id FROM messages WHERE id = $1 AND conversation_id = $2", share.Data.Message.ID, share.Data.ConversationID).Scan(&sharedPostID); err != nil || sharedPostID != post {
		t.Fatalf("shared_post_id = %v, want %v (error: %v)", sharedPostID, post, err)
	}

	t.Run("M19 local message permissions", func(t *testing.T) {
		admin := uuid.New()
		adminEmail := admin.String() + "@example.test"
		if _, err := db.Exec("INSERT INTO users (id,email,password_hash,role) VALUES ($1,$2,'fixture','admin')", admin, adminEmail); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() {
			if _, err := db.Exec("DELETE FROM users WHERE id=$1", admin); err != nil {
				t.Error(err)
			}
		})
		if _, err := db.Exec("INSERT INTO profiles (id,email,role) VALUES ($1,$2,'admin')", admin, adminEmail); err != nil {
			t.Fatal(err)
		}
		if _, err := db.Exec("INSERT INTO participants (conversation_id,user_id) VALUES ($1,$2)", conversation, recipient); err != nil {
			t.Fatal(err)
		}
		for _, actor := range []struct {
			name, role string
			id         uuid.UUID
			read, edit int
		}{
			{"guest", "", uuid.Nil, 401, 401},
			{"member", "user", recipient, 200, 403},
			{"outsider", "user", third, 403, 403},
			{"admin outside chat", "admin", admin, 403, 403},
			{"message author", "user", user, 200, 200},
		} {
			t.Run(actor.name, func(t *testing.T) {
				var bearer string
				if actor.id != uuid.Nil {
					token, _, err := tm.GenerateTokenPair(actor.id, actor.id.String()+"@example.test", actor.role)
					if err != nil {
						t.Fatal(err)
					}
					bearer = "Bearer " + token
				}
				for _, call := range []struct {
					method, path string
					status       int
				}{
					{"GET", "/api/v1/chats/conversations/" + conversation.String() + "/messages", actor.read},
					{"PUT", "/api/v1/chats/messages/" + message.String(), actor.edit},
				} {
					req := httptest.NewRequest(call.method, call.path, strings.NewReader(`{"content":"changed"}`))
					req.Header.Set("Content-Type", "application/json")
					req.Header.Set("Authorization", bearer)
					rec := httptest.NewRecorder()
					router.ServeHTTP(rec, req)
					if rec.Code != call.status {
						t.Fatalf("%s: status %d, want %d: %s", call.method, rec.Code, call.status, rec.Body.String())
					}
					if call.method == "GET" && call.status == 200 && !strings.Contains(rec.Body.String(), message.String()) {
						t.Fatal("permitted list missing fixture message")
					}
				}
				want := "fixture"
				if actor.edit == http.StatusOK {
					want = "changed"
				}
				var stored string
				if err := db.QueryRow("SELECT message FROM messages WHERE id=$1", message).Scan(&stored); err != nil || stored != want {
					t.Fatalf("stored message=%q, want %q (error: %v)", stored, want, err)
				}
			})
		}
	})
}
