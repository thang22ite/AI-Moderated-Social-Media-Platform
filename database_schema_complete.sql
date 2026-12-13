-- =========================================================================
-- COMPLETE PRODUCTION DATABASE SCHEMA
-- Project: Instagram Clone with AI Moderation (DoAnTotNghiep)
-- Consolidated from: database.spl, database_schema_master.sql, schema_extracted.txt
-- Compatible with: Standalone PostgreSQL 16 + Go Microservices + Python AI
-- =========================================================================

-- Enable Required Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =========================================================================
-- 1. CUSTOM TYPES / ENUMS
-- =========================================================================

DO $$ BEGIN
    CREATE TYPE conversation_type AS ENUM ('one-on-one', 'group');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE message_type AS ENUM ('text', 'image', 'video', 'voice', 'post_share');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE attachment_type AS ENUM ('image', 'file', 'video', 'giphy', 'audio', 'url_preview');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE story_content_type AS ENUM ('image', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE media_type_enum AS ENUM ('photo', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE call_type_enum AS ENUM ('audio', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE call_status_enum AS ENUM ('ringing', 'accepted', 'rejected', 'ended', 'missed');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE report_status_enum AS ENUM ('pending', 'approved', 'rejected');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE report_target_enum AS ENUM ('post', 'comment', 'user', 'story');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE notification_type_enum AS ENUM ('like', 'comment', 'follow', 'mention', 'moderation_alert', 'message');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- =========================================================================
-- 2. AUTHENTICATION & USER MANAGEMENT
-- =========================================================================

-- Core Users Table (Independent Auth for Go Backend)
CREATE TABLE IF NOT EXISTS public.users (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email           TEXT NOT NULL UNIQUE,
    password_hash   TEXT NOT NULL,
    role            TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin', 'moderator')),
    is_blocked      BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Public User Profiles
CREATE TABLE IF NOT EXISTS public.profiles (
    id              UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    email           TEXT NOT NULL UNIQUE,
    username        TEXT UNIQUE CHECK (char_length(username) >= 3 AND char_length(username) <= 30),
    full_name       TEXT,
    avatar_url      TEXT,
    bio             TEXT DEFAULT '',
    push_token      TEXT,
    role            TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin', 'moderator')),
    is_blocked      BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Refresh Tokens for JWT Session Management
CREATE TABLE IF NOT EXISTS public.refresh_tokens (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    token           TEXT NOT NULL UNIQUE,
    expires_at      TIMESTAMPTZ NOT NULL,
    revoked         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Subscriptions / Followers-Following
CREATE TABLE IF NOT EXISTS public.subscriptions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    subscriber_id       UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    subscribed_to_id    UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT subscriptions_unique UNIQUE (subscriber_id, subscribed_to_id)
);

-- =========================================================================
-- 3. POSTS, MEDIA, COMMENTS & INTERACTIONS
-- =========================================================================

-- Posts Table
CREATE TABLE IF NOT EXISTS public.posts (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    caption             TEXT,
    media               TEXT,
    is_blocked          BOOLEAN DEFAULT FALSE,
    moderation_score    INTEGER DEFAULT 0,
    moderation_labels   TEXT[] DEFAULT '{}',
    moderation_status   TEXT DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'manual_review', 'blocked')),
    moderation_reason   TEXT DEFAULT 'Pending AI media moderation',
    moderated_at        TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ DEFAULT NOW()
);

-- Video Assets
CREATE TABLE IF NOT EXISTS public.videos (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id            UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES public.posts(id) ON DELETE CASCADE,
    url                 TEXT NOT NULL,
    first_frame_url     TEXT NOT NULL,
    blur_hash           TEXT NOT NULL,
    duration            INTEGER DEFAULT 0,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Image Assets
CREATE TABLE IF NOT EXISTS public.images (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id            UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES public.posts(id) ON DELETE CASCADE,
    url                 TEXT NOT NULL,
    blur_hash           TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Comments Table with AI Toxicity Fields
CREATE TABLE IF NOT EXISTS public.comments (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id                 UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    user_id                 UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content                 TEXT NOT NULL,
    replied_to_comment_id   UUID REFERENCES public.comments(id) ON DELETE CASCADE,
    is_blocked              BOOLEAN DEFAULT FALSE,
    toxicity_score          INTEGER DEFAULT 0,
    moderation_labels       TEXT[] DEFAULT '{}',
    moderation_status       TEXT DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'manual_review', 'blocked')),
    moderation_reason       TEXT,
    moderated_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Likes Table (for Posts & Comments)
CREATE TABLE IF NOT EXISTS public.likes (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES public.posts(id) ON DELETE CASCADE,
    comment_id          UUID REFERENCES public.comments(id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT likes_post_unique UNIQUE (user_id, post_id),
    CONSTRAINT likes_comment_unique UNIQUE (user_id, comment_id)
);

-- Bookmarks / Saved Posts
CREATE TABLE IF NOT EXISTS public.saved_posts (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    post_id             UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT saved_posts_unique UNIQUE (user_id, post_id)
);

-- =========================================================================
-- 4. STORIES & STORY INTERACTIONS
-- =========================================================================

-- Stories Table (24h Expiration)
CREATE TABLE IF NOT EXISTS public.stories (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content_type        story_content_type NOT NULL,
    content_url         TEXT NOT NULL,
    duration            INTEGER DEFAULT 5,
    is_blocked          BOOLEAN DEFAULT FALSE,
    moderation_score    INTEGER DEFAULT 0,
    moderation_labels   TEXT[] DEFAULT '{}',
    moderation_status   TEXT DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'manual_review', 'blocked')),
    moderation_reason   TEXT DEFAULT 'Pending AI media moderation',
    moderated_at        TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at          TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '1 day')
);

-- Story Views Table
CREATE TABLE IF NOT EXISTS public.story_views (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    story_id            UUID NOT NULL REFERENCES public.stories(id) ON DELETE CASCADE,
    viewer_id           UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    viewed_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT story_views_unique UNIQUE (story_id, viewer_id)
);

-- Story Interactive Widgets (Poll, Q&A, Countdown)
CREATE TABLE IF NOT EXISTS public.story_interactions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    story_id            UUID NOT NULL REFERENCES public.stories(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    widget_type         TEXT NOT NULL CHECK (widget_type IN ('poll', 'qa', 'countdown')),
    response_data       JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT story_interactions_unique UNIQUE (story_id, user_id, widget_type)
);

-- =========================================================================
-- 5. REALTIME CHAT, GROUP CHAT & CALLS
-- =========================================================================

-- Conversations Table
CREATE TABLE IF NOT EXISTS public.conversations (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type                conversation_type NOT NULL DEFAULT 'one-on-one',
    name                TEXT NOT NULL,
    avatar_url          TEXT,
    leader_id           UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    is_vanish_mode      BOOLEAN DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Participants in Conversations
CREATE TABLE IF NOT EXISTS public.participants (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id     UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    nickname            TEXT,
    last_read_message_id UUID,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT participants_unique UNIQUE (conversation_id, user_id)
);

-- Messages Table
CREATE TABLE IF NOT EXISTS public.messages (
    id                              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id                 UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
    from_id                         UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    from_username                   TEXT,
    type                            message_type NOT NULL DEFAULT 'text',
    message                         TEXT NOT NULL,
    message_type                    TEXT DEFAULT 'text',
    reply_message_id                UUID REFERENCES public.messages(id) ON DELETE SET NULL,
    reply_message_username          TEXT,
    reply_message_attachment_url    TEXT,
    reply_message_message           TEXT,
    shared_post_id                  UUID REFERENCES public.posts(id) ON DELETE SET NULL,
    media_duration                  INTEGER DEFAULT 0,
    is_vanish                       BOOLEAN DEFAULT FALSE,
    expires_at                      TIMESTAMPTZ,
    is_read                         INTEGER NOT NULL DEFAULT 0,
    is_deleted                      INTEGER NOT NULL DEFAULT 0,
    is_edited                       INTEGER NOT NULL DEFAULT 0,
    created_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Add foreign key constraint for participants last_read_message_id
ALTER TABLE public.participants 
    ADD CONSTRAINT participants_last_read_message_fkey 
    FOREIGN KEY (last_read_message_id) REFERENCES public.messages(id) ON DELETE SET NULL;

-- Message Reactions (Emoji Reactions)
CREATE TABLE IF NOT EXISTS public.message_reactions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    message_id          UUID NOT NULL REFERENCES public.messages(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    emoji               TEXT NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT message_reactions_unique UNIQUE (message_id, user_id)
);

-- Message Attachments
CREATE TABLE IF NOT EXISTS public.attachments (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    message_id          UUID NOT NULL REFERENCES public.messages(id) ON DELETE CASCADE,
    title               TEXT,
    text                TEXT,
    title_link          TEXT,
    image_url           TEXT,
    thumb_url           TEXT,
    author_name         TEXT,
    author_link         TEXT,
    asset_url           TEXT,
    og_scrape_url       TEXT,
    type                attachment_type NOT NULL DEFAULT 'image',
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Audio/Video Calls Table
CREATE TABLE IF NOT EXISTS public.calls (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id     UUID REFERENCES public.conversations(id) ON DELETE CASCADE,
    caller_id           UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    receiver_id         UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    call_type           call_type_enum NOT NULL,
    status              call_status_enum NOT NULL DEFAULT 'ringing',
    channel_name        TEXT NOT NULL,
    started_at          TIMESTAMPTZ DEFAULT NOW(),
    ended_at            TIMESTAMPTZ
);

-- =========================================================================
-- 6. MODERATION, REPORTS & NOTIFICATIONS
-- =========================================================================

-- User Reports System
CREATE TABLE IF NOT EXISTS public.reports (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_id         UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    target_type         report_target_enum NOT NULL,
    target_id           UUID NOT NULL,
    reason              TEXT NOT NULL,
    description         TEXT DEFAULT '',
    status              report_status_enum NOT NULL DEFAULT 'pending',
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at         TIMESTAMPTZ
);

-- Media AI Moderation Results Cache / Logs
CREATE TABLE IF NOT EXISTS public.media_moderation_results (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    target_type         TEXT NOT NULL CHECK (target_type IN ('post', 'story')),
    target_id           UUID NOT NULL,
    post_id             UUID REFERENCES public.posts(id) ON DELETE CASCADE,
    story_id            UUID REFERENCES public.stories(id) ON DELETE CASCADE,
    media_url           TEXT NOT NULL,
    media_type          TEXT NOT NULL CHECK (media_type IN ('image', 'video')),
    moderation_status   TEXT NOT NULL DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'manual_review', 'blocked')),
    moderation_score    INTEGER NOT NULL DEFAULT 0,
    moderation_labels   TEXT[] DEFAULT '{}',
    moderation_reason   TEXT,
    raw_result          JSONB DEFAULT '{}'::jsonb,
    moderated_at        TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT media_moderation_results_unique UNIQUE (target_type, target_id, media_url)
);

-- Notifications System
CREATE TABLE IF NOT EXISTS public.notifications (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipient_id        UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    sender_id           UUID REFERENCES public.users(id) ON DELETE SET NULL,
    type                notification_type_enum NOT NULL,
    target_type         TEXT CHECK (target_type IN ('post', 'comment', 'story', 'user', 'message')),
    target_id           UUID,
    title               TEXT,
    body                TEXT NOT NULL,
    is_read             BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Moderation & Audit Logs Table
CREATE TABLE IF NOT EXISTS public.moderation_logs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    moderator_id        UUID REFERENCES public.users(id) ON DELETE SET NULL,
    target_type         TEXT NOT NULL CHECK (target_type IN ('post', 'comment', 'story', 'user', 'report')),
    target_id           UUID NOT NULL,
    action              TEXT NOT NULL,
    reason              TEXT DEFAULT '',
    score               INTEGER DEFAULT 0,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_moderation_logs_target ON public.moderation_logs(target_type, target_id);

-- =========================================================================
-- 7. PERFORMANCE INDEXES
-- =========================================================================

-- Auth & Users
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users(role);
CREATE INDEX IF NOT EXISTS idx_profiles_username ON public.profiles(username);
CREATE INDEX IF NOT EXISTS idx_refresh_tokens_token ON public.refresh_tokens(token);
CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user ON public.refresh_tokens(user_id);

-- Subscriptions
CREATE INDEX IF NOT EXISTS idx_subscriptions_subscriber ON public.subscriptions(subscriber_id);
CREATE INDEX IF NOT EXISTS idx_subscriptions_subscribed_to ON public.subscriptions(subscribed_to_id);

-- Posts & Comments
CREATE INDEX IF NOT EXISTS idx_posts_user_id ON public.posts(user_id);
CREATE INDEX IF NOT EXISTS idx_posts_created_at ON public.posts(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_posts_moderation_status ON public.posts(moderation_status);
CREATE INDEX IF NOT EXISTS idx_posts_is_blocked ON public.posts(is_blocked);

CREATE INDEX IF NOT EXISTS idx_comments_post_id ON public.comments(post_id);
CREATE INDEX IF NOT EXISTS idx_comments_user_id ON public.comments(user_id);
CREATE INDEX IF NOT EXISTS idx_comments_toxicity_score ON public.comments(toxicity_score);
CREATE INDEX IF NOT EXISTS idx_comments_moderation_status ON public.comments(moderation_status);

CREATE INDEX IF NOT EXISTS idx_likes_post ON public.likes(post_id);
CREATE INDEX IF NOT EXISTS idx_likes_comment ON public.likes(comment_id);
CREATE INDEX IF NOT EXISTS idx_saved_posts_user ON public.saved_posts(user_id);

-- Stories
CREATE INDEX IF NOT EXISTS idx_stories_user_id ON public.stories(user_id);
CREATE INDEX IF NOT EXISTS idx_stories_expires_at ON public.stories(expires_at);
CREATE INDEX IF NOT EXISTS idx_stories_moderation_status ON public.stories(moderation_status);
CREATE INDEX IF NOT EXISTS idx_story_views_story ON public.story_views(story_id);
CREATE INDEX IF NOT EXISTS idx_story_views_viewer ON public.story_views(viewer_id);

-- Chat & Messages
CREATE INDEX IF NOT EXISTS idx_participants_convo ON public.participants(conversation_id);
CREATE INDEX IF NOT EXISTS idx_participants_user ON public.participants(user_id);
CREATE INDEX IF NOT EXISTS idx_messages_convo ON public.messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_created_at ON public.messages(created_at ASC);
CREATE INDEX IF NOT EXISTS idx_message_reactions_message ON public.message_reactions(message_id);
CREATE INDEX IF NOT EXISTS idx_calls_convo ON public.calls(conversation_id);
CREATE INDEX IF NOT EXISTS idx_calls_caller ON public.calls(caller_id);
CREATE INDEX IF NOT EXISTS idx_calls_receiver ON public.calls(receiver_id);

-- Moderation & Reports
CREATE INDEX IF NOT EXISTS idx_reports_reporter ON public.reports(reporter_id);
CREATE INDEX IF NOT EXISTS idx_reports_target ON public.reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_reports_status ON public.reports(status);
CREATE INDEX IF NOT EXISTS idx_media_moderation_target ON public.media_moderation_results(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON public.notifications(recipient_id);
CREATE INDEX IF NOT EXISTS idx_notifications_is_read ON public.notifications(is_read);

-- =========================================================================
-- 8. HELPER FUNCTIONS
-- =========================================================================

-- Helper function to check if a user is participant of a conversation
CREATE OR REPLACE FUNCTION public.is_conversation_participant(convo_id UUID, p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.participants
        WHERE conversation_id = convo_id
          AND user_id = p_user_id
    );
$$;

-- Trigger to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE OR REPLACE TRIGGER update_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE OR REPLACE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE OR REPLACE TRIGGER update_posts_updated_at BEFORE UPDATE ON public.posts FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE OR REPLACE TRIGGER update_conversations_updated_at BEFORE UPDATE ON public.conversations FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE OR REPLACE TRIGGER update_messages_updated_at BEFORE UPDATE ON public.messages FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
