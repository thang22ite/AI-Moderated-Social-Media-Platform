import React, { useEffect, useState } from 'react';
import {
  Alert,
  Avatar,
  Box,
  Card,
  CardContent,
  Chip,
  Grid,
  LinearProgress,
  Paper,
  Typography,
  useTheme,
} from '@mui/material';
import {
  Block as BlockIcon,
  Comment as CommentIcon,
  Flag as FlagIcon,
  People as PeopleIcon,
  PhotoLibrary as PostsIcon,
} from '@mui/icons-material';
import {
  Area,
  AreaChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from 'recharts';
import { adminApi, type AdminUser, type DashboardCharts } from '../services/apiClient';

export const Dashboard: React.FC = () => {
  const theme = useTheme();
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState({
    totalUsers: 0,
    totalPosts: 0,
    totalComments: 0,
    blockedComments: 0,
    pendingReports: 0,
  });
  const [recentUsers, setRecentUsers] = useState<AdminUser[]>([]);
  const [weeklyChartData, setWeeklyChartData] = useState<DashboardCharts['weekly_data']>([]);
  const [moderationChartData, setModerationChartData] = useState<DashboardCharts['moderation_data']>([]);
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  useEffect(() => {
    const fetchStats = async () => {
      setLoading(true);
      setErrorMsg(null);
      try {
        const [data, usersRes, chartsRes] = await Promise.all([
          adminApi.getStats(),
          adminApi.getUsers('', 5, 0),
          adminApi.getCharts(),
        ]);

        setStats({
          totalUsers: data?.total_users ?? 0,
          totalPosts: data?.total_posts ?? 0,
          totalComments: data?.total_comments ?? 0,
          blockedComments: data?.blocked_content ?? 0,
          pendingReports: data?.total_reports ?? 0,
        });

        setRecentUsers(usersRes?.items?.length ? usersRes.items : []);
        setWeeklyChartData(chartsRes?.weekly_data ?? []);
        setModerationChartData(chartsRes?.moderation_data ?? []);
      } catch (error) {
        console.error('Error fetching dashboard statistics:', error);
        setErrorMsg(error instanceof Error ? error.message : 'Không thể tải dữ liệu thống kê từ máy chủ.');
      } finally {
        setLoading(false);
      }
    };

    fetchStats();
  }, []);

  const statCards = [
    { title: 'Tổng người dùng', value: stats.totalUsers, icon: <PeopleIcon />, color: '#3f51b5' },
    { title: 'Tổng bài viết', value: stats.totalPosts, icon: <PostsIcon />, color: '#e91e63' },
    { title: 'Tổng bình luận', value: stats.totalComments, icon: <CommentIcon />, color: '#009688' },
    { title: 'Nội dung bị chặn', value: stats.blockedComments, icon: <BlockIcon />, color: '#f44336' },
    { title: 'Report chờ xử lý', value: stats.pendingReports, icon: <FlagIcon />, color: '#ff9800' },
  ];

  return (
    <Box>
      <Box sx={{ mb: 4 }}>
        <Typography variant="h4" sx={{ fontWeight: 700, mb: 1 }}>
          Dashboard tổng quan
        </Typography>
        <Typography variant="body2" color="text.secondary">
          Giám sát người dùng, nội dung, report và hiệu quả kiểm duyệt AI.
        </Typography>
      </Box>

      {loading && <LinearProgress sx={{ mb: 3 }} />}
      {errorMsg && (
        <Alert severity="error" sx={{ mb: 3 }} onClose={() => setErrorMsg(null)}>
          {errorMsg}
        </Alert>
      )}

      <Grid container spacing={3} sx={{ mb: 4 }}>
        {statCards.map((card) => (
          <Grid size={{ xs: 12, sm: 6, md: 2.4 }} key={card.title}>
            <Card sx={{ height: '100%', bgcolor: card.color, color: 'white' }}>
              <CardContent>
                <Box sx={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <Box>
                    <Typography variant="body2" sx={{ opacity: 0.85 }}>
                      {card.title}
                    </Typography>
                    <Typography variant="h4" sx={{ fontWeight: 800, mt: 1 }}>
                      {card.value}
                    </Typography>
                  </Box>
                  <Box sx={{ opacity: 0.35 }}>{React.cloneElement(card.icon, { fontSize: 'large' })}</Box>
                </Box>
              </CardContent>
            </Card>
          </Grid>
        ))}
      </Grid>

      <Grid container spacing={3} sx={{ mb: 4 }}>
        <Grid size={{ xs: 12, md: 8 }}>
          <Paper sx={{ p: 3, height: 400 }}>
            <Typography variant="h6" sx={{ fontWeight: 700, mb: 3 }}>
              Tăng trưởng và kiểm duyệt theo tuần
            </Typography>
            <ResponsiveContainer width="100%" height="85%">
              <AreaChart data={weeklyChartData}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} />
                <XAxis dataKey="name" />
                <YAxis />
                <Tooltip />
                <Area type="monotone" dataKey="users" name="Người dùng mới" stroke={theme.palette.primary.main} fill={theme.palette.primary.light} />
                <Area type="monotone" dataKey="posts" name="Bài viết mới" stroke={theme.palette.secondary.main} fill="#f0943333" />
                <Area type="monotone" dataKey="blocked" name="Nội dung bị chặn" stroke="#f44336" fill="#f4433633" />
              </AreaChart>
            </ResponsiveContainer>
          </Paper>
        </Grid>

        <Grid size={{ xs: 12, md: 4 }}>
          <Paper sx={{ p: 3, height: 400 }}>
            <Typography variant="h6" sx={{ fontWeight: 700, mb: 3 }}>
              Tỷ lệ kiểm duyệt AI
            </Typography>
            <ResponsiveContainer width="100%" height="80%">
              <PieChart>
                <Pie data={moderationChartData} cx="50%" cy="45%" innerRadius={60} outerRadius={85} dataKey="value">
                  {moderationChartData.map((entry) => (
                    <Cell key={entry.name} fill={entry.color} />
                  ))}
                </Pie>
                <Tooltip />
                <Legend verticalAlign="bottom" />
              </PieChart>
            </ResponsiveContainer>
          </Paper>
        </Grid>
      </Grid>

      <Paper sx={{ p: 3 }}>
        <Typography variant="h6" sx={{ fontWeight: 700, mb: 2 }}>
          Người dùng mới
        </Typography>
        <Box sx={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
          {recentUsers.length === 0 ? (
            <Typography variant="body2" color="text.secondary">
              Chưa có người dùng mới nào.
            </Typography>
          ) : (
            recentUsers.map((user) => (
              <Box key={user.id} sx={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <Box sx={{ display: 'flex', alignItems: 'center', gap: 2 }}>
                  <Avatar src={user.avatar_url} />
                  <Box>
                    <Typography sx={{ fontWeight: 600 }}>{user.full_name || 'Instagram User'}</Typography>
                    <Typography variant="caption" color="text.secondary">
                      @{user.username}
                    </Typography>
                  </Box>
                </Box>
                <Chip label={user.email || 'N/A'} size="small" variant="outlined" />
              </Box>
            ))
          )}
        </Box>
      </Paper>
    </Box>
  );
};

export default Dashboard;
