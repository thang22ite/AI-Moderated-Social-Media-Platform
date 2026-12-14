export interface ApiResponse<T = unknown> {
  code: number;
  message: string;
  data: T;
}

export interface UserProfile {
  id: string;
  email?: string;
  username: string;
  full_name: string;
  avatar_url?: string;
  bio?: string;
  website?: string;
  role?: string;
  followers_count?: number;
  following_count?: number;
  posts_count?: number;
  is_following?: boolean;
  created_at?: string;
}

export interface AuthTokens {
  access_token: string;
  refresh_token: string;
  user: UserProfile;
}

export interface PostItem {
  id: string;
  user_id: string;
  username: string;
  full_name?: string;
  avatar_url?: string;
  caption: string;
  media: string;
  media_url?: string;
  media_type?: string;
  likes_count: number;
  comments_count: number;
  is_liked?: boolean;
  is_saved?: boolean;
  moderation_status?: string;
  created_at: string;
}

export interface CommentItem {
  id: string;
  post_id: string;
  user_id: string;
  username?: string;
  full_name?: string;
  avatar_url?: string;
  content: string;
  replied_to_comment_id?: string | null;
  replies_count?: number;
  created_at: string;
}

export interface StoryItem {
  id: string;
  user_id: string;
  username?: string;
  full_name?: string;
  avatar_url?: string;
  content_type: 'image' | 'video' | string;
  content_url: string;
  duration?: number;
  is_viewed?: boolean;
  created_at: string;
  expires_at?: string;
}

export interface NotificationItem {
  id: string;
  user_id: string;
  actor_id?: string;
  actor_username?: string;
  actor_avatar_url?: string;
  type: string;
  message?: string;
  post_id?: string;
  is_read: boolean;
  created_at: string;
}

export interface ConversationItem {
  id: string;
  type: 'direct' | 'one-on-one' | 'group' | string;
  name?: string;
  avatar_url?: string;
  last_message?: string;
  last_message_at?: string;
  unread_count?: number;
  leader_id?: string;
  participants?: UserProfile[];
  other_user?: UserProfile;
}

export interface MessageReaction {
  user_id: string;
  emoji: string;
}

export interface ChatMessage {
  id: string;
  conversation_id: string;
  from_id: string;
  sender_username?: string;
  sender_avatar_url?: string;
  message: string;
  type?: 'text' | 'image' | 'video' | 'voice' | 'post_share' | string;
  attachment_url?: string;
  reply_message_id?: string | null;
  reactions?: MessageReaction[];
  created_at: string;
}
