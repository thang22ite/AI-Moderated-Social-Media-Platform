-- +goose Up
-- +goose StatementBegin

-- Custom Types for Chat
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
    CREATE TYPE call_type_enum AS ENUM ('audio', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE call_status_enum AS ENUM ('ringing', 'accepted', 'rejected', 'ended', 'missed');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 1. Conversations Table
CREATE TABLE IF NOT EXISTS conversations (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    type                conversation_type NOT NULL DEFAULT 'one-on-one',
    name                TEXT NOT NULL,
    avatar_url          TEXT,
    leader_id           UUID REFERENCES profiles(id) ON DELETE SET NULL,
    is_vanish_mode      BOOLEAN DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Participants Table
CREATE TABLE IF NOT EXISTS participants (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id     UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    nickname            TEXT,
    last_read_message_id UUID,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT participants_unique UNIQUE (conversation_id, user_id)
);

-- 3. Messages Table
CREATE TABLE IF NOT EXISTS messages (
    id                              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id                 UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    from_id                         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    from_username                   TEXT,
    type                            message_type NOT NULL DEFAULT 'text',
    message                         TEXT NOT NULL,
    message_type                    TEXT DEFAULT 'text',
    reply_message_id                UUID REFERENCES messages(id) ON DELETE SET NULL,
    reply_message_username          TEXT,
    reply_message_attachment_url    TEXT,
    reply_message_message           TEXT,
    shared_post_id                  UUID REFERENCES posts(id) ON DELETE SET NULL,
    media_duration                  INTEGER DEFAULT 0,
    is_vanish                       BOOLEAN DEFAULT FALSE,
    expires_at                      TIMESTAMPTZ,
    is_read                         INTEGER NOT NULL DEFAULT 0,
    is_deleted                      INTEGER NOT NULL DEFAULT 0,
    is_edited                       INTEGER NOT NULL DEFAULT 0,
    created_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Add Foreign Key for last_read_message_id in participants
ALTER TABLE participants 
    ADD CONSTRAINT participants_last_read_message_fkey 
    FOREIGN KEY (last_read_message_id) REFERENCES messages(id) ON DELETE SET NULL;

-- 4. Message Reactions
CREATE TABLE IF NOT EXISTS message_reactions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    message_id          UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    emoji               TEXT NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT message_reactions_unique UNIQUE (message_id, user_id)
);

-- 5. Attachments Table
CREATE TABLE IF NOT EXISTS attachments (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    message_id          UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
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

-- 6. Calls Table
CREATE TABLE IF NOT EXISTS calls (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id     UUID REFERENCES conversations(id) ON DELETE CASCADE,
    caller_id           UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    receiver_id         UUID REFERENCES profiles(id) ON DELETE CASCADE,
    call_type           call_type_enum NOT NULL,
    status              call_status_enum NOT NULL DEFAULT 'ringing',
    channel_name        TEXT NOT NULL,
    started_at          TIMESTAMPTZ DEFAULT NOW(),
    ended_at            TIMESTAMPTZ
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_participants_convo ON participants(conversation_id);
CREATE INDEX IF NOT EXISTS idx_participants_user ON participants(user_id);
CREATE INDEX IF NOT EXISTS idx_messages_convo ON messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_created_at ON messages(created_at ASC);
CREATE INDEX IF NOT EXISTS idx_message_reactions_message ON message_reactions(message_id);
CREATE INDEX IF NOT EXISTS idx_calls_convo ON calls(conversation_id);
CREATE INDEX IF NOT EXISTS idx_calls_caller ON calls(caller_id);
CREATE INDEX IF NOT EXISTS idx_calls_receiver ON calls(receiver_id);

-- Helper function
CREATE OR REPLACE FUNCTION is_conversation_participant(convo_id UUID, p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1 FROM participants
        WHERE conversation_id = convo_id
          AND user_id = p_user_id
    );
$$;

-- Triggers
CREATE OR REPLACE TRIGGER update_conversations_updated_at BEFORE UPDATE ON conversations FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE OR REPLACE TRIGGER update_messages_updated_at BEFORE UPDATE ON messages FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP FUNCTION IF EXISTS is_conversation_participant(UUID, UUID) CASCADE;
DROP TABLE IF EXISTS calls CASCADE;
DROP TABLE IF EXISTS attachments CASCADE;
DROP TABLE IF EXISTS message_reactions CASCADE;
ALTER TABLE participants DROP CONSTRAINT IF EXISTS participants_last_read_message_fkey;
DROP TABLE IF EXISTS messages CASCADE;
DROP TABLE IF EXISTS participants CASCADE;
DROP TABLE IF EXISTS conversations CASCADE;
DROP TYPE IF EXISTS call_status_enum CASCADE;
DROP TYPE IF EXISTS call_type_enum CASCADE;
DROP TYPE IF EXISTS attachment_type CASCADE;
DROP TYPE IF EXISTS message_type CASCADE;
DROP TYPE IF EXISTS conversation_type CASCADE;
-- +goose StatementEnd
