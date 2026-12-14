import { useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Alert,
  Avatar,
  Box,
  Button,
  Card,
  CardActions,
  CardContent,
  CardHeader,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  IconButton,
  Menu,
  MenuItem,
  Stack,
  TextField,
  Typography,
} from '@mui/material';
import FavoriteIcon from '@mui/icons-material/Favorite';
import FavoriteBorderIcon from '@mui/icons-material/FavoriteBorder';
import ChatBubbleOutlineOutlinedIcon from '@mui/icons-material/ChatBubbleOutlineOutlined';
import BookmarkIcon from '@mui/icons-material/Bookmark';
import BookmarkBorderIcon from '@mui/icons-material/BookmarkBorder';
import MoreVertIcon from '@mui/icons-material/MoreVert';
import SendIcon from '@mui/icons-material/Send';
import { useAuth } from '../context/AuthContext';
import { isVideoUrl, parseApiError, postApi, reportApi, resolveMediaUrl } from '../services/apiClient';
import type { CommentItem, PostItem } from '../types';

interface PostCardProps {
  post: PostItem;
  onDeleted?: (postId: string) => void;
}

export default function PostCard({ post, onDeleted }: PostCardProps) {
  const { user } = useAuth();
  const navigate = useNavigate();

  const [liked, setLiked] = useState(Boolean(post.is_liked));
  const [likesCount, setLikesCount] = useState(post.likes_count || 0);
  const [saved, setSaved] = useState(Boolean(post.is_saved));
  const [commentsCount, setCommentsCount] = useState(post.comments_count || 0);

  const [commentsOpen, setCommentsOpen] = useState(false);
  const [comments, setComments] = useState<CommentItem[]>([]);
  const [loadingComments, setLoadingComments] = useState(false);
  const [commentText, setCommentText] = useState('');
  const [commentError, setCommentError] = useState('');
  const [submittingComment, setSubmittingComment] = useState(false);

  const [menuAnchor, setMenuAnchor] = useState<HTMLElement | null>(null);
  const [reportOpen, setReportOpen] = useState(false);
  const [reportReason, setReportReason] = useState('Nội dung độc hại / Xúc phạm');
  const [reportDesc, setReportDesc] = useState('');
  const [reportSuccess, setReportSuccess] = useState(false);

  const mediaUrl = resolveMediaUrl(post.media_url || post.media);
  const isVideo = post.media_type === 'video' || isVideoUrl(mediaUrl);

  const handleToggleLike = async () => {
    const nextLiked = !liked;
    setLiked(nextLiked);
    setLikesCount((c) => Math.max(0, c + (nextLiked ? 1 : -1)));
    try {
      const res = await postApi.toggleLike(post.id);
      if (typeof res.is_liked === 'boolean') setLiked(res.is_liked);
      if (typeof res.likes_count === 'number') setLikesCount(res.likes_count);
    } catch {
      setLiked(!nextLiked);
      setLikesCount((c) => Math.max(0, c + (nextLiked ? -1 : 1)));
    }
  };

  const handleToggleSave = async () => {
    const nextSaved = !saved;
    setSaved(nextSaved);
    try {
      const res = await postApi.toggleSave(post.id);
      if (typeof res.is_saved === 'boolean') setSaved(res.is_saved);
    } catch {
      setSaved(!nextSaved);
    }
  };

  const openComments = async () => {
    setCommentsOpen(true);
    setCommentError('');
    setLoadingComments(true);
    try {
      const list = await postApi.getComments(post.id);
      setComments(list);
    } catch {
      setComments([]);
    } finally {
      setLoadingComments(false);
    }
  };

  const handleAddComment = async (e: FormEvent) => {
    e.preventDefault();
    if (!commentText.trim()) return;
    setCommentError('');
    setSubmittingComment(true);
    try {
      const created = await postApi.createComment(post.id, commentText.trim());
      setComments((prev) => [created, ...prev]);
      setCommentsCount((c) => c + 1);
      setCommentText('');
    } catch (err) {
      const info = parseApiError(err, 'Không thể gửi bình luận');
      setCommentError(
        info.isModerationBlocked
          ? `Bình luận bị hệ thống AI chặn do chứa nội dung độc hại: ${info.message}`
          : info.message
      );
    } finally {
      setSubmittingComment(false);
    }
  };

  const handleDeletePost = async () => {
    setMenuAnchor(null);
    try {
      await postApi.deletePost(post.id);
      onDeleted?.(post.id);
    } catch {
      // Ignore
    }
  };

  const handleReportSubmit = async () => {
    try {
      await reportApi.createReport({
        target_type: 'post',
        target_id: post.id,
        reason: reportReason,
        description: reportDesc,
      });
      setReportSuccess(true);
      setTimeout(() => {
        setReportOpen(false);
        setReportSuccess(false);
        setReportDesc('');
      }, 1200);
    } catch {
      // Ignore
    }
  };

  return (
    <Card sx={{ mb: 3 }}>
      <CardHeader
        avatar={
          <Avatar
            src={resolveMediaUrl(post.avatar_url)}
            sx={{ cursor: 'pointer' }}
            onClick={() => navigate(`/profile/${post.user_id}`)}
          >
            {post.username?.[0]?.toUpperCase() || 'U'}
          </Avatar>
        }
        title={
          <Typography
            variant="subtitle2"
            sx={{ fontWeight: 700, cursor: 'pointer', display: 'inline' }}
            onClick={() => navigate(`/profile/${post.user_id}`)}
          >
            {post.username}
          </Typography>
        }
        subheader={new Date(post.created_at).toLocaleString('vi-VN')}
        action={
          <IconButton onClick={(e) => setMenuAnchor(e.currentTarget)}>
            <MoreVertIcon />
          </IconButton>
        }
      />

      {mediaUrl && (
        <Box sx={{ bgcolor: 'black', display: 'flex', justifyContent: 'center', maxHeight: 580 }}>
          {isVideo ? (
            <video src={mediaUrl} controls style={{ width: '100%', maxHeight: 580 }} />
          ) : (
            <img
              src={mediaUrl}
              alt={post.caption || 'Post media'}
              style={{ width: '100%', maxHeight: 580, objectFit: 'contain' }}
            />
          )}
        </Box>
      )}

      <CardActions disableSpacing sx={{ px: 1.5, pt: 1 }}>
        <IconButton onClick={handleToggleLike} color={liked ? 'error' : 'default'}>
          {liked ? <FavoriteIcon /> : <FavoriteBorderIcon />}
        </IconButton>
        <IconButton onClick={openComments}>
          <ChatBubbleOutlineOutlinedIcon />
        </IconButton>
        <Box sx={{ flexGrow: 1 }} />
        <IconButton onClick={handleToggleSave}>
          {saved ? <BookmarkIcon /> : <BookmarkBorderIcon />}
        </IconButton>
      </CardActions>

      <CardContent sx={{ pt: 0, pb: 2 }}>
        <Typography variant="subtitle2" sx={{ fontWeight: 700, mb: 0.5 }}>
          {likesCount.toLocaleString('vi-VN')} lượt thích
        </Typography>
        {post.caption && (
          <Typography variant="body2">
            <Box component="span" sx={{ fontWeight: 700, mr: 1 }}>
              {post.username}
            </Box>
            {post.caption}
          </Typography>
        )}
        <Typography
          variant="body2"
          color="text.secondary"
          sx={{ mt: 0.75, cursor: 'pointer' }}
          onClick={openComments}
        >
          Xem tất cả {commentsCount} bình luận
        </Typography>
      </CardContent>

      <Menu anchorEl={menuAnchor} open={Boolean(menuAnchor)} onClose={() => setMenuAnchor(null)}>
        {user?.id === post.user_id && (
          <MenuItem onClick={handleDeletePost} sx={{ color: 'error.main' }}>
            Xóa bài viết
          </MenuItem>
        )}
        <MenuItem
          onClick={() => {
            setMenuAnchor(null);
            setReportOpen(true);
          }}
        >
          Báo cáo vi phạm
        </MenuItem>
      </Menu>

      {/* Comments Dialog */}
      <Dialog open={commentsOpen} onClose={() => setCommentsOpen(false)} maxWidth="sm" fullWidth>
        <DialogTitle sx={{ fontWeight: 700 }}>Bình luận</DialogTitle>
        <DialogContent dividers sx={{ minHeight: 280 }}>
          {commentError && (
            <Alert severity="warning" sx={{ mb: 2 }}>
              {commentError}
            </Alert>
          )}
          {loadingComments ? (
            <Typography variant="body2" color="text.secondary">
              Đang tải bình luận...
            </Typography>
          ) : comments.length === 0 ? (
            <Typography variant="body2" color="text.secondary">
              Chưa có bình luận nào. Hãy là người đầu tiên bình luận!
            </Typography>
          ) : (
            <Stack spacing={1.5}>
              {comments.map((c) => (
                <Stack key={c.id} direction="row" spacing={1.5} sx={{ alignItems: 'flex-start' }}>
                  <Avatar src={resolveMediaUrl(c.avatar_url)} sx={{ width: 32, height: 32 }}>
                    {c.username?.[0]?.toUpperCase() || 'U'}
                  </Avatar>
                  <Box>
                    <Typography variant="body2">
                      <Box component="span" sx={{ fontWeight: 700, mr: 1 }}>
                        {c.username || 'Người dùng'}
                      </Box>
                      {c.content}
                    </Typography>
                    <Typography variant="caption" color="text.secondary">
                      {new Date(c.created_at).toLocaleString('vi-VN')}
                    </Typography>
                  </Box>
                </Stack>
              ))}
            </Stack>
          )}
        </DialogContent>
        <Divider />
        <Box component="form" onSubmit={handleAddComment} sx={{ p: 2, display: 'flex', gap: 1 }}>
          <TextField
            size="small"
            fullWidth
            placeholder="Thêm bình luận..."
            value={commentText}
            onChange={(e) => setCommentText(e.target.value)}
            disabled={submittingComment}
          />
          <IconButton type="submit" color="primary" disabled={submittingComment || !commentText.trim()}>
            <SendIcon />
          </IconButton>
        </Box>
      </Dialog>

      {/* Report Dialog */}
      <Dialog open={reportOpen} onClose={() => setReportOpen(false)} maxWidth="xs" fullWidth>
        <DialogTitle>Báo cáo bài viết</DialogTitle>
        <DialogContent>
          {reportSuccess ? (
            <Alert severity="success">Đã gửi báo cáo tới quản trị viên!</Alert>
          ) : (
            <Stack spacing={2} sx={{ mt: 1 }}>
              <TextField
                label="Lý do"
                fullWidth
                size="small"
                value={reportReason}
                onChange={(e) => setReportReason(e.target.value)}
              />
              <TextField
                label="Mô tả chi tiết"
                fullWidth
                multiline
                minRows={3}
                value={reportDesc}
                onChange={(e) => setReportDesc(e.target.value)}
              />
            </Stack>
          )}
        </DialogContent>
        {!reportSuccess && (
          <DialogActions>
            <Button onClick={() => setReportOpen(false)}>Hủy</Button>
            <Button variant="contained" color="error" onClick={handleReportSubmit}>
              Gửi báo cáo
            </Button>
          </DialogActions>
        )}
      </Dialog>
    </Card>
  );
}
