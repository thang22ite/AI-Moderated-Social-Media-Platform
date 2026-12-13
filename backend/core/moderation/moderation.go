package moderation

import (
	"bytes"
	"encoding/json"
	"net/http"
	"strings"
	"time"
)

const (
	// BlockScoreThreshold is the minimum toxicity/nudity score that automatically blocks content.
	BlockScoreThreshold = 80
	// ManualReviewScoreThreshold is the minimum score that routes content to manual moderation.
	ManualReviewScoreThreshold = 45
)

// TextResult represents the normalized outcome of text toxicity moderation.
type TextResult struct {
	Predictions      map[string]int `json:"predictions"`
	Labels           []string       `json:"labels"`
	ToxicityScore    int            `json:"toxicity_score"`
	ModerationStatus string         `json:"moderation_status"`
	ModerationReason string         `json:"moderation_reason"`
	Reachable        bool           `json:"-"`
}

// MediaResult represents the normalized outcome of image/video moderation.
type MediaResult struct {
	ModerationStatus string   `json:"moderation_status"`
	ModerationScore  int      `json:"moderation_score"`
	ModerationLabels []string `json:"moderation_labels"`
	ModerationReason string   `json:"moderation_reason"`
	IsSafe           bool     `json:"is_safe"`
	Reachable        bool     `json:"-"`
}

// AggregateResult represents the combined decision across text and media moderation.
type AggregateResult struct {
	IsBlocked bool
	Score     int
	Status    string
	Reason    string
}

// Client communicates with the Python AI Moderation Service.
type Client struct {
	aiURL      string
	httpClient *http.Client
}

// NewClient creates a new AI moderation client with the given base URL and timeout.
func NewClient(aiURL string, timeout time.Duration) *Client {
	if timeout <= 0 {
		timeout = 5 * time.Second
	}
	return &Client{
		aiURL:      strings.TrimRight(aiURL, "/"),
		httpClient: &http.Client{Timeout: timeout},
	}
}

// CheckText sends text content to the AI Service /predict endpoint.
func (c *Client) CheckText(text string) TextResult {
	if strings.TrimSpace(text) == "" {
		return TextResult{
			ToxicityScore:    0,
			ModerationStatus: "approved",
			ModerationReason: "An toàn",
			Reachable:        true,
		}
	}

	reqBody, _ := json.Marshal(map[string]string{"comment": text})
	resp, err := c.httpClient.Post(c.aiURL+"/predict", "application/json", bytes.NewBuffer(reqBody))
	if err != nil {
		return TextResult{
			ToxicityScore:    50,
			ModerationStatus: "manual_review",
			ModerationReason: "AI Service ngoại tuyến - tự động chuyển kiểm duyệt thủ công",
			Reachable:        false,
		}
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return TextResult{
			ToxicityScore:    50,
			ModerationStatus: "manual_review",
			ModerationReason: "AI Service lỗi phản hồi - chuyển kiểm duyệt thủ công",
			Reachable:        false,
		}
	}

	var raw struct {
		Predictions      map[string]int `json:"predictions"`
		Labels           []string       `json:"labels"`
		ToxicityScore    float64        `json:"toxicity_score"`
		ModerationStatus string         `json:"moderation_status"`
		ModerationReason string         `json:"moderation_reason"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&raw); err != nil {
		return TextResult{
			ToxicityScore:    50,
			ModerationStatus: "manual_review",
			ModerationReason: "Lỗi giải mã phản hồi AI - chuyển kiểm duyệt thủ công",
			Reachable:        false,
		}
	}

	score := int(raw.ToxicityScore)
	status := raw.ModerationStatus
	if status == "" {
		if score >= BlockScoreThreshold {
			status = "blocked"
		} else if score >= ManualReviewScoreThreshold {
			status = "manual_review"
		} else {
			status = "approved"
		}
	}

	return TextResult{
		Predictions:      raw.Predictions,
		Labels:           raw.Labels,
		ToxicityScore:    score,
		ModerationStatus: status,
		ModerationReason: raw.ModerationReason,
		Reachable:        true,
	}
}

// CheckMedia sends a media URL to the AI Service /moderate-media endpoint.
func (c *Client) CheckMedia(mediaURL, mediaType string) MediaResult {
	if strings.TrimSpace(mediaURL) == "" {
		return MediaResult{
			ModerationStatus: "approved",
			ModerationScore:  0,
			ModerationReason: "Không có tệp phương tiện",
			IsSafe:           true,
			Reachable:        true,
		}
	}

	resolvedType := DetectMediaType(mediaURL, mediaType)
	reqBody, _ := json.Marshal(map[string]string{
		"media_url":  mediaURL,
		"media_type": resolvedType,
	})
	resp, err := c.httpClient.Post(c.aiURL+"/moderate-media", "application/json", bytes.NewBuffer(reqBody))
	if err != nil {
		return MediaResult{
			ModerationStatus: "manual_review",
			ModerationScore:  50,
			ModerationReason: "AI Service ngoại tuyến - tự động chuyển kiểm duyệt thủ công",
			IsSafe:           false,
			Reachable:        false,
		}
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return MediaResult{
			ModerationStatus: "manual_review",
			ModerationScore:  50,
			ModerationReason: "AI Service lỗi phản hồi - chuyển kiểm duyệt thủ công",
			IsSafe:           false,
			Reachable:        false,
		}
	}

	var result MediaResult
	if err := json.NewDecoder(resp.Body).Decode(&result); err != nil {
		return MediaResult{
			ModerationStatus: "manual_review",
			ModerationScore:  50,
			ModerationReason: "Lỗi giải mã phản hồi AI - chuyển kiểm duyệt thủ công",
			IsSafe:           false,
			Reachable:        false,
		}
	}
	result.Reachable = true
	return result
}

// Aggregate combines text and media moderation outcomes using shared thresholds.
func Aggregate(text TextResult, media MediaResult) AggregateResult {
	finalScore := text.ToxicityScore
	if media.ModerationScore > finalScore {
		finalScore = media.ModerationScore
	}

	if text.ModerationStatus == "blocked" || media.ModerationStatus == "blocked" || finalScore >= BlockScoreThreshold {
		if media.ModerationStatus == "blocked" {
			return AggregateResult{
				IsBlocked: true,
				Score:     finalScore,
				Status:    "blocked",
				Reason:    "Tệp phương tiện vi phạm kiểm duyệt AI: " + media.ModerationReason,
			}
		}
		return AggregateResult{
			IsBlocked: true,
			Score:     finalScore,
			Status:    "blocked",
			Reason:    "Nội dung vi phạm kiểm duyệt AI: " + text.ModerationReason,
		}
	}

	if text.ModerationStatus == "manual_review" || media.ModerationStatus == "manual_review" || finalScore >= ManualReviewScoreThreshold {
		return AggregateResult{
			IsBlocked: false,
			Score:     finalScore,
			Status:    "manual_review",
			Reason:    "Cần kiểm duyệt thủ công do điểm rủi ro trung bình",
		}
	}

	return AggregateResult{
		IsBlocked: false,
		Score:     finalScore,
		Status:    "approved",
		Reason:    "An toàn",
	}
}

// DetectMediaType infers "video" or "image" from the file extension, falling back to fallback or "image".
func DetectMediaType(mediaURL, fallback string) string {
	lowerMedia := strings.ToLower(strings.TrimSpace(mediaURL))
	if strings.HasSuffix(lowerMedia, ".mp4") ||
		strings.HasSuffix(lowerMedia, ".mov") ||
		strings.HasSuffix(lowerMedia, ".webm") ||
		strings.HasSuffix(lowerMedia, ".avi") {
		return "video"
	}
	if lowerMedia != "" && (strings.HasSuffix(lowerMedia, ".jpg") ||
		strings.HasSuffix(lowerMedia, ".jpeg") ||
		strings.HasSuffix(lowerMedia, ".png") ||
		strings.HasSuffix(lowerMedia, ".gif") ||
		strings.HasSuffix(lowerMedia, ".webp")) {
		return "image"
	}
	if fallback == "video" || fallback == "image" {
		return fallback
	}
	return "image"
}

// NormalizeMediaPath strips local gateway origins from uploaded media URLs so
// the database stores platform-independent `/media/<filename>` paths.
func NormalizeMediaPath(raw string) string {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return ""
	}
	for _, origin := range []string{
		"http://localhost:8000",
		"http://127.0.0.1:8000",
		"http://10.0.2.2:8000",
		"http://gateway:8000",
	} {
		if strings.HasPrefix(trimmed, origin+"/media/") {
			return strings.TrimPrefix(trimmed, origin)
		}
	}
	return trimmed
}

// NormalizeMediaInput normalizes either a single media URL or a JSON array of
// media URLs/objects (as sent by the mobile client) and returns the normalized
// payload string along with the extracted list of normalized media URLs.
func NormalizeMediaInput(raw string) (string, []string) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return "", nil
	}

	if strings.HasPrefix(trimmed, "[") {
		var strURLs []string
		if err := json.Unmarshal([]byte(trimmed), &strURLs); err == nil {
			urls := make([]string, 0, len(strURLs))
			for i, u := range strURLs {
				norm := NormalizeMediaPath(u)
				strURLs[i] = norm
				if norm != "" {
					urls = append(urls, norm)
				}
			}
			encoded, err := json.Marshal(strURLs)
			if err == nil {
				return string(encoded), urls
			}
		}

		var objList []map[string]any
		if err := json.Unmarshal([]byte(trimmed), &objList); err == nil {
			urls := make([]string, 0, len(objList))
			for _, obj := range objList {
				if rawURL, ok := obj["url"].(string); ok {
					norm := NormalizeMediaPath(rawURL)
					obj["url"] = norm
					if norm != "" {
						urls = append(urls, norm)
					}
				}
			}
			encoded, err := json.Marshal(objList)
			if err == nil {
				return string(encoded), urls
			}
		}
	}

	norm := NormalizeMediaPath(trimmed)
	if norm == "" {
		return "", nil
	}
	return norm, []string{norm}
}

// CheckMediaList runs CheckMedia across all media URLs and returns the highest-risk
// MediaResult along with the resolved media type ("video" if any item is video).
func (c *Client) CheckMediaList(urls []string, fallbackType string) (MediaResult, string) {
	if len(urls) == 0 {
		return c.CheckMedia("", fallbackType), DetectMediaType("", fallbackType)
	}

	best := MediaResult{
		ModerationStatus: "approved",
		ModerationScore:  0,
		ModerationReason: "An toàn",
		IsSafe:           true,
		Reachable:        true,
	}
	resolvedType := "image"

	for _, u := range urls {
		itemType := DetectMediaType(u, fallbackType)
		if itemType == "video" {
			resolvedType = "video"
		}
		res := c.CheckMedia(u, itemType)
		if res.ModerationScore > best.ModerationScore ||
			(res.ModerationStatus == "blocked" && best.ModerationStatus != "blocked") ||
			(res.ModerationStatus == "manual_review" && best.ModerationStatus == "approved") {
			best = res
		}
		if best.ModerationStatus == "blocked" {
			break
		}
	}
	return best, resolvedType
}
