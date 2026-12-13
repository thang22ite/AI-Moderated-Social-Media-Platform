package config

import (
	"database/sql"
	"fmt"
	"net/url"
	"os"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
)

// GetEnv returns the environment variable value or defaultVal if unset/empty.
func GetEnv(key, defaultVal string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}
	return defaultVal
}

// GetEnvInt returns the integer environment variable value or defaultVal if unset/invalid.
func GetEnvInt(key string, defaultVal int) int {
	if raw := os.Getenv(key); raw != "" {
		if val, err := strconv.Atoi(raw); err == nil && val > 0 {
			return val
		}
	}
	return defaultVal
}

// ParsePagination parses and clamps limit and offset query parameters.
func ParsePagination(c *gin.Context, defaultLimit, maxLimit int) (int, int) {
	limit := defaultLimit
	if rawLimit := c.Query("limit"); rawLimit != "" {
		if parsed, err := strconv.Atoi(rawLimit); err == nil && parsed > 0 {
			limit = parsed
		}
	}
	if maxLimit > 0 && limit > maxLimit {
		limit = maxLimit
	}

	offset := 0
	if rawOffset := c.Query("offset"); rawOffset != "" {
		if parsed, err := strconv.Atoi(rawOffset); err == nil && parsed >= 0 {
			offset = parsed
		}
	}
	return limit, offset
}

// OpenPostgresPool opens a *sql.DB connection pool using the registered pgx driver,
// applies standard pool limits, and verifies connectivity with Ping.
func OpenPostgresPool(host, port, user, password, dbname, sslmode string) (*sql.DB, error) {
	dsn := postgresDSN(host, port, user, password, dbname, sslmode)
	db, err := sql.Open("pgx", dsn)
	if err != nil {
		return nil, fmt.Errorf("failed to open database: %w", err)
	}
	return configurePostgresPool(db)
}

func postgresDSN(host, port, user, password, dbname, sslmode string) string {
	// pgx accepts host lists and Unix socket paths as query parameters.
	// Keep credentials in User so pgx can redact the password in parse errors.
	dsn := url.URL{
		Scheme: "postgres",
		User:   url.UserPassword(user, password),
		RawQuery: url.Values{
			"host":    {host},
			"port":    {port},
			"dbname":  {dbname},
			"sslmode": {sslmode},
		}.Encode(),
	}
	return dsn.String()
}

func configurePostgresPool(db *sql.DB) (*sql.DB, error) {
	db.SetMaxOpenConns(25)
	db.SetMaxIdleConns(10)
	db.SetConnMaxLifetime(15 * time.Minute)
	if err := db.Ping(); err != nil {
		db.Close()
		return nil, fmt.Errorf("failed to ping database: %w", err)
	}
	return db, nil
}
