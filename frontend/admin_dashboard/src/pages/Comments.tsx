import React, { useCallback, useEffect, useState } from 'react';
import {
  Alert,
  Box,
  Button,
  Chip,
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
  Delete as DeleteIcon,
  Refresh as RefreshIcon,
  Search as SearchIcon,
  SmartToy as SmartToyIcon,
} from '@mui/icons-material';
import { ModerationScoreChip } from '../components/ModerationScoreChip';
import { adminApi, getErrorMessage, type ModerationComment } from '../services/apiClient';

type ModerationStatus = 'pending' | 'approved' | 'blocked' | 'manual_review';

interface CommentRow {
  id: string;
  content: string;
  post_id: string;
  user_id: string;
  username: string;
  created_at: string;
  is_blocked: boolean;
  toxicity_score: number;
  moderation_status: ModerationStatus;
  moderation_labels: string[];
  moderation_reason: string;
}

const statusLabel: Record<ModerationStatus, string> = {
  pending: 'Chờ AI xử lý',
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

export const Comments: React.FC = () => {
  const [comments, setComments] = useState<CommentRow[]>([]);
  const [total, setTotal] = useState(0);
  const [paginationModel, setPaginationModel] = useState<GridPaginationModel>({ page: 0, pageSize: 10 });
  const [loading, setLoading] = useState(true);
  const [processingAi, setProcessingAi] = useState(false);
  const [search, setSearch] = useState('');
  const [submittedSearch, setSubmittedSearch] = useState('');
  const [tabValue, setTabValue] = useState(0);
  const [summary, setSummary] = useState<{ pending: number; manual_review: number; blocked: number; approved: number } | null>(null);
  const [toast, setToast] = useState<{ open: boolean; message: string; severity: 'success' | 'error' }>({
    open: false,
    message: '',
    severity: 'success',
  });

  const fetchSummary = useCallback(async () => {
    try {
      const res = await adminApi.getModerationSummary();
      if (res?.comments) {
        setSummary(res.comments);
      }
    } catch {
      // Non-critical
    }
  }, []);

  const fetchComments = useCallback(async () => {
    setLoading(true);
    try {
      const statusParam = tabStatusMap[tabValue] || 'all';
      const res = await adminApi.getCommentsModeration(
        statusParam,
        submittedSearch,
        paginationModel.pageSize,
        paginationModel.page * paginationModel.pageSize,
      );
      const data = res?.items || [];

      if (data.length > 0) {
        const mappedComments = data.map((comment: ModerationComment, index: number): CommentRow => {
          const isBlocked = comment.moderation_status === 'blocked';
          const score = Number(comment.toxicity_score ?? 0);
          const derivedStatus: ModerationStatus =
            (comment.moderation_status as ModerationStatus) || (isBlocked ? 'blocked' : 'approved');

          return {
            id: comment.id || `comment-${index}`,
            content: comment.content || '',
            post_id: comment.post_id || '',
            user_id: comment.user_id || '',
            username: comment.username || `user_${comment.user_id?.substring(0, 5) || index}`,
            created_at: comment.created_at ? new Date(comment.created_at).toLocaleString('vi-VN') : 'Vừa xong',
            is_blocked: isBlocked,
            toxicity_score: score,
            moderation_status: derivedStatus,
            moderation_labels: [],
            moderation_reason: comment.moderation_reason || '',
          };
        });
        setComments(mappedComments);
      } else {
        setComments([]);
      }
      setTotal(res?.total ?? res?.count ?? 0);
    } catch (error: unknown) {
      setComments([]);
      setTotal(0);
      setToast({
        open: true,
        message: `Lỗi tải bình luận từ API: ${getErrorMessage(error, 'Không thể kết nối máy chủ.')}`,
        severity: 'error',
      });
    } finally {
      setLoading(false);
    }
  }, [tabValue, submittedSearch, paginationModel.page, paginationModel.pageSize]);

  useEffect(() => {
    const timer = setTimeout(() => {
      void fetchComments();
      void fetchSummary();
    }, 0);
    return () => clearTimeout(timer);
  }, [fetchComments, fetchSummary]);

  const submitSearch = () => {
    setSubmittedSearch(search);
    setPaginationModel((prev) => (prev.page === 0 ? prev : { ...prev, page: 0 }));
  };

  const handleSearchKeyDown = (event: React.KeyboardEvent) => {
    if (event.key === 'Enter') {
      submitSearch();
    }
  };

  const updateModeration = async (commentId: string, action: 'approve' | 'block') => {
    try {
      await adminApi.updateCommentAction(commentId, action);
      await Promise.all([fetchComments(), fetchSummary()]);
    } catch (err: unknown) {
      throw new Error(getErrorMessage(err, 'Không lưu được kết quả kiểm duyệt bình luận.'), { cause: err });
    }
  };

  const handleProcessPendingWithAi = async () => {
    setProcessingAi(true);
    try {
      const res = await adminApi.batchModerateComments();
      await Promise.all([fetchComments(), fetchSummary()]);
      setToast({
        open: true,
        message: `AI đã quét xong ${res.total_processed} bình luận (${res.approved_count} an toàn, ${res.blocked_count} đã chặn, ${res.review_count} cần xem xét).`,
        severity: 'success',
      });
    } catch (error: unknown) {
      setToast({
        open: true,
        message: getErrorMessage(error, 'Không thể xử lý bình luận bằng AI.'),
        severity: 'error',
      });
    } finally {
      setProcessingAi(false);
    }
  };

  const handleApproveComment = async (commentId: string) => {
    try {
      await updateModeration(commentId, 'approve');
      setToast({ open: true, message: 'Đã duyệt bình luận.', severity: 'success' });
    } catch (error: unknown) {
      setToast({ open: true, message: getErrorMessage(error, 'Không thể lưu trạng thái duyệt.'), severity: 'error' });
    }
  };

  const handleBlockComment = async (commentId: string) => {
    try {
      await updateModeration(commentId, 'block');
      setToast({ open: true, message: 'Đã chặn bình luận.', severity: 'success' });
    } catch (error: unknown) {
      setToast({ open: true, message: getErrorMessage(error, 'Không thể lưu trạng thái chặn.'), severity: 'error' });
    }
  };

  const handleDeleteComment = async (commentId: string) => {
    const backup = [...comments];
    setComments((prev) => prev.filter((comment) => comment.id !== commentId));
    try {
      await adminApi.deleteComment(commentId);
      setTotal((prev) => Math.max(0, prev - 1));
      setToast({ open: true, message: 'Đã xóa bình luận khỏi hệ thống.', severity: 'success' });
      await Promise.all([fetchComments(), fetchSummary()]);
    } catch (error) {
      setComments(backup);
      setToast({ open: true, message: `Không thể xóa bình luận: ${getErrorMessage(error, '')}`, severity: 'error' });
    }
  };

  const columns: GridColDef[] = [
    {
      field: 'username',
      headerName: 'Người gửi',
      width: 150,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', alignItems: 'center', height: '100%' }}>
          <Typography variant="body2" sx={{ fontWeight: 600 }}>
            @{params.value}
          </Typography>
        </Box>
      ),
    },
    { field: 'content', headerName: 'Nội dung bình luận', flex: 1.5, minWidth: 280 },
    {
      field: 'toxicity_score',
      headerName: 'Điểm AI',
      width: 120,
      renderCell: (params) => (
        <ModerationScoreChip
          score={Number(params.value || 0)}
          status={(params.row as CommentRow).moderation_status}
          bold
        />
      ),
    },
    {
      field: 'moderation_status',
      headerName: 'Trạng thái',
      width: 150,
      renderCell: (params) => (
        <Chip
          label={statusLabel[params.value as ModerationStatus] || 'Không rõ'}
          color={statusColor[params.value as ModerationStatus] || 'default'}
          size="small"
        />
      ),
    },
    { field: 'moderation_reason', headerName: 'Lý do', flex: 1, minWidth: 220 },
    { field: 'created_at', headerName: 'Thời gian', width: 170 },
    {
      field: 'actions',
      headerName: 'Kiểm duyệt',
      width: 160,
      sortable: false,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', gap: 0.5, alignItems: 'center', height: '100%' }}>
          <Tooltip title="Duyệt bình luận">
            <IconButton color="success" onClick={() => handleApproveComment(params.row.id)}>
              <CheckIcon />
            </IconButton>
          </Tooltip>
          <Tooltip title="Chặn bình luận">
            <IconButton color="warning" onClick={() => handleBlockComment(params.row.id)}>
              <BlockIcon />
            </IconButton>
          </Tooltip>
          <Tooltip title="Xóa bình luận">
            <IconButton color="error" onClick={() => handleDeleteComment(params.row.id)}>
              <DeleteIcon />
            </IconButton>
          </Tooltip>
        </Box>
      ),
    },
  ];

  return (
    <Box>
      <Box sx={{ mb: 4, display: 'flex', flexDirection: { xs: 'column', sm: 'row' }, justifyContent: 'space-between', gap: 2 }}>
        <Box>
          <Typography variant="h4" sx={{ fontWeight: 700, mb: 1 }}>
            Kiểm duyệt bình luận bằng AI
          </Typography>
          <Typography variant="body2" color="text.secondary">
            Theo dõi bình luận, điểm độc hại, nhãn AI và xử lý thủ công khi cần.
          </Typography>
        </Box>

        <Box sx={{ display: 'flex', gap: 1, alignItems: 'center', flexWrap: 'wrap', justifyContent: { xs: 'flex-start', sm: 'flex-end' } }}>
          <Tooltip title="Tải lại danh sách">
            <IconButton onClick={() => fetchComments()} disabled={loading}>
              <RefreshIcon />
            </IconButton>
          </Tooltip>
          <Button
            variant="contained"
            startIcon={<SmartToyIcon />}
            onClick={handleProcessPendingWithAi}
            disabled={processingAi || loading}
            sx={{ whiteSpace: 'nowrap' }}
          >
            {processingAi ? 'Đang xử lý...' : 'Chạy AI'}
          </Button>
          <TextField
            placeholder="Tìm bình luận (Nhấn Enter)..."
            variant="outlined"
            size="small"
            value={search}
            onChange={(event) => setSearch(event.target.value)}
            onKeyDown={handleSearchKeyDown}
            sx={{ width: { xs: '100%', sm: 340 }, bgcolor: 'background.paper', '& .MuiOutlinedInput-root': { borderRadius: 2 } }}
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

      <Paper sx={{ mb: 3, borderRadius: 1, boxShadow: '0 2px 8px rgba(0,0,0,0.03)' }}>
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

      <Paper sx={{ width: '100%', height: 590, borderRadius: 1.5, overflow: 'hidden' }}>
        <DataGrid
          rows={comments}
          columns={columns}
          loading={loading}
          paginationMode="server"
          rowCount={total}
          paginationModel={paginationModel}
          onPaginationModelChange={setPaginationModel}
          pageSizeOptions={[5, 10, 20, 50]}
          disableRowSelectionOnClick
          rowHeight={66}
          sx={{ border: 'none' }}
        />
      </Paper>

      <Snackbar
        open={toast.open}
        autoHideDuration={4000}
        onClose={() => setToast((prev) => ({ ...prev, open: false }))}
        anchorOrigin={{ vertical: 'bottom', horizontal: 'right' }}
      >
        <Alert severity={toast.severity} sx={{ width: '100%' }}>
          {toast.message}
        </Alert>
      </Snackbar>
    </Box>
  );
};

export default Comments;
