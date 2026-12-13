package middleware

import (
	"net"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"
	"instagram_clone/core/cache"
)

func TestRateLimitLocalFallback(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	host, port, err := net.SplitHostPort(listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	listener.Close()
	for name, client := range map[string]*cache.Client{"disabled": nil, "unavailable": cache.NewRedisClient(host, port, "")} {
		t.Run(name, func(t *testing.T) {
			r := gin.New()
			r.Use(RateLimitMiddleware(client, "test", 2, 60))
			r.GET("/", func(c *gin.Context) { c.Status(http.StatusOK) })
			for _, want := range []int{200, 200, 429} {
				w := httptest.NewRecorder()
				r.ServeHTTP(w, httptest.NewRequest("GET", "/", nil))
				if w.Code != want {
					t.Fatalf("status %d, want %d", w.Code, want)
				}
			}
		})
	}
}
