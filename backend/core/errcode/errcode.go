package errcode

import (
	"net/http"

	"instagram_clone/core/response"
)

const (
	// 2xxxx - Thành công & Lỗi Tham số (Client Errors)
	ErrCodeSuccess      = 20000 // Thành công
	ErrParamInvalid     = 20001 // Tham số không hợp lệ
	ErrTooManyRequests  = 20002 // Quá nhiều yêu cầu (Rate limit)

	// 3xxxx - Xác thực & Phân quyền (Auth & Permissions)
	ErrInvalidToken       = 30001 // Token không hợp lệ
	ErrExpiredToken       = 30002 // Token đã hết hạn
	ErrMissingToken       = 30003 // Thiếu Token xác thực
	ErrInvalidCredentials = 30004 // Email hoặc mật khẩu không chính xác
	ErrUserBlocked        = 30005 // Tài khoản đã bị khóa bởi quản trị viên
	ErrForbidden          = 30006 // Bạn không có quyền thực hiện hành động này

	// 4xxxx - Không tìm thấy dữ liệu (Not Found)
	ErrUserNotFound         = 40001 // Người dùng không tồn tại
	ErrPostNotFound         = 40002 // Bài viết không tồn tại
	ErrCommentNotFound      = 40003 // Bình luận không tồn tại
	ErrStoryNotFound        = 40004 // Story không tồn tại hoặc đã hết hạn
	ErrConversationNotFound = 40005 // Cuộc trò chuyện không tồn tại

	// 5xxxx - Logic Nghiệp vụ & Xung đột (Business Logic & AI Moderation)
	ErrUserAlreadyExists  = 50001 // Email hoặc Username đã được sử dụng
	ErrCommentBlockedByAI = 50002 // Bình luận bị AI chặn do chứa ngôn từ độc hại/xúc phạm
	ErrMediaBlockedByAI   = 50003 // Phương tiện bị chặn do chứa hình ảnh/video không phù hợp
	ErrAlreadyFollowing   = 50004 // Đã theo dõi người dùng này
	ErrNotFollowing       = 50005 // Chưa theo dõi người dùng này

	// 9xxxx - Lỗi Hệ Thống (Internal Server Errors)
	ErrInternalServer  = 90001 // Lỗi nội bộ máy chủ
	ErrDatabaseError   = 90002 // Lỗi truy vấn cơ sở dữ liệu
	ErrAIServiceFailed = 90003 // Dịch vụ AI kiểm duyệt tạm thời không phản hồi
)

func init() {
	response.RegisterCodes(map[int]string{
		ErrCodeSuccess:        "Thành công",
		ErrParamInvalid:       "Tham số truyền vào không hợp lệ",
		ErrTooManyRequests:    "Quá nhiều yêu cầu, vui lòng thử lại sau",

		ErrInvalidToken:       "Token không hợp lệ",
		ErrExpiredToken:       "Token đã hết hạn, vui lòng đăng nhập lại",
		ErrMissingToken:       "Vui lòng cung cấp Token xác thực",
		ErrInvalidCredentials: "Email hoặc mật khẩu không chính xác",
		ErrUserBlocked:        "Tài khoản của bạn đã bị khóa do vi phạm tiêu chuẩn",
		ErrForbidden:          "Bạn không có quyền thực hiện chức năng này",

		ErrUserNotFound:         "Không tìm thấy người dùng",
		ErrPostNotFound:         "Bài viết không tồn tại hoặc đã bị xóa",
		ErrCommentNotFound:      "Bình luận không tồn tại",
		ErrStoryNotFound:        "Story không tồn tại hoặc đã hết hạn 24 giờ",
		ErrConversationNotFound: "Cuộc trò chuyện không tồn tại",

		ErrUserAlreadyExists:  "Email hoặc Username này đã được sử dụng",
		ErrCommentBlockedByAI: "Nội dung bình luận bị chặn do chứa từ ngữ vi phạm tiêu chuẩn cộng đồng",
		ErrMediaBlockedByAI:   "Ảnh/Video bị chặn do vi phạm tiêu chuẩn an toàn hình ảnh",
		ErrAlreadyFollowing:   "Bạn đã theo dõi người dùng này rồi",
		ErrNotFollowing:       "Bạn chưa theo dõi người dùng này",

		ErrInternalServer:  "Đã có lỗi hệ thống xảy ra, vui lòng thử lại sau",
		ErrDatabaseError:   "Lỗi tương tác cơ sở dữ liệu",
		ErrAIServiceFailed: "Hệ thống kiểm duyệt AI tạm thời gián đoạn",
	})

	response.RegisterHTTPStatus(map[int]int{
		ErrCodeSuccess:        http.StatusOK,
		ErrParamInvalid:       http.StatusBadRequest,
		ErrTooManyRequests:    http.StatusTooManyRequests,

		ErrInvalidToken:       http.StatusUnauthorized,
		ErrExpiredToken:       http.StatusUnauthorized,
		ErrMissingToken:       http.StatusUnauthorized,
		ErrInvalidCredentials: http.StatusUnauthorized,
		ErrUserBlocked:        http.StatusForbidden,
		ErrForbidden:          http.StatusForbidden,

		ErrUserNotFound:         http.StatusNotFound,
		ErrPostNotFound:         http.StatusNotFound,
		ErrCommentNotFound:      http.StatusNotFound,
		ErrStoryNotFound:        http.StatusNotFound,
		ErrConversationNotFound: http.StatusNotFound,

		ErrUserAlreadyExists:  http.StatusConflict,
		ErrCommentBlockedByAI: http.StatusBadRequest,
		ErrMediaBlockedByAI:   http.StatusBadRequest,
		ErrAlreadyFollowing:   http.StatusConflict,
		ErrNotFollowing:       http.StatusBadRequest,

		ErrInternalServer:  http.StatusInternalServerError,
		ErrDatabaseError:   http.StatusInternalServerError,
		ErrAIServiceFailed: http.StatusBadGateway,
	})
}
