package database_test

import (
	"errors"
	"net/url"
	"os"
	"strings"
	"testing"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgconn"
	_ "github.com/jackc/pgx/v5/stdlib"
	"instagram_clone/core/config"
)

func TestPoolConfigErrorRedactsPassword(t *testing.T) {
	db, err := config.OpenPostgresPool("localhost", "invalid", "fixture", "secretA 'secretB @secretC", "db", "disable")
	if db != nil {
		db.Close()
		t.Fatal("unexpected pool for invalid port")
	}
	if err == nil || strings.Contains(err.Error(), "secret") {
		t.Fatal("expected a redacted configuration error")
	}
}

func TestSharedPostgresPool(t *testing.T) {
	raw := os.Getenv("CORE_TEST_POSTGRES_DSN")
	if raw == "" {
		t.Skip("CORE_TEST_POSTGRES_DSN is unset")
	}
	u, err := url.Parse(raw)
	if err != nil || u.User == nil || u.Path == "" {
		t.Fatal("expected PostgreSQL fixture URL with user and database")
	}
	password, _ := u.User.Password()
	dbName := strings.TrimPrefix(u.Path, "/")
	for _, name := range []string{"absent_" + uuid.NewString(), dbName} {
		db, err := config.OpenPostgresPool(u.Hostname(), u.Port(), u.User.Username(), password, name, u.Query().Get("sslmode"))
		if db != nil {
			t.Cleanup(func() { db.Close() })
		}
		if name != dbName {
			var pgErr *pgconn.PgError
			if db != nil || !errors.As(err, &pgErr) || pgErr.Code != "3D000" {
				t.Fatal("expected nil pool and PostgreSQL invalid_catalog_name")
			}
			continue
		}
		if err != nil || db == nil {
			t.Fatal("failed to open fixture database")
		}
		var actual string
		if err := db.QueryRow("SELECT current_database()").Scan(&actual); err != nil || actual != name || db.Stats().MaxOpenConnections != 25 {
			t.Fatal("unexpected fixture database or pool limit")
		}
	}
}
