import { useEffect, useState, type ChangeEvent } from 'react';
import {
  Alert,
  Avatar,
  Box,
  Button,
  Card,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  IconButton,
  LinearProgress,
  Stack,
  Typography,
} from '@mui/material';
import AddIcon from '@mui/icons-material/Add';
import CloseIcon from '@mui/icons-material/Close';
import ChevronLeftIcon from '@mui/icons-material/ChevronLeft';
import ChevronRightIcon from '@mui/icons-material/ChevronRight';
import { useAuth } from '../context/AuthContext';
import { isVideoUrl, parseApiError, resolveMediaUrl, storageApi, storyApi } from '../services/apiClient';
import type { StoryItem } from '../types';

export default function StoriesBar() {
  const { user } = useAuth();
  const [stories, setStories] = useState<StoryItem[]>([]);
  const [activeIndex, setActiveIndex] = useState<number | null>(null);
  const [createOpen, setCreateOpen] = useState(false);
  const [file, setFile] = useState<File | null>(null);
  const [previewUrl, setPreviewUrl] = useState('');
  const [error, setError] = useState('');
  const [uploading, setUploading] = useState(false);

  const loadStories = async () => {
    try {
      const items = await storyApi.getFeed();
      setStories(items);
    } catch {
      setStories([]);
    }
  };

  useEffect(() => {
    loadStories();
  }, []);

  useEffect(() => {
    if (activeIndex === null) return;
    const current = stories[activeIndex];
    if (current) {
      storyApi.markViewed(current.id).catch(() => {});
    }
    const timer = setTimeout(() => {
      if (activeIndex < stories.length - 1) {
        setActiveIndex(activeIndex + 1);
      } else {
        setActiveIndex(null);
      }
    }, (current?.duration || 5) * 1000);
    return () => clearTimeout(timer);
  }, [activeIndex, stories]);

  const handleFileChange = (e: ChangeEvent<HTMLInputElement>) => {
    const selected = e.target.files?.[0];
    if (!selected) return;
    setFile(selected);
    setPreviewUrl(URL.createObjectURL(selected));
    setError('');
  };

  const handleCreateStory = async () => {
    if (!file) return;
    setUploading(true);
    setError('');
    try {
      const url = await storageApi.uploadMedia(file);
      const isVid = file.type.startsWith('video/') || isVideoUrl(file.name);
      await storyApi.createStory({
        content_type: isVid ? 'video' : 'image',
        content_url: url,
        duration: 5,
      });
      setCreateOpen(false);
      setFile(null);
      setPreviewUrl('');
      loadStories();
    } catch (err) {
      setError(parseApiError(err, 'Không thể đăng Story').message);
    } finally {
      setUploading(false);
    }
  };

  const activeStory = activeIndex !== null ? stories[activeIndex] : null;

  return (
    <>
      <Card sx={{ p: 2, mb: 3, overflowX: 'auto' }}>
        <Stack direction="row" spacing={2} sx={{ alignItems: 'center' }}>
          <Stack
            spacing={0.5}
            sx={{ alignItems: 'center', cursor: 'pointer', minWidth: 68 }}
            onClick={() => setCreateOpen(true)}
          >
            <Box sx={{ position: 'relative' }}>
              <Avatar src={resolveMediaUrl(user?.avatar_url)} sx={{ width: 58, height: 58 }}>
                {user?.username?.[0]?.toUpperCase() || 'U'}
              </Avatar>
              <Box
                sx={{
                  position: 'absolute',
                  bottom: 0,
                  right: 0,
                  bgcolor: 'primary.main',
                  color: 'white',
                  borderRadius: '50%',
                  width: 20,
                  height: 20,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  border: '2px solid white',
                }}
              >
                <AddIcon sx={{ fontSize: 14 }} />
              </Box>
            </Box>
            <Typography variant="caption" noWrap sx={{ maxWidth: 68 }}>
              Tin của bạn
            </Typography>
          </Stack>

          {stories.map((story, idx) => (
            <Stack
              key={story.id}
              spacing={0.5}
              sx={{ alignItems: 'center', cursor: 'pointer', minWidth: 68 }}
              onClick={() => setActiveIndex(idx)}
            >
              <Box
                sx={{
                  p: '2px',
                  borderRadius: '50%',
                  background: 'linear-gradient(45deg, #f09433, #dc2743, #bc1888)',
                }}
              >
                <Avatar
                  src={resolveMediaUrl(story.avatar_url || story.content_url)}
                  sx={{ width: 56, height: 56, border: '2px solid white' }}
                >
                  {story.username?.[0]?.toUpperCase() || 'S'}
                </Avatar>
              </Box>
              <Typography variant="caption" noWrap sx={{ maxWidth: 68 }}>
                {story.username || 'User'}
              </Typography>
            </Stack>
          ))}
        </Stack>
      </Card>

      {/* Story Viewer */}
      <Dialog open={activeStory !== null} onClose={() => setActiveIndex(null)} maxWidth="xs" fullWidth>
        {activeStory && (
          <Box sx={{ bgcolor: 'black', color: 'white', position: 'relative' }}>
            <LinearProgress variant="determinate" value={100} sx={{ height: 3 }} />
            <Stack direction="row" sx={{ alignItems: 'center', justifyContent: 'space-between', p: 1.5 }}>
              <Stack direction="row" spacing={1} sx={{ alignItems: 'center' }}>
                <Avatar src={resolveMediaUrl(activeStory.avatar_url)} sx={{ width: 32, height: 32 }} />
                <Typography variant="subtitle2" sx={{ fontWeight: 700 }}>
                  {activeStory.username || 'Người dùng'}
                </Typography>
              </Stack>
              <IconButton size="small" sx={{ color: 'white' }} onClick={() => setActiveIndex(null)}>
                <CloseIcon />
              </IconButton>
            </Stack>

            <Box sx={{ height: 460, display: 'flex', alignItems: 'center', justifyContent: 'center', position: 'relative' }}>
              {activeStory.content_type === 'video' || isVideoUrl(activeStory.content_url) ? (
                <video
                  src={resolveMediaUrl(activeStory.content_url)}
                  autoPlay
                  controls
                  style={{ maxHeight: '100%', maxWidth: '100%' }}
                />
              ) : (
                <img
                  src={resolveMediaUrl(activeStory.content_url)}
                  alt="Story"
                  style={{ maxHeight: '100%', maxWidth: '100%', objectFit: 'contain' }}
                />
              )}

              {activeIndex !== null && activeIndex > 0 && (
                <IconButton
                  onClick={() => setActiveIndex(activeIndex - 1)}
                  sx={{ position: 'absolute', left: 8, color: 'white', bgcolor: 'rgba(0,0,0,0.4)' }}
                >
                  <ChevronLeftIcon />
                </IconButton>
              )}
              {activeIndex !== null && activeIndex < stories.length - 1 && (
                <IconButton
                  onClick={() => setActiveIndex(activeIndex + 1)}
                  sx={{ position: 'absolute', right: 8, color: 'white', bgcolor: 'rgba(0,0,0,0.4)' }}
                >
                  <ChevronRightIcon />
                </IconButton>
              )}
            </Box>
          </Box>
        )}
      </Dialog>

      {/* Create Story Dialog */}
      <Dialog open={createOpen} onClose={() => setCreateOpen(false)} maxWidth="xs" fullWidth>
        <DialogTitle>Tạo Tin 24h (Story)</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1 }}>
            {error && <Alert severity="error">{error}</Alert>}
            {previewUrl && (
              <Box sx={{ textAlign: 'center' }}>
                {file?.type.startsWith('video/') ? (
                  <video src={previewUrl} controls style={{ maxHeight: 260, maxWidth: '100%' }} />
                ) : (
                  <img src={previewUrl} alt="Story preview" style={{ maxHeight: 260, maxWidth: '100%' }} />
                )}
              </Box>
            )}
            <Button variant="outlined" component="label">
              {file ? 'Chọn tệp khác' : 'Chọn ảnh / video'}
              <input type="file" hidden accept="image/*,video/*" onChange={handleFileChange} />
            </Button>
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setCreateOpen(false)}>Hủy</Button>
          <Button variant="contained" disabled={!file || uploading} onClick={handleCreateStory}>
            {uploading ? 'Đang đăng...' : 'Đăng Tin'}
          </Button>
        </DialogActions>
      </Dialog>
    </>
  );
}
