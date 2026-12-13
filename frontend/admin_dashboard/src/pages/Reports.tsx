import React, { useCallback, useEffect, useState } from 'react';
import {
  Alert,
  Box,
  Button,
  Chip,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  IconButton,
  InputAdornment,
  Paper,
  Snackbar,
  Stack,
  Tab,
  Tabs,
  TextField,
  Tooltip,
  Typography,
} from '@mui/material';
import { DataGrid } from '@mui/x-data-grid';
import type { GridColDef, GridPaginationModel } from '@mui/x-data-grid';
import { CheckCircle, Close, Delete, Search as SearchIcon, Visibility } from '@mui/icons-material';
import { adminApi, type ReportItem } from '../services/apiClient';

type ReportStatus = 'pending' | 'approved' | 'rejected';
type TargetType = 'post' | 'comment' | 'user' | 'story';

interface ReportRow {
  id: string;
  reporter_id: string;
  reporter_username: string;
  target_type: TargetType;
  target_id: string;
  reason: string;
  description: string;
  status: ReportStatus;
  created_at: string;
}

const statusLabel: Record<ReportStatus, string> = {
  pending: 'Chờ xử lý',
  approved: 'Đã chấp nhận',
  rejected: 'Đã từ chối',
};

const targetLabel: Record<TargetType, string> = {
  story: 'Story',
  post: 'Bài viết',
  comment: 'Bình luận',
  user: 'Người dùng',
};

export const Reports: React.FC = () => {
  const [reports, setReports] = useState<ReportRow[]>([]);
  const [total, setTotal] = useState(0);
  const [paginationModel, setPaginationModel] = useState<GridPaginationModel>({ page: 0, pageSize: 10 });
  const [loading, setLoading] = useState(true);
  const [statusFilter, setStatusFilter] = useState<'all' | ReportStatus>('all');
  const [search, setSearch] = useState('');
  const [selectedReport, setSelectedReport] = useState<ReportRow | null>(null);
  const [toast, setToast] = useState<{ open: boolean; message: string; severity: 'success' | 'error' }>({
    open: false,
    message: '',
    severity: 'success',
  });

  const fetchReports = useCallback(async () => {
    setLoading(true);
    try {
      const res = await adminApi.getReports(
        statusFilter === 'all' ? '' : statusFilter,
        search,
        paginationModel.pageSize,
        paginationModel.page * paginationModel.pageSize,
      );

      if (res?.items && res.items.length > 0) {
        setReports(
          res.items.map((report: ReportItem, index: number) => ({
            id: report.id || `report-${index}`,
            reporter_id: report.reporter_id || '',
            reporter_username: report.reporter_username || 'anonymous',
            target_type: (report.target_type as TargetType) || 'post',
            target_id: report.target_id || '',
            reason: report.reason || 'Không rõ lý do',
            description: report.description || '',
            status: (report.status as ReportStatus) || 'pending',
            created_at: report.created_at ? new Date(report.created_at).toLocaleString('vi-VN') : 'Vừa xong',
          })),
        );
      } else {
        setReports([]);
      }
      setTotal(res?.total ?? res?.count ?? 0);
    } catch (error: unknown) {
      setReports([]);
      setTotal(0);
      const message = error instanceof Error ? error.message : 'Lỗi không xác định';
      setToast({
        open: true,
        message: `Lỗi tải danh sách báo cáo: ${message}`,
        severity: 'error',
      });
    } finally {
      setLoading(false);
    }
  }, [statusFilter, search, paginationModel.page, paginationModel.pageSize]);

  useEffect(() => {
    const timer = setTimeout(() => {
      void fetchReports();
    }, 300);
    return () => clearTimeout(timer);
  }, [fetchReports]);

  const updateReportStatus = async (id: string, status: ReportStatus) => {
    try {
      await adminApi.resolveReport(id, status === 'approved' ? 'approved' : 'rejected', false);
      setReports((prev) => prev.map((report) => (report.id === id ? { ...report, status } : report)));
      setToast({ open: true, message: 'Đã cập nhật trạng thái report.', severity: 'success' });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Lỗi cập nhật report.';
      setToast({ open: true, message, severity: 'error' });
    }
  };

  const deleteTarget = async (report: ReportRow) => {
    try {
      // Backend handles cascading delete of target (post/comment/story/user) and resolves report in one transaction
      await adminApi.resolveReport(report.id, 'approved', true);
      setReports((prev) => prev.map((r) => (r.id === report.id ? { ...r, status: 'approved' } : r)));
      setSelectedReport(null);
      setToast({ open: true, message: 'Đã chấp thuận báo cáo và xóa nội dung vi phạm.', severity: 'success' });
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : 'Không thể xử lý báo cáo.';
      setToast({ open: true, message, severity: 'error' });
    }
  };

  const columns: GridColDef[] = [
    {
      field: 'reporter_username',
      headerName: 'Người báo cáo',
      width: 160,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', alignItems: 'center', height: '100%' }}>
          <Typography variant="body2" sx={{ fontWeight: 600 }}>
            @{params.value}
          </Typography>
        </Box>
      ),
    },
    {
      field: 'target_type',
      headerName: 'Đối tượng',
      width: 130,
      renderCell: (params) => <Chip label={targetLabel[params.value as TargetType]} size="small" />,
    },
    { field: 'reason', headerName: 'Lý do', width: 180 },
    { field: 'description', headerName: 'Mô tả', flex: 1, minWidth: 260 },
    {
      field: 'status',
      headerName: 'Trạng thái',
      width: 150,
      renderCell: (params) => {
        const status = params.value as ReportStatus;
        return (
          <Chip
            label={statusLabel[status]}
            color={status === 'approved' ? 'success' : status === 'rejected' ? 'default' : 'warning'}
            size="small"
          />
        );
      },
    },
    { field: 'created_at', headerName: 'Thời gian', width: 170 },
    {
      field: 'actions',
      headerName: 'Xử lý',
      width: 180,
      sortable: false,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', gap: 0.5, height: '100%', alignItems: 'center' }}>
          <Tooltip title="Xem chi tiết báo cáo">
            <IconButton onClick={() => setSelectedReport(params.row)}>
              <Visibility />
            </IconButton>
          </Tooltip>
          <Tooltip title="Chấp nhận report">
            <IconButton color="success" onClick={() => updateReportStatus(params.row.id, 'approved')}>
              <CheckCircle />
            </IconButton>
          </Tooltip>
          <Tooltip title="Từ chối report">
            <IconButton color="inherit" onClick={() => updateReportStatus(params.row.id, 'rejected')}>
              <Close />
            </IconButton>
          </Tooltip>
          <Tooltip title="Xử lý nội dung">
            <IconButton color="error" onClick={() => deleteTarget(params.row)}>
              <Delete />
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
            Báo cáo vi phạm
          </Typography>
          <Typography variant="body2" color="text.secondary">
            Xử lý report từ người dùng cho bài viết, bình luận và tài khoản.
          </Typography>
        </Box>
        <TextField
          placeholder="Tìm report..."
          size="small"
          value={search}
          onChange={(event) => {
            setSearch(event.target.value);
            setPaginationModel((prev) => ({ ...prev, page: 0 }));
          }}
          sx={{ width: { xs: '100%', sm: 320 }, bgcolor: 'background.paper' }}
          slotProps={{
            input: {
              startAdornment: (
                <InputAdornment position="start">
                  <SearchIcon color="action" />
                </InputAdornment>
              ),
            },
          }}
        />
      </Box>

      <Paper sx={{ mb: 2 }}>
        <Tabs
          value={statusFilter}
          onChange={(_, val: 'all' | ReportStatus) => {
            setStatusFilter(val);
            setPaginationModel((prev) => ({ ...prev, page: 0 }));
          }}
        >
          <Tab label="Tất cả" value="all" />
          <Tab label="Chờ duyệt" value="pending" />
          <Tab label="Đã duyệt" value="approved" />
          <Tab label="Đã từ chối" value="rejected" />
        </Tabs>
      </Paper>

      <Paper sx={{ height: 620, width: '100%', overflow: 'hidden' }}>
        <DataGrid
          rows={reports}
          columns={columns}
          loading={loading}
          paginationMode="server"
          rowCount={total}
          paginationModel={paginationModel}
          onPaginationModelChange={setPaginationModel}
          pageSizeOptions={[5, 10, 20, 50]}
          disableRowSelectionOnClick
          sx={{ border: 'none' }}
        />
      </Paper>

      <Dialog open={Boolean(selectedReport)} onClose={() => setSelectedReport(null)} maxWidth="sm" fullWidth>
        <DialogTitle>Chi tiết báo cáo vi phạm</DialogTitle>
        <DialogContent dividers>
          {selectedReport && (
            <Stack spacing={1.5}>
              <Typography variant="body2">
                <strong>Người báo cáo:</strong> @{selectedReport.reporter_username}
              </Typography>
              <Typography variant="body2">
                <strong>Loại đối tượng:</strong> {targetLabel[selectedReport.target_type]}
              </Typography>
              <Typography variant="body2" sx={{ wordBreak: 'break-all' }}>
                <strong>Mã đối tượng:</strong> {selectedReport.target_id || 'N/A'}
              </Typography>
              <Divider />
              <Typography variant="body2">
                <strong>Lý do:</strong> {selectedReport.reason}
              </Typography>
              <Typography variant="body2">
                <strong>Mô tả:</strong> {selectedReport.description || 'Không có mô tả thêm'}
              </Typography>
              <Typography variant="body2">
                <strong>Trạng thái:</strong> {statusLabel[selectedReport.status]}
              </Typography>
              <Typography variant="body2" color="text.secondary">
                <strong>Thời gian:</strong> {selectedReport.created_at}
              </Typography>
            </Stack>
          )}
        </DialogContent>
        <DialogActions>
          {selectedReport && (
            <>
              <Button
                color="success"
                onClick={async () => {
                  await updateReportStatus(selectedReport.id, 'approved');
                  setSelectedReport(null);
                }}
              >
                Chấp nhận
              </Button>
              <Button
                color="inherit"
                onClick={async () => {
                  await updateReportStatus(selectedReport.id, 'rejected');
                  setSelectedReport(null);
                }}
              >
                Từ chối
              </Button>
              <Button color="error" onClick={() => deleteTarget(selectedReport)}>
                Xóa nội dung
              </Button>
            </>
          )}
          <Button onClick={() => setSelectedReport(null)}>Đóng</Button>
        </DialogActions>
      </Dialog>

      <Snackbar open={toast.open} autoHideDuration={4000} onClose={() => setToast((prev) => ({ ...prev, open: false }))}>
        <Alert severity={toast.severity}>{toast.message}</Alert>
      </Snackbar>
    </Box>
  );
};

export default Reports;
