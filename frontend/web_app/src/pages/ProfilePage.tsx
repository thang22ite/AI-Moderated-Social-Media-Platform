import { useCallback, useEffect, useState, type ChangeEvent } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import {
  Avatar,
  Box,
  Button,
  CircularProgress,
  Container,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  Grid,
  Stack,
  Tab,
  Tabs,
  TextField,
  Typography,
} from '@mui/material';
import { useAuth } from '../context/AuthContext';
import {
  chatApi,
  isVideoUrl,
  postApi,
  resolveMediaUrl,
  storageApi,
  userApi,
} from '../services/apiClient';
import type { PostItem, UserProfile } from '../types';
import PostCard from '../components/PostCard';

export default function ProfilePage() {
  const { userId } = useParams<{ userId: string }>();
  const { user: currentUser, refreshUser } = useAuth();
  const navigate = useNavigate();

  const targetId = userId === 'me' || !userId ? currentUser?.id : userId;
  const isOwnProfile = Boolean(currentUser && targetId === currentUser.id);

  const [profile, setProfile] = useState<UserProfile | null>(null);
  const [posts, setPosts] = useState<PostItem[]>([]);
  const [savedPosts, setSavedPosts] = useState<PostItem[]>([]);
  const [tab, setTab] = useState(0);
  const [loading, setLoading] = useState(true);
  const [selectedPost, setSelectedPost] = useState<PostItem | null>(null);

  const [editOpen, setEditOpen] = useState(false);
  const [editName, setEditName] = useState('');
  const [editBio, setEditBio] = useState('');
  const [editAvatar, setEditAvatar] = useState('');
  const [saving, setSaving] = useState(false);

  const loadProfile = useCallback(async () => {
    if (!targetId) return;
    setLoading(true);
    try {
      const [prof, userPosts] = await Promise.all([
        userApi.getProfile(targetId),
        postApi.getUserPosts(targetId).catch(() => []),
      ]);
      setProfile(prof);
      setPosts(userPosts);
      if (isOwnProfile) {
        const saved = await postApi.getSavedPosts().catch(() => []);
        setSavedPosts(saved);
      }
    } catch {
      setProfile(null);
    } finally {
      setLoading(false);
    }
  }, [targetId, isOwnProfile]);

  useEffect(() => {
    loadProfile();
  }, [loadProfile]);

  const handleFollowToggle = async () => {
    if (!profile) return;
    try {
      const res = await userApi.followToggle(profile.id);
      setProfile((prev) =>
        prev
          ? {
              ...prev,
              is_following: res.is_following,
              followers_count: (prev.followers_count || 0) + (res.is_following ? 1 : -1),
            }
          : null
      );
    } catch {
      // Ignore
    }
  };

  const handleMessageUser = async () => {
    if (!currentUser || !profile) return;
    try {
      await chatApi.createConversation({
        type: 'direct',
        participant_ids: [currentUser.id, profile.id],
      });
      navigate('/chats');
    } catch {
      navigate('/chats');
    }
  };

  const openEditModal = () => {
    if (!profile) return;
    setEditName(profile.full_name || '');
    setEditBio(profile.bio || '');
    setEditAvatar(profile.avatar_url || '');
    setEditOpen(true);
  };

  const handleAvatarUpload = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const url = await storageApi.uploadMedia(file);
      setEditAvatar(url);
    } catch {
      // Ignore
    }
  };

  const handleSaveProfile = async () => {
    setSaving(true);
    try {
      await userApi.updateProfile({
        full_name: editName.trim(),
        bio: editBio.trim(),
        avatar_url: editAvatar,
      });
      setEditOpen(false);
      await Promise.all([loadProfile(), refreshUser()]);
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return (
      <Box sx={{ display: 'flex', justifyContent: 'center', py: 8 }}>
        <CircularProgress />
      </Box>
    );
  }

  if (!profile) {
    return (
      <Container maxWidth="md" sx={{ pt: 6 }}>
        <Typography align="center" color="text.secondary">
          Không tìm thấy người dùng.
        </Typography>
      </Container>
    );
  }

  const displayedPosts = tab === 0 ? posts : savedPosts;

  return (
    <Container maxWidth="md" sx={{ pt: 4 }}>
      <Stack direction={{ xs: 'column', sm: 'row' }} spacing={4} sx={{ alignItems: 'center', mb: 4 }}>
        <Avatar src={resolveMediaUrl(profile.avatar_url)} sx={{ width: 120, height: 120, fontSize: 40 }}>
          {profile.username?.[0]?.toUpperCase()}
        </Avatar>

        <Box sx={{ flexGrow: 1 }}>
          <Stack direction="row" spacing={2} sx={{ alignItems: 'center', flexWrap: 'wrap', mb: 2 }}>
            <Typography variant="h5" sx={{ fontWeight: 600 }}>
              {profile.username}
            </Typography>
            {isOwnProfile ? (
              <Button variant="outlined" size="small" onClick={openEditModal}>
                Chỉnh sửa trang cá nhân
              </Button>
            ) : (
              <>
                <Button
                  variant={profile.is_following ? 'outlined' : 'contained'}
                  size="small"
                  onClick={handleFollowToggle}
                >
                  {profile.is_following ? 'Đang theo dõi' : 'Theo dõi'}
                </Button>
                <Button variant="outlined" size="small" onClick={handleMessageUser}>
                  Nhắn tin
                </Button>
              </>
            )}
          </Stack>

          <Stack direction="row" spacing={4} sx={{ mb: 1.5 }}>
            <Typography variant="body2">
              <strong>{posts.length}</strong> bài viết
            </Typography>
            <Typography variant="body2">
              <strong>{profile.followers_count ?? 0}</strong> người theo dõi
            </Typography>
            <Typography variant="body2">
              Đang theo dõi <strong>{profile.following_count ?? 0}</strong>
            </Typography>
          </Stack>

          <Typography variant="subtitle2" sx={{ fontWeight: 700 }}>
            {profile.full_name}
          </Typography>
          {profile.bio && (
            <Typography variant="body2" color="text.secondary">
              {profile.bio}
            </Typography>
          )}
        </Box>
      </Stack>

      <Divider />
      <Tabs value={tab} onChange={(_, v) => setTab(v)} centered sx={{ mb: 2 }}>
        <Tab label="Bài viết" />
        {isOwnProfile && <Tab label="Đã lưu" />}
      </Tabs>

      {displayedPosts.length === 0 ? (
        <Typography align="center" color="text.secondary" sx={{ py: 6 }}>
          Chưa có bài viết nào.
        </Typography>
      ) : (
        <Grid container spacing={1}>
          {displayedPosts.map((p) => {
            const url = resolveMediaUrl(p.media_url || p.media);
            const isVid = p.media_type === 'video' || isVideoUrl(url);
            return (
              <Grid size={{ xs: 4 }} key={p.id}>
                <Box
                  onClick={() => setSelectedPost(p)}
                  sx={{
                    aspectRatio: '1 / 1',
                    bgcolor: 'black',
                    cursor: 'pointer',
                    overflow: 'hidden',
                    '&:hover': { opacity: 0.88 },
                  }}
                >
                  {isVid ? (
                    <video src={url} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
                  ) : (
                    <img src={url} alt={p.caption} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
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

      <Dialog open={editOpen} onClose={() => setEditOpen(false)} maxWidth="xs" fullWidth>
        <DialogTitle>Chỉnh sửa trang cá nhân</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ mt: 1, alignItems: 'center' }}>
            <Avatar src={resolveMediaUrl(editAvatar)} sx={{ width: 80, height: 80 }} />
            <Button variant="outlined" size="small" component="label">
              Đổi ảnh đại diện
              <input type="file" hidden accept="image/*" onChange={handleAvatarUpload} />
            </Button>
            <TextField
              label="Họ và tên"
              fullWidth
              size="small"
              value={editName}
              onChange={(e) => setEditName(e.target.value)}
            />
            <TextField
              label="Tiểu sử (Bio)"
              fullWidth
              multiline
              minRows={3}
              value={editBio}
              onChange={(e) => setEditBio(e.target.value)}
            />
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setEditOpen(false)}>Hủy</Button>
          <Button variant="contained" onClick={handleSaveProfile} disabled={saving}>
            {saving ? 'Đang lưu...' : 'Lưu'}
          </Button>
        </DialogActions>
      </Dialog>
    </Container>
  );
}
