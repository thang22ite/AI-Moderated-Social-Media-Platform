package middleware

import (
	"bytes"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestWebSocketLogsOmitCredentials(t *testing.T) {
	oldOut, oldErr := gin.DefaultWriter, gin.DefaultErrorWriter
	defer func() { gin.DefaultWriter, gin.DefaultErrorWriter = oldOut, oldErr }()
	var access, failures bytes.Buffer
	gin.DefaultWriter, gin.DefaultErrorWriter = &access, &failures
	const query = "token=first-marker&token=second-marker&other=third-marker"
	router := WebSocketRouter()
	router.GET("/ws/chat/", RedirectChatSocket)
	router.GET("/ws/chat", func(c *gin.Context) {
		if c.Request.URL.RawQuery != query || c.Query("token") != "first-marker" {
			t.Error("handler received a modified query")
		}
		panic(c.Request.RequestURI)
	})
	router.GET("/health", func(c *gin.Context) { c.Status(204) })
	for _, tc := range []struct {
		path string
		want int
	}{
		{"/ws/chat?" + query, 500},
		{"/ws/chat/?" + query, 301},
		{"/health", 204},
	} {
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, httptest.NewRequest("GET", tc.path, nil))
		if rec.Code != tc.want {
			t.Fatalf("got HTTP %d, want %d", rec.Code, tc.want)
		}
		if tc.want == 301 && rec.Header().Get("Location") != "/ws/chat?"+query {
			t.Error("redirect dropped credentials")
		}
	}
	if strings.Contains(access.String()+failures.String(), "-marker") {
		t.Fatal("query value exposed in logs")
	}
	if !strings.Contains(failures.String(), "[Recovery]") || !strings.Contains(access.String(), "GET /ws/chat") ||
		!strings.Contains(access.String(), "500") || !strings.Contains(access.String(), "/health") {
		t.Fatal("missing access or recovery diagnostics")
	}
}
