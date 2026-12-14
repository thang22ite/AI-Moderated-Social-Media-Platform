import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Avatar,
  Box,
  CircularProgress,
  Container,
  List,
  ListItemAvatar,
  ListItemButton,
  ListItemText,
  Tab,
  Tabs,
  TextField,
  Typography,
} from '@mui/material';
import SearchIcon from '@mui/icons-material/Search';
import { postApi, resolveMediaUrl, userApi } from '../services/apiClient';
import type { PostItem, UserProfile } from '../types';
import PostCard from '../components/PostCard';

export default function SearchPage() {
  const navigate = useNavigate();
  const [query, setQuery] = useState('');
  const [tab, setTab] = useState(0);
  const [users, setUsers] = useState<UserProfile[]>([]);
  const [posts, setPosts] = useState<PostItem[]>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    const trimmed = query.trim();
    if (!trimmed) {
      setUsers([]);
      setPosts([]);
      return;
    }

    const timer = setTimeout(async () => {
      setLoading(true);
      try {
        const [uRes, pRes] = await Promise.all([
          userApi.searchUsers(trimmed).catch(() => []),
          postApi.searchPosts(trimmed).catch(() => []),
        ]);
        setUsers(uRes);
        setPosts(pRes);
      } finally {
        setLoading(false);
      }
    }, 350);

    return () => clearTimeout(timer);
  }, [query]);

  return (
    <Container maxWidth="sm" sx={{ pt: 3 }}>
      <TextField
        fullWidth
        placeholder="Tìm kiếm người dùng hoặc bài viết..."
        value={query}
        onChange={(e) => setQuery(e.target.value)}
        slotProps={{
          input: {
            startAdornment: <SearchIcon sx={{ mr: 1, color: 'text.secondary' }} />,
          },
        }}
        sx={{ mb: 2 }}
      />

      <Tabs value={tab} onChange={(_, v) => setTab(v)} sx={{ mb: 2 }}>
        <Tab label={`Người dùng (${users.length})`} />
        <Tab label={`Bài viết (${posts.length})`} />
      </Tabs>

      {loading ? (
        <Box sx={{ display: 'flex', justifyContent: 'center', py: 4 }}>
          <CircularProgress size={28} />
        </Box>
      ) : tab === 0 ? (
        users.length === 0 ? (
          <Typography color="text.secondary" sx={{ py: 2 }}>
            {query.trim() ? 'Không tìm thấy người dùng nào.' : 'Nhập từ khóa để tìm kiếm người dùng.'}
          </Typography>
        ) : (
          <List>
            {users.map((u) => (
              <ListItemButton key={u.id} onClick={() => navigate(`/profile/${u.id}`)} sx={{ borderRadius: 2 }}>
                <ListItemAvatar>
                  <Avatar src={resolveMediaUrl(u.avatar_url)}>{u.username?.[0]?.toUpperCase()}</Avatar>
                </ListItemAvatar>
                <ListItemText primary={u.username} secondary={u.full_name} />
              </ListItemButton>
            ))}
          </List>
        )
      ) : posts.length === 0 ? (
        <Typography color="text.secondary" sx={{ py: 2 }}>
          {query.trim() ? 'Không tìm thấy bài viết nào.' : 'Nhập từ khóa để tìm kiếm bài viết.'}
        </Typography>
      ) : (
        posts.map((p) => <PostCard key={p.id} post={p} />)
      )}
    </Container>
  );
}
