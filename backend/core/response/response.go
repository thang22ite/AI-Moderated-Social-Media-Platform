package response

import (
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
)

// ResponseData represents the standardized JSON structure for all API endpoints.
type ResponseData struct {
	Code    int         `json:"code"`              // Business error code
	Message string      `json:"message"`           // Human-readable message
	Data    interface{} `json:"data,omitempty"`    // Response payload (nil on errors)
}

var (
	mu            sync.RWMutex
	messageMap    = map[int]string{}
	httpStatusMap = map[int]int{}
)

// RegisterCodes registers business error codes with default messages.
func RegisterCodes(codes map[int]string) {
	mu.Lock()
	defer mu.Unlock()
	for k, v := range codes {
		messageMap[k] = v
	}
}

// RegisterHTTPStatus registers custom mappings from business code to HTTP status code.
func RegisterHTTPStatus(mapping map[int]int) {
	mu.Lock()
	defer mu.Unlock()
	for k, v := range mapping {
		httpStatusMap[k] = v
	}
}

// SuccessResponse sends a successful response with HTTP 200.
func SuccessResponse(c *gin.Context, code int, data interface{}) {
	mu.RLock()
	msg, exists := messageMap[code]
	mu.RUnlock()

	if !exists {
		msg = "Thành công"
	}

	c.JSON(http.StatusOK, ResponseData{
		Code:    code,
		Message: msg,
		Data:    data,
	})
}

// ErrorResponse sends an error response with appropriate HTTP status code.
func ErrorResponse(c *gin.Context, code int, customMessage string) {
	httpStatus := resolveHTTPStatus(code)

	mu.RLock()
	msg, exists := messageMap[code]
	mu.RUnlock()

	if customMessage != "" {
		msg = customMessage
	} else if !exists {
		msg = "Đã xảy ra lỗi"
	}

	c.JSON(httpStatus, ResponseData{
		Code:    code,
		Message: msg,
		Data:    nil,
	})
}

// resolveHTTPStatus determines the HTTP status code based on error code ranges.
func resolveHTTPStatus(code int) int {
	mu.RLock()
	if status, ok := httpStatusMap[code]; ok {
		mu.RUnlock()
		return status
	}
	mu.RUnlock()

	switch {
	case code >= 20000 && code < 30000:
		return http.StatusBadRequest
	case code >= 30000 && code < 40000:
		return http.StatusUnauthorized
	case code >= 40000 && code < 50000:
		return http.StatusNotFound
	case code >= 50000 && code < 60000:
		return http.StatusConflict
	default:
		return http.StatusInternalServerError
	}
}
