import { useEffect, useState } from 'react';
import {
  Avatar,
  Box,
  CircularProgress,
  Container,
  IconButton,
  Stack,
  Typography,
} from '@mui/material';
import FavoriteIcon from '@mui/icons-material/Favorite';
import FavoriteBorderIcon from '@mui/icons-material/FavoriteBorder';
import VolumeOffIcon from '@mui/icons-material/VolumeOff';
import VolumeUpIcon from '@mui/icons-material/VolumeUp';
import { isVideoUrl, postApi, resolveMediaUrl } from '../services/apiClient';
import type { PostItem } from '../types';

export default function ReelsPage() {
  const [reels, setReels] = useState<PostItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [muted, setMuted] = useState(true);

  useEffect(() => {
    const load = async () => {
      try {
        const items = await postApi.getRecommended(30, 0);
        const videoItems = items.filter((p) => {
          const url = resolveMediaUrl(p.media_url || p.media);
          return p.media_type === 'video' || isVideoUrl(url);
        });
        setReels(videoItems.length > 0 ? videoItems : items);
      } catch {
        setReels([]);
      } finally {
        setLoading(false);
      }
    };
    load();
  }, []);

  const handleLike = async (postId: string) => {
    try {
      const res = await postApi.toggleLike(postId);
      setReels((prev) =>
        prev.map((p) =>
          p.id === postId
            ? {
                ...p,
                is_liked: res.is_liked,
                likes_count: res.likes_count ?? p.likes_count + (res.is_liked ? 1 : -1),
              }
            : p
        )
      );
    } catch {
      // Ignore
    }
  };

  if (loading) {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', py: 8 }}>
        <CircularProgress />
      </Box>
    );
  }

  return (
    <Container maxWidth="xs" sx={{ pt: 3 }}>
      {reels.length === 0 ? (
        <Typography align="center" color="text.secondary" sx={{ py: 6 }}>
          Chưa có video Reels nào.
        </Typography>
      ) : (
        <Stack spacing={3}>
          {reels.map((reel) => {
            const url = resolveMediaUrl(reel.media_url || reel.media);
            const isVid = reel.media_type === 'video' || isVideoUrl(url);
            return (
              <Box
                key={reel.id}
                sx={{
                  position: 'relative',
                  bgcolor: 'black',
                  borderRadius: 3,
                  overflow: 'hidden',
                  height: 600,
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                {isVid ? (
                  <video
                    src={url}
                    autoPlay
                    loop
                    muted={muted}
                    playsInline
                    controls
                    style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                  />
                ) : (
                  <img
                    src={url}
                    alt={reel.caption}
                    style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                  />
                )}

                <IconButton
                  onClick={() => setMuted((m) => !m)}
                  sx={{ position: 'absolute', top: 12, right: 12, color: 'white', bgcolor: 'rgba(0,0,0,0.45)' }}
                >
                  {muted ? <VolumeOffIcon /> : <VolumeUpIcon />}
                </IconButton>

                <Box
                  sx={{
                    position: 'absolute',
                    bottom: 0,
                    left: 0,
                    right: 0,
                    p: 2,
                    background: 'linear-gradient(transparent, rgba(0,0,0,0.75))',
                    color: 'white',
                    display: 'flex',
                    alignItems: 'flex-end',
                    justifyContent: 'space-between',
                  }}
                >
                  <Box sx={{ pr: 2 }}>
                    <Stack direction="row" spacing={1} sx={{ alignItems: 'center', mb: 0.5 }}>
                      <Avatar src={resolveMediaUrl(reel.avatar_url)} sx={{ width: 32, height: 32 }}>
                        {reel.username?.[0]?.toUpperCase()}
                      </Avatar>
                      <Typography variant="subtitle2" sx={{ fontWeight: 700 }}>
                        {reel.username}
                      </Typography>
                    </Stack>
                    <Typography variant="body2" noWrap>
                      {reel.caption}
                    </Typography>
                  </Box>

                  <Stack sx={{ alignItems: 'center' }}>
                    <IconButton onClick={() => handleLike(reel.id)} sx={{ color: reel.is_liked ? '#ff3040' : 'white' }}>
                      {reel.is_liked ? <FavoriteIcon /> : <FavoriteBorderIcon />}
                    </IconButton>
                    <Typography variant="caption">{reel.likes_count}</Typography>
                  </Stack>
                </Box>
              </Box>
            );
          })}
        </Stack>
      )}
    </Container>
  );
}
