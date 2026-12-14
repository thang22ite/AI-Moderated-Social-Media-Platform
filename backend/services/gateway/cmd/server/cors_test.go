package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gin-gonic/gin"

	"instagram_clone/core/middleware"
)

func TestProxyCORS(t *testing.T) {
	const origin = "http://127.0.0.1:43210"
	const path = "/api/v1/auth/login"
	service := gin.New()
	service.Use(middleware.CORSMiddleware())
	service.POST(path, func(c *gin.Context) {
		c.Header("X-Service", "identity")
		c.String(http.StatusUnauthorized, "denied")
	})
	server := httptest.NewServer(service)
	defer server.Close()
	gateway := gin.New()
	gateway.Use(middleware.CORSMiddleware())
	gateway.Any(path, createReverseProxy(server.URL))
	edge := httptest.NewServer(gateway)
	defer edge.Close()

	for method, status := range map[string]int{"OPTIONS": 204, "POST": 401} {
		t.Run(method, func(t *testing.T) {
			req, err := http.NewRequest(method, edge.URL+path, nil)
			if err != nil {
				t.Fatal(err)
			}
			req.Header.Set("Origin", origin)
			if method == "OPTIONS" {
				req.Header.Set("Access-Control-Request-Method", "POST")
				req.Header.Set("Access-Control-Request-Headers", "content-type")
			}
			res, err := edge.Client().Do(req)
			if err != nil {
				t.Fatal(err)
			}
			defer res.Body.Close()
			if res.StatusCode != status {
				t.Fatalf("status = %d, want %d", res.StatusCode, status)
			}
			for _, key := range []string{"Origin", "Credentials", "Headers", "Methods"} {
				values := res.Header.Values("Access-Control-Allow-" + key)
				if len(values) != 1 || values[0] == "" {
					t.Errorf("%s = %v, want one value", key, values)
				}
			}
			if res.Header.Get("Access-Control-Allow-Origin") != origin || res.Header.Get("Access-Control-Allow-Credentials") != "true" {
				t.Error("incorrect origin or credentials")
			}
			body, err := io.ReadAll(res.Body)
			if err != nil {
				t.Fatal(err)
			}
			if method == "POST" && (string(body) != "denied" || res.Header.Get("X-Service") != "identity") {
				t.Error("lost upstream error body or service header")
			}
		})
	}
}
