.PHONY: goose-up goose-down goose-status

# Database URL for Goose Migrations
DB_STRING ?= "postgres://postgres:postgres@localhost:5432/instagram_db?sslmode=disable"

# ─── Goose Migrations ─────────────────────────────────────────────
goose-up:
	goose -dir migrations postgres $(DB_STRING) up

goose-down:
	goose -dir migrations postgres $(DB_STRING) down

goose-status:
	goose -dir migrations postgres $(DB_STRING) status
