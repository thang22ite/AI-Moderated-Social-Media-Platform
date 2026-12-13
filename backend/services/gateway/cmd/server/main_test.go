package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	"instagram_clone/core/token"
)

func TestAccountActive(t *testing.T) {
	for _, tc := range []struct{ upstream, want int }{
		{200, 204}, {401, 401}, {403, 403}, {500, 500}, {302, 500},
	} {
		identity := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.Method != "GET" || r.URL.Path != "/api/v1/users/me" || r.Header.Get("Authorization") != "Bearer fixture" {
				t.Error("unexpected Identity request")
			}
			w.WriteHeader(tc.upstream)
		}))
		router := gin.New()
		router.POST("/", func(c *gin.Context) {
			if accountActive(c, identity.URL) {
				c.Status(http.StatusNoContent)
			}
		})
		req := httptest.NewRequest("POST", "/", nil)
		req.Header.Set("Authorization", "Bearer fixture")
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		identity.Close()
		if rec.Code != tc.want {
			t.Errorf("Identity HTTP %d: got %d, want %d", tc.upstream, rec.Code, tc.want)
		}
	}
}

func TestPostRoutesProxy(t *testing.T) {
	type proxyRequest struct {
		method, path, postID, query, body, authorization string
	}

	calls := make(chan proxyRequest, 1)
	upstream := func(status int) *httptest.Server {
		return httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			body, err := io.ReadAll(r.Body)
			if err != nil {
				http.Error(w, err.Error(), http.StatusBadRequest)
				return
			}
			calls <- proxyRequest{r.Method, r.URL.Path, r.URL.Query().Get("post_id"), r.URL.Query().Get("source"), string(body), r.Header.Get("Authorization")}
			w.WriteHeader(status)
		}))
	}
	post := upstream(http.StatusNoContent)
	defer post.Close()
	chat := upstream(http.StatusCreated)
	defer chat.Close()

	tm := token.NewTokenManager("gateway-test-access", "gateway-test-refresh", 5, 1)
	access, _, err := tm.GenerateTokenPair(uuid.New(), "user@example.test", "user")
	if err != nil {
		t.Fatal(err)
	}
	bearer := "Bearer " + access
	const shareBody = `{"recipient_id":"493fc222-5b05-4472-9d83-b53a77ef6f46"}`
	router := gin.New()
	registerPostRoutes(router, tm, post.URL, chat.URL)
	gateway := httptest.NewServer(router)
	defer gateway.Close()

	for _, tc := range []struct {
		name, method, url, auth, body string
		wantStatus                    int
		want                          *proxyRequest
	}{
		{"share", "POST", "/api/v1/posts/a/share?post_id=old&source=feed", bearer, shareBody, 201, &proxyRequest{"POST", "/api/v1/chats/share-post", "a", "feed", shareBody, bearer}},
		{"unauthenticated share", "POST", "/api/v1/posts/a/share", "", "", 401, nil},
		{"create post", "POST", "/api/v1/posts", bearer, "payload", 204, &proxyRequest{"POST", "/api/v1/posts", "", "", "payload", bearer}},
		{"like post", "POST", "/api/v1/posts/a/like", bearer, "", 204, &proxyRequest{"POST", "/api/v1/posts/a/like", "", "", "", bearer}},
		{"read without auth", "GET", "/api/v1/posts/a", "", "", 204, &proxyRequest{"GET", "/api/v1/posts/a", "", "", "", ""}},
		{"different method", "GET", "/api/v1/posts/a/share", "", "", 204, &proxyRequest{"GET", "/api/v1/posts/a/share", "", "", "", ""}},
		{"different path", "POST", "/api/v1/posts/a/comments/share", "", "", 204, &proxyRequest{"POST", "/api/v1/posts/a/comments/share", "", "", "", ""}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			req, err := http.NewRequest(tc.method, gateway.URL+tc.url, strings.NewReader(tc.body))
			if err != nil {
				t.Fatal(err)
			}
			req.Header.Set("Authorization", tc.auth)
			res, err := gateway.Client().Do(req)
			if err != nil {
				t.Fatal(err)
			}
			defer res.Body.Close()
			if res.StatusCode != tc.wantStatus {
				t.Errorf("status = %d, want %d", res.StatusCode, tc.wantStatus)
			}
			select {
			case got := <-calls:
				if tc.want == nil || got != *tc.want {
					t.Errorf("forwarded %+v, want %+v", got, tc.want)
				}
			default:
				if tc.want != nil {
					t.Error("request did not reach upstream")
				}
			}
		})
	}
}
