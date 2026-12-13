package cache

import (
	"bufio"
	"fmt"
	"net"
	"os"
	"sync"
	"testing"
	"time"
)

func TestCounterWindow(t *testing.T) {
	addr := os.Getenv("M2_TEST_REDIS_ADDR")
	if addr == "" {
		t.Skip("set M2_TEST_REDIS_ADDR to an isolated Redis instance")
	}
	host, port, err := net.SplitHostPort(addr)
	if err != nil {
		t.Fatal(err)
	}
	c := NewRedisClient(host, port, "")
	defer c.reset()
	key := fmt.Sprintf("test:m2:%d", time.Now().UnixNano())
	defer c.Del(key)
	check := func(want int64) {
		t.Helper()
		got, err := c.IncrWithExpire(key, 2)
		if err != nil || got != want {
			t.Fatalf("counter = %d, %v, want %d", got, err, want)
		}
	}
	check(1)
	time.Sleep(1100 * time.Millisecond)
	check(2)
	time.Sleep(1100 * time.Millisecond)
	check(1)
	if _, err := c.exec("SET", key, "8"); err != nil {
		t.Fatal(err)
	}
	check(9)
	ttl, err := c.exec("TTL", key)
	if err != nil || (ttl != "1" && ttl != "2") {
		t.Fatalf("repaired TTL = %q, %v", ttl, err)
	}
	var wg sync.WaitGroup
	for i := 0; i < 10; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			other := NewRedisClient(host, port, "")
			defer other.reset()
			if _, err := other.IncrWithExpire(key, 2); err != nil {
				t.Error(err)
			}
		}()
	}
	wg.Wait()
	check(20)
}

func TestCounterLostReplyDoesNotReplay(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	client, server := net.Pipe()
	defer server.Close()
	c := &Client{addr: listener.Addr().String(), conn: client, reader: bufio.NewReader(client)}
	defer c.reset()
	read := make(chan error, 1)
	go func() {
		_, err := server.Read(make([]byte, 4096))
		server.Close()
		read <- err
	}()
	if _, err := c.IncrWithExpire("lost", 60); err == nil {
		t.Fatal("expected lost reply error")
	}
	if err := <-read; err != nil {
		t.Fatal(err)
	}
	if c.conn != nil {
		t.Fatal("failed connection retained")
	}
	tcp := listener.(*net.TCPListener)
	if err := tcp.SetDeadline(time.Now().Add(100 * time.Millisecond)); err != nil {
		t.Fatal(err)
	}
	conn, err := tcp.Accept()
	if err == nil {
		conn.Close()
		t.Fatal("unexpected reconnect after lost reply")
	}
	if e, ok := err.(net.Error); !ok || !e.Timeout() {
		t.Fatal(err)
	}
}
