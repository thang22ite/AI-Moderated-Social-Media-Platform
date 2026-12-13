# =========================================================================
# Multi-stage Dockerfile for Chat Service (:8003)
# =========================================================================
FROM golang:1.25-alpine AS builder

WORKDIR /app
RUN apk add --no-cache git

COPY core/ ./core/
COPY services/chat/ ./services/chat/

WORKDIR /app/services/chat
RUN GOWORK=off CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/chat_bin cmd/server/main.go

FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app

COPY --from=builder /app/chat_bin /app/chat_bin

EXPOSE 8003
CMD ["/app/chat_bin"]
