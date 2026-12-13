# =========================================================================
# Multi-stage Dockerfile for Identity Service (:8001)
# =========================================================================
FROM golang:1.25-alpine AS builder

WORKDIR /app
RUN apk add --no-cache git

COPY core/ ./core/
COPY services/identity/ ./services/identity/

WORKDIR /app/services/identity
RUN GOWORK=off CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/identity_bin cmd/server/main.go

FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app

COPY --from=builder /app/identity_bin /app/identity_bin

EXPOSE 8001
CMD ["/app/identity_bin"]
