package middleware

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/token"
)

func TestAuthRequestOutcomes(t *testing.T) {
	manager := token.NewTokenManager("fixture-access", "fixture-refresh", 5, 1)
	expiredManager := token.NewTokenManager("fixture-access", "fixture-refresh", -1, 1)
	actor := uuid.New()
	bearer := func(m *token.TokenManager) string {
		t.Helper()
		access, _, err := m.GenerateTokenPair(actor, "fixture@example.test", "user")
		if err != nil {
			t.Fatal(err)
		}
		return "Bearer " + access
	}
	for _, tc := range []struct {
		name, header string
		code         int
	}{
		{"missing", "", 30003},
		{"scheme", "Basic fixture", 30001},
		{"invalid", "Bearer invalid", 30001},
		{"expired", bearer(expiredManager), 30002},
		{"valid", bearer(manager), 0},
	} {
		for _, mode := range []string{"required", "optional"} {
			t.Run(mode+"/"+tc.name, func(t *testing.T) {
				auth := AuthMiddleware(manager)
				if mode == "optional" {
					auth = OptionalAuthMiddleware(manager)
				}
				called := false
				r := gin.New()
				r.GET("/", auth, func(c *gin.Context) {
					called = true
					id, ok := GetCurrentUserID(c)
					if ok != (tc.code == 0) || (ok && id != actor) {
						t.Error("unexpected authentication context")
					}
					c.Status(http.StatusNoContent)
				})
				req := httptest.NewRequest(http.MethodGet, "/", nil)
				req.Header.Set("Authorization", tc.header)
				rec := httptest.NewRecorder()
				r.ServeHTTP(rec, req)
				if mode == "required" && tc.code != 0 {
					var body struct {
						Code    int
						Message string
						Data    json.RawMessage
					}
					if called || rec.Code != 401 || json.Unmarshal(rec.Body.Bytes(), &body) != nil || body.Code != tc.code || body.Message == "" || body.Data != nil {
						t.Fatalf("unexpected rejection: downstream=%v status=%d body=%s", called, rec.Code, rec.Body)
					}
					t.Logf("HTTP %d %s", rec.Code, rec.Body)
				} else if !called || rec.Code != 204 {
					t.Fatalf("downstream=%v status=%d", called, rec.Code)
				}
			})
		}
	}
}

func TestAdminRouteRoles(t *testing.T) {
	manager := token.NewTokenManager("fixture-access", "fixture-refresh", 5, 1)
	userID := uuid.New()
	router := gin.New()
	router.GET("/admin", AuthMiddleware(manager), RequireAdmin(), func(c *gin.Context) {
		id, ok := GetCurrentUserID(c)
		if !ok || id != userID {
			t.Error("authenticated actor differs from the fixture")
		}
		c.Status(http.StatusNoContent)
	})
	for _, tc := range []struct {
		role   string
		status int
	}{
		{"guest", http.StatusUnauthorized},
		{"user", http.StatusForbidden},
		{"moderator", http.StatusNoContent},
		{"admin", http.StatusNoContent},
	} {
		t.Run(tc.role, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodGet, "/admin", nil)
			if tc.role != "guest" {
				access, _, err := manager.GenerateTokenPair(userID, "fixture@example.test", tc.role)
				if err != nil {
					t.Fatal(err)
				}
				req.Header.Set("Authorization", "Bearer "+access)
			}
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			if rec.Code != tc.status {
				t.Fatalf("HTTP status %d, want %d", rec.Code, tc.status)
			}
			if tc.status == http.StatusForbidden {
				var body struct {
					Code    int
					Message string
					Data    json.RawMessage
				}
				if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil || body.Code != 30006 || body.Message == "" || body.Data != nil {
					t.Fatalf("unexpected role rejection: %s", rec.Body)
				}
				t.Logf("HTTP %d %s", rec.Code, rec.Body)
			}
		})
	}
}
