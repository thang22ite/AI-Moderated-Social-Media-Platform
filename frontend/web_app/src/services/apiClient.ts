import axios, { AxiosError, type InternalAxiosRequestConfig } from 'axios';
import type {
  ApiResponse,
  AuthTokens,
  ChatMessage,
  CommentItem,
  ConversationItem,
  NotificationItem,
  PostItem,
  StoryItem,
  UserProfile,
} from '../types';

const API_BASE_URL = import.meta.env.VITE_API_URL || '/api/v1';

const ACCESS_TOKEN_KEY = 'ig_web_access_token';
const REFRESH_TOKEN_KEY = 'ig_web_refresh_token';

export const tokenStorage = {
  getAccessToken: () => localStorage.getItem(ACCESS_TOKEN_KEY),
  getRefreshToken: () => localStorage.getItem(REFRESH_TOKEN_KEY),
  setTokens: (access: string, refresh: string) => {
    localStorage.setItem(ACCESS_TOKEN_KEY, access);
    if (refresh) localStorage.setItem(REFRESH_TOKEN_KEY, refresh);
  },
  clear: () => {
    localStorage.removeItem(ACCESS_TOKEN_KEY);
    localStorage.removeItem(REFRESH_TOKEN_KEY);
  },
};

export interface ApiErrorInfo {
  status: number;
  code?: number;
  message: string;
  isModerationBlocked: boolean;
}

export function parseApiError(error: unknown, fallback = 'Đã có lỗi xảy ra'): ApiErrorInfo {
  if (axios.isAxiosError(error)) {
    const status = error.response?.status ?? 0;
    const body = error.response?.data as Partial<ApiResponse<unknown>> & { error?: string } | undefined;
    const code = body?.code;
    const message = body?.message || body?.error || error.message || fallback;
    return {
      status,
      code,
      message,
      isModerationBlocked: code === 50002 || code === 50001 || code === 50003,
    };
  }
  if (error instanceof Error) {
    return { status: 0, message: error.message, isModerationBlocked: false };
  }
  return { status: 0, message: fallback, isModerationBlocked: false };
}

export function resolveMediaUrl(path?: string | null): string {
  if (!path) return '';
  if (path.startsWith('http://') || path.startsWith('https://') || path.startsWith('blob:')) {
    return path;
  }
  // Handle JSON-encoded media array or object if backend stores it that way
  if (path.startsWith('[') || path.startsWith('{')) {
    try {
      const parsed = JSON.parse(path);
      if (Array.isArray(parsed) && parsed.length > 0) {
        const first = parsed[0];
        return resolveMediaUrl(typeof first === 'string' ? first : first?.url || first?.media_url || '');
      }
      if (parsed && typeof parsed === 'object') {
        return resolveMediaUrl(parsed.url || parsed.media_url || '');
      }
    } catch {
      // Fall through
    }
  }
  return path.startsWith('/') ? path : `/${path}`;
}

export function isVideoUrl(url?: string | null): boolean {
  if (!url) return false;
  const clean = url.split('?')[0].toLowerCase();
  return clean.endsWith('.mp4') || clean.endsWith('.mov') || clean.endsWith('.webm') || clean.endsWith('.avi');
}

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: { 'Content-Type': 'application/json' },
});

api.interceptors.request.use((config: InternalAxiosRequestConfig) => {
  const token = tokenStorage.getAccessToken();
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

let refreshPromise: Promise<string | null> | null = null;

api.interceptors.response.use(
  (response) => response,
  async (error: AxiosError) => {
    const originalRequest = error.config as (InternalAxiosRequestConfig & { _retry?: boolean }) | undefined;
    if (error.response?.status === 401 && originalRequest && !originalRequest._retry && !originalRequest.url?.includes('/auth/')) {
      originalRequest._retry = true;
      const refreshToken = tokenStorage.getRefreshToken();
      if (!refreshToken) {
        tokenStorage.clear();
        return Promise.reject(error);
      }
      if (!refreshPromise) {
        refreshPromise = axios
          .post<ApiResponse<{ access_token: string; refresh_token?: string }>>(
            `${API_BASE_URL}/auth/refresh`,
            { refresh_token: refreshToken }
          )
          .then((res) => {
            const newAccess = res.data?.data?.access_token;
            const newRefresh = res.data?.data?.refresh_token || refreshToken;
            if (newAccess) {
              tokenStorage.setTokens(newAccess, newRefresh);
              return newAccess;
            }
            tokenStorage.clear();
            return null;
          })
          .catch(() => {
            tokenStorage.clear();
            return null;
          })
          .finally(() => {
            refreshPromise = null;
          });
      }
      const newToken = await refreshPromise;
      if (newToken) {
        originalRequest.headers.Authorization = `Bearer ${newToken}`;
        return api(originalRequest);
      }
    }
    return Promise.reject(error);
  }
);

function extractItems<T>(data: unknown): T[] {
  if (Array.isArray(data)) return data as T[];
  if (data && typeof data === 'object') {
    const obj = data as Record<string, unknown>;
    if (Array.isArray(obj.items)) return obj.items as T[];
    if (Array.isArray(obj.posts)) return obj.posts as T[];
    if (Array.isArray(obj.stories)) return obj.stories as T[];
    if (Array.isArray(obj.users)) return obj.users as T[];
    if (Array.isArray(obj.comments)) return obj.comments as T[];
    if (Array.isArray(obj.conversations)) return obj.conversations as T[];
    if (Array.isArray(obj.messages)) return obj.messages as T[];
  }
  return [];
}

// ─── AUTH & USERS ─────────────────────────────────────────────────────────────
export const authApi = {
  login: async (email: string, password: string) => {
    const res = await api.post<ApiResponse<AuthTokens>>('/auth/login', { email, password });
    return res.data.data;
  },
  register: async (payload: { email: string; password: string; username: string; full_name: string }) => {
    const res = await api.post<ApiResponse<AuthTokens>>('/auth/register', payload);
    return res.data.data;
  },
  logout: async () => {
    try {
      await api.post('/auth/logout');
    } finally {
      tokenStorage.clear();
    }
  },
  getMe: async (): Promise<UserProfile> => {
    const res = await api.get<ApiResponse<{ profile?: UserProfile } & UserProfile>>('/users/me');
    return res.data.data.profile ?? res.data.data;
  },
};

export const userApi = {
  getProfile: async (userId: string): Promise<UserProfile> => {
    const res = await api.get<ApiResponse<{ profile?: UserProfile } & UserProfile>>(`/users/${userId}`);
    return res.data.data.profile ?? res.data.data;
  },
  updateProfile: async (payload: { full_name?: string; bio?: string; avatar_url?: string; website?: string }) => {
    const res = await api.put<ApiResponse<UserProfile>>('/users/me', payload);
    return res.data.data;
  },
  searchUsers: async (q: string): Promise<UserProfile[]> => {
    const res = await api.get<ApiResponse<unknown>>('/users/search', { params: { q } });
    return extractItems<UserProfile>(res.data.data);
  },
  getSuggested: async (): Promise<UserProfile[]> => {
    const res = await api.get<ApiResponse<unknown>>('/users/suggested');
    return extractItems<UserProfile>(res.data.data);
  },
  followToggle: async (userId: string): Promise<{ is_following: boolean }> => {
    const res = await api.post<ApiResponse<{ is_following: boolean }>>(`/users/${userId}/follow`);
    return res.data.data;
  },
  getFollowers: async (userId: string): Promise<UserProfile[]> => {
    const res = await api.get<ApiResponse<unknown>>(`/users/${userId}/followers`);
    return extractItems<UserProfile>(res.data.data);
  },
  getFollowing: async (userId: string): Promise<UserProfile[]> => {
    const res = await api.get<ApiResponse<unknown>>(`/users/${userId}/following`);
    return extractItems<UserProfile>(res.data.data);
  },
};

// ─── STORAGE UPLOAD ───────────────────────────────────────────────────────────
export const storageApi = {
  uploadMedia: async (file: File): Promise<string> => {
    const formData = new FormData();
    formData.append('file', file);
    const res = await api.post<ApiResponse<{ url: string; path?: string }>>('/storage/upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    });
    return res.data.data.url || res.data.data.path || '';
  },
};

// ─── POSTS, COMMENTS, STORIES & NOTIFICATIONS ─────────────────────────────────
export const postApi = {
  getFeed: async (limit = 20, offset = 0): Promise<PostItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/posts/feed', { params: { limit, offset } });
    return extractItems<PostItem>(res.data.data);
  },
  getRecommended: async (limit = 30, offset = 0): Promise<PostItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/posts/recommended', { params: { limit, offset } });
    return extractItems<PostItem>(res.data.data);
  },
  searchPosts: async (q: string): Promise<PostItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/posts/search', { params: { q } });
    return extractItems<PostItem>(res.data.data);
  },
  getUserPosts: async (userId: string): Promise<PostItem[]> => {
    const res = await api.get<ApiResponse<unknown>>(`/posts/user/${userId}`);
    return extractItems<PostItem>(res.data.data);
  },
  getSavedPosts: async (): Promise<PostItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/posts/saved');
    return extractItems<PostItem>(res.data.data);
  },
  getPost: async (postId: string): Promise<PostItem> => {
    const res = await api.get<ApiResponse<PostItem>>(`/posts/${postId}`);
    return res.data.data;
  },
  createPost: async (payload: { caption: string; media: string }): Promise<PostItem> => {
    const res = await api.post<ApiResponse<PostItem>>('/posts', payload);
    return res.data.data;
  },
  deletePost: async (postId: string) => {
    await api.delete(`/posts/${postId}`);
  },
  toggleLike: async (postId: string): Promise<{ is_liked: boolean; likes_count?: number }> => {
    const res = await api.post<ApiResponse<{ is_liked: boolean; likes_count?: number }>>(`/posts/${postId}/like`);
    return res.data.data;
  },
  toggleSave: async (postId: string): Promise<{ is_saved: boolean }> => {
    const res = await api.post<ApiResponse<{ is_saved: boolean }>>(`/posts/${postId}/save`);
    return res.data.data;
  },
  getComments: async (postId: string): Promise<CommentItem[]> => {
    const res = await api.get<ApiResponse<unknown>>(`/posts/${postId}/comments`);
    return extractItems<CommentItem>(res.data.data);
  },
  createComment: async (postId: string, content: string, repliedToId?: string): Promise<CommentItem> => {
    const res = await api.post<ApiResponse<CommentItem>>(`/posts/${postId}/comments`, {
      content,
      replied_to_comment_id: repliedToId || null,
    });
    return res.data.data;
  },
  deleteComment: async (postId: string, commentId: string) => {
    await api.delete(`/posts/${postId}/comments/${commentId}`);
  },
};

export const storyApi = {
  getFeed: async (): Promise<StoryItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/stories/feed');
    return extractItems<StoryItem>(res.data.data);
  },
  createStory: async (payload: { content_type: string; content_url: string; duration?: number }): Promise<StoryItem> => {
    const res = await api.post<ApiResponse<StoryItem>>('/stories', payload);
    return res.data.data;
  },
  markViewed: async (storyId: string) => {
    await api.post(`/stories/${storyId}/view`);
  },
  deleteStory: async (storyId: string) => {
    await api.delete(`/stories/${storyId}`);
  },
};

export const notificationApi = {
  list: async (): Promise<{ items: NotificationItem[]; unread_count: number }> => {
    const res = await api.get<ApiResponse<{ items?: NotificationItem[]; unread_count?: number }>>('/notifications');
    return {
      items: extractItems<NotificationItem>(res.data.data),
      unread_count: res.data.data?.unread_count ?? 0,
    };
  },
  markAllRead: async () => {
    await api.put('/notifications/read-all');
  },
};

// ─── CHAT & REPORTS ───────────────────────────────────────────────────────────
export const chatApi = {
  listConversations: async (): Promise<ConversationItem[]> => {
    const res = await api.get<ApiResponse<unknown>>('/chats/conversations');
    return extractItems<ConversationItem>(res.data.data);
  },
  createConversation: async (payload: {
    type: 'direct' | 'group';
    name?: string;
    participant_ids: string[];
  }): Promise<ConversationItem> => {
    const res = await api.post<ApiResponse<ConversationItem>>('/chats/conversations', payload);
    return res.data.data;
  },
  listMessages: async (conversationId: string): Promise<ChatMessage[]> => {
    const res = await api.get<ApiResponse<unknown>>(`/chats/conversations/${conversationId}/messages`);
    return extractItems<ChatMessage>(res.data.data);
  },
  sendMessage: async (
    conversationId: string,
    payload: { content: string; type?: string; attachment_url?: string; reply_message_id?: string }
  ): Promise<ChatMessage> => {
    const res = await api.post<ApiResponse<ChatMessage>>(`/chats/conversations/${conversationId}/messages`, payload);
    return res.data.data;
  },
  addReaction: async (messageId: string, emoji: string, conversationId?: string) => {
    await api.post(`/chats/messages/${messageId}/reactions`, { emoji, conversation_id: conversationId });
  },
  setTyping: async (conversationId: string, isTyping: boolean) => {
    await api.post(`/chats/conversations/${conversationId}/typing`, { is_typing: isTyping });
  },
};

export const reportApi = {
  createReport: async (payload: {
    target_type: 'post' | 'comment' | 'user';
    target_id: string;
    reason: string;
    description?: string;
  }) => {
    const res = await api.post<ApiResponse<{ id: string }>>('/reports', payload);
    return res.data.data;
  },
};

export default api;
