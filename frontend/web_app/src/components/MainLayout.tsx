import { useEffect, useState, type ReactNode } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import {
  Avatar,
  Badge,
  BottomNavigation,
  BottomNavigationAction,
  Box,
  Divider,
  Drawer,
  IconButton,
  List,
  ListItemAvatar,
  ListItemButton,
  ListItemIcon,
  ListItemText,
  Paper,
  Popover,
  Stack,
  Typography,
  useMediaQuery,
  useTheme,
} from '@mui/material';
import HomeIcon from '@mui/icons-material/Home';
import HomeOutlinedIcon from '@mui/icons-material/HomeOutlined';
import SearchIcon from '@mui/icons-material/Search';
import ExploreIcon from '@mui/icons-material/Explore';
import ExploreOutlinedIcon from '@mui/icons-material/ExploreOutlined';
import MovieIcon from '@mui/icons-material/Movie';
import MovieOutlinedIcon from '@mui/icons-material/MovieOutlined';
import ChatBubbleIcon from '@mui/icons-material/ChatBubble';
import ChatBubbleOutlineOutlinedIcon from '@mui/icons-material/ChatBubbleOutlineOutlined';
import FavoriteBorderIcon from '@mui/icons-material/FavoriteBorder';
import AddBoxOutlinedIcon from '@mui/icons-material/AddBoxOutlined';
import LogoutIcon from '@mui/icons-material/Logout';
import DarkModeOutlinedIcon from '@mui/icons-material/DarkModeOutlined';
import LightModeOutlinedIcon from '@mui/icons-material/LightModeOutlined';
import { useAuth } from '../context/AuthContext';
import { notificationApi, resolveMediaUrl } from '../services/apiClient';
import type { NotificationItem } from '../types';
import CreatePostModal from './CreatePostModal';

const DRAWER_WIDTH = 244;

interface MainLayoutProps {
  children: ReactNode;
  mode: 'light' | 'dark';
  onToggleMode: () => void;
  onPostCreated?: () => void;
}

export default function MainLayout({ children, mode, onToggleMode, onPostCreated }: MainLayoutProps) {
  const { user, logout } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const theme = useTheme();
  const isMobile = useMediaQuery(theme.breakpoints.down('md'));

  const [createOpen, setCreateOpen] = useState(false);
  const [notifAnchor, setNotifAnchor] = useState<HTMLElement | null>(null);
  const [notifications, setNotifications] = useState<NotificationItem[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);

  const loadNotifications = async () => {
    try {
      const data = await notificationApi.list();
      setNotifications(data.items);
      setUnreadCount(data.unread_count);
    } catch {
      // Ignore transient errors
    }
  };

  useEffect(() => {
    loadNotifications();
    const timer = setInterval(loadNotifications, 30000);
    return () => clearInterval(timer);
  }, []);

  const handleOpenNotifications = async (event: React.MouseEvent<HTMLElement>) => {
    setNotifAnchor(event.currentTarget);
    if (unreadCount > 0) {
      try {
        await notificationApi.markAllRead();
        setUnreadCount(0);
      } catch {
        // Ignore
      }
    }
  };

  const navItems = [
    { label: 'Trang chủ', path: '/', icon: <HomeOutlinedIcon />, activeIcon: <HomeIcon /> },
    { label: 'Tìm kiếm', path: '/search', icon: <SearchIcon />, activeIcon: <SearchIcon /> },
    { label: 'Khám phá', path: '/explore', icon: <ExploreOutlinedIcon />, activeIcon: <ExploreIcon /> },
    { label: 'Reels', path: '/reels', icon: <MovieOutlinedIcon />, activeIcon: <MovieIcon /> },
    { label: 'Tin nhắn', path: '/chats', icon: <ChatBubbleOutlineOutlinedIcon />, activeIcon: <ChatBubbleIcon /> },
  ];

  const handleLogout = async () => {
    await logout();
    navigate('/login');
  };

  return (
    <Box sx={{ display: 'flex', minHeight: '100vh', bgcolor: 'background.default' }}>
      {!isMobile && (
        <Drawer
          variant="permanent"
          sx={{
            width: DRAWER_WIDTH,
            flexShrink: 0,
            '& .MuiDrawer-paper': {
              width: DRAWER_WIDTH,
              boxSizing: 'border-box',
              borderRight: 1,
              borderColor: 'divider',
              px: 1.5,
              py: 3,
              display: 'flex',
              flexDirection: 'column',
              justifyContent: 'space-between',
            },
          }}
        >
          <Box>
            <Typography
              variant="h5"
              onClick={() => navigate('/')}
              sx={{
                px: 2,
                mb: 3,
                fontWeight: 700,
                cursor: 'pointer',
                background: 'linear-gradient(45deg, #f09433, #dc2743, #bc1888)',
                WebkitBackgroundClip: 'text',
                WebkitTextFillColor: 'transparent',
              }}
            >
              Instagram
            </Typography>

            <List disablePadding>
              {navItems.map((item) => {
                const active = location.pathname === item.path;
                return (
                  <ListItemButton
                    key={item.path}
                    onClick={() => navigate(item.path)}
                    sx={{ borderRadius: 2, mb: 0.5 }}
                  >
                    <ListItemIcon sx={{ minWidth: 40, color: 'text.primary' }}>
                      {active ? item.activeIcon : item.icon}
                    </ListItemIcon>
                    <ListItemText
                      primary={item.label}
                      slotProps={{ primary: { sx: { fontWeight: active ? 700 : 400 } } }}
                    />
                  </ListItemButton>
                );
              })}

              <ListItemButton onClick={handleOpenNotifications} sx={{ borderRadius: 2, mb: 0.5 }}>
                <ListItemIcon sx={{ minWidth: 40, color: 'text.primary' }}>
                  <Badge badgeContent={unreadCount} color="error" max={99}>
                    <FavoriteBorderIcon />
                  </Badge>
                </ListItemIcon>
                <ListItemText primary="Thông báo" />
              </ListItemButton>

              <ListItemButton onClick={() => setCreateOpen(true)} sx={{ borderRadius: 2, mb: 0.5 }}>
                <ListItemIcon sx={{ minWidth: 40, color: 'text.primary' }}>
                  <AddBoxOutlinedIcon />
                </ListItemIcon>
                <ListItemText primary="Tạo bài viết" />
              </ListItemButton>

              <ListItemButton
                onClick={() => navigate(`/profile/${user?.id || 'me'}`)}
                sx={{ borderRadius: 2, mb: 0.5 }}
              >
                <ListItemIcon sx={{ minWidth: 40 }}>
                  <Avatar
                    src={resolveMediaUrl(user?.avatar_url)}
                    sx={{ width: 26, height: 26, fontSize: 13 }}
                  >
                    {user?.username?.[0]?.toUpperCase()}
                  </Avatar>
                </ListItemIcon>
                <ListItemText
                  primary="Trang cá nhân"
                  slotProps={{
                    primary: { sx: { fontWeight: location.pathname.startsWith('/profile') ? 700 : 400 } },
                  }}
                />
              </ListItemButton>
            </List>
          </Box>

          <Box>
            <Divider sx={{ mb: 1.5 }} />
            <Stack direction="row" spacing={1} sx={{ alignItems: 'center', justifyContent: 'space-between', px: 1 }}>
              <IconButton onClick={onToggleMode} size="small" title="Đổi giao diện Sáng/Tối">
                {mode === 'dark' ? <LightModeOutlinedIcon /> : <DarkModeOutlinedIcon />}
              </IconButton>
              <IconButton onClick={handleLogout} size="small" color="error" title="Đăng xuất">
                <LogoutIcon />
              </IconButton>
            </Stack>
          </Box>
        </Drawer>
      )}

      <Box
        component="main"
        sx={{
          flexGrow: 1,
          pb: isMobile ? 8 : 4,
          minWidth: 0,
        }}
      >
        {isMobile && (
          <Paper
            square
            elevation={0}
            sx={{
              px: 2,
              py: 1,
              borderBottom: 1,
              borderColor: 'divider',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              position: 'sticky',
              top: 0,
              zIndex: 10,
            }}
          >
            <Typography
              variant="h6"
              onClick={() => navigate('/')}
              sx={{
                fontWeight: 700,
                background: 'linear-gradient(45deg, #f09433, #dc2743, #bc1888)',
                WebkitBackgroundClip: 'text',
                WebkitTextFillColor: 'transparent',
              }}
            >
              Instagram
            </Typography>
            <Stack direction="row" spacing={1}>
              <IconButton onClick={() => setCreateOpen(true)} size="small">
                <AddBoxOutlinedIcon />
              </IconButton>
              <IconButton onClick={handleOpenNotifications} size="small">
                <Badge badgeContent={unreadCount} color="error">
                  <FavoriteBorderIcon />
                </Badge>
              </IconButton>
              <IconButton onClick={onToggleMode} size="small">
                {mode === 'dark' ? <LightModeOutlinedIcon /> : <DarkModeOutlinedIcon />}
              </IconButton>
            </Stack>
          </Paper>
        )}

        {children}
      </Box>

      {isMobile && (
        <Paper sx={{ position: 'fixed', bottom: 0, left: 0, right: 0, zIndex: 20 }} elevation={3}>
          <BottomNavigation
            showLabels={false}
            value={location.pathname}
            onChange={(_, newValue: string) => navigate(newValue)}
          >
            <BottomNavigationAction value="/" icon={<HomeIcon />} />
            <BottomNavigationAction value="/explore" icon={<ExploreIcon />} />
            <BottomNavigationAction value="/reels" icon={<MovieIcon />} />
            <BottomNavigationAction value="/chats" icon={<ChatBubbleIcon />} />
            <BottomNavigationAction
              value={`/profile/${user?.id || 'me'}`}
              icon={
                <Avatar src={resolveMediaUrl(user?.avatar_url)} sx={{ width: 24, height: 24 }}>
                  {user?.username?.[0]?.toUpperCase()}
                </Avatar>
              }
            />
          </BottomNavigation>
        </Paper>
      )}

      <Popover
        open={Boolean(notifAnchor)}
        anchorEl={notifAnchor}
        onClose={() => setNotifAnchor(null)}
        anchorOrigin={{ vertical: 'bottom', horizontal: 'right' }}
        transformOrigin={{ vertical: 'top', horizontal: 'left' }}
      >
        <Box sx={{ width: 340, maxHeight: 420, overflowY: 'auto', p: 2 }}>
          <Typography variant="subtitle1" sx={{ fontWeight: 700, mb: 1 }}>
            Thông báo
          </Typography>
          {notifications.length === 0 ? (
            <Typography variant="body2" color="text.secondary" sx={{ py: 2 }}>
              Chưa có thông báo nào.
            </Typography>
          ) : (
            <List dense disablePadding>
              {notifications.map((n) => (
                <ListItemButton
                  key={n.id}
                  onClick={() => {
                    setNotifAnchor(null);
                    if (n.actor_id) navigate(`/profile/${n.actor_id}`);
                  }}
                  sx={{ borderRadius: 1.5 }}
                >
                  <ListItemAvatar>
                    <Avatar src={resolveMediaUrl(n.actor_avatar_url)} sx={{ width: 36, height: 36 }}>
                      {n.actor_username?.[0]?.toUpperCase() || 'U'}
                    </Avatar>
                  </ListItemAvatar>
                  <ListItemText
                    primary={n.message || `${n.actor_username || 'Ai đó'} đã tương tác với bạn`}
                    secondary={new Date(n.created_at).toLocaleString('vi-VN')}
                  />
                </ListItemButton>
              ))}
            </List>
          )}
        </Box>
      </Popover>

      <CreatePostModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        onCreated={() => {
          setCreateOpen(false);
          onPostCreated?.();
          if (location.pathname !== '/') navigate('/');
        }}
      />
    </Box>
  );
}
