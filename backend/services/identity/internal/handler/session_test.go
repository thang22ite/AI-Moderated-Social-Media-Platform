package handler

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	_ "github.com/jackc/pgx/v5/stdlib"

	"instagram_clone/core/cache"
	"instagram_clone/core/middleware"
	"instagram_clone/core/token"
	"instagram_clone/services/identity/internal/repository"
	"instagram_clone/services/identity/internal/service"
)

func TestRemainingSeconds(t *testing.T) {
	now := time.Now()
	for delta, want := range map[time.Duration]int{-time.Second: 0, 0: 0, time.Millisecond: 1, 30 * time.Minute: 1800, time.Second + 1: 2} {
		if got := remainingSeconds(now.Add(delta), now); got != want {
			t.Errorf("%v: got %d, want %d", delta, got, want)
		}
	}
}

func TestSessionPostgres(t *testing.T) {
	dsn := os.Getenv("IDENTITY_TEST_POSTGRES_DSN")
	if dsn == "" {
		t.Skip("set IDENTITY_TEST_POSTGRES_DSN to an isolated PostgreSQL fixture")
	}
	db, err := sql.Open("pgx", dsn)
	if err != nil {
		t.Fatal("fixture unavailable")
	}
	defer db.Close()
	tm := token.NewTokenManager(uuid.NewString(), uuid.NewString(), 30, 7)
	h := NewAuthHandler(service.NewAuthService(repository.NewIdentityRepository(db), tm, 7), nil)
	router := gin.New()
	router.POST("/register", h.Register)
	router.POST("/login", h.Login)
	router.POST("/refresh", h.Refresh)
	router.POST("/logout", middleware.AuthMiddleware(tm), h.Logout)
	type result struct {
		Code int
		Data struct {
			Access    string `json:"access_token"`
			Refresh   string `json:"refresh_token"`
			User      repository.Profile
			LoggedOut bool `json:"logged_out"`
		}
	}
	call := func(path, access string, body map[string]string) result {
		payload, _ := json.Marshal(body)
		req := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(payload))
		req.Header.Set("Content-Type", "application/json")
		if access != "" {
			req.Header.Set("Authorization", "Bearer "+access)
		}
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		var out result
		if err := json.Unmarshal(w.Body.Bytes(), &out); err != nil {
			t.Error("invalid response")
		}
		wantStatus := map[int]int{20000: 200, 20001: 400, 30002: 401, 30003: 401, 30004: 401, 50001: 409, 90001: 500}
		if out.Code == 90001 {
			var envelope map[string]json.RawMessage
			if json.Unmarshal(w.Body.Bytes(), &envelope) != nil || envelope["data"] != nil {
				t.Error("failed logout must omit data")
			}
		}
		if w.Code != wantStatus[out.Code] {
			t.Errorf("unexpected response %d/%d", w.Code, out.Code)
		}
		return out
	}
	name := "m4_" + uuid.NewString()[:12]
	email := name + "@example.test"
	password := "fixture-only-password"
	register := map[string]string{"email": email, "username": name, "password": password}
	first := call("/register", "", register)
	if first.Code != 20000 || first.Data.User.ID == uuid.Nil || first.Data.Refresh == "" {
		t.Fatalf("register: %d", first.Code)
	}
	defer func() {
		if _, err := db.Exec("DELETE FROM users WHERE id=$1 AND email=$2", first.Data.User.ID, email); err != nil {
			t.Error(err)
		}
	}()
	if call("/register", "", register).Code != 50001 {
		t.Fatal("duplicate email")
	}
	if call("/login", "", map[string]string{"email": email, "password": "wrong"}).Code != 30004 {
		t.Fatal("wrong password")
	}
	login := func() result { return call("/login", "", map[string]string{"email": email, "password": password}) }
	second := login()
	if second.Code != 20000 || second.Data.User.ID != first.Data.User.ID {
		t.Fatal("login identity")
	}
	refresh := func(value string) result { return call("/refresh", "", map[string]string{"refresh_token": value}) }
	logout := func(access, value string) result {
		return call("/logout", access, map[string]string{"refresh_token": value})
	}
	if logout("", second.Data.Refresh).Code != 30003 {
		t.Fatal("logout requires access")
	}
	other, _, err := tm.GenerateTokenPair(uuid.New(), "other@example.test", "user")
	if err != nil {
		t.Fatal(err)
	}
	logout(other, second.Data.Refresh)
	results := make(chan result, 2)
	start := make(chan struct{})
	for i := 0; i < 2; i++ {
		go func() { <-start; results <- refresh(second.Data.Refresh) }()
	}
	close(start)
	winner, loser := <-results, <-results
	if loser.Code == 20000 {
		winner, loser = loser, winner
	}
	if winner.Code != 20000 || loser.Code != 30002 || winner.Data.User.ID != first.Data.User.ID || winner.Data.Refresh == second.Data.Refresh {
		t.Fatalf("rotation: %d/%d", winner.Code, loser.Code)
	}
	if refresh(second.Data.Refresh).Code != 30002 {
		t.Fatal("reused original token")
	}
	checkRevoked := func(want bool) {
		t.Helper()
		var revoked bool
		err := db.QueryRow("SELECT revoked FROM refresh_tokens WHERE token=$1", cache.HashToken(winner.Data.Refresh)).Scan(&revoked)
		if err != nil || revoked != want {
			t.Fatalf("revoked=%v want=%v err=%v", revoked, want, err)
		}
	}
	closed, err := sql.Open("pgx", dsn)
	if err != nil {
		t.Fatal("cannot initialize failure fixture")
	}
	closed.Close()
	original := h.authService
	h.authService = service.NewAuthService(repository.NewIdentityRepository(closed), tm, 7)
	if logout(winner.Data.Access, winner.Data.Refresh).Code != 90001 {
		t.Fatal("SQL error must fail logout")
	}
	h.authService = original
	checkRevoked(false)

	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	host, port, err := net.SplitHostPort(listener.Addr().String())
	listener.Close()
	if err != nil {
		t.Fatal(err)
	}
	h.redis = cache.NewRedisClient(host, port, "")
	if logout(winner.Data.Access, winner.Data.Refresh).Code != 90001 {
		t.Fatal("Redis error must fail logout")
	}
	checkRevoked(true)
	if addr := os.Getenv("IDENTITY_TEST_REDIS_ADDR"); addr != "" {
		host, port, err = net.SplitHostPort(addr)
		if err != nil {
			t.Fatal(err)
		}
		h.redis = cache.NewRedisClient(host, port, "")
		if !logout(winner.Data.Access, winner.Data.Refresh).Data.LoggedOut {
			t.Fatal("logout retry failed")
		}
		key := "blacklist:token:" + cache.HashToken(winner.Data.Access)
		if found, err := h.redis.Exists(key); err != nil || !found {
			t.Fatal("retry did not blacklist access token")
		}
		h.redis.Del(key)
		t.Log("Redis retry and access revocation verified")
	}
	h.redis = nil
	for i := 0; i < 2; i++ {
		if !logout(winner.Data.Access, winner.Data.Refresh).Data.LoggedOut {
			t.Fatal("logout failed")
		}
	}
	if refresh(winner.Data.Refresh).Code != 30002 {
		t.Fatal("refresh after logout")
	}
	var active, revoked int
	err = db.QueryRow("SELECT count(*) FILTER (WHERE NOT revoked), count(*) FILTER (WHERE revoked) FROM refresh_tokens WHERE user_id=$1", first.Data.User.ID).Scan(&active, &revoked)
	if err != nil || active != 1 || revoked != 2 {
		t.Fatalf("active=%d revoked=%d err=%v", active, revoked, err)
	}
	var stored string
	if err := db.QueryRow("SELECT token FROM refresh_tokens WHERE user_id=$1 AND NOT revoked", first.Data.User.ID).Scan(&stored); err != nil || stored != cache.HashToken(first.Data.Refresh) {
		t.Fatal("independent session hash")
	}
	if refresh(first.Data.Refresh).Code != 20000 || login().Data.User.ID != first.Data.User.ID {
		t.Fatal("other session or re-login failed")
	}
}
