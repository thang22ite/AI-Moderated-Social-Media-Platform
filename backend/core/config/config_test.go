package config

import (
	"context"
	"database/sql"
	"database/sql/driver"
	"errors"
	"net/url"
	"testing"
)

func TestPostgresDSNPreservesParameters(t *testing.T) {
	for _, password := range []string{"", "two words", "a'\\b@:/?#%+&=", " mật khẩu "} {
		dsn := postgresDSN("::1", "5432", "user @", password, "db /&+", "require")
		u, err := url.Parse(dsn)
		if err != nil || u.Scheme != "postgres" || u.User == nil {
			t.Fatal("invalid PostgreSQL URL")
		}
		got, present := u.User.Password()
		if !present || got != password || u.User.Username() != "user @" {
			t.Fatal("credentials did not round-trip")
		}
		query := u.Query()
		if query.Get("host") != "::1" || query.Get("port") != "5432" ||
			query.Get("dbname") != "db /&+" || query.Get("sslmode") != "require" || query.Has("password") {
			t.Fatal("unexpected connection parameters")
		}
	}
}

type failingConnector struct {
	err    error
	closed bool
}

func (c *failingConnector) Connect(context.Context) (driver.Conn, error) {
	return nil, c.err
}

func (*failingConnector) Driver() driver.Driver { return nil }

func (c *failingConnector) Close() error {
	c.closed = true
	return nil
}

func TestConfigurePostgresPoolClosesOnPingFailure(t *testing.T) {
	connector := &failingConnector{err: errors.New("connection unavailable")}
	db := sql.OpenDB(connector)
	t.Cleanup(func() { db.Close() })

	pool, err := configurePostgresPool(db)
	if pool != nil || !errors.Is(err, connector.err) {
		t.Fatalf("expected nil pool and original connection error, got pool=%p err=%v", pool, err)
	}
	if !connector.closed {
		t.Fatal("pool returned without closing its connector")
	}
}
