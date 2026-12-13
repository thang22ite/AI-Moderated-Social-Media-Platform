# =========================================================================
# Multi-stage Dockerfile for Post Service (:8002)
# =========================================================================
FROM golang:1.25-alpine AS builder

WORKDIR /app
RUN apk add --no-cache git

COPY core/ ./core/
COPY services/post/ ./services/post/

WORKDIR /app/services/post
RUN GOWORK=off CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/post_bin cmd/server/main.go

FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app

COPY --from=builder /app/post_bin /app/post_bin

EXPOSE 8002
CMD ["/app/post_bin"]
