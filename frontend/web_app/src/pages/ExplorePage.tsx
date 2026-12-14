import { useEffect, useState } from 'react';
import {
  Box,
  CircularProgress,
  Container,
  Dialog,
  Grid,
  Typography,
} from '@mui/material';
import PlayArrowIcon from '@mui/icons-material/PlayArrow';
import { isVideoUrl, postApi, resolveMediaUrl } from '../services/apiClient';
import type { PostItem } from '../types';
import PostCard from '../components/PostCard';

export default function ExplorePage() {
  const [posts, setPosts] = useState<PostItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedPost, setSelectedPost] = useState<PostItem | null>(null);

  useEffect(() => {
    postApi
      .getRecommended(30, 0)
      .then(setPosts)
      .catch(() => setPosts([]))
      .finally(() => setLoading(false));
  }, []);

  if (loading) {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', py: 8 }}>
        <CircularProgress />
      </Box>
    );
  }

  return (
    <Container maxWidth="md" sx={{ pt: 3 }}>
      <Typography variant="h6" sx={{ fontWeight: 700, mb: 2 }}>
        Khám phá
      </Typography>
      {posts.length === 0 ? (
        <Typography color="text.secondary">Chưa có nội dung khám phá.</Typography>
      ) : (
        <Grid container spacing={1}>
          {posts.map((post) => {
            const url = resolveMediaUrl(post.media_url || post.media);
            const isVid = post.media_type === 'video' || isVideoUrl(url);
            return (
              <Grid size={{ xs: 4 }} key={post.id}>
                <Box
                  onClick={() => setSelectedPost(post)}
                  sx={{
                    position: 'relative',
                    aspectRatio: '1 / 1',
                    bgcolor: 'black',
                    cursor: 'pointer',
                    overflow: 'hidden',
                    '&:hover': { opacity: 0.88 },
                  }}
                >
                  {isVid ? (
                    <>
                      <video src={url} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                      <PlayArrowIcon
                        sx={{ position: 'absolute', top: 8, right: 8, color: 'white', filter: 'drop-shadow(0 1px 2px rgba(0,0,0,0.8))' }}
                      />
                    </>
                  ) : (
                    <img
                      src={url}
                      alt={post.caption}
                      style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                    />
                  )}
                </Box>
              </Grid>
            );
          })}
        </Grid>
      )}

      <Dialog open={Boolean(selectedPost)} onClose={() => setSelectedPost(null)} maxWidth="sm" fullWidth>
        {selectedPost && (
          <PostCard
            post={selectedPost}
            onDeleted={(id) => {
              setPosts((prev) => prev.filter((p) => p.id !== id));
              setSelectedPost(null);
            }}
          />
        )}
      </Dialog>
    </Container>
  );
}
