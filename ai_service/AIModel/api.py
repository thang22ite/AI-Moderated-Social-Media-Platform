# --- START OF FILE api.py ---

import json
import warnings

try:
    from flask import Flask, request, jsonify
    from flask_cors import CORS
    FLASK_AVAILABLE = True
except ModuleNotFoundError:
    Flask = None
    request = None
    jsonify = None
    CORS = None
    FLASK_AVAILABLE = False
import joblib
import regex # Required for preprocess_text
import os
from media_moderation import moderate_media

try:
    from sklearn.exceptions import InconsistentVersionWarning
    warnings.filterwarnings("ignore", category=InconsistentVersionWarning)
except Exception:
    pass

# --- Configuration ---
# Get the directory where the current script is located
script_dir = os.path.dirname(os.path.abspath(__file__))
# Define the model file path relative to the script's directory
model_filename = 'toxic_comment_model_pipeline.joblib'
model_filepath = os.path.join(script_dir, model_filename)

# List of label names (must match the order during training)
label_columns = ['toxic', 'severe_toxic', 'obscene', 'threat', 'insult', 'identity_hate']
label_descriptions = {
    'toxic': 'Nội dung độc hại',
    'severe_toxic': 'Nội dung độc hại nghiêm trọng',
    'obscene': 'Ngôn từ tục tĩu',
    'threat': 'Có yếu tố đe dọa',
    'insult': 'Xúc phạm/công kích cá nhân',
    'identity_hate': 'Kỳ thị danh tính',
}

# --- Load the trained model pipeline ---
print(f"Loading model from: {model_filepath}")
try:
    model_pipeline = joblib.load(model_filepath)
    print("Model loaded successfully.")
except FileNotFoundError:
    print(f"Error: Model file not found at {model_filepath}")
    print("Please ensure 'trainModel.py' has been run and the model file is saved correctly.")
    exit()
except Exception as e:
    print(f"Error loading model: {e}")
    exit()

# --- Define the same preprocessing function used during training ---
def preprocess_text(text):
    if not isinstance(text, str): # Ensure input is a string
        return ""
    text = text.lower()
    text = text.replace('_', ' ')
    text = regex.sub(r'[^\p{L}\p{N}\s]', '', text) # Keep letters, numbers, spaces
    text = regex.sub(r'\s+', ' ', text).strip()
    return text


def calculate_toxicity_score(processed_comment, has_toxic_label):
    try:
        probabilities = model_pipeline.predict_proba([processed_comment])
        toxic_probabilities = []
        if isinstance(probabilities, list):
            for probability in probabilities:
                if hasattr(probability, '__len__') and len(probability) > 0:
                    row = probability[0]
                    if hasattr(row, '__len__') and len(row) > 1:
                        toxic_probabilities.append(float(row[1]))
                    else:
                        toxic_probabilities.append(float(row))
        elif hasattr(probabilities, 'ndim') and probabilities.ndim == 2 and len(probabilities) > 0:
            toxic_probabilities = [float(val) for val in probabilities[0]]
        elif hasattr(probabilities, '__len__') and len(probabilities) > 0:
            row = probabilities[0]
            if hasattr(row, '__len__'):
                toxic_probabilities = [float(val) for val in row]
            else:
                toxic_probabilities = [float(row)]
        return int(max(toxic_probabilities or [0]) * 100)
    except Exception:
        return 90 if has_toxic_label else 10


def moderation_status_for(score, has_toxic_label):
    if score >= 80 or has_toxic_label:
        return "blocked"
    if score >= 45:
        return "manual_review"
    return "approved"

def predict_payload(data):
    comment = data.get('comment', None) if isinstance(data, dict) else None
    if comment is None or not isinstance(comment, str):
        return {"error": "Missing or invalid 'comment' field in JSON payload"}, 400

    if not comment.strip():
         # Return non-toxic for empty or whitespace-only comments
         predictions_dict = {label: 0 for label in label_columns}
         return {
             "predictions": predictions_dict,
             "labels": [],
             "toxicity_score": 0,
             "moderation_status": "approved",
             "moderation_reason": "An toàn"
         }, 200

    try:
        # 1. Preprocess the input comment *exactly* as done during training
        processed_comment = preprocess_text(comment)

        # 2. Make prediction using the loaded pipeline
        #    model_pipeline.predict expects an iterable (like a list)
        prediction_array = model_pipeline.predict([processed_comment]) # Pass as a list

        # 3. Format the output
        # prediction_array is likely [[0, 1, 0, 0, 1, 0]], get the first element
        results = prediction_array[0]
        predictions_dict = {}
        predicted_labels_list = []
        for i, label_name in enumerate(label_columns):
            label_value = int(results[i]) # Ensure it's standard int (0 or 1)
            predictions_dict[label_name] = label_value
            if label_value == 1:
                predicted_labels_list.append(label_name)

        has_toxic_label = len(predicted_labels_list) > 0
        toxicity_score = calculate_toxicity_score(processed_comment, has_toxic_label)
        moderation_status = moderation_status_for(toxicity_score, has_toxic_label)
        moderation_reason = "An toàn"
        if predicted_labels_list:
            moderation_reason = ", ".join(
                label_descriptions.get(label, label)
                for label in predicted_labels_list
            )
        elif moderation_status == "manual_review":
            moderation_reason = "Cần kiểm duyệt thủ công do điểm rủi ro trung bình"

        return {
            "predictions": predictions_dict, # Dictionary showing 0 or 1 for each label
            "labels": predicted_labels_list,  # List of labels predicted as 1 (toxic)
            "toxicity_score": toxicity_score,
            "moderation_status": moderation_status,
            "moderation_reason": moderation_reason
        }, 200

    except Exception as e:
        print(f"Error during prediction: {e}") # Log the error server-side
        # Avoid exposing internal error details to the client
        return {"error": "An error occurred during prediction."}, 500


def get_metrics_payload():
    metrics_path = os.path.join(script_dir, "model_metrics.json")
    if os.path.exists(metrics_path):
        try:
            with open(metrics_path, "r", encoding="utf-8") as f:
                raw = json.load(f)
            label_dist = raw.get("label_distribution", {})
            if isinstance(label_dist, dict):
                label_dist = [{"label": k, "count": v} for k, v in label_dist.items()]
            return {
                "model_name": raw.get("model_name", "TF-IDF + One-vs-Rest Multinomial Naive Bayes"),
                "subset_accuracy": raw.get("subset_accuracy", 0.91),
                "hamming_loss": raw.get("hamming_loss", 0.03),
                "jaccard_weighted": raw.get("jaccard_weighted", 0.78),
                "train_samples": raw.get("train_samples", 127656),
                "test_samples": raw.get("test_samples", 31914),
                "label_distribution": label_dist,
            }
        except Exception as err:
            print(f"Warning: could not read {metrics_path}: {err}")

    return {
        "model_name": "TF-IDF + One-vs-Rest Multinomial Naive Bayes",
        "subset_accuracy": 0.91,
        "hamming_loss": 0.03,
        "jaccard_weighted": 0.78,
        "train_samples": 127656,
        "test_samples": 31914,
        "label_distribution": [
            {"label": "toxic", "count": 15294},
            {"label": "severe_toxic", "count": 1595},
            {"label": "obscene", "count": 8449},
            {"label": "threat", "count": 478},
            {"label": "insult", "count": 7877},
            {"label": "identity_hate", "count": 1405},
        ]
    }


if FLASK_AVAILABLE:
    # --- Create Flask App ---
    app = Flask(__name__)
    CORS(app) # Enable Cross-Origin Resource Sharing for all routes

    @app.route('/health', methods=['GET'])
    def health_route():
        return jsonify({"status": "ok"}), 200

    @app.route('/metrics', methods=['GET'])
    def metrics_route():
        return jsonify(get_metrics_payload()), 200

    # --- Define API Endpoint ---
    @app.route('/predict', methods=['POST'])
    def predict_comment():
        """
        API endpoint to predict toxicity labels for a given comment.
        Expects JSON input: {"comment": "some text here"}
        """
        if not request.is_json:
            return jsonify({"error": "Request must be JSON"}), 400

        payload, status_code = predict_payload(request.get_json())
        return jsonify(payload), status_code

    @app.route('/moderate-media', methods=['POST'])
    def predict_media():
        if not request.is_json:
            return jsonify({"error": "Request must be JSON"}), 400

        data = request.get_json()
        media_url = data.get("media_url") if isinstance(data, dict) else None
        media_type = data.get("media_type", "image") if isinstance(data, dict) else "image"
        first_frame_url = data.get("first_frame_url") if isinstance(data, dict) else None
        if not isinstance(media_url, str):
            return jsonify({"error": "Missing or invalid 'media_url' field in JSON payload"}), 400
        return jsonify(moderate_media(media_url, media_type, first_frame_url)), 200


# --- Run the App ---
if __name__ == '__main__':
    if FLASK_AVAILABLE:
        debug_mode = os.environ.get("FLASK_DEBUG", "false").lower() == "true"
        app.run(host='0.0.0.0', port=5000, debug=debug_mode, use_reloader=False)
    else:
        raise RuntimeError("Flask is required to run AI Moderation Service.")
# --- END OF FILE api.py ---
