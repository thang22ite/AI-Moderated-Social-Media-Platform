import { useState, type ChangeEvent } from 'react';
import {
  Alert,
  Box,
  Button,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Stack,
  TextField,
  Typography,
} from '@mui/material';
import CloudUploadOutlinedIcon from '@mui/icons-material/CloudUploadOutlined';
import { isVideoUrl, parseApiError, postApi, storageApi } from '../services/apiClient';

interface CreatePostModalProps {
  open: boolean;
  onClose: () => void;
  onCreated: () => void;
}

export default function CreatePostModal({ open, onClose, onCreated }: CreatePostModalProps) {
  const [file, setFile] = useState<File | null>(null);
  const [previewUrl, setPreviewUrl] = useState('');
  const [caption, setCaption] = useState('');
  const [error, setError] = useState('');
  const [isBlocked, setIsBlocked] = useState(false);
  const [submitting, setSubmitting] = useState(false);

  const handleFileChange = (e: ChangeEvent<HTMLInputElement>) => {
    const selected = e.target.files?.[0];
    if (!selected) return;
    setFile(selected);
    setPreviewUrl(URL.createObjectURL(selected));
    setError('');
    setIsBlocked(false);
  };

  const resetAndClose = () => {
    setFile(null);
    setPreviewUrl('');
    setCaption('');
    setError('');
    setIsBlocked(false);
    onClose();
  };

  const handleSubmit = async () => {
    if (!file) {
      setError('Vui lòng chọn hình ảnh hoặc video.');
      return;
    }
    setError('');
    setIsBlocked(false);
    setSubmitting(true);
    try {
      const uploadedPath = await storageApi.uploadMedia(file);
      await postApi.createPost({
        caption: caption.trim(),
        media: uploadedPath,
      });
      setFile(null);
      setPreviewUrl('');
      setCaption('');
      onCreated();
    } catch (err) {
      const info = parseApiError(err, 'Không thể đăng bài viết');
      setError(info.message);
      setIsBlocked(info.isModerationBlocked);
    } finally {
      setSubmitting(false);
    }
  };

  const isVideo = file ? file.type.startsWith('video/') || isVideoUrl(file.name) : false;

  return (
    <Dialog open={open} onClose={resetAndClose} maxWidth="sm" fullWidth>
      <DialogTitle sx={{ fontWeight: 700 }}>Tạo bài viết mới</DialogTitle>
      <DialogContent dividers>
        <Stack spacing={2.5}>
          {error && (
            <Alert severity={isBlocked ? 'warning' : 'error'}>
              {isBlocked ? `Kiểm duyệt AI tự động: ${error}` : error}
            </Alert>
          )}

          <Box
            sx={{
              border: '2px dashed',
              borderColor: 'divider',
              borderRadius: 2,
              p: 3,
              textAlign: 'center',
              bgcolor: 'action.hover',
            }}
          >
            {previewUrl ? (
              isVideo ? (
                <video src={previewUrl} controls style={{ maxHeight: 320, maxWidth: '100%', borderRadius: 8 }} />
              ) : (
                <img
                  src={previewUrl}
                  alt="Preview"
                  style={{ maxHeight: 320, maxWidth: '100%', objectFit: 'contain', borderRadius: 8 }}
                />
              )
            ) : (
              <Stack spacing={1} sx={{ alignItems: 'center' }}>
                <CloudUploadOutlinedIcon sx={{ fontSize: 48, color: 'text.secondary' }} />
                <Typography variant="body2" color="text.secondary">
                  Chọn ảnh (JPG, PNG, WEBP) hoặc video ngắn (MP4, MOV)
                </Typography>
              </Stack>
            )}

            <Box sx={{ mt: 2 }}>
              <Button variant="outlined" component="label">
                {file ? 'Đổi tệp khác' : 'Chọn từ máy tính'}
                <input type="file" hidden accept="image/*,video/*" onChange={handleFileChange} />
              </Button>
            </Box>
          </Box>

          <TextField
            label="Chú thích bài viết"
            multiline
            minRows={3}
            fullWidth
            placeholder="Viết cảm nghĩ của bạn..."
            value={caption}
            onChange={(e) => setCaption(e.target.value)}
          />
        </Stack>
      </DialogContent>
      <DialogActions sx={{ px: 3, py: 2 }}>
        <Button onClick={resetAndClose} disabled={submitting}>
          Hủy
        </Button>
        <Button variant="contained" onClick={handleSubmit} disabled={submitting || !file}>
          {submitting ? 'Đang kiểm duyệt & đăng...' : 'Chia sẻ'}
        </Button>
      </DialogActions>
    </Dialog>
  );
}
