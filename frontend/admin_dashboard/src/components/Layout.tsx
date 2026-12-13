import React, { useMemo, useState } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import { authApi, type AdminUser } from '../services/apiClient';
import {
  Box,
  Drawer,
  AppBar,
  Toolbar,
  List,
  Typography,
  Divider,
  IconButton,
  ListItem,
  ListItemButton,
  ListItemIcon,
  ListItemText,
  Avatar,
  Menu,
  MenuItem,
  Tooltip,
} from '@mui/material';
import {
  Menu as MenuIcon,
  Dashboard as DashboardIcon,
  People as PeopleIcon,
  Comment as CommentIcon,
  Brightness4 as DarkIcon,
  Brightness7 as LightIcon,
  Instagram as InstagramIcon,
  PhotoLibrary as PostsIcon,
  AutoStories as StoriesIcon,
  Flag as FlagIcon,
  Assessment as AssessmentIcon,
} from '@mui/icons-material';

const drawerWidth = 260;

interface LayoutProps {
  children: React.ReactNode;
  darkMode: boolean;
  toggleDarkMode: () => void;
}

export const Layout: React.FC<LayoutProps> = ({ children, darkMode, toggleDarkMode }) => {
  const navigate = useNavigate();
  const location = useLocation();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [anchorEl, setAnchorEl] = useState<null | HTMLElement>(null);
  const [logoutState, setLogoutState] = useState<'idle' | 'pending' | 'failed'>('idle');

  const adminUser = useMemo<Partial<AdminUser> | null>(() => {
    try {
      const raw = localStorage.getItem('admin_user');
      return raw ? (JSON.parse(raw) as Partial<AdminUser>) : null;
    } catch {
      return null;
    }
  }, []);

  const displayName = adminUser?.full_name || adminUser?.username || 'Administrator';
  const displayEmail = adminUser?.email || '';
  const avatarSrc = adminUser?.avatar_url || undefined;
  const avatarFallback = displayName.charAt(0).toUpperCase();

  const menuItems = [
    { text: 'Dashboard', icon: <DashboardIcon />, path: '/' },
    { text: 'Kiểm duyệt Story', icon: <StoriesIcon />, path: '/stories' },
    { text: 'Quản lý người dùng', icon: <PeopleIcon />, path: '/users' },
    { text: 'Quản lý bài viết', icon: <PostsIcon />, path: '/posts' },
    { text: 'Kiểm duyệt bình luận', icon: <CommentIcon />, path: '/comments' },
    { text: 'Báo cáo vi phạm', icon: <FlagIcon />, path: '/reports' },
    { text: 'Đánh giá AI', icon: <AssessmentIcon />, path: '/ai-evaluation' },
  ];

  const sidebarContent = (
    <Box sx={{ height: '100%', display: 'flex', flexDirection: 'column' }}>
      <Box
        sx={{
          height: 64,
          px: 3,
          display: 'flex',
          alignItems: 'center',
          gap: 1.5,
          background: 'linear-gradient(45deg, #f09433 0%, #e6683c 25%, #dc2743 50%, #cc2366 75%, #bc1888 100%)',
          color: 'white',
        }}
      >
        <InstagramIcon fontSize="large" />
        <Typography variant="h6" sx={{ fontWeight: 700, letterSpacing: 0.5, lineHeight: 1 }}>
          InstaAdmin
        </Typography>
      </Box>
      <Divider />
      <List sx={{ px: 1.5, py: 2, flexGrow: 1 }}>
        {menuItems.map((item) => {
          const isActive = location.pathname === item.path;
          return (
            <ListItem key={item.path} disablePadding sx={{ mb: 1 }}>
              <ListItemButton
                onClick={() => {
                  navigate(item.path);
                  setMobileOpen(false);
                }}
                sx={{
                  borderRadius: 2,
                  py: 1.25,
                  backgroundColor: isActive ? 'primary.light' : 'transparent',
                  color: isActive ? 'primary.main' : 'text.primary',
                  '&:hover': {
                    backgroundColor: isActive ? 'primary.light' : 'action.hover',
                  },
                }}
              >
                <ListItemIcon
                  sx={{
                    color: isActive ? 'primary.main' : 'text.secondary',
                    minWidth: 42,
                  }}
                >
                  {item.icon}
                </ListItemIcon>
                <ListItemText
                  primary={
                    <Typography sx={{ fontWeight: isActive ? 600 : 500, fontSize: '0.95rem' }}>
                      {item.text}
                    </Typography>
                  }
                />
              </ListItemButton>
            </ListItem>
          );
        })}
      </List>
      <Divider />
      <Box sx={{ p: 2, display: 'flex', alignItems: 'center', gap: 2 }}>
        <Avatar alt={displayName} src={avatarSrc} sx={{ width: 44, height: 44 }}>
          {avatarFallback}
        </Avatar>
        <Box sx={{ overflow: 'hidden' }}>
          <Typography variant="subtitle2" noWrap sx={{ fontWeight: 600 }}>
            {displayName}
          </Typography>
          <Typography variant="caption" color="text.secondary" noWrap>
            {displayEmail}
          </Typography>
        </Box>
      </Box>
    </Box>
  );

  return (
    <Box sx={{ display: 'flex', minHeight: '100vh', bgcolor: 'background.default', maxWidth: '100%' }}>
      <AppBar
        position="fixed"
        elevation={0}
        sx={{
          width: { md: `calc(100% - ${drawerWidth}px)` },
          ml: { md: `${drawerWidth}px` },
          borderBottom: '1px solid',
          borderColor: 'divider',
          bgcolor: 'background.paper',
          color: 'text.primary',
          zIndex: (theme) => theme.zIndex.drawer + 1,
        }}
      >
        <Toolbar sx={{ justifyContent: 'space-between', px: { xs: 2, md: 3 }, height: 64 }}>
          <Box sx={{ display: 'flex', alignItems: 'center' }}>
            <IconButton
              color="inherit"
              aria-label="open drawer"
              edge="start"
              onClick={() => setMobileOpen((value) => !value)}
              sx={{ mr: 2, display: { md: 'none' } }}
            >
              <MenuIcon />
            </IconButton>
            <Typography variant="h6" sx={{ fontWeight: 600, display: { xs: 'none', sm: 'block' } }}>
              Hệ thống Quản trị Instagram Clone
            </Typography>
          </Box>

          <Box sx={{ display: 'flex', alignItems: 'center', gap: 1.5 }}>
            <Tooltip title={darkMode ? 'Chuyển sang chế độ sáng' : 'Chuyển sang chế độ tối'}>
              <IconButton onClick={toggleDarkMode} color="inherit">
                {darkMode ? <LightIcon /> : <DarkIcon />}
              </IconButton>
            </Tooltip>
            <IconButton onClick={(event) => setAnchorEl(event.currentTarget)} size="small">
              <Avatar alt={displayName} src={avatarSrc} sx={{ width: 36, height: 36 }}>
                {avatarFallback}
              </Avatar>
            </IconButton>
            <Menu
              anchorEl={anchorEl}
              open={Boolean(anchorEl)}
              onClose={() => setAnchorEl(null)}
              transformOrigin={{ horizontal: 'right', vertical: 'top' }}
              anchorOrigin={{ horizontal: 'right', vertical: 'bottom' }}
            >
              <MenuItem
                disabled={logoutState === 'pending'}
                onClick={async () => {
                  if (logoutState === 'pending') return;
                  setLogoutState('pending');
                  const refreshToken = localStorage.getItem('admin_refresh_token');
                  if (refreshToken) {
                    try {
                      await authApi.logout(refreshToken);
                    } catch {
                      setLogoutState('failed');
                      return;
                    }
                  }
                  localStorage.removeItem('admin_token');
                  localStorage.removeItem('admin_refresh_token');
                  localStorage.removeItem('admin_user');
                  setAnchorEl(null);
                  navigate('/login');
                }}
                sx={{ color: 'error.main' }}
              >
                {logoutState === 'pending' ? 'Đang đăng xuất…' :
                  logoutState === 'failed' ? 'Đăng xuất thất bại. Thử lại' : 'Đăng xuất'}
              </MenuItem>
            </Menu>
          </Box>
        </Toolbar>
      </AppBar>

      <Drawer
        variant="temporary"
        open={mobileOpen}
        onClose={() => setMobileOpen(false)}
        ModalProps={{ keepMounted: true }}
        sx={{
          display: { xs: 'block', md: 'none' },
          '& .MuiDrawer-paper': { boxSizing: 'border-box', width: drawerWidth },
        }}
      >
        {sidebarContent}
      </Drawer>

      <Drawer
        variant="permanent"
        sx={{
          display: { xs: 'none', md: 'block' },
          width: drawerWidth,
          flexShrink: 0,
          '& .MuiDrawer-paper': {
            boxSizing: 'border-box',
            width: drawerWidth,
            borderRight: '1px solid',
            borderColor: 'divider',
          },
        }}
        open
      >
        {sidebarContent}
      </Drawer>

      <Box
        component="main"
        sx={{
          flexGrow: 1,
          p: { xs: 2, md: 4 },
          mt: '64px',
          minWidth: 0,
          width: { xs: '100%', md: `calc(100% - ${drawerWidth}px)` },
        }}
      >
        {children}
      </Box>
    </Box>
  );
};
