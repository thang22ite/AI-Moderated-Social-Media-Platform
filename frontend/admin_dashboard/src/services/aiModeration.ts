import { apiRequest } from './apiClient';

export interface AiMetrics {
  model_name: string;
  subset_accuracy: number;
  hamming_loss: number;
  jaccard_weighted: number;
  train_samples: number;
  test_samples: number;
  label_distribution: {
    label: string;
    count: number;
  }[];
}

export const getAiMetrics = async (): Promise<AiMetrics> => {
  return apiRequest<AiMetrics>('/ai/metrics', { method: 'GET' });
};

export interface AiPredictionResult {
  predictions: Record<string, number>;
  labels: string[];
  toxicity_score: number;
  moderation_status: 'approved' | 'manual_review' | 'blocked';
  moderation_reason: string;
}

export const predictComment = async (comment: string): Promise<AiPredictionResult> => {
  return apiRequest<AiPredictionResult>('/ai/predict', {
    method: 'POST',
    body: JSON.stringify({ comment }),
  });
};
