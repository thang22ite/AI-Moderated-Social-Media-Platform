import json
import os

import joblib
import pandas as pd
import regex
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    hamming_loss,
    jaccard_score,
)
from sklearn.model_selection import train_test_split
from sklearn.multiclass import OneVsRestClassifier
from sklearn.naive_bayes import MultinomialNB
from sklearn.pipeline import Pipeline


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DATASET_PATH = os.path.join(SCRIPT_DIR, "translated_toxic_comment.csv")
MODEL_PATH = os.path.join(SCRIPT_DIR, "toxic_comment_model_pipeline.joblib")
METRICS_PATH = os.path.join(SCRIPT_DIR, "model_metrics.json")
REPORT_PATH = os.path.join(SCRIPT_DIR, "classification_report.txt")

LABEL_COLUMNS = [
    "toxic",
    "severe_toxic",
    "obscene",
    "threat",
    "insult",
    "identity_hate",
]


def preprocess_text(text):
    if not isinstance(text, str):
        return ""
    text = text.lower()
    text = text.replace("_", " ")
    text = regex.sub(r"[^\p{L}\p{N}\s]", "", text)
    text = regex.sub(r"\s+", " ", text).strip()
    return text


def main():
    print(f"Loading dataset: {DATASET_PATH}")
    df = pd.read_csv(DATASET_PATH)
    print(f"Total samples: {len(df)}")

    df["translated_comment_text"] = df["translated_comment_text"].fillna("")
    df["comment_cleaned"] = df["translated_comment_text"].apply(preprocess_text)

    x = df["comment_cleaned"]
    y = df[LABEL_COLUMNS]
    mask = y.notnull().all(axis=1)
    x = x[mask]
    y = y[mask]

    x_train, x_test, y_train, y_test = train_test_split(
        x,
        y,
        test_size=0.2,
        random_state=42,
    )

    model_pipeline = Pipeline(
        [
            ("tfidf", TfidfVectorizer(ngram_range=(1, 2), max_features=5000)),
            ("classifier", OneVsRestClassifier(MultinomialNB())),
        ]
    )

    print("Training model...")
    model_pipeline.fit(x_train, y_train)
    print("Training completed.")

    y_pred = model_pipeline.predict(x_test)
    subset_accuracy = accuracy_score(y_test, y_pred)
    h_loss = hamming_loss(y_test, y_pred)
    jaccard_samples = jaccard_score(y_test, y_pred, average="samples")
    jaccard_weighted = jaccard_score(y_test, y_pred, average="weighted")
    report = classification_report(
        y_test,
        y_pred,
        target_names=LABEL_COLUMNS,
        zero_division=0,
    )

    metrics = {
        "model_name": "TF-IDF + One-vs-Rest Multinomial Naive Bayes",
        "dataset": os.path.basename(DATASET_PATH),
        "total_samples": int(len(df)),
        "usable_samples": int(len(x)),
        "train_samples": int(len(x_train)),
        "test_samples": int(len(x_test)),
        "subset_accuracy": float(subset_accuracy),
        "hamming_loss": float(h_loss),
        "jaccard_samples": float(jaccard_samples),
        "jaccard_weighted": float(jaccard_weighted),
        "labels": LABEL_COLUMNS,
        "label_distribution": {
            label: int(y[label].sum()) for label in LABEL_COLUMNS
        },
    }

    joblib.dump(model_pipeline, MODEL_PATH)
    with open(METRICS_PATH, "w", encoding="utf-8") as metrics_file:
        json.dump(metrics, metrics_file, ensure_ascii=False, indent=2)
    with open(REPORT_PATH, "w", encoding="utf-8") as report_file:
        report_file.write(report)

    print(report)
    print(f"Saved model: {MODEL_PATH}")
    print(f"Saved metrics: {METRICS_PATH}")
    print(f"Saved classification report: {REPORT_PATH}")


if __name__ == "__main__":
    main()
