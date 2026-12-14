import { useCallback, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Avatar,
  Box,
  Button,
  CircularProgress,
  Container,
  Grid,
  Stack,
  Typography,
} from '@mui/material';
import { useAuth } from '../context/AuthContext';
import { postApi, resolveMediaUrl, userApi } from '../services/apiClient';
import type { PostItem, UserProfile } from '../types';
import PostCard from '../components/PostCard';
import StoriesBar from '../components/StoriesBar';

export default function FeedPage({ refreshKey }: { refreshKey: number }) {
  const { user } = useAuth();
  const navigate = useNavigate();
  const [posts, setPosts] = useState<PostItem[]>([]);
  const [suggested, setSuggested] = useState<UserProfile[]>([]);
  const [loading, setLoading] = useState(true);

  const loadData = useCallback(async () => {
    setLoading(true);
    try {
      const [feedPosts, sugUsers] = await Promise.all([
        postApi.getFeed(20, 0),
        userApi.getSuggested().catch(() => []),
      ]);
      setPosts(feedPosts);
      setSuggested(sugUsers.slice(0, 5));
    } catch {
      setPosts([]);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadData();
  }, [loadData, refreshKey]);

  const handleFollowToggle = async (targetId: string) => {
    try {
      const res = await userApi.followToggle(targetId);
      setSuggested((prev) =>
        prev.map((u) => (u.id === targetId ? { ...u, is_following: res.is_following } : u))
      );
    } catch {
      // Ignore
    }
  };

  return (
    <Container maxWidth="md" sx={{ pt: 3 }}>
      <Grid container spacing={4}>
        <Grid size={{ xs: 12, md: 8 }}>
          <StoriesBar />

          {loading ? (
            <Box sx={{ display: 'flex', justifyContent: 'center', py: 6 }}>
              <CircularProgress />
            </Box>
          ) : posts.length === 0 ? (
            <Box sx={{ textAlign: 'center', py: 6 }}>
              <Typography variant="h6" color="text.secondary">
                Chưa có bài viết nào trên bảng tin.
              </Typography>
              <Typography variant="body2" color="text.secondary" sx={{ mt: 1 }}>
                Hãy theo dõi thêm bạn bè hoặc tạo bài viết đầu tiên của bạn!
              </Typography>
            </Box>
          ) : (
            posts.map((post) => (
              <PostCard
                key={post.id}
                post={post}
                onDeleted={(id) => setPosts((prev) => prev.filter((p) => p.id !== id))}
              />
            ))
          )}
        </Grid>

        <Grid size={{ md: 4 }} sx={{ display: { xs: 'none', md: 'block' } }}>
          <Box sx={{ position: 'sticky', top: 24 }}>
            <Stack direction="row" spacing={1.5} sx={{ alignItems: 'center', mb: 3 }}>
              <Avatar
                src={resolveMediaUrl(user?.avatar_url)}
                sx={{ width: 48, height: 48, cursor: 'pointer' }}
                onClick={() => navigate(`/profile/${user?.id}`)}
              >
                {user?.username?.[0]?.toUpperCase()}
              </Avatar>
              <Box sx={{ minWidth: 0 }}>
                <Typography
                  variant="subtitle2"
                  noWrap
                  sx={{ fontWeight: 700, cursor: 'pointer' }}
                  onClick={() => navigate(`/profile/${user?.id}`)}
                >
                  {user?.username}
                </Typography>
                <Typography variant="body2" color="text.secondary" noWrap>
                  {user?.full_name}
                </Typography>
              </Box>
            </Stack>

            <Typography variant="subtitle2" color="text.secondary" sx={{ fontWeight: 700, mb: 1.5 }}>
              Gợi ý cho bạn
            </Typography>

            <Stack spacing={1.5}>
              {suggested.map((su) => (
                <Stack key={su.id} direction="row" sx={{ alignItems: 'center', justifyContent: 'space-between' }}>
                  <Stack
                    direction="row"
                    spacing={1.25}
                    sx={{ alignItems: 'center', cursor: 'pointer', minWidth: 0 }}
                    onClick={() => navigate(`/profile/${su.id}`)}
                  >
                    <Avatar src={resolveMediaUrl(su.avatar_url)} sx={{ width: 36, height: 36 }}>
                      {su.username?.[0]?.toUpperCase()}
                    </Avatar>
                    <Box sx={{ minWidth: 0 }}>
                      <Typography variant="subtitle2" sx={{ fontWeight: 600 }} noWrap>
                        {su.username}
                      </Typography>
                      <Typography variant="caption" color="text.secondary" noWrap sx={{ display: 'block' }}>
                        {su.full_name}
                      </Typography>
                    </Box>
                  </Stack>
                  <Button size="small" onClick={() => handleFollowToggle(su.id)}>
                    {su.is_following ? 'Đang theo dõi' : 'Theo dõi'}
                  </Button>
                </Stack>
              ))}
            </Stack>
          </Box>
        </Grid>
      </Grid>
    </Container>
  );
}
