import React, { useEffect, useState } from 'react';
import {
  Alert,
  Box,
  Button,
  Chip,
  Grid,
  LinearProgress,
  Paper,
  Stack,
  TextField,
  Typography,
} from '@mui/material';
import { Psychology, Send } from '@mui/icons-material';
import {
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { getAiMetrics, predictComment } from '../services/aiModeration';
import type { AiMetrics, AiPredictionResult } from '../services/aiModeration';

const statusText = {
  approved: 'Được duyệt',
  manual_review: 'Cần duyệt tay',
  blocked: 'Bị chặn',
};

export const AIEvaluation: React.FC = () => {
  const [metrics, setMetrics] = useState<AiMetrics | null>(null);
  const [metricsLoading, setMetricsLoading] = useState<boolean>(true);
  const [metricsError, setMetricsError] = useState<string>('');
  const [comment, setComment] = useState('Bạn thật phiền phức và khó chịu.');
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<AiPredictionResult | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    const fetchMetrics = async () => {
      try {
        setMetricsLoading(true);
        const data = await getAiMetrics();
        if (data) {
          setMetrics(data);
          setMetricsError('');
        }
      } catch {
        setMetrics(null);
        setMetricsError('Không thể kết nối đến AI Service để lấy thông số mô hình thực tế. Vui lòng đảm bảo Gateway (:8000) và container ai_service (:5000) đang chạy.');
      } finally {
        setMetricsLoading(false);
      }
    };

    fetchMetrics();
  }, []);

  const runPrediction = async () => {
    setLoading(true);
    setError('');
    try {
      const prediction = await predictComment(comment);
      setResult(prediction);
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Không thể gọi AI API.');
      setResult(null);
    } finally {
      setLoading(false);
    }
  };

  const scoreColor = !result
    ? 'default'
    : result.moderation_status === 'blocked'
      ? 'error'
      : result.moderation_status === 'manual_review'
        ? 'warning'
        : 'success';

  return (
    <Box>
      <Box sx={{ mb: 4 }}>
        <Typography variant="h4" sx={{ fontWeight: 700, mb: 1 }}>
          Đánh giá mô hình AI
        </Typography>
        <Typography variant="body2" color="text.secondary">
          Theo dõi thông số huấn luyện {metrics?.model_name ? `(${metrics.model_name})` : ''} và thử dự đoán bình luận trực tiếp qua API Flask.
        </Typography>
      </Box>

      {metricsLoading && <LinearProgress sx={{ mb: 3 }} />}
      {metricsError && (
        <Alert severity="warning" sx={{ mb: 3 }}>
          {metricsError}
        </Alert>
      )}

      {metrics && (
        <Grid container spacing={3} sx={{ mb: 3 }}>
          {[
            { label: 'Subset Accuracy', value: `${Math.round(metrics.subset_accuracy * 100)}%` },
            { label: 'Hamming Loss', value: metrics.hamming_loss.toFixed(3) },
            { label: 'Jaccard Weighted', value: metrics.jaccard_weighted.toFixed(2) },
            { label: 'Tập kiểm thử', value: metrics.test_samples.toLocaleString('vi-VN') },
          ].map((metric) => (
            <Grid size={{ xs: 12, sm: 6, md: 3 }} key={metric.label}>
              <Paper sx={{ p: 3, height: '100%' }}>
                <Typography variant="body2" color="text.secondary">
                  {metric.label}
                </Typography>
                <Typography variant="h4" sx={{ fontWeight: 700, mt: 1 }}>
                  {metric.value}
                </Typography>
              </Paper>
            </Grid>
          ))}
        </Grid>
      )}

      <Grid container spacing={3}>
        <Grid size={{ xs: 12, md: 7 }}>
          <Paper sx={{ p: 3, height: 420 }}>
            <Typography variant="h6" sx={{ fontWeight: 700, mb: 2 }}>
              Phân bố nhãn độc hại trong tập dữ liệu
            </Typography>
            {metrics ? (
              <ResponsiveContainer width="100%" height="85%">
                <BarChart data={metrics.label_distribution}>
                  <CartesianGrid strokeDasharray="3 3" vertical={false} />
                  <XAxis dataKey="label" />
                  <YAxis />
                  <Tooltip />
                  <Bar dataKey="count" fill="#bc1888" radius={[6, 6, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            ) : (
              <Box sx={{ display: 'grid', placeItems: 'center', height: '80%' }}>
                <Typography color="text.secondary">Chưa có dữ liệu phân bố nhãn từ AI Service</Typography>
              </Box>
            )}
          </Paper>
        </Grid>

        <Grid size={{ xs: 12, md: 5 }}>
          <Paper sx={{ p: 3, minHeight: 420 }}>
            <Stack direction="row" spacing={1} sx={{ mb: 2, alignItems: 'center' }}>
              <Psychology color="primary" />
              <Typography variant="h6" sx={{ fontWeight: 700 }}>
                Test bình luận
              </Typography>
            </Stack>
            <TextField
              value={comment}
              onChange={(event) => setComment(event.target.value)}
              label="Nội dung bình luận"
              multiline
              minRows={4}
              fullWidth
              sx={{ mb: 2 }}
            />
            <Button
              variant="contained"
              startIcon={<Send />}
              disabled={loading || !comment.trim()}
              onClick={runPrediction}
            >
              Dự đoán
            </Button>
            {loading && <LinearProgress sx={{ mt: 2 }} />}
            {error && (
              <Alert severity="error" sx={{ mt: 2 }}>
                {error}
              </Alert>
            )}
            {result && (
              <Box sx={{ mt: 3 }}>
                <Stack direction="row" spacing={1} sx={{ mb: 2, flexWrap: 'wrap' }}>
                  <Chip label={`Điểm toxic: ${result.toxicity_score}%`} color={scoreColor} />
                  <Chip label={statusText[result.moderation_status]} color={scoreColor} variant="outlined" />
                </Stack>
                <Typography variant="body2" color="text.secondary" sx={{ mb: 1 }}>
                  Lý do
                </Typography>
                <Typography variant="body1" sx={{ mb: 2 }}>
                  {result.moderation_reason}
                </Typography>
                <Typography variant="body2" color="text.secondary" sx={{ mb: 1 }}>
                  Nhãn AI
                </Typography>
                <Stack direction="row" spacing={1} sx={{ flexWrap: 'wrap' }}>
                  {result.labels.length ? (
                    result.labels.map((label) => <Chip key={label} label={label} size="small" />)
                  ) : (
                    <Chip label="Không có nhãn vi phạm" size="small" color="success" />
                  )}
                </Stack>
              </Box>
            )}
          </Paper>
        </Grid>
      </Grid>
    </Box>
  );
};

export default AIEvaluation;
