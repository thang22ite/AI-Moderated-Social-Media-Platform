# --- START OF FILE moderator.py ---
import os
import time
import joblib
import regex
import warnings
from datetime import datetime, timezone
try:
    from supabase import create_client, Client
except ModuleNotFoundError:
    create_client = None
    Client = None

try:
    from sklearn.exceptions import InconsistentVersionWarning
    warnings.filterwarnings("ignore", category=InconsistentVersionWarning)
except Exception:
    pass

# --- Configuration & Env Loading ---
script_dir = os.path.dirname(os.path.abspath(__file__))
project_dir = os.path.dirname(script_dir)  # D:\DoAnTotNghiep
env_file_path = os.path.join(project_dir, 'admin_dashboard', '.env')

supabase_url = ""
supabase_key = ""

# Load from admin_dashboard/.env if exists
if os.path.exists(env_file_path):
    print(f"Loading Supabase credentials from: {env_file_path}")
    with open(env_file_path, 'r') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            if '=' in line:
                key, val = line.split('=', 1)
                key = key.strip()
                val = val.strip().strip('"').strip("'")
                if key == 'VITE_SUPABASE_URL':
                    supabase_url = val
                elif key == 'VITE_SUPABASE_ANON_KEY':
                    supabase_key = val

# Fallback to env variables if not found in file
if not supabase_url:
    supabase_url = os.environ.get("SUPABASE_URL", "")
if not supabase_key:
    supabase_key = os.environ.get("SUPABASE_KEY", os.environ.get("SUPABASE_SERVICE_ROLE_KEY", ""))

supabase_client = None
if supabase_url and supabase_key:
    try:
        print(f"Connecting to Supabase at: {supabase_url}")
        supabase_client = create_client(supabase_url, supabase_key)
    except Exception as e:
        print(f"Failed to connect to Supabase: {e}")
else:
    print("Supabase credentials not set. Standalone Go Microservices mode active.")


# --- Load Model ---
model_filename = 'toxic_comment_model_pipeline.joblib'
model_filepath = os.path.join(script_dir, model_filename)
label_columns = ['toxic', 'severe_toxic', 'obscene', 'threat', 'insult', 'identity_hate']
label_descriptions = {
    'toxic': 'Nội dung độc hại',
    'severe_toxic': 'Nội dung độc hại nghiêm trọng',
    'obscene': 'Ngôn từ tục tĩu',
    'threat': 'Có yếu tố đe dọa',
    'insult': 'Xúc phạm/công kích cá nhân',
    'identity_hate': 'Kỳ thị danh tính',
}

print(f"Loading AI model pipeline from: {model_filepath}")
try:
    model_pipeline = joblib.load(model_filepath)
    print("AI Model loaded successfully.")
except Exception as e:
    print(f"Error loading model: {e}")
    exit(1)

# Preprocessing helper
def preprocess_text(text):
    if not isinstance(text, str):
        return ""
    text = text.lower()
    text = text.replace('_', ' ')
    text = regex.sub(r'[^\p{L}\p{N}\s]', '', text)
    text = regex.sub(r'\s+', ' ', text).strip()
    return text

# Moderate text and calculate score
def moderate_comment(content):
    processed = preprocess_text(content)
    if not processed.strip():
        return False, 0, [], "approved", "An toàn"

    # Predict 0/1 labels
    prediction = model_pipeline.predict([processed])[0]
    is_blocked = any(val == 1 for val in prediction)
    predicted_labels = [label_columns[i] for i, val in enumerate(prediction) if val == 1]

    # Calculate toxicity score using predict_proba if available
    try:
        probabilities = model_pipeline.predict_proba([processed])
        toxic_probabilities = []
        for probability in probabilities:
            if hasattr(probability, '__len__') and len(probability) > 0:
                toxic_probabilities.append(float(probability[0][1]))
        toxicity_score = int(max(toxic_probabilities or [0]) * 100)
    except Exception:
        # Fallback if predict_proba is not supported or fails
        toxicity_score = 90 if is_blocked else 10

    if toxicity_score >= 80 or is_blocked:
        moderation_status = "blocked"
    elif toxicity_score >= 45:
        moderation_status = "manual_review"
    else:
        moderation_status = "approved"

    reason = "An toàn"
    if predicted_labels:
        reason = ", ".join(label_descriptions.get(label, label) for label in predicted_labels)
    elif moderation_status == "manual_review":
        reason = "Cần kiểm duyệt thủ công do điểm rủi ro trung bình"

    return moderation_status == "blocked", toxicity_score, predicted_labels, moderation_status, reason


def create_auto_report(target_type, target_id, reason, score):
    try:
        existing = supabase_client.table("reports") \
            .select("id") \
            .eq("target_type", target_type) \
            .eq("target_id", target_id) \
            .execute()
        if not existing.data:
            supabase_client.table("reports").insert({
                "target_type": target_type,
                "target_id": target_id,
                "reason": reason or "Nội dung vi phạm tiêu chuẩn cộng đồng",
                "description": f"Hệ thống AI tự động phát hiện vi phạm (Độ độc hại: {score}%)",
                "status": "pending",
            }).execute()
            print(f"Auto-report created for {target_type} [{target_id}]")
    except Exception as e:
        print(f"Failed to create auto-report: {e}")


def update_comment_moderation(comment_id, moderation_payload):
    try:
        return supabase_client.table("comments") \
            .update(moderation_payload) \
            .eq("id", comment_id) \
            .execute()
    except Exception as e:
        print(f"Extended moderation columns unavailable, falling back: {e}")
        fallback_payload = {
            "is_blocked": moderation_payload["is_blocked"],
            "toxicity_score": moderation_payload["toxicity_score"],
        }
        return supabase_client.table("comments") \
            .update(fallback_payload) \
            .eq("id", comment_id) \
            .execute()

# --- Worker Loop ---
def run_moderator():
    print("AI Comment Moderator background worker started. Polling Supabase for new comments...")
    print("Press Ctrl+C to stop.")

    while True:
        try:
            # Pick up both old pending rows and rows created by the mobile app.
            response = supabase_client.table("comments") \
                .select("id, content, is_blocked, moderation_status") \
                .or_("is_blocked.is.null,moderation_status.eq.pending") \
                .limit(20) \
                .execute()

            comments_to_process = response.data

            if comments_to_process:
                print(f"Found {len(comments_to_process)} unprocessed comments.")
                for comment in comments_to_process:
                    comment_id = comment['id']
                    content = comment['content'] or ""

                    print(f"Processing comment [{comment_id}]: '{content}'")
                    is_blocked, score, labels, status, reason = moderate_comment(content)

                    # Update comment in Supabase
                    update_response = update_comment_moderation(
                        comment_id,
                        {
                            "is_blocked": is_blocked,
                            "toxicity_score": score,
                            "moderation_labels": labels,
                            "moderation_status": status,
                            "moderation_reason": reason,
                            "moderated_at": datetime.now(timezone.utc).isoformat(),
                        },
                    )

                    # If toxic or flagged for manual review, create auto-report in reports table for Admin Dashboard
                    if is_blocked or status in ["blocked", "manual_review"]:
                        create_auto_report("comment", comment_id, reason, score)

                    result_status = "BLOCKED" if is_blocked else "APPROVED"
                    print(f"Result for [{comment_id}]: Status={result_status}, Score={score}%, Labels={labels}, Reason={reason}")

            time.sleep(2)  # Poll every 2 seconds

        except KeyboardInterrupt:
            print("\nStopping moderator background worker...")
            break
        except Exception as e:
            print(f"Error in moderation loop: {e}")
            time.sleep(5)  # Wait longer before retrying on error

if __name__ == '__main__':
    run_moderator()
# --- END OF FILE moderator.py ---
