import React, { useCallback, useEffect, useState } from 'react';
import {
  Alert,
  Box,
  Button,
  Chip,
  Dialog,
  DialogContent,
  IconButton,
  InputAdornment,
  Paper,
  Snackbar,
  Tab,
  Tabs,
  TextField,
  Tooltip,
  Typography,
} from '@mui/material';
import { DataGrid } from '@mui/x-data-grid';
import type { GridColDef, GridPaginationModel } from '@mui/x-data-grid';
import {
  Block as BlockIcon,
  Check as CheckIcon,
  Close,
  Delete as DeleteIcon,
  PlayArrow as PlayIcon,
  Refresh as RefreshIcon,
  Search as SearchIcon,
  SmartToy as SmartToyIcon,
} from '@mui/icons-material';
import { ModerationScoreChip } from '../components/ModerationScoreChip';
import { adminApi, getErrorMessage, type AdminStory } from '../services/apiClient';

type ModerationStatus = 'pending' | 'approved' | 'blocked' | 'manual_review';
type MediaType = 'image' | 'video';

interface StoryRow {
  id: string;
  username: string;
  content_type: MediaType;
  content_url: string;
  created_at: string;
  expires_at: string;
  is_blocked: boolean;
  moderation_score: number;
  moderation_status: ModerationStatus;
  moderation_reason: string;
}

const statusLabel: Record<ModerationStatus, string> = {
  pending: 'Chờ AI',
  approved: 'Đã duyệt',
  blocked: 'Bị chặn',
  manual_review: 'Cần duyệt tay',
};

const statusColor: Record<ModerationStatus, 'default' | 'success' | 'error' | 'warning'> = {
  pending: 'default',
  approved: 'success',
  blocked: 'error',
  manual_review: 'warning',
};

const tabStatusMap: Record<number, string> = {
  0: 'all',
  1: 'pending',
  2: 'manual_review',
  3: 'blocked',
  4: 'approved',
};

export const Stories: React.FC = () => {
  const [stories, setStories] = useState<StoryRow[]>([]);
  const [total, setTotal] = useState(0);
  const [paginationModel, setPaginationModel] = useState<GridPaginationModel>({ page: 0, pageSize: 10 });
  const [loading, setLoading] = useState(true);
  const [processingAi, setProcessingAi] = useState(false);
  const [search, setSearch] = useState('');
  const [submittedSearch, setSubmittedSearch] = useState('');
  const [tabValue, setTabValue] = useState(0);
  const [summary, setSummary] = useState<{ pending: number; manual_review: number; blocked: number; approved: number } | null>(null);
  const [preview, setPreview] = useState<StoryRow | null>(null);
  const [toast, setToast] = useState<{ open: boolean; message: string; severity: 'success' | 'error' }>({
    open: false,
    message: '',
    severity: 'success',
  });

  const fetchSummary = useCallback(async () => {
    try {
      const res = await adminApi.getModerationSummary();
      if (res?.stories) {
        setSummary(res.stories);
      }
    } catch {
      // Non-critical
    }
  }, []);

  const fetchStories = useCallback(async () => {
    setLoading(true);
    try {
      const statusParam = tabStatusMap[tabValue] || 'all';
      const res = await adminApi.getAdminStories(
        statusParam,
        submittedSearch,
        paginationModel.pageSize,
        paginationModel.page * paginationModel.pageSize,
      );
      const data = res?.items || [];
      setStories(
        data.map((story: AdminStory, index: number) => {
          const isBlocked = Boolean(story.is_blocked);
          return {
            id: story.id || `story-${index}`,
            username: story.username || `user_${story.user_id?.substring(0, 5) || index}`,
            content_type: story.content_type === 'video' ? 'video' : 'image',
            content_url: story.content_url || '',
            created_at: story.created_at ? new Date(story.created_at).toLocaleString('vi-VN') : 'Vừa xong',
            expires_at: story.expires_at ? new Date(story.expires_at).toLocaleString('vi-VN') : '',
            is_blocked: isBlocked,
            moderation_score: Number(story.moderation_score ?? 0),
            moderation_status: (story.moderation_status as ModerationStatus) || (isBlocked ? 'blocked' : 'pending'),
            moderation_reason: story.moderation_reason || 'Pending AI media moderation',
          };
        }),
      );
      setTotal(res?.total ?? res?.count ?? 0);
    } catch (error: unknown) {
      setStories([]);
      setTotal(0);
      setToast({ open: true, message: `Không tải được story. ${getErrorMessage(error, '')}`, severity: 'error' });
    } finally {
      setLoading(false);
    }
  }, [tabValue, submittedSearch, paginationModel.page, paginationModel.pageSize]);

  useEffect(() => {
    const timer = setTimeout(() => {
      void fetchStories();
      void fetchSummary();
    }, 0);
    return () => clearTimeout(timer);
  }, [fetchStories, fetchSummary]);

  const submitSearch = () => {
    setSubmittedSearch(search);
    setPaginationModel((prev) => (prev.page === 0 ? prev : { ...prev, page: 0 }));
  };

  const handleSearchKeyDown = (event: React.KeyboardEvent) => {
    if (event.key === 'Enter') {
      submitSearch();
    }
  };

  const handleModerateStory = async (storyId: string, action: 'approve' | 'block') => {
    try {
      const res = await adminApi.updateStoryAction(storyId, action);
      await Promise.all([fetchStories(), fetchSummary()]);
      setToast({
        open: true,
        message: res.is_blocked ? 'Đã chặn story.' : 'Đã duyệt story.',
        severity: 'success',
      });
    } catch (error: unknown) {
      setToast({ open: true, message: getErrorMessage(error, 'Không thể cập nhật trạng thái story.'), severity: 'error' });
    }
  };

  const handleProcessPendingWithAi = async () => {
    setProcessingAi(true);
    try {
      const res = await adminApi.batchModerateStories();
      setToast({
        open: true,
        message: `AI đã xử lý ${res.total_processed} story (Duyệt: ${res.approved_count}, Chặn: ${res.blocked_count}, Xem xét: ${res.review_count}).`,
        severity: 'success',
      });
      await Promise.all([fetchStories(), fetchSummary()]);
    } catch (error: unknown) {
      setToast({ open: true, message: getErrorMessage(error, 'Không thể xử lý story bằng AI.'), severity: 'error' });
    } finally {
      setProcessingAi(false);
    }
  };

  const handleDeleteStory = async (storyId: string) => {
    const backup = [...stories];
    setStories((prev) => prev.filter((story) => story.id !== storyId));
    try {
      await adminApi.deleteStory(storyId);
      setTotal((prev) => Math.max(0, prev - 1));
      setToast({ open: true, message: 'Đã xóa story.', severity: 'success' });
      await Promise.all([fetchStories(), fetchSummary()]);
    } catch (error) {
      setStories(backup);
      setToast({ open: true, message: `Không thể xóa story: ${getErrorMessage(error, '')}`, severity: 'error' });
    }
  };

  const columns: GridColDef[] = [
    {
      field: 'content_url',
      headerName: 'Media',
      width: 110,
      renderCell: (params) => (
        <Box onClick={() => setPreview(params.row)} sx={{ position: 'relative', width: 50, height: 50, cursor: 'pointer' }}>
          <Box component="img" src={params.row.content_type === 'video' ? '' : params.value} alt="story" sx={{ width: 50, height: 50, borderRadius: 1, objectFit: 'cover', bgcolor: 'grey.200' }} />
          {params.row.content_type === 'video' && (
            <Box sx={{ position: 'absolute', inset: 0, display: 'grid', placeItems: 'center', bgcolor: 'rgba(0,0,0,.35)', borderRadius: 1 }}>
              <PlayIcon sx={{ color: 'white' }} />
            </Box>
          )}
        </Box>
      ),
      sortable: false,
      filterable: false,
    },
    { field: 'username', headerName: 'Người đăng', width: 160 },
    {
      field: 'content_type',
      headerName: 'Loại',
      width: 100,
      renderCell: (params) => <Chip label={params.value === 'video' ? 'Video' : 'Ảnh'} size="small" />,
    },
    {
      field: 'moderation_score',
      headerName: 'Điểm AI',
      width: 110,
      renderCell: (params) => (
        <ModerationScoreChip
          score={Number(params.value || 0)}
          status={(params.row as StoryRow).moderation_status}
        />
      ),
    },
    {
      field: 'moderation_status',
      headerName: 'Trạng thái',
      width: 140,
      renderCell: (params) => <Chip label={statusLabel[params.value as ModerationStatus]} color={statusColor[params.value as ModerationStatus]} size="small" />,
    },
    { field: 'moderation_reason', headerName: 'Lý do', flex: 1, minWidth: 240 },
    { field: 'created_at', headerName: 'Ngày đăng', width: 170 },
    { field: 'expires_at', headerName: 'Hết hạn', width: 170 },
    {
      field: 'actions',
      headerName: 'Kiểm duyệt',
      width: 190,
      sortable: false,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', gap: 0.5, alignItems: 'center', height: '100%' }}>
          <Tooltip title="Duyệt story">
            <IconButton color="success" onClick={() => handleModerateStory(params.row.id, 'approve')}>
              <CheckIcon />
            </IconButton>
          </Tooltip>
          <Tooltip title="Chặn story">
            <IconButton color="warning" onClick={() => handleModerateStory(params.row.id, 'block')}>
              <BlockIcon />
            </IconButton>
          </Tooltip>
          <Tooltip title="Xóa story">
            <IconButton color="error" onClick={() => handleDeleteStory(params.row.id)}>
              <DeleteIcon />
            </IconButton>
          </Tooltip>
        </Box>
      ),
    },
  ];

  return (
    <Box>
      <Box sx={{ mb: 4, display: 'flex', justifyContent: 'space-between', flexDirection: { xs: 'column', sm: 'row' }, gap: 2 }}>
        <Box>
          <Typography variant="h4" sx={{ fontWeight: 700, mb: 1 }}>
            Kiểm duyệt story
          </Typography>
          <Typography variant="body2" color="text.secondary">
            Theo dõi ảnh/video story trước khi hiển thị cho người dùng khác.
          </Typography>
        </Box>
        <Box sx={{ display: 'flex', gap: 1, alignItems: 'center', flexWrap: 'wrap', justifyContent: { xs: 'flex-start', sm: 'flex-end' } }}>
          <Tooltip title="Tải lại danh sách">
            <IconButton onClick={() => fetchStories()} disabled={loading}>
              <RefreshIcon />
            </IconButton>
          </Tooltip>
          <Button variant="contained" startIcon={<SmartToyIcon />} onClick={handleProcessPendingWithAi} disabled={processingAi || loading}>
            {processingAi ? 'Đang xử lý...' : 'Chạy AI'}
          </Button>
          <TextField
            placeholder="Tìm story (Nhấn Enter)..."
            size="small"
            value={search}
            onChange={(event) => setSearch(event.target.value)}
            onKeyDown={handleSearchKeyDown}
            sx={{ width: { xs: '100%', sm: 320 }, bgcolor: 'background.paper' }}
            slotProps={{
              input: {
                startAdornment: (
                  <InputAdornment position="start">
                    <SearchIcon color="action" />
                  </InputAdornment>
                ),
                endAdornment: (
                  <InputAdornment position="end">
                    <IconButton size="small" onClick={submitSearch}>
                      <SearchIcon fontSize="small" />
                    </IconButton>
                  </InputAdornment>
                ),
              },
            }}
          />
        </Box>
      </Box>

      <Paper sx={{ mb: 3, borderRadius: 1 }}>
        <Tabs
          value={tabValue}
          onChange={(_event, value) => {
            setTabValue(value);
            setPaginationModel((prev) => ({ ...prev, page: 0 }));
          }}
          variant="scrollable"
        >
          <Tab label="Tất cả" />
          <Tab label={`Chờ AI ${summary ? `(${summary.pending})` : ''}`} />
          <Tab label={`Cần duyệt tay ${summary ? `(${summary.manual_review})` : ''}`} />
          <Tab label={`Bị chặn ${summary ? `(${summary.blocked})` : ''}`} />
          <Tab label={`Đã duyệt ${summary ? `(${summary.approved})` : ''}`} />
        </Tabs>
      </Paper>

      <Paper sx={{ height: 620, width: '100%', overflow: 'hidden' }}>
        <DataGrid
          rows={stories}
          columns={columns}
          loading={loading}
          paginationMode="server"
          rowCount={total}
          paginationModel={paginationModel}
          onPaginationModelChange={setPaginationModel}
          pageSizeOptions={[5, 10, 20, 50]}
          disableRowSelectionOnClick
          rowHeight={64}
          sx={{ border: 'none' }}
        />
      </Paper>

      <Dialog open={Boolean(preview)} onClose={() => setPreview(null)} maxWidth="sm" fullWidth>
        <Box sx={{ display: 'flex', justifyContent: 'flex-end', p: 1 }}>
          <IconButton onClick={() => setPreview(null)}>
            <Close />
          </IconButton>
        </Box>
        <DialogContent sx={{ pt: 0 }}>
          {preview?.content_type === 'video' ? (
            <Box component="video" src={preview.content_url} controls autoPlay sx={{ width: '100%', maxHeight: '65vh', bgcolor: 'black' }} />
          ) : (
            <Box component="img" src={preview?.content_url} alt="story preview" sx={{ width: '100%', maxHeight: '65vh', objectFit: 'contain' }} />
          )}
          {preview && (
            <Box sx={{ mt: 2 }}>
              <Typography sx={{ fontWeight: 700 }}>@{preview.username}</Typography>
              <Typography variant="body2" color="text.secondary">
                {preview.moderation_reason}
              </Typography>
            </Box>
          )}
        </DialogContent>
      </Dialog>

      <Snackbar open={toast.open} autoHideDuration={4000} onClose={() => setToast((prev) => ({ ...prev, open: false }))}>
        <Alert severity={toast.severity}>{toast.message}</Alert>
      </Snackbar>
    </Box>
  );
};

export default Stories;
