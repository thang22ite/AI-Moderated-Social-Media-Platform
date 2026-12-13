-- =========================================================================
-- DATABASE SCHEMA MASTER MIGRATION FILE
-- Project: Instagram Clone Graduation Project (DoAnTotNghiep)
-- Consolidated SQL script containing helper functions, table updates,
-- indexes, GRANTS, and Row Level Security (RLS) policies.
-- Run this in the Supabase SQL Editor.
-- =========================================================================

-- ==========================================
-- 1. HELPER FUNCTIONS
-- ==========================================

-- Helper function to check if the current authenticated user is a participant of a conversation
-- Defined as SECURITY DEFINER to bypass RLS recursion errors
CREATE OR REPLACE FUNCTION public.is_conversation_participant(convo_id uuid)
RETURNS boolean
SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.participants
    WHERE conversation_id = convo_id
    AND user_id = auth.uid()
  );
END;
$$;


-- ==========================================
-- 2. TABLE CREATIONS & ALTERATIONS
-- ==========================================

-- --- 2.1 Chat & Conversations Upgrades ---
-- Add avatar_url to public.conversations to support group avatar images
ALTER TABLE public.conversations 
  ADD COLUMN IF NOT EXISTS avatar_url text;

-- Add nickname to public.participants to support group user nicknames
ALTER TABLE public.participants 
  ADD COLUMN IF NOT EXISTS nickname text;

-- Add last_read_message_id to public.participants to track chat read receipts
ALTER TABLE public.participants 
  ADD COLUMN IF NOT EXISTS last_read_message_id uuid REFERENCES public.messages(id);

-- Add extra columns to public.messages for caching metadata
ALTER TABLE public.messages 
  ADD COLUMN IF NOT EXISTS from_username text,
  ADD COLUMN IF NOT EXISTS reply_message_message text;

-- Add group chat leader (leader_id) to public.conversations
ALTER TABLE public.conversations 
  ADD COLUMN IF NOT EXISTS leader_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL;

-- Automatically assign default leaders to existing group chats
UPDATE public.conversations c
SET leader_id = (
  SELECT user_id FROM public.participants p 
  WHERE p.conversation_id = c.id 
  LIMIT 1
)
WHERE c.type = 'group' AND c.leader_id IS NULL;


-- --- 2.2 Message Reactions ---
CREATE TABLE IF NOT EXISTS public.message_reactions (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  message_id  uuid NOT NULL,
  user_id     uuid NOT NULL,
  emoji       text NOT NULL,
  created_at  timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT message_reactions_pkey PRIMARY KEY (id),
  CONSTRAINT message_reactions_message_id_fkey FOREIGN KEY (message_id) REFERENCES public.messages(id) ON DELETE CASCADE,
  CONSTRAINT message_reactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE,
  CONSTRAINT message_reactions_unique UNIQUE (message_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_message_reactions_message_id ON public.message_reactions (message_id);


-- --- 2.3 Story Views ---
CREATE TABLE IF NOT EXISTS public.story_views (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  story_id    uuid NOT NULL,
  viewer_id   uuid NOT NULL,
  viewed_at   timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT story_views_pkey PRIMARY KEY (id),
  CONSTRAINT story_views_story_id_fkey  FOREIGN KEY (story_id)  REFERENCES public.stories(id)  ON DELETE CASCADE,
  CONSTRAINT story_views_viewer_id_fkey FOREIGN KEY (viewer_id) REFERENCES public.profiles(id) ON DELETE CASCADE,
  CONSTRAINT story_views_unique UNIQUE (story_id, viewer_id)
);

CREATE INDEX IF NOT EXISTS idx_story_views_story_id ON public.story_views (story_id);


-- --- 2.4 Moderation & AI Reports System ---
-- Upgrade comments table
ALTER TABLE public.comments
  ADD COLUMN IF NOT EXISTS toxicity_score integer default 0,
  ADD COLUMN IF NOT EXISTS is_blocked boolean,
  ADD COLUMN IF NOT EXISTS moderation_labels text[] default '{}',
  ADD COLUMN IF NOT EXISTS moderation_status text default 'pending',
  ADD COLUMN IF NOT EXISTS moderation_reason text,
  ADD COLUMN IF NOT EXISTS moderated_at timestamptz;

-- Reports table
CREATE TABLE IF NOT EXISTS public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles(id) on delete cascade,
  target_type text not null,
  target_id uuid not null,
  reason text not null,
  description text default '',
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

ALTER TABLE public.reports drop constraint if exists reports_target_type_check;
ALTER TABLE public.reports
  ADD CONSTRAINT reports_target_type_check check (target_type in ('post', 'comment', 'user', 'story'));

-- Upgrade posts table
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS is_blocked boolean default false,
  ADD COLUMN IF NOT EXISTS moderation_score integer default 0,
  ADD COLUMN IF NOT EXISTS moderation_labels text[] default '{}',
  ADD COLUMN IF NOT EXISTS moderation_status text default 'pending',
  ADD COLUMN IF NOT EXISTS moderation_reason text default 'Pending AI media moderation',
  ADD COLUMN IF NOT EXISTS moderated_at timestamptz;

-- Upgrade stories table
ALTER TABLE public.stories
  ADD COLUMN IF NOT EXISTS is_blocked boolean default false,
  ADD COLUMN IF NOT EXISTS moderation_score integer default 0,
  ADD COLUMN IF NOT EXISTS moderation_labels text[] default '{}',
  ADD COLUMN IF NOT EXISTS moderation_status text default 'pending',
  ADD COLUMN IF NOT EXISTS moderation_reason text default 'Pending AI media moderation',
  ADD COLUMN IF NOT EXISTS moderated_at timestamptz;

-- Media moderation results
CREATE TABLE IF NOT EXISTS public.media_moderation_results (
  id uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('post', 'story')),
  target_id uuid not null,
  media_url text not null,
  media_type text not null check (media_type in ('image', 'video')),
  moderation_status text not null default 'pending' check (moderation_status in ('pending', 'approved', 'manual_review', 'blocked')),
  moderation_score integer not null default 0,
  moderation_labels text[] default '{}',
  moderation_reason text,
  raw_result jsonb default '{}'::jsonb,
  moderated_at timestamptz,
  created_at timestamptz not null default now(),
  unique (target_type, target_id, media_url)
);

-- Indices for moderation speedups
CREATE INDEX IF NOT EXISTS reports_reporter_idx on public.reports(reporter_id);
CREATE INDEX IF NOT EXISTS reports_target_idx on public.reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS reports_status_idx on public.reports(status);
CREATE INDEX IF NOT EXISTS comments_moderation_status_idx on public.comments(moderation_status);
CREATE INDEX IF NOT EXISTS comments_toxicity_score_idx on public.comments(toxicity_score);
CREATE INDEX IF NOT EXISTS posts_moderation_status_idx on public.posts(moderation_status);
CREATE INDEX IF NOT EXISTS posts_is_blocked_idx on public.posts(is_blocked);
CREATE INDEX IF NOT EXISTS stories_moderation_status_idx on public.stories(moderation_status);
CREATE INDEX IF NOT EXISTS stories_is_blocked_idx on public.stories(is_blocked);
CREATE INDEX IF NOT EXISTS media_moderation_target_idx on public.media_moderation_results(target_type, target_id);
CREATE INDEX IF NOT EXISTS media_moderation_status_idx on public.media_moderation_results(moderation_status);


-- ==========================================
-- 3. SQL PERMISSIONS (GRANTS)
-- ==========================================
GRANT ALL PRIVILEGES ON public.conversations TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.participants TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.messages TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.comments TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.stories TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.message_reactions TO authenticated, service_role;
GRANT ALL PRIVILEGES ON public.story_views TO authenticated, service_role;


-- ==========================================
-- 4. ROW LEVEL SECURITY (RLS) POLICIES
-- ==========================================

-- --- 4.1 conversations ---
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow select for authenticated participants" ON public.conversations;
CREATE POLICY "Allow select for authenticated participants" ON public.conversations
  FOR SELECT TO authenticated
  USING (public.is_conversation_participant(id));

DROP POLICY IF EXISTS "Allow insert for authenticated users" ON public.conversations;
CREATE POLICY "Allow insert for authenticated users" ON public.conversations
  FOR INSERT TO authenticated
  WITH CHECK (true);

DROP POLICY IF EXISTS "Allow update for authenticated participants" ON public.conversations;
CREATE POLICY "Allow update for authenticated participants" ON public.conversations
  FOR UPDATE TO authenticated
  USING (public.is_conversation_participant(id));


-- --- 4.2 participants ---
ALTER TABLE public.participants ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow select for authenticated participants" ON public.participants;
CREATE POLICY "Allow select for authenticated participants" ON public.participants
  FOR SELECT TO authenticated
  USING (public.is_conversation_participant(conversation_id));

DROP POLICY IF EXISTS "Allow insert for authenticated users" ON public.participants;
CREATE POLICY "Allow insert for authenticated users" ON public.participants
  FOR INSERT TO authenticated
  WITH CHECK (true);

DROP POLICY IF EXISTS "Allow delete for participant or leader" ON public.participants;
CREATE POLICY "Allow delete for participant or leader" ON public.participants
  FOR DELETE TO authenticated
  USING (
    user_id = auth.uid()
    OR
    EXISTS (
      SELECT 1 FROM public.conversations
      WHERE conversations.id = conversation_id
      AND conversations.leader_id = auth.uid()
    )
  );


-- --- 4.3 messages ---
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow select for authenticated participants" ON public.messages;
CREATE POLICY "Allow select for authenticated participants" ON public.messages
  FOR SELECT TO authenticated
  USING (public.is_conversation_participant(conversation_id));

DROP POLICY IF EXISTS "Allow insert for authenticated participants" ON public.messages;
CREATE POLICY "Allow insert for authenticated participants" ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    from_id = auth.uid()
    AND public.is_conversation_participant(conversation_id)
  );


-- --- 4.4 comments ---
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow select for everyone" ON public.comments;
CREATE POLICY "Allow select for everyone" ON public.comments
  FOR SELECT TO authenticated, anon
  USING (true);

DROP POLICY IF EXISTS "Allow insert for authenticated users" ON public.comments;
CREATE POLICY "Allow insert for authenticated users" ON public.comments
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Allow update for owners" ON public.comments;
CREATE POLICY "Allow update for owners" ON public.comments
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Allow delete for owners" ON public.comments;
CREATE POLICY "Allow delete for owners" ON public.comments
  FOR DELETE TO authenticated
  USING (auth.uid() = user_id);


-- --- 4.5 stories ---
ALTER TABLE public.stories ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow select for everyone" ON public.stories;
CREATE POLICY "Allow select for everyone" ON public.stories
  FOR SELECT TO authenticated, anon
  USING (true);

DROP POLICY IF EXISTS "Allow insert for authenticated users" ON public.stories;
CREATE POLICY "Allow insert for authenticated users" ON public.stories
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Allow update for owners" ON public.stories;
CREATE POLICY "Allow update for owners" ON public.stories
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Allow delete for owners" ON public.stories;
CREATE POLICY "Allow delete for owners" ON public.stories
  FOR DELETE TO authenticated
  USING (auth.uid() = user_id);


-- --- 4.6 story_views ---
ALTER TABLE public.story_views ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can record their own views" ON public.story_views;
CREATE POLICY "Users can record their own views" ON public.story_views
  FOR INSERT TO authenticated
  WITH CHECK (viewer_id = auth.uid());

DROP POLICY IF EXISTS "Users can update their own views" ON public.story_views;
CREATE POLICY "Users can update their own views" ON public.story_views
  FOR UPDATE TO authenticated
  USING (viewer_id = auth.uid())
  WITH CHECK (viewer_id = auth.uid());

DROP POLICY IF EXISTS "Viewers can read their own views" ON public.story_views;
CREATE POLICY "Viewers can read their own views" ON public.story_views
  FOR SELECT TO authenticated
  USING (viewer_id = auth.uid());

DROP POLICY IF EXISTS "Story authors can read views on their stories" ON public.story_views;
CREATE POLICY "Story authors can read views on their stories" ON public.story_views
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.stories s
      WHERE s.id = story_views.story_id
        AND s.user_id = auth.uid()
    )
  );


-- --- 4.7 message_reactions (SECURED ENHANCED) ---
ALTER TABLE public.message_reactions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone authenticated can read reactions" ON public.message_reactions;
DROP POLICY IF EXISTS "Users can insert their own reactions" ON public.message_reactions;
DROP POLICY IF EXISTS "Users can update their own reactions" ON public.message_reactions;
DROP POLICY IF EXISTS "Users can delete their own reactions" ON public.message_reactions;
DROP POLICY IF EXISTS "Allow select reactions for conversation participants" ON public.message_reactions;
DROP POLICY IF EXISTS "Allow insert reactions for conversation participants" ON public.message_reactions;
DROP POLICY IF EXISTS "Allow update reactions for owners" ON public.message_reactions;
DROP POLICY IF EXISTS "Allow delete reactions for owners" ON public.message_reactions;

CREATE POLICY "Allow select reactions for conversation participants"
  ON public.message_reactions
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.messages m
      WHERE m.id = message_reactions.message_id
      AND public.is_conversation_participant(m.conversation_id)
    )
  );

CREATE POLICY "Allow insert reactions for conversation participants"
  ON public.message_reactions
  FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.messages m
      WHERE m.id = message_id
      AND public.is_conversation_participant(m.conversation_id)
    )
  );

CREATE POLICY "Allow update reactions for owners"
  ON public.message_reactions
  FOR UPDATE
  TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

CREATE POLICY "Allow delete reactions for owners"
  ON public.message_reactions
  FOR DELETE
  TO authenticated
  USING (user_id = auth.uid());


-- ==========================================
-- 5. PROPOSAL A: VOICE/VIDEO CALL, VANISH MODE & STORY INTERACTION SCHEMAS
-- ==========================================

-- --- 5.1 Vanish Mode & Voice Message Columns ---
ALTER TABLE public.conversations 
  ADD COLUMN IF NOT EXISTS is_vanish_mode boolean DEFAULT false;

ALTER TABLE public.messages 
  ADD COLUMN IF NOT EXISTS is_vanish boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS expires_at timestamptz,
  ADD COLUMN IF NOT EXISTS message_type text DEFAULT 'text',
  ADD COLUMN IF NOT EXISTS media_duration integer DEFAULT 0;

-- --- 5.2 Calls Table ---
CREATE TABLE IF NOT EXISTS public.calls (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid REFERENCES public.conversations(id) ON DELETE CASCADE,
  caller_id       uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  receiver_id     uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
  call_type       text NOT NULL CHECK (call_type IN ('audio', 'video')),
  status          text NOT NULL DEFAULT 'ringing' CHECK (status IN ('ringing', 'accepted', 'rejected', 'ended', 'missed')),
  channel_name    text NOT NULL,
  started_at      timestamptz DEFAULT now(),
  ended_at        timestamptz
);

CREATE INDEX IF NOT EXISTS idx_calls_conversation ON public.calls(conversation_id);
CREATE INDEX IF NOT EXISTS idx_calls_caller ON public.calls(caller_id);
CREATE INDEX IF NOT EXISTS idx_calls_receiver ON public.calls(receiver_id);
CREATE INDEX IF NOT EXISTS idx_calls_status ON public.calls(status);

GRANT ALL PRIVILEGES ON public.calls TO authenticated, service_role;

ALTER TABLE public.calls ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow select calls for authenticated participants" ON public.calls;
CREATE POLICY "Allow select calls for authenticated participants" ON public.calls
  FOR SELECT TO authenticated
  USING (
    caller_id = auth.uid() OR receiver_id = auth.uid()
    OR (conversation_id IS NOT NULL AND public.is_conversation_participant(conversation_id))
  );

DROP POLICY IF EXISTS "Allow insert calls for authenticated users" ON public.calls;
CREATE POLICY "Allow insert calls for authenticated users" ON public.calls
  FOR INSERT TO authenticated
  WITH CHECK (caller_id = auth.uid());

DROP POLICY IF EXISTS "Allow update calls for participants" ON public.calls;
CREATE POLICY "Allow update calls for participants" ON public.calls
  FOR UPDATE TO authenticated
  USING (
    caller_id = auth.uid() OR receiver_id = auth.uid()
    OR (conversation_id IS NOT NULL AND public.is_conversation_participant(conversation_id))
  );

-- --- 5.3 Story Interactions Table ---
CREATE TABLE IF NOT EXISTS public.story_interactions (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  story_id      uuid NOT NULL REFERENCES public.stories(id) ON DELETE CASCADE,
  user_id       uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  widget_type   text NOT NULL CHECK (widget_type IN ('poll', 'qa', 'countdown')),
  response_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT story_interactions_unique UNIQUE (story_id, user_id, widget_type)
);

CREATE INDEX IF NOT EXISTS idx_story_interactions_story ON public.story_interactions(story_id);
CREATE INDEX IF NOT EXISTS idx_story_interactions_user ON public.story_interactions(user_id);

GRANT ALL PRIVILEGES ON public.story_interactions TO authenticated, service_role;

ALTER TABLE public.story_interactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow select interactions for authenticated users" ON public.story_interactions;
CREATE POLICY "Allow select interactions for authenticated users" ON public.story_interactions
  FOR SELECT TO authenticated, anon
  USING (true);

DROP POLICY IF EXISTS "Allow insert interactions for authenticated users" ON public.story_interactions;
CREATE POLICY "Allow insert interactions for authenticated users" ON public.story_interactions
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Allow update interactions for owners" ON public.story_interactions;
CREATE POLICY "Allow update interactions for owners" ON public.story_interactions
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

