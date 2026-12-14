// =========================================================================
// Unified API Client for Go Microservices Gateway
// Connects to Go API Gateway (:8000)
// =========================================================================

const API_BASE_URL = import.meta.env.VITE_API_URL || '/api/v1';

export const getErrorMessage = (error: unknown, fallback: string): string => {
  if (error instanceof Error) return error.message;
  if (error && typeof error === 'object' && 'message' in error) {
    return String((error as { message: unknown }).message);
  }
  return fallback;
};

export type ModerationStatus = 'pending' | 'approved' | 'manual_review' | 'blocked';

export interface ModerationActionResult {
  action: string;
  is_blocked: boolean;
  moderation_status: ModerationStatus;
  moderation_reason: string;
  moderation_score?: number;
}

export interface DashboardStats {
  total_users: number;
  total_posts: number;
  total_comments: number;
  total_reports: number;
  blocked_content: number;
}

export interface DashboardCharts {
  weekly_data: {
    name: string;
    users: number;
    posts: number;
    blocked: number;
  }[];
  moderation_data: {
    name: string;
    value: number;
    color: string;
  }[];
}

export interface AdminUser {
  id: string;
  email: string;
  username: string;
  full_name: string;
  avatar_url: string;
  role: string;
  is_blocked: boolean;
  created_at: string;
}

export interface ModerationComment {
  id: string;
  post_id: string;
  user_id: string;
  username?: string;
  avatar_url?: string;
  content: string;
  toxicity_score: number;
  moderation_status: string;
  moderation_reason: string;
  created_at: string;
}

export interface AdminPost {
  id: string;
  user_id: string;
  username: string;
  caption: string;
  media: string;
  media_url?: string;
  media_type?: string;
  video_url?: string;
  is_blocked: boolean;
  moderation_score: number;
  moderation_status: string;
  moderation_reason: string;
  likes_count: number;
  comments_count: number;
  created_at: string;
}

export interface AdminStory {
  id: string;
  user_id: string;
  username: string;
  content_type: string;
  content_url: string;
  duration: number;
  is_blocked: boolean;
  moderation_score: number;
  moderation_status: string;
  moderation_reason: string;
  created_at: string;
  expires_at: string;
}

export interface ModerationStatusCounts {
  total: number;
  pending: number;
  manual_review: number;
  blocked: number;
  approved: number;
}

export interface ModerationSummary {
  posts: ModerationStatusCounts;
  comments: ModerationStatusCounts;
  stories: ModerationStatusCounts;
}

export interface ReportItem {
  id: string;
  reporter_id?: string;
  reporter_username?: string;
  reporter_avatar?: string;
  target_type: string;
  target_id: string;
  reason: string;
  description: string;
  status: string;
  created_at: string;
  resolved_at?: string;
}

let refreshPromise: Promise<string | null> | null = null;
let logoutPending = false;

const sessionKey = 'admin_session';
const legacyKeys = ['admin_token', 'admin_refresh_token', 'admin_user'];
type PendingRotation = { previous: string; session: LoginResult };
let pendingRotation: PendingRotation | null = null;

function discardPendingRotation() {
  pendingRotation = null;
  try { sessionStorage.removeItem(sessionKey); } catch { /* Storage may be disabled. */ }
}

function readStoredSession(): LoginResult | null {
  const raw = localStorage.getItem(sessionKey);
  try {
    if (raw) {
      const session = JSON.parse(raw) as LoginResult;
      return session?.access_token && session.refresh_token ? session : null;
    }
    const access = localStorage.getItem('admin_token');
    const refresh = localStorage.getItem('admin_refresh_token');
    if (!access || !refresh) return null;
    const user = JSON.parse(localStorage.getItem('admin_user') || 'null');
    return { access_token: access, refresh_token: refresh, user };
  } catch {
    return null;
  }
}

export function getAdminSession(): LoginResult | null {
  const stored = readStoredSession();
  if (!stored) return null;
  if (!pendingRotation) {
    try {
      pendingRotation = JSON.parse(sessionStorage.getItem(sessionKey) || 'null');
    } catch { /* In-memory retry still works without sessionStorage. */ }
  }
  // A different login or another tab may have replaced the previous session.
  if (pendingRotation?.previous === stored.refresh_token &&
      pendingRotation.session?.access_token && pendingRotation.session.refresh_token) {
    return pendingRotation.session;
  }
  if (pendingRotation) discardPendingRotation();
  return stored;
}

export function saveAdminSession(session: LoginResult): void {
  if (!session.access_token || !session.refresh_token) throw new Error('Phiên không đầy đủ.');
  localStorage.setItem(sessionKey, JSON.stringify(session));
  discardPendingRotation();
  for (const key of legacyKeys) localStorage.removeItem(key);
}

export function clearAdminSession(): void {
  discardPendingRotation();
  for (const key of legacyKeys) localStorage.removeItem(key);
  localStorage.removeItem(sessionKey);
}

async function tryRefreshAdminToken(): Promise<string | null> {
  if (refreshPromise) return refreshPromise;

  const current = getAdminSession();
  if (!current) return null;
  const refreshToken = current.refresh_token;

  refreshPromise = (async () => {
    try {
      const res = await fetch(`${API_BASE_URL}/auth/refresh`, {
        method: 'POST',
        signal: AbortSignal.timeout(15000),
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh_token: refreshToken }),
      });
      if (getAdminSession()?.refresh_token !== refreshToken) throw new Error('Phiên đã thay đổi.');
      if (res.status === 401 || res.status === 403) return null;
      if (!res.ok) throw new Error('Không thể làm mới phiên.');
      const json = await res.json().catch(() => null);
      const data = json && 'data' in json ? json.data : json;
      const newAccess = data?.access_token as string | undefined;
      const newRefresh = data?.refresh_token as string | undefined;
      if (!newAccess || !newRefresh) throw new Error('Không thể làm mới phiên.');
      if (getAdminSession()?.refresh_token !== refreshToken) throw new Error('Phiên đã thay đổi.');
      const session = { ...current, access_token: newAccess, refresh_token: newRefresh };
      try {
        saveAdminSession(session);
      } catch {
        // Rotation invalidated the old refresh token. Retry with the new pair,
        // even if the durable write failed. Scope the fallback to this tab.
        pendingRotation = { previous: pendingRotation?.previous ?? refreshToken, session };
        try { sessionStorage.setItem(sessionKey, JSON.stringify(pendingRotation)); } catch { /* RAM only */ }
        throw new Error('Không thể lưu phiên mới. Vui lòng thử lại.');
      }
      return newAccess;
    } finally {
      refreshPromise = null;
    }
  })();

  return refreshPromise;
}

function clearAdminSessionAndRedirect(): void {
  clearAdminSession();
  if (typeof window !== 'undefined' && window.location.pathname !== '/login') {
    window.location.href = '/login';
  }
}

// Helper for making HTTP requests with optional JWT token & silent refresh
export async function apiRequest<T>(endpoint: string, options: RequestInit = {}, isRetry = false): Promise<T> {
  const token = getAdminSession()?.access_token || '';

  const headers: HeadersInit = {
    'Content-Type': 'application/json',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...options.headers,
  };

  const response = await fetch(`${API_BASE_URL}${endpoint}`, {
    ...options,
    headers,
  });

  if (
    response.status === 401 &&
    !isRetry &&
    endpoint !== '/auth/login' &&
    endpoint !== '/auth/refresh'
  ) {
    if (token !== getAdminSession()?.access_token) throw new Error('Phiên đã thay đổi.');
    // Only logout may start a rotation once sign-out has begun.
    if (endpoint !== '/auth/logout' && logoutPending) {
      throw new Error('Đang đăng xuất.');
    }
    const newToken = await tryRefreshAdminToken();
    if (endpoint !== '/auth/logout' && logoutPending) {
      throw new Error('Đang đăng xuất.');
    }
    if (newToken) {
      if (endpoint === '/auth/logout') {
        const refreshToken = getAdminSession()?.refresh_token;
        return apiRequest<T>(endpoint, {
          ...options,
          body: JSON.stringify({ refresh_token: refreshToken }),
        }, true);
      }
      return apiRequest<T>(endpoint, options, true);
    }
    clearAdminSessionAndRedirect();
  }

  const resJson = await response.json().catch(() => null);
  if (endpoint === '/auth/logout' && token !== getAdminSession()?.access_token) {
    throw new Error('Phiên đã thay đổi.');
  }

  if (!response.ok) {
    const message = resJson?.message || resJson?.error || `Lỗi API HTTP ${response.status}`;
    throw Object.assign(new Error(message), { status: response.status });
  }

  // Go standard response: { code: 20000, message: "...", data: ... }
  if (resJson && 'data' in resJson) {
    return resJson.data as T;
  }

  return resJson as T;
}

// ─── ADMIN DASHBOARD APIS ────────────────────────────────────────────────

export interface LoginResult {
  access_token: string;
  refresh_token: string;
  user: AdminUser;
}

export const authApi = {
  login: (email: string, password: string) =>
    apiRequest<LoginResult>('/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }),
  logout: async () => {
    if (logoutPending) throw new Error('Đang đăng xuất.');
    logoutPending = true;
    try {
      if (refreshPromise) await refreshPromise;
      const current = getAdminSession()?.refresh_token;
      if (!current) throw new Error('Không tìm thấy phiên đăng xuất.');
      const result = await apiRequest<{ logged_out: boolean }>('/auth/logout', {
        method: 'POST',
        body: JSON.stringify({ refresh_token: current }),
      });
      if (!result?.logged_out) throw new Error('Chưa xác nhận đăng xuất.');
      clearAdminSession();
    } finally {
      logoutPending = false;
    }
  },
};

export const adminApi = {
  // 1. Thống kê tổng quan Dashboard
  getStats: () => apiRequest<DashboardStats>('/admin/dashboard/stats'),
  getCharts: () => apiRequest<DashboardCharts>('/admin/dashboard/charts'),
  getModerationSummary: () => apiRequest<ModerationSummary>('/admin/moderation/summary'),

  // 2. Quản lý người dùng
  getUsers: (search = '', limit = 50, offset = 0) =>
    apiRequest<{ items: AdminUser[]; count: number; total?: number }>(
      `/admin/users?search=${encodeURIComponent(search)}&limit=${limit}&offset=${offset}`,
    ),

  setUserBlocked: (userId: string, blocked: boolean) =>
    apiRequest<{ blocked: boolean }>(`/admin/users/${userId}/block`, {
      method: 'PUT',
      body: JSON.stringify({ blocked }),
    }),

  // 3. Quản lý kiểm duyệt bình luận
  getCommentsModeration: (status = '', search = '', limit = 50, offset = 0) =>
    apiRequest<{ items: ModerationComment[]; count: number; total?: number }>(
      `/admin/comments/moderation?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}&limit=${limit}&offset=${offset}`,
    ),

  batchModerateComments: () =>
    apiRequest<{ total_processed: number; approved_count: number; blocked_count: number; review_count: number }>(
      '/admin/comments/batch-moderate',
      { method: 'POST' },
    ),

  updateCommentAction: (commentId: string, action: 'approve' | 'block') =>
    apiRequest<ModerationActionResult>(`/admin/comments/${commentId}/action`, {
      method: 'PUT',
      body: JSON.stringify({ action }),
    }),

  // 4. Báo cáo vi phạm (Reports)
  getReports: (status = '', search = '', limit = 50, offset = 0) =>
    apiRequest<{ items: ReportItem[]; count: number; total?: number }>(
      `/admin/reports?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}&limit=${limit}&offset=${offset}`,
    ),

  resolveReport: (reportId: string, status: 'approved' | 'rejected', deleteTarget: boolean = false) =>
    apiRequest<{ status: string; target_deleted: boolean }>(`/admin/reports/${reportId}/resolve`, {
      method: 'PUT',
      body: JSON.stringify({ status, delete_target: deleteTarget }),
    }),

  // 5. Quản lý Bài viết & Story
  getAdminPosts: (status = '', search = '', limit = 50, offset = 0) =>
    apiRequest<{ items: AdminPost[]; count: number; total?: number }>(
      `/admin/posts?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}&limit=${limit}&offset=${offset}`,
    ),

  batchModeratePosts: () =>
    apiRequest<{ total_processed: number; approved_count: number; blocked_count: number; review_count: number }>(
      '/admin/posts/batch-moderate',
      { method: 'POST' },
    ),

  deletePost: (postId: string) =>
    apiRequest<{ deleted: boolean }>(`/admin/posts/${postId}`, {
      method: 'DELETE',
    }),

  updatePostAction: (postId: string, action: 'approve' | 'block') =>
    apiRequest<ModerationActionResult>(`/admin/posts/${postId}/action`, {
      method: 'PUT',
      body: JSON.stringify({ action }),
    }),

  getAdminStories: (status = '', search = '', limit = 50, offset = 0) =>
    apiRequest<{ items: AdminStory[]; count: number; total?: number }>(
      `/admin/stories?status=${encodeURIComponent(status)}&search=${encodeURIComponent(search)}&limit=${limit}&offset=${offset}`,
    ),

  batchModerateStories: () =>
    apiRequest<{ total_processed: number; approved_count: number; blocked_count: number; review_count: number }>(
      '/admin/stories/batch-moderate',
      { method: 'POST' },
    ),

  deleteStory: (storyId: string) =>
    apiRequest<{ deleted: boolean }>(`/admin/stories/${storyId}`, {
      method: 'DELETE',
    }),

  updateStoryAction: (storyId: string, action: 'approve' | 'block') =>
    apiRequest<ModerationActionResult>(`/admin/stories/${storyId}/action`, {
      method: 'PUT',
      body: JSON.stringify({ action }),
    }),

  deleteComment: (commentId: string) =>
    apiRequest<{ deleted: boolean }>(`/admin/comments/${commentId}`, {
      method: 'DELETE',
    }),
};

