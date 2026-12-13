# =========================================================================
# Multi-stage Dockerfile for Admin Service (:8005)
# =========================================================================
FROM golang:1.25-alpine AS builder

WORKDIR /app
RUN apk add --no-cache git

COPY core/ ./core/
COPY services/admin/ ./services/admin/

WORKDIR /app/services/admin
RUN GOWORK=off CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/admin_bin cmd/server/main.go

FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app

COPY --from=builder /app/admin_bin /app/admin_bin

EXPOSE 8005
CMD ["/app/admin_bin"]
