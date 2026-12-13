# =========================================================================
# Multi-stage Dockerfile for Go API Gateway (:8000)
# =========================================================================
FROM golang:1.25-alpine AS builder

WORKDIR /app
RUN apk add --no-cache git

# Copy shared core and gateway module
COPY core/ ./core/
COPY services/gateway/ ./services/gateway/

# Build binary (GOWORK=off since other workspace modules are not copied)
WORKDIR /app/services/gateway
RUN GOWORK=off CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/gateway_bin cmd/server/main.go

# Production runtime stage
FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata
WORKDIR /app

COPY --from=builder /app/gateway_bin /app/gateway_bin

# Create uploads directory for persistent media storage
RUN mkdir -p /app/uploads

EXPOSE 8000
CMD ["/app/gateway_bin"]
