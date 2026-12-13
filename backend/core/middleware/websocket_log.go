package middleware

import (
	"bufio"
	"fmt"
	"net"
	"net/http"
	"runtime/debug"
	"time"

	"github.com/gin-gonic/gin"
)

// WebSocketRouter keeps Gin's normal logging except on the token-bearing chat route.
func WebSocketRouter() *gin.Engine {
	r := gin.New()
	logger, recovery := gin.Logger(), gin.Recovery()
	accessLog, errorLog := gin.DefaultWriter, gin.DefaultErrorWriter
	// Gin's debug recovery dumps the request URI, including the entire query.
	wsRecovery := gin.CustomRecoveryWithWriter(nil, func(c *gin.Context, recovered any) {
		fmt.Fprintf(errorLog, "[Recovery] /ws/chat panic (%T)\n%s", recovered, debug.Stack())
		c.AbortWithStatus(http.StatusInternalServerError)
	})
	r.Use(func(c *gin.Context) {
		if c.Request.URL.Path != "/ws/chat" && c.Request.URL.Path != "/ws/chat/" {
			logger(c)
			return
		}
		start := time.Now()
		writer := &upgradeWriter{ResponseWriter: c.Writer}
		c.Writer = writer
		c.Next()
		status := writer.Status()
		if writer.upgraded {
			status = http.StatusSwitchingProtocols
		}
		fmt.Fprintf(accessLog, "[GIN] %s | %d | %s | %s /ws/chat\n",
			start.Format(time.RFC3339), status, time.Since(start), c.Request.Method)
	}, func(c *gin.Context) {
		if _, ok := c.Writer.(*upgradeWriter); ok {
			wsRecovery(c)
			return
		}
		recovery(c)
	})
	return r
}

// Gin's automatic trailing-slash redirect prints the full URL in debug mode.
func RedirectChatSocket(c *gin.Context) {
	target := "/ws/chat"
	if c.Request.URL.RawQuery != "" {
		target += "?" + c.Request.URL.RawQuery
	}
	status := http.StatusTemporaryRedirect
	if c.Request.Method == http.MethodGet {
		status = http.StatusMovedPermanently
	}
	c.Redirect(status, target)
}

// WebSocket upgrades write 101 directly to the hijacked connection, bypassing Gin.
type upgradeWriter struct {
	gin.ResponseWriter
	upgraded bool
}

func (w *upgradeWriter) Hijack() (net.Conn, *bufio.ReadWriter, error) {
	conn, rw, err := w.ResponseWriter.Hijack()
	w.upgraded = err == nil
	return conn, rw, err
}
