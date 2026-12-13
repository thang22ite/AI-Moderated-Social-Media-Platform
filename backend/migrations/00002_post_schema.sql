-- +goose Up
-- +goose StatementBegin

-- Enums for Post & Story
DO $$ BEGIN
    CREATE TYPE story_content_type AS ENUM ('image', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE media_type_enum AS ENUM ('photo', 'video');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 1. Posts Table
CREATE TABLE IF NOT EXISTS posts (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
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

-- 2. Videos Table
CREATE TABLE IF NOT EXISTS videos (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id            UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES posts(id) ON DELETE CASCADE,
    url                 TEXT NOT NULL,
    first_frame_url     TEXT NOT NULL,
    blur_hash           TEXT NOT NULL,
    duration            INTEGER DEFAULT 0,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Images Table
CREATE TABLE IF NOT EXISTS images (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id            UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES posts(id) ON DELETE CASCADE,
    url                 TEXT NOT NULL,
    blur_hash           TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Comments Table
CREATE TABLE IF NOT EXISTS comments (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id                 UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
    user_id                 UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    content                 TEXT NOT NULL,
    replied_to_comment_id   UUID REFERENCES comments(id) ON DELETE CASCADE,
    is_blocked              BOOLEAN DEFAULT FALSE,
    toxicity_score          INTEGER DEFAULT 0,
    moderation_labels       TEXT[] DEFAULT '{}',
    moderation_status       TEXT DEFAULT 'pending' CHECK (moderation_status IN ('pending', 'approved', 'manual_review', 'blocked')),
    moderation_reason       TEXT,
    moderated_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Likes Table
CREATE TABLE IF NOT EXISTS likes (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    post_id             UUID REFERENCES posts(id) ON DELETE CASCADE,
    comment_id          UUID REFERENCES comments(id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT likes_post_unique UNIQUE (user_id, post_id),
    CONSTRAINT likes_comment_unique UNIQUE (user_id, comment_id)
);

-- 6. Saved Posts (Bookmarks)
CREATE TABLE IF NOT EXISTS saved_posts (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    post_id             UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT saved_posts_unique UNIQUE (user_id, post_id)
);

-- 7. Stories Table (24h Expiration)
CREATE TABLE IF NOT EXISTS stories (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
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

-- 8. Story Views Table
CREATE TABLE IF NOT EXISTS story_views (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    story_id            UUID NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
    viewer_id           UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    viewed_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT story_views_unique UNIQUE (story_id, viewer_id)
);

-- 9. Story Interactive Widgets
CREATE TABLE IF NOT EXISTS story_interactions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    story_id            UUID NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    widget_type         TEXT NOT NULL CHECK (widget_type IN ('poll', 'qa', 'countdown')),
    response_data       JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT story_interactions_unique UNIQUE (story_id, user_id, widget_type)
);

-- 10. Media Moderation Results
CREATE TABLE IF NOT EXISTS media_moderation_results (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    target_type         TEXT NOT NULL CHECK (target_type IN ('post', 'story')),
    target_id           UUID NOT NULL,
    post_id             UUID REFERENCES posts(id) ON DELETE CASCADE,
    story_id            UUID REFERENCES stories(id) ON DELETE CASCADE,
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

-- Indexes
CREATE INDEX IF NOT EXISTS idx_posts_user_id ON posts(user_id);
CREATE INDEX IF NOT EXISTS idx_posts_created_at ON posts(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_posts_moderation_status ON posts(moderation_status);
CREATE INDEX IF NOT EXISTS idx_posts_is_blocked ON posts(is_blocked);
CREATE INDEX IF NOT EXISTS idx_comments_post_id ON comments(post_id);
CREATE INDEX IF NOT EXISTS idx_comments_user_id ON comments(user_id);
CREATE INDEX IF NOT EXISTS idx_comments_toxicity_score ON comments(toxicity_score);
CREATE INDEX IF NOT EXISTS idx_comments_moderation_status ON comments(moderation_status);
CREATE INDEX IF NOT EXISTS idx_likes_post ON likes(post_id);
CREATE INDEX IF NOT EXISTS idx_likes_comment ON likes(comment_id);
CREATE INDEX IF NOT EXISTS idx_saved_posts_user ON saved_posts(user_id);
CREATE INDEX IF NOT EXISTS idx_stories_user_id ON stories(user_id);
CREATE INDEX IF NOT EXISTS idx_stories_expires_at ON stories(expires_at);
CREATE INDEX IF NOT EXISTS idx_stories_moderation_status ON stories(moderation_status);
CREATE INDEX IF NOT EXISTS idx_story_views_story ON story_views(story_id);
CREATE INDEX IF NOT EXISTS idx_story_views_viewer ON story_views(viewer_id);
CREATE INDEX IF NOT EXISTS idx_media_moderation_target ON media_moderation_results(target_type, target_id);

-- Triggers
CREATE OR REPLACE TRIGGER update_posts_updated_at BEFORE UPDATE ON posts FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP TABLE IF EXISTS media_moderation_results CASCADE;
DROP TABLE IF EXISTS story_interactions CASCADE;
DROP TABLE IF EXISTS story_views CASCADE;
DROP TABLE IF EXISTS stories CASCADE;
DROP TABLE IF EXISTS saved_posts CASCADE;
DROP TABLE IF EXISTS likes CASCADE;
DROP TABLE IF EXISTS comments CASCADE;
DROP TABLE IF EXISTS images CASCADE;
DROP TABLE IF EXISTS videos CASCADE;
DROP TABLE IF EXISTS posts CASCADE;
DROP TYPE IF EXISTS media_type_enum CASCADE;
DROP TYPE IF EXISTS story_content_type CASCADE;
-- +goose StatementEnd
