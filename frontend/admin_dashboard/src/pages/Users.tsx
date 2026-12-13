import React, { useCallback, useEffect, useState } from 'react';
import {
  Alert,
  Avatar,
  Box,
  Button,
  IconButton,
  InputAdornment,
  Paper,
  Snackbar,
  TextField,
  Tooltip,
  Typography,
} from '@mui/material';
import { DataGrid } from '@mui/x-data-grid';
import type { GridColDef, GridPaginationModel } from '@mui/x-data-grid';
import { Block as BlockIcon, CheckCircle as UnblockIcon, Search as SearchIcon } from '@mui/icons-material';
import { adminApi, type AdminUser } from '../services/apiClient';

interface UserRow {
  id: string;
  full_name: string;
  username: string;
  email: string;
  avatar_url: string;
  is_blocked: boolean;
}

export const Users: React.FC = () => {
  const [users, setUsers] = useState<UserRow[]>([]);
  const [total, setTotal] = useState(0);
  const [paginationModel, setPaginationModel] = useState<GridPaginationModel>({ page: 0, pageSize: 10 });
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const [toast, setToast] = useState<{ open: boolean; message: string; severity: 'success' | 'error' }>({
    open: false,
    message: '',
    severity: 'success',
  });

  const fetchUsers = useCallback(async () => {
    setLoading(true);
    try {
      const res = await adminApi.getUsers(
        search,
        paginationModel.pageSize,
        paginationModel.page * paginationModel.pageSize,
      );

      setUsers(
        res?.items?.length
          ? res.items.map((user: AdminUser, index: number) => ({
              id: user.id || `user-${index}`,
              full_name: user.full_name || 'Không tên',
              username: user.username || 'user',
              email: user.email || 'N/A',
              avatar_url: user.avatar_url || '',
              is_blocked: Boolean(user.is_blocked),
            }))
          : [],
      );
      setTotal(res?.total ?? res?.count ?? 0);
    } catch (error: unknown) {
      setUsers([]);
      setTotal(0);
      const message = error instanceof Error ? error.message : 'Lỗi không xác định';
      setToast({ open: true, message: `Không tải được người dùng: ${message}`, severity: 'error' });
    } finally {
      setLoading(false);
    }
  }, [search, paginationModel.page, paginationModel.pageSize]);

  useEffect(() => {
    const timer = setTimeout(() => {
      void fetchUsers();
    }, 300);
    return () => clearTimeout(timer);
  }, [fetchUsers]);

  const toggleUserBlockStatus = async (userId: string, currentStatus: boolean) => {
    const nextStatus = !currentStatus;
    setUsers((prev) => prev.map((user) => (user.id === userId ? { ...user, is_blocked: nextStatus } : user)));
    try {
      await adminApi.setUserBlocked(userId, nextStatus);
      setToast({
        open: true,
        message: nextStatus ? 'Đã khóa người dùng.' : 'Đã mở khóa người dùng.',
        severity: 'success',
      });
    } catch (error: unknown) {
      setUsers((prev) => prev.map((user) => (user.id === userId ? { ...user, is_blocked: currentStatus } : user)));
      const message = error instanceof Error ? error.message : 'Không thể cập nhật trạng thái người dùng.';
      setToast({ open: true, message, severity: 'error' });
    }
  };

  const columns: GridColDef[] = [
    {
      field: 'avatar_url',
      headerName: 'Ảnh',
      width: 90,
      renderCell: (params) => <Avatar src={params.value} alt={params.row.full_name} />,
      sortable: false,
      filterable: false,
    },
    { field: 'full_name', headerName: 'Họ và tên', flex: 1, minWidth: 180 },
    {
      field: 'username',
      headerName: 'Username',
      flex: 1,
      minWidth: 150,
      renderCell: (params) => (
        <Box sx={{ display: 'flex', alignItems: 'center', height: '100%' }}>
          <Typography variant="body2" sx={{ fontWeight: 600 }}>
            @{params.value}
          </Typography>
        </Box>
      ),
    },
    { field: 'email', headerName: 'Email', flex: 1.3, minWidth: 220 },
    {
      field: 'is_blocked',
      headerName: 'Trạng thái',
      width: 150,
      renderCell: (params) => (
        <Button variant="contained" size="small" color={params.value ? 'error' : 'success'} sx={{ pointerEvents: 'none' }}>
          {params.value ? 'Đã khóa' : 'Hoạt động'}
        </Button>
      ),
    },
    {
      field: 'actions',
      headerName: 'Thao tác',
      width: 130,
      sortable: false,
      renderCell: (params) => (
        <Tooltip title={params.row.is_blocked ? 'Mở khóa tài khoản' : 'Khóa tài khoản'}>
          <IconButton
            color={params.row.is_blocked ? 'success' : 'error'}
            onClick={() => toggleUserBlockStatus(params.row.id, params.row.is_blocked)}
          >
            {params.row.is_blocked ? <UnblockIcon /> : <BlockIcon />}
          </IconButton>
        </Tooltip>
      ),
    },
  ];

  return (
    <Box>
      <Box sx={{ mb: 4, display: 'flex', justifyContent: 'space-between', flexDirection: { xs: 'column', sm: 'row' }, gap: 2 }}>
        <Box>
          <Typography variant="h4" sx={{ fontWeight: 700, mb: 1 }}>
            Quản lý người dùng
          </Typography>
          <Typography variant="body2" color="text.secondary">
            Xem, tìm kiếm và quản trị trạng thái tài khoản người dùng.
          </Typography>
        </Box>
        <TextField
          placeholder="Tìm người dùng..."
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

      <Paper sx={{ height: 620, width: '100%', overflow: 'hidden' }}>
        <DataGrid
          rows={users}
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

      <Snackbar open={toast.open} autoHideDuration={4000} onClose={() => setToast((prev) => ({ ...prev, open: false }))}>
        <Alert severity={toast.severity}>{toast.message}</Alert>
      </Snackbar>
    </Box>
  );
};

export default Users;
