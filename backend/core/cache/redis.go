package cache

import (
	"bufio"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Client is a lightweight, thread-safe Redis RESP client using only Go stdlib.
type Client struct {
	addr     string
	password string
	mu       sync.Mutex
	conn     net.Conn
	reader   *bufio.Reader
}

// NewRedisClient creates a Redis client; returns nil if host is empty.
func NewRedisClient(host, port, password string) *Client {
	if strings.TrimSpace(host) == "" {
		return nil
	}
	if strings.TrimSpace(port) == "" {
		port = "6379"
	}
	return &Client{
		addr:     net.JoinHostPort(host, port),
		password: password,
	}
}

func (c *Client) connect() error {
	if c.conn != nil {
		return nil
	}
	conn, err := net.DialTimeout("tcp", c.addr, 500*time.Millisecond)
	if err != nil {
		return err
	}
	c.conn = conn
	c.reader = bufio.NewReader(conn)

	if c.password != "" {
		if _, err := c.execLocked("AUTH", c.password); err != nil {
			_ = c.conn.Close()
			c.conn = nil
			c.reader = nil
			return err
		}
	}
	return nil
}

func (c *Client) reset() {
	if c.conn != nil {
		_ = c.conn.Close()
		c.conn = nil
		c.reader = nil
	}
}

func (c *Client) exec(args ...string) (string, error) {
	if c == nil {
		return "", errors.New("redis client is nil")
	}
	c.mu.Lock()
	defer c.mu.Unlock()

	if err := c.connect(); err != nil {
		return "", err
	}
	res, err := c.execLocked(args...)
	if err != nil {
		c.reset()
		if err2 := c.connect(); err2 != nil {
			return "", err
		}
		return c.execLocked(args...)
	}
	return res, nil
}

func (c *Client) execLocked(args ...string) (string, error) {
	_ = c.conn.SetDeadline(time.Now().Add(500 * time.Millisecond))

	var sb strings.Builder
	sb.WriteString(fmt.Sprintf("*%d\r\n", len(args)))
	for _, arg := range args {
		sb.WriteString(fmt.Sprintf("$%d\r\n%s\r\n", len(arg), arg))
	}

	if _, err := io.WriteString(c.conn, sb.String()); err != nil {
		return "", err
	}

	line, err := c.reader.ReadString('\n')
	if err != nil {
		return "", err
	}
	line = strings.TrimSuffix(line, "\r\n")
	if len(line) == 0 {
		return "", errors.New("empty redis response")
	}

	switch line[0] {
	case '+', ':':
		return line[1:], nil
	case '-':
		return "", errors.New(line[1:])
	case '$':
		length, err := strconv.Atoi(line[1:])
		if err != nil {
			return "", err
		}
		if length < 0 {
			return "", nil
		}
		buf := make([]byte, length+2)
		if _, err := io.ReadFull(c.reader, buf); err != nil {
			return "", err
		}
		return string(buf[:length]), nil
	default:
		return line, nil
	}
}

// Ping checks Redis connectivity.
func (c *Client) Ping() error {
	_, err := c.exec("PING")
	return err
}

// SetEX sets key with expiration in seconds.
func (c *Client) SetEX(key, value string, ttlSeconds int) error {
	if ttlSeconds <= 0 {
		ttlSeconds = 60
	}
	_, err := c.exec("SET", key, value, "EX", strconv.Itoa(ttlSeconds))
	return err
}

// Del deletes one or more keys.
func (c *Client) Del(keys ...string) error {
	if len(keys) == 0 {
		return nil
	}
	args := append([]string{"DEL"}, keys...)
	_, err := c.exec(args...)
	return err
}

// Exists checks whether key exists in Redis.
func (c *Client) Exists(key string) (bool, error) {
	res, err := c.exec("EXISTS", key)
	if err != nil {
		return false, err
	}
	return res == "1", nil
}

// Set the deadline before incrementing even for legacy keys without a TTL.
// Redis serializes the script but does not roll back writes on script errors.
const incrementWindow = `
local ttl = redis.call('TTL', KEYS[1])
if ttl == -2 then
    redis.call('SET', KEYS[1], '1', 'EX', ARGV[1])
    return 1
end
if ttl == -1 then
    redis.call('EXPIRE', KEYS[1], ARGV[1])
end
return redis.call('INCR', KEYS[1])
`

// IncrWithExpire increments a fixed-window counter without extending its TTL.
func (c *Client) IncrWithExpire(key string, ttlSeconds int) (int64, error) {
	if c == nil {
		return 0, errors.New("redis client is nil")
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	if err := c.connect(); err != nil {
		return 0, err
	}
	// A lost response may follow a successful increment. Never replay it.
	args := []string{"INCR", key}
	if ttlSeconds > 0 {
		args = []string{"EVAL", incrementWindow, "1", key, strconv.Itoa(ttlSeconds)}
	}
	res, err := c.execLocked(args...)
	if err != nil {
		c.reset()
		return 0, err
	}
	return strconv.ParseInt(res, 10, 64)
}

// HashToken returns a deterministic SHA-256 hex digest for token keys.
func HashToken(rawToken string) string {
	sum := sha256.Sum256([]byte(rawToken))
	return hex.EncodeToString(sum[:])
}
