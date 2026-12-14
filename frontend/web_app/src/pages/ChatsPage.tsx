import { useCallback, useEffect, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import {
  Avatar,
  Box,
  Button,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogTitle,
  Divider,
  IconButton,
  List,
  ListItemAvatar,
  ListItemButton,
  ListItemText,
  Paper,
  Stack,
  TextField,
  Typography,
} from '@mui/material';
import SendIcon from '@mui/icons-material/Send';
import AddCommentOutlinedIcon from '@mui/icons-material/AddCommentOutlined';
import ImageOutlinedIcon from '@mui/icons-material/ImageOutlined';
import ReplyIcon from '@mui/icons-material/Reply';
import CloseIcon from '@mui/icons-material/Close';
import { useAuth } from '../context/AuthContext';
import { useChatSocket, type WsEvent } from '../hooks/useChatSocket';
import { chatApi, resolveMediaUrl, storageApi, userApi } from '../services/apiClient';
import type { ChatMessage, ConversationItem, UserProfile } from '../types';

const QUICK_EMOJIS = ['❤️', '😂', '😮', '😢', '👍'];

export default function ChatsPage() {
  const { user } = useAuth();
  const [conversations, setConversations] = useState<ConversationItem[]>([]);
  const [activeConvo, setActiveConvo] = useState<ConversationItem | null>(null);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [loadingConvos, setLoadingConvos] = useState(true);
  const [loadingMsgs, setLoadingMsgs] = useState(false);
  const [text, setText] = useState('');
  const [replyTo, setReplyTo] = useState<ChatMessage | null>(null);

  const [newChatOpen, setNewChatOpen] = useState(false);
  const [userQuery, setUserQuery] = useState('');
  const [searchResults, setSearchResults] = useState<UserProfile[]>([]);

  const messagesEndRef = useRef<HTMLDivElement | null>(null);

  const loadConversations = useCallback(async () => {
    try {
      const list = await chatApi.listConversations();
      setConversations(list);
      setActiveConvo((prev) => prev ?? (list.length > 0 ? list[0] : null));
    } catch {
      setConversations([]);
    } finally {
      setLoadingConvos(false);
    }
  }, []);

  useEffect(() => {
    loadConversations();
  }, [loadConversations]);

  const loadMessages = useCallback(async (convoId: string) => {
    setLoadingMsgs(true);
    try {
      const list = await chatApi.listMessages(convoId);
      setMessages(list);
    } catch {
      setMessages([]);
    } finally {
      setLoadingMsgs(false);
    }
  }, []);

  useEffect(() => {
    if (activeConvo) {
      loadMessages(activeConvo.id);
    }
  }, [activeConvo, loadMessages]);

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages]);

  const handleWsEvent = useCallback(
    (ev: WsEvent) => {
      const eventType = ev.type || ev.event;
      const payload = (ev.data || ev.payload || ev) as Record<string, unknown>;
      const convoId = (payload.conversation_id || ev.conversation_id) as string | undefined;

      if (eventType === 'new_message' || eventType === 'message') {
        const incoming = payload as unknown as ChatMessage;
        if (activeConvo && convoId === activeConvo.id && incoming.id) {
          setMessages((prev) => (prev.some((m) => m.id === incoming.id) ? prev : [...prev, incoming]));
        }
        loadConversations();
      } else if (eventType === 'reaction' && activeConvo && convoId === activeConvo.id) {
        loadMessages(activeConvo.id);
      }
    },
    [activeConvo, loadConversations, loadMessages]
  );

  const { connected } = useChatSocket(handleWsEvent);

  const handleSend = async (e: FormEvent) => {
    e.preventDefault();
    if (!activeConvo || !text.trim()) return;
    const content = text.trim();
    setText('');
    try {
      const sent = await chatApi.sendMessage(activeConvo.id, {
        content,
        type: 'text',
        reply_message_id: replyTo?.id,
      });
      setReplyTo(null);
      setMessages((prev) => (prev.some((m) => m.id === sent.id) ? prev : [...prev, sent]));
      loadConversations();
    } catch {
      setText(content);
    }
  };

  const handleUploadAttachment = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || !activeConvo) return;
    try {
      const url = await storageApi.uploadMedia(file);
      const isVid = file.type.startsWith('video/');
      const sent = await chatApi.sendMessage(activeConvo.id, {
        content: isVid ? '[Video]' : '[Hình ảnh]',
        type: isVid ? 'video' : 'image',
        attachment_url: url,
      });
      setMessages((prev) => (prev.some((m) => m.id === sent.id) ? prev : [...prev, sent]));
    } catch {
      // Ignore
    }
  };

  const handleReaction = async (messageId: string, emoji: string) => {
    if (!activeConvo) return;
    try {
      await chatApi.addReaction(messageId, emoji, activeConvo.id);
      loadMessages(activeConvo.id);
    } catch {
      // Ignore
    }
  };

  useEffect(() => {
    if (!userQuery.trim()) {
      setSearchResults([]);
      return;
    }
    const timer = setTimeout(() => {
      userApi.searchUsers(userQuery.trim()).then(setSearchResults).catch(() => setSearchResults([]));
    }, 300);
    return () => clearTimeout(timer);
  }, [userQuery]);

  const startDirectChat = async (targetUser: UserProfile) => {
    if (!user) return;
    try {
      const convo = await chatApi.createConversation({
        type: 'direct',
        participant_ids: [user.id, targetUser.id],
      });
      setNewChatOpen(false);
      setUserQuery('');
      await loadConversations();
      setActiveConvo(convo);
    } catch {
      // Ignore
    }
  };

  const getConvoTitle = (c: ConversationItem) => {
    if (c.name) return c.name;
    if (c.other_user?.username) return c.other_user.username;
    const other = c.participants?.find((p) => p.id !== user?.id);
    return other?.username || other?.full_name || 'Cuộc trò chuyện';
  };

  const getConvoAvatar = (c: ConversationItem) => {
    if (c.avatar_url) return resolveMediaUrl(c.avatar_url);
    if (c.other_user?.avatar_url) return resolveMediaUrl(c.other_user.avatar_url);
    const other = c.participants?.find((p) => p.id !== user?.id);
    return resolveMediaUrl(other?.avatar_url);
  };

  return (
    <Box sx={{ height: 'calc(100vh - 32px)', p: { xs: 1, md: 3 } }}>
      <Paper
        variant="outlined"
        sx={{
          height: '100%',
          display: 'flex',
          overflow: 'hidden',
          borderRadius: 3,
        }}
      >
        {/* Conversations List */}
        <Box
          sx={{
            width: { xs: activeConvo ? 0 : '100%', md: 320 },
            display: { xs: activeConvo ? 'none' : 'flex', md: 'flex' },
            flexDirection: 'column',
            borderRight: 1,
            borderColor: 'divider',
          }}
        >
          <Stack direction="row" sx={{ alignItems: 'center', justifyContent: 'space-between', p: 2 }}>
            <Stack direction="row" spacing={1} sx={{ alignItems: 'center' }}>
              <Typography variant="subtitle1" sx={{ fontWeight: 700 }}>
                {user?.username || 'Tin nhắn'}
              </Typography>
              <Chip
                size="small"
                label={connected ? 'Online' : 'Offline'}
                color={connected ? 'success' : 'default'}
                variant="outlined"
              />
            </Stack>
            <IconButton onClick={() => setNewChatOpen(true)} title="Tin nhắn mới">
              <AddCommentOutlinedIcon />
            </IconButton>
          </Stack>
          <Divider />

          <Box sx={{ flexGrow: 1, overflowY: 'auto' }}>
            {loadingConvos ? (
              <Box sx={{ display: 'flex', justifyContent: 'center', py: 4 }}>
                <CircularProgress size={24} />
              </Box>
            ) : conversations.length === 0 ? (
              <Typography variant="body2" color="text.secondary" sx={{ p: 3 }} align="center">
                Chưa có cuộc trò chuyện nào.
              </Typography>
            ) : (
              <List disablePadding>
                {conversations.map((c) => (
                  <ListItemButton
                    key={c.id}
                    selected={activeConvo?.id === c.id}
                    onClick={() => setActiveConvo(c)}
                  >
                    <ListItemAvatar>
                      <Avatar src={getConvoAvatar(c)}>{getConvoTitle(c)[0]?.toUpperCase()}</Avatar>
                    </ListItemAvatar>
                    <ListItemText
                      primary={getConvoTitle(c)}
                      secondary={c.last_message || 'Bắt đầu trò chuyện'}
                      slotProps={{
                        primary: { sx: { fontWeight: 600 }, noWrap: true },
                        secondary: { noWrap: true },
                      }}
                    />
                  </ListItemButton>
                ))}
              </List>
            )}
          </Box>
        </Box>

        {/* Active Chat Pane */}
        <Box sx={{ flexGrow: 1, display: 'flex', flexDirection: 'column', minWidth: 0 }}>
          {activeConvo ? (
            <>
              <Stack direction="row" spacing={1.5} sx={{ alignItems: 'center', p: 2, borderBottom: 1, borderColor: 'divider' }}>
                <Button
                  size="small"
                  sx={{ display: { xs: 'inline-flex', md: 'none' } }}
                  onClick={() => setActiveConvo(null)}
                >
                  Quay lại
                </Button>
                <Avatar src={getConvoAvatar(activeConvo)} sx={{ width: 36, height: 36 }}>
                  {getConvoTitle(activeConvo)[0]?.toUpperCase()}
                </Avatar>
                <Typography variant="subtitle1" sx={{ fontWeight: 700 }}>
                  {getConvoTitle(activeConvo)}
                </Typography>
              </Stack>

              <Box sx={{ flexGrow: 1, overflowY: 'auto', p: 2 }}>
                {loadingMsgs ? (
                  <Box sx={{ display: 'flex', justifyContent: 'center', py: 4 }}>
                    <CircularProgress size={24} />
                  </Box>
                ) : (
                  <Stack spacing={1.5}>
                    {messages.map((m) => {
                      const isMine = m.from_id === user?.id;
                      return (
                        <Box
                          key={m.id}
                          sx={{
                            display: 'flex',
                            flexDirection: 'column',
                            alignItems: isMine ? 'flex-end' : 'flex-start',
                          }}
                        >
                          <Stack direction="row" spacing={0.5} sx={{ alignItems: 'center', maxWidth: '75%' }}>
                            {!isMine && (
                              <IconButton size="small" onClick={() => setReplyTo(m)} title="Trả lời">
                                <ReplyIcon fontSize="small" />
                              </IconButton>
                            )}
                            <Box
                              sx={{
                                px: 2,
                                py: 1,
                                borderRadius: 3,
                                bgcolor: isMine ? 'primary.main' : 'action.selected',
                                color: isMine ? 'primary.contrastText' : 'text.primary',
                              }}
                            >
                              {m.attachment_url && (
                                <Box sx={{ mb: 0.5 }}>
                                  {m.type === 'video' ? (
                                    <video
                                      src={resolveMediaUrl(m.attachment_url)}
                                      controls
                                      style={{ maxWidth: 240, borderRadius: 8 }}
                                    />
                                  ) : (
                                    <img
                                      src={resolveMediaUrl(m.attachment_url)}
                                      alt="Attachment"
                                      style={{ maxWidth: 240, borderRadius: 8 }}
                                    />
                                  )}
                                </Box>
                              )}
                              <Typography variant="body2">{m.message}</Typography>
                            </Box>
                            {isMine && (
                              <IconButton size="small" onClick={() => setReplyTo(m)} title="Trả lời">
                                <ReplyIcon fontSize="small" />
                              </IconButton>
                            )}
                          </Stack>

                          <Stack direction="row" spacing={0.5} sx={{ mt: 0.25 }}>
                            {QUICK_EMOJIS.map((emoji) => (
                              <Typography
                                key={emoji}
                                variant="caption"
                                sx={{ cursor: 'pointer', opacity: 0.7, '&:hover': { opacity: 1 } }}
                                onClick={() => handleReaction(m.id, emoji)}
                              >
                                {emoji}
                              </Typography>
                            ))}
                            {m.reactions && m.reactions.length > 0 && (
                              <Chip
                                size="small"
                                label={m.reactions.map((r) => r.emoji).join(' ')}
                                sx={{ height: 20, fontSize: 11 }}
                              />
                            )}
                          </Stack>
                        </Box>
                      );
                    })}
                    <div ref={messagesEndRef} />
                  </Stack>
                )}
              </Box>

              {replyTo && (
                <Stack
                  direction="row"
                  sx={{
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    px: 2,
                    py: 0.75,
                    bgcolor: 'action.hover',
                  }}
                >
                  <Typography variant="caption" noWrap>
                    Đang trả lời: {replyTo.message}
                  </Typography>
                  <IconButton size="small" onClick={() => setReplyTo(null)}>
                    <CloseIcon fontSize="small" />
                  </IconButton>
                </Stack>
              )}

              <Box component="form" onSubmit={handleSend} sx={{ p: 1.5, borderTop: 1, borderColor: 'divider', display: 'flex', gap: 1 }}>
                <IconButton component="label" title="Gửi ảnh/video">
                  <ImageOutlinedIcon />
                  <input type="file" hidden accept="image/*,video/*" onChange={handleUploadAttachment} />
                </IconButton>
                <TextField
                  size="small"
                  fullWidth
                  placeholder="Nhắn tin..."
                  value={text}
                  onChange={(e) => setText(e.target.value)}
                />
                <IconButton type="submit" color="primary" disabled={!text.trim()}>
                  <SendIcon />
                </IconButton>
              </Box>
            </>
          ) : (
            <Box sx={{ flexGrow: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center', p: 3 }}>
              <Typography variant="h6" sx={{ mb: 1 }}>
                Tin nhắn của bạn
              </Typography>
              <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
                Chọn một cuộc trò chuyện hoặc bắt đầu nhắn tin mới.
              </Typography>
              <Button variant="contained" onClick={() => setNewChatOpen(true)}>
                Gửi tin nhắn mới
              </Button>
            </Box>
          )}
        </Box>
      </Paper>

      <Dialog open={newChatOpen} onClose={() => setNewChatOpen(false)} maxWidth="xs" fullWidth>
        <DialogTitle>Tin nhắn mới</DialogTitle>
        <DialogContent>
          <TextField
            autoFocus
            fullWidth
            size="small"
            placeholder="Tìm người dùng..."
            value={userQuery}
            onChange={(e) => setUserQuery(e.target.value)}
            sx={{ mt: 1, mb: 1.5 }}
          />
          <List dense>
            {searchResults.map((u) => (
              <ListItemButton key={u.id} onClick={() => startDirectChat(u)}>
                <ListItemAvatar>
                  <Avatar src={resolveMediaUrl(u.avatar_url)}>{u.username?.[0]?.toUpperCase()}</Avatar>
                </ListItemAvatar>
                <ListItemText primary={u.username} secondary={u.full_name} />
              </ListItemButton>
            ))}
          </List>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setNewChatOpen(false)}>Đóng</Button>
        </DialogActions>
      </Dialog>
    </Box>
  );
}
