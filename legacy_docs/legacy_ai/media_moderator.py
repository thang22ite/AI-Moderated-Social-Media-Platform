import os
import time
from datetime import datetime, timezone

from media_moderation import extract_media_items, moderate_media

# Standalone AI Moderation Mode for Go Microservices Architecture
supabase_client = None



def _save_media_result(target_type, target_id, item, result):
    if supabase_client is None:
        return
    payload = {
        "target_type": target_type,
        "target_id": target_id,
        "media_url": item["media_url"],
        "media_type": item["media_type"],
        "moderation_status": result["moderation_status"],
        "moderation_score": result["moderation_score"],
        "moderation_labels": result["moderation_labels"],
        "moderation_reason": result["moderation_reason"],
        "raw_result": result,
        "moderated_at": datetime.now(timezone.utc).isoformat(),
    }
    attempts = [
        payload,
        {key: value for key, value in payload.items() if key not in ("raw_result",)},
        {key: value for key, value in payload.items() if key not in ("raw_result", "moderation_labels")},
    ]
    for attempt in attempts:
        try:
            supabase_client.table("media_moderation_results").upsert(
                attempt,
                on_conflict="target_type,target_id,media_url",
            ).execute()
            return
        except Exception as error:
            last_error = error
    print(f"Could not save media_moderation_results row: {last_error}")


def _aggregate_results(results):
    if not results:
        return {
            "is_blocked": True,
            "moderation_score": 80,
            "moderation_labels": ["missing_media"],
            "moderation_status": "blocked",
            "moderation_reason": "No media found for moderation",
        }

    score = max(result["moderation_score"] for result in results)
    labels = sorted({label for result in results for label in result["moderation_labels"]})
    if any(result["moderation_status"] == "blocked" for result in results):
        status = "blocked"
    elif any(result["moderation_status"] == "manual_review" for result in results):
        status = "manual_review"
    else:
        status = "approved"

    reasons = [result["moderation_reason"] for result in results if result["moderation_reason"]]
    return {
        "is_blocked": status == "blocked",
        "moderation_score": score,
        "moderation_labels": labels,
        "moderation_status": status,
        "moderation_reason": "; ".join(sorted(set(reasons)))[:500],
        "moderated_at": datetime.now(timezone.utc).isoformat(),
    }


def _update_target(target_type, target_id, payload):
    table = "stories" if target_type == "story" else "posts"
    if supabase_client is None:
        print(f"Standalone Go Microservices mode: moderation update for {table}.{target_id} acknowledged.")
        return payload

    attempts = [
        payload,
        {key: value for key, value in payload.items() if key != "moderation_labels"},
        {
            "is_blocked": payload["is_blocked"],
            "moderation_score": payload["moderation_score"],
            "moderation_status": payload["moderation_status"],
            "moderation_reason": payload["moderation_reason"],
            "moderated_at": payload.get("moderated_at"),
        },
        {
            "is_blocked": payload["is_blocked"],
            "moderation_status": payload["moderation_status"],
            "moderation_reason": payload["moderation_reason"],
        },
    ]
    for attempt in attempts:
        clean_attempt = {key: value for key, value in attempt.items() if value is not None}
        try:
            supabase_client.table(table).update(clean_attempt).eq("id", target_id).execute()
            return clean_attempt
        except Exception as error:
            last_error = error
    raise RuntimeError(f"Could not update {table}.{target_id}: {last_error}")


def update_target_moderation(target_type, target_id, payload):
    return _update_target(target_type, target_id, payload)


def _process_record(target_type, record):
    target_id = record["id"]
    items = extract_media_items(target_type, record)
    print(f"Moderating {target_type} {target_id} with {len(items)} media item(s)")

    results = []
    for item in items:
        result = moderate_media(
            item["media_url"],
            item["media_type"],
            item.get("first_frame_url"),
        )
        results.append(result)
        _save_media_result(target_type, target_id, item, result)

    payload = _aggregate_results(results)
    saved_payload = _update_target(target_type, target_id, payload)
    print(
        f"{target_type} {target_id}: {payload['moderation_status']} "
        f"score={payload['moderation_score']} labels={payload['moderation_labels']}"
    )
    return saved_payload


def process_target(target_type, target_id):
    table = "stories" if target_type == "story" else "posts"
    response = supabase_client.table(table).select("*").eq("id", target_id).limit(1).execute()
    if not response.data:
        raise RuntimeError(f"{table}.{target_id} was not found or cannot be read")
    return _process_record(target_type, response.data[0])


def _fetch_pending(table):
    return (
        supabase_client.table(table)
        .select("*")
        .or_("moderation_status.eq.pending,moderation_status.is.null")
        .limit(20)
        .execute()
        .data
    )


def run_media_moderator():
    print("AI media moderator worker started. Press Ctrl+C to stop.")
    while True:
        try:
            for post in _fetch_pending("posts"):
                _process_record("post", post)
            for story in _fetch_pending("stories"):
                _process_record("story", story)
            time.sleep(5)
        except KeyboardInterrupt:
            print("\nStopping media moderator worker...")
            break
        except Exception as error:
            print(f"Error in media moderation loop: {error}")
            time.sleep(8)


if __name__ == "__main__":
    run_media_moderator()
