package moderation

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
)

// RemoveUploadedMediaFiles deletes local files under UPLOAD_DIR referenced by a media string or JSON payload.
func RemoveUploadedMediaFiles(raw string) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return
	}
	uploadDir := os.Getenv("UPLOAD_DIR")
	if uploadDir == "" {
		uploadDir = "./uploads"
	}

	var urls []string
	if strings.HasPrefix(trimmed, "[") {
		var strItems []string
		if err := json.Unmarshal([]byte(trimmed), &strItems); err == nil {
			for _, u := range strItems {
				if u != "" {
					urls = append(urls, u)
				}
			}
		} else {
			var items []map[string]interface{}
			if err := json.Unmarshal([]byte(trimmed), &items); err == nil {
				for _, item := range items {
					if u, ok := item["url"].(string); ok && u != "" {
						urls = append(urls, u)
					}
					if ff, ok := item["first_frame_url"].(string); ok && ff != "" {
						urls = append(urls, ff)
					}
				}
			}
		}
	} else if strings.HasPrefix(trimmed, "{") {
		var item map[string]interface{}
		if err := json.Unmarshal([]byte(trimmed), &item); err == nil {
			if u, ok := item["url"].(string); ok && u != "" {
				urls = append(urls, u)
			}
			if ff, ok := item["first_frame_url"].(string); ok && ff != "" {
				urls = append(urls, ff)
			}
		}
	} else {
		urls = append(urls, trimmed)
	}

	for _, u := range urls {
		idx := strings.Index(u, "/media/")
		if idx == -1 {
			continue
		}
		filename := filepath.Base(u[idx+len("/media/"):])
		if filename != "" && filename != "." && filename != ".." {
			_ = os.Remove(filepath.Join(uploadDir, filename))
		}
	}
}
