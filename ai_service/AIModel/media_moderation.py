import ipaddress
import json
import mimetypes
import os
import re
import socket
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path


RISK_KEYWORDS = {
    "adult": 80,
    "porn": 95,
    "sex": 85,
    "nude": 90,
    "naked": 90,
    "nsfw": 90,
    "violent": 80,
    "violence": 80,
    "blood": 75,
    "weapon": 70,
    "gun": 75,
    "knife": 75,
    "kill": 80,
    "drug": 75,
    "cocaine": 85,
    "suicide": 90,
}

SAFE_IMAGE_TYPES = ("image/jpeg", "image/png", "image/webp", "image/gif")
SAFE_VIDEO_TYPES = ("video/mp4", "video/quicktime", "video/webm", "video/ogg")

EXPLICIT_NUDENET_CLASSES = {
    "FEMALE_BREAST_EXPOSED",
    "FEMALE_GENITALIA_EXPOSED",
    "MALE_GENITALIA_EXPOSED",
    "ANUS_EXPOSED",
    "BUTTOCKS_EXPOSED",
}

SUGGESTIVE_NUDENET_CLASSES = {
    "BELLY_EXPOSED",
    "ARMPITS_EXPOSED",
    "FEET_EXPOSED",
}

MAX_IMAGE_BYTES = 12 * 1024 * 1024
MAX_VIDEO_BYTES = 120 * 1024 * 1024
VIDEO_FRAME_COUNT = 8

_NUDENET_DETECTOR = None
_NUDENET_IMPORT_ERROR = None


def _normalize_text(value):
    if not isinstance(value, str):
        return ""
    decoded = urllib.parse.unquote(value).lower()
    return re.sub(r"[^a-z0-9]+", " ", decoded)


def _resolve_local_upload_path(url):
    """Resolve /media/<filename> URLs (relative or localhost/10.0.2.2) to local UPLOAD_DIR file if present."""
    if not url or not isinstance(url, str):
        return None
    parsed = urllib.parse.urlparse(url)
    path = parsed.path if parsed.scheme else url
    if not path.startswith("/media/"):
        return None
    filename = Path(path).name
    if not filename:
        return None
    upload_dir = Path(os.environ.get("UPLOAD_DIR", "/app/uploads"))
    candidate = upload_dir / filename
    if candidate.is_file():
        return str(candidate)
    return None


def _normalize_media_url(url):
    """Rewrite relative /media/... URLs to internal gateway URL when local file is unavailable."""
    if not url or not isinstance(url, str):
        return url
    if url.startswith("/media/"):
        gateway_url = os.environ.get("GATEWAY_INTERNAL_URL", "http://gateway:8000").rstrip("/")
        return f"{gateway_url}{url}"
    return url


def _validate_safe_url(url):
    """Reject internal/private/loopback/link-local hosts to prevent SSRF, except configured internal gateway."""
    if not url or not url.startswith(("http://", "https://")):
        raise ValueError("media_url must be an http(s) URL")
    parsed = urllib.parse.urlparse(url)
    host = (parsed.hostname or "").strip().lower()
    if not host:
        raise ValueError("media_url missing hostname")

    gateway_url = os.environ.get("GATEWAY_INTERNAL_URL", "http://gateway:8000").rstrip("/")
    gateway_host = (urllib.parse.urlparse(gateway_url).hostname or "").strip().lower()
    if host == gateway_host and host != "":
        return

    if host in ("localhost", "127.0.0.1", "::1", "0.0.0.0", "169.254.169.254") or host.endswith(".local"):
        raise ValueError("disallowed internal host in media_url")

    try:
        infos = socket.getaddrinfo(host, None)
    except socket.gaierror as exc:
        raise ValueError(f"cannot resolve host: {exc}") from exc

    for info in infos:
        ip_str = info[4][0].split("%")[0]
        ip_obj = ipaddress.ip_address(ip_str)
        if ip_obj.is_private or ip_obj.is_loopback or ip_obj.is_link_local or ip_obj.is_multicast or ip_obj.is_reserved:
            raise ValueError("disallowed private or reserved IP in media_url")


def _fetch_content_type(url):
    local_path = _resolve_local_upload_path(url)
    if local_path:
        guessed, _ = mimetypes.guess_type(local_path)
        return (guessed or "").lower()
    url = _normalize_media_url(url)
    if not url or not url.startswith(("http://", "https://")):
        return ""
    try:
        _validate_safe_url(url)
        request = urllib.request.Request(url, method="HEAD")
        request.add_header("User-Agent", "InstaCloneModeration/1.0")
        with urllib.request.urlopen(request, timeout=8) as response:
            return response.headers.get("content-type", "").split(";")[0].lower()
    except Exception:
        return ""


def _keyword_score(*values):
    combined = " ".join(_normalize_text(value) for value in values)
    score = 0
    labels = []
    for keyword, value in RISK_KEYWORDS.items():
        if re.search(rf"\b{re.escape(keyword)}\b", combined):
            score = max(score, value)
            labels.append(keyword)
    return score, labels


def _status_for_score(score):
    if score >= 80:
        return "blocked"
    if score >= 45:
        return "manual_review"
    return "approved"


def _suffix_for(url, content_type, default_suffix):
    suffix = Path(urllib.parse.urlparse(url).path).suffix
    if suffix:
        return suffix
    guessed = mimetypes.guess_extension(content_type or "")
    return guessed or default_suffix


def _download_to_temp(url, content_type="", max_bytes=MAX_IMAGE_BYTES, default_suffix=".bin"):
    _validate_safe_url(url)

    request = urllib.request.Request(url)
    request.add_header("User-Agent", "InstaCloneModeration/1.0")
    suffix = _suffix_for(url, content_type, default_suffix)
    output = tempfile.NamedTemporaryFile(delete=False, suffix=suffix)
    bytes_read = 0
    try:
        with output:
            with urllib.request.urlopen(request, timeout=20) as response:
                while True:
                    chunk = response.read(1024 * 256)
                    if not chunk:
                        break
                    bytes_read += len(chunk)
                    if bytes_read > max_bytes:
                        raise ValueError("media file is too large for local moderation")
                    output.write(chunk)
        return output.name
    except Exception:
        try:
            os.unlink(output.name)
        except OSError:
            pass
        raise


def _get_nudenet_detector():
    global _NUDENET_DETECTOR, _NUDENET_IMPORT_ERROR
    if os.environ.get("MEDIA_MODERATION_ENABLE_NUDENET", "1") == "0":
        return None, "NudeNet disabled by MEDIA_MODERATION_ENABLE_NUDENET=0"
    if _NUDENET_DETECTOR is not None:
        return _NUDENET_DETECTOR, None
    if _NUDENET_IMPORT_ERROR is not None:
        return None, _NUDENET_IMPORT_ERROR
    try:
        from nudenet import NudeDetector

        _NUDENET_DETECTOR = NudeDetector()
        return _NUDENET_DETECTOR, None
    except Exception as error:
        _NUDENET_IMPORT_ERROR = str(error)
        return None, _NUDENET_IMPORT_ERROR


def _score_nudenet_detection(detection):
    class_name = str(detection.get("class", "")).upper()
    confidence = float(detection.get("score", 0))
    score = int(confidence * 100)
    if class_name in EXPLICIT_NUDENET_CLASSES:
        return max(score, 80), class_name.lower()
    if class_name in SUGGESTIVE_NUDENET_CLASSES and score >= 65:
        return max(score, 45), class_name.lower()
    return 0, ""


def _moderate_image_file(image_path):
    detector, error = _get_nudenet_detector()
    if detector is not None:
        detections = detector.detect(image_path) or []
        scores = []
        labels = []
        for detection in detections:
            score, label = _score_nudenet_detection(detection)
            if score:
                scores.append(score)
                labels.append(label)
        return {
            "score": max(scores or [0]),
            "labels": sorted(set(labels)),
            "provider": "nudenet",
            "raw": detections,
        }

    fallback = _skin_exposure_fallback(image_path)
    fallback["provider"] = "skin_tone_fallback"
    fallback["model_error"] = error
    return fallback


def _skin_exposure_fallback(image_path):
    try:
        from PIL import Image

        image = Image.open(image_path).convert("RGB")
        image.thumbnail((256, 256))
        pixels = list(image.getdata())
        if not pixels:
            return {"score": 0, "labels": [], "raw": {"skin_ratio": 0}}

        skin_pixels = 0
        for red, green, blue in pixels:
            max_channel = max(red, green, blue)
            min_channel = min(red, green, blue)
            if red > 95 and green > 40 and blue > 20 and max_channel - min_channel > 15 and red > green and red > blue:
                skin_pixels += 1
        ratio = skin_pixels / len(pixels)
        if ratio >= 0.45:
            return {"score": 55, "labels": ["skin_exposure_review"], "raw": {"skin_ratio": ratio}}
        if ratio >= 0.32:
            return {"score": 45, "labels": ["skin_exposure_review"], "raw": {"skin_ratio": ratio}}
        return {"score": 0, "labels": [], "raw": {"skin_ratio": ratio}}
    except Exception as error:
        return {
            "score": 45,
            "labels": ["image_model_unavailable"],
            "raw": {"error": str(error)},
        }


def _moderate_image_url(media_url, content_type="", source="image"):
    local_path = _resolve_local_upload_path(media_url)
    should_cleanup = local_path is None
    image_path = local_path or _download_to_temp(
        _normalize_media_url(media_url),
        content_type=content_type,
        max_bytes=MAX_IMAGE_BYTES,
        default_suffix=".jpg",
    )
    try:
        result = _moderate_image_file(image_path)
        result["source"] = source
        return result
    finally:
        if should_cleanup:
            try:
                os.unlink(image_path)
            except OSError:
                pass


def _extract_video_frames(video_path, frame_count=VIDEO_FRAME_COUNT):
    try:
        import cv2
    except Exception as error:
        raise RuntimeError(f"OpenCV is not installed: {error}") from error

    capture = cv2.VideoCapture(video_path)
    if not capture.isOpened():
        raise RuntimeError("Cannot open video file")

    total_frames = int(capture.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
    if total_frames <= 0:
        total_frames = frame_count

    indexes = sorted(
        {
            int(total_frames * position / max(frame_count - 1, 1))
            for position in range(frame_count)
        }
    )
    frame_paths = []
    try:
        for index in indexes:
            capture.set(cv2.CAP_PROP_POS_FRAMES, min(index, max(total_frames - 1, 0)))
            ok, frame = capture.read()
            if not ok or frame is None:
                continue
            frame_file = tempfile.NamedTemporaryFile(delete=False, suffix=".jpg")
            frame_file.close()
            cv2.imwrite(frame_file.name, frame)
            frame_paths.append(frame_file.name)
        return frame_paths
    finally:
        capture.release()


def _moderate_video_url(media_url, content_type="", first_frame_url=None):
    local_path = _resolve_local_upload_path(media_url)
    should_cleanup = local_path is None
    video_path = local_path or _download_to_temp(
        _normalize_media_url(media_url),
        content_type=content_type,
        max_bytes=MAX_VIDEO_BYTES,
        default_suffix=".mp4",
    )
    frame_results = []
    frame_paths = []
    try:
        frame_paths = _extract_video_frames(video_path)
        if not frame_paths and first_frame_url:
            frame_result = _moderate_image_url(first_frame_url, source="first_frame")
            frame_results.append(frame_result)
        for frame_index, frame_path in enumerate(frame_paths):
            result = _moderate_image_file(frame_path)
            result["source"] = f"frame_{frame_index}"
            frame_results.append(result)
    finally:
        for frame_path in frame_paths:
            try:
                os.unlink(frame_path)
            except OSError:
                pass
        if should_cleanup:
            try:
                os.unlink(video_path)
            except OSError:
                pass

    if not frame_results:
        return {
            "score": 45,
            "labels": ["video_frame_extraction_unavailable"],
            "provider": "video_frame_sampler",
            "raw": [],
        }

    score = max(result["score"] for result in frame_results)
    labels = sorted({label for result in frame_results for label in result["labels"]})
    providers = sorted({result.get("provider", "unknown") for result in frame_results})
    return {
        "score": score,
        "labels": labels,
        "provider": "video_frames:" + ",".join(providers),
        "raw": frame_results,
    }


def moderate_media(media_url, media_type="image", first_frame_url=None):
    media_type = "video" if media_type == "video" else "image"
    content_type = _fetch_content_type(media_url)
    first_frame_content_type = _fetch_content_type(first_frame_url) if first_frame_url else ""

    score, labels = _keyword_score(media_url, first_frame_url or "")
    raw_result = {}
    provider = "url_heuristic"

    expected_types = SAFE_VIDEO_TYPES if media_type == "video" else SAFE_IMAGE_TYPES
    if content_type and not content_type.startswith(expected_types):
        score = max(score, 55)
        labels.append("content_type_mismatch")

    if media_type == "video" and first_frame_url and first_frame_content_type:
        if not first_frame_content_type.startswith(SAFE_IMAGE_TYPES):
            score = max(score, 55)
            labels.append("first_frame_mismatch")

    if not media_url:
        score = max(score, 80)
        labels.append("missing_media_url")
    else:
        try:
            model_result = (
                _moderate_video_url(media_url, content_type, first_frame_url)
                if media_type == "video"
                else _moderate_image_url(media_url, content_type)
            )
            score = max(score, model_result["score"])
            labels.extend(model_result["labels"])
            provider = model_result["provider"]
            raw_result = model_result["raw"]
        except Exception as error:
            score = max(score, 45)
            labels.append("media_model_error")
            provider = "model_error"
            raw_result = {"error": str(error)}

    labels = sorted(set(labels))
    status = _status_for_score(score)

    if labels:
        reason = "Flagged by media moderation: " + ", ".join(labels)
    elif status == "manual_review":
        reason = "Medium-risk media requires manual review"
    else:
        reason = "Media passed automated checks"

    return {
        "is_safe": status == "approved",
        "media_type": media_type,
        "moderation_status": status,
        "moderation_score": score,
        "moderation_labels": labels,
        "moderation_reason": reason,
        "content_type": content_type,
        "first_frame_content_type": first_frame_content_type,
        "provider": provider,
        "raw_result": raw_result,
    }
