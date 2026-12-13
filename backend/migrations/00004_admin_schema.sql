-- +goose Up
-- +goose StatementBegin

-- Custom Types for Admin & Reports
DO $$ BEGIN
    CREATE TYPE report_status_enum AS ENUM ('pending', 'approved', 'rejected');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE report_target_enum AS ENUM ('post', 'comment', 'user', 'story');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE notification_type_enum AS ENUM ('like', 'comment', 'follow', 'mention', 'moderation_alert', 'message');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 1. Reports Table
CREATE TABLE IF NOT EXISTS reports (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_id         UUID REFERENCES profiles(id) ON DELETE SET NULL,
    target_type         report_target_enum NOT NULL,
    target_id           UUID NOT NULL,
    reason              TEXT NOT NULL,
    description         TEXT DEFAULT '',
    status              report_status_enum NOT NULL DEFAULT 'pending',
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at         TIMESTAMPTZ
);

-- 2. Notifications Table
CREATE TABLE IF NOT EXISTS notifications (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipient_id        UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    sender_id           UUID REFERENCES users(id) ON DELETE SET NULL,
    type                notification_type_enum NOT NULL,
    target_type         TEXT CHECK (target_type IN ('post', 'comment', 'story', 'user', 'message')),
    target_id           UUID,
    title               TEXT,
    body                TEXT NOT NULL,
    is_read             BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Moderation & Audit Logs Table
CREATE TABLE IF NOT EXISTS moderation_logs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    moderator_id        UUID REFERENCES users(id) ON DELETE SET NULL,
    target_type         TEXT NOT NULL CHECK (target_type IN ('post', 'comment', 'story', 'user', 'report')),
    target_id           UUID NOT NULL,
    action              TEXT NOT NULL,
    reason              TEXT DEFAULT '',
    score               INTEGER DEFAULT 0,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_reports_reporter ON reports(reporter_id);
CREATE INDEX IF NOT EXISTS idx_reports_target ON reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_reports_status ON reports(status);
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON notifications(recipient_id);
CREATE INDEX IF NOT EXISTS idx_notifications_is_read ON notifications(is_read);
CREATE INDEX IF NOT EXISTS idx_moderation_logs_target ON moderation_logs(target_type, target_id);

-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP TABLE IF EXISTS moderation_logs CASCADE;
DROP TABLE IF EXISTS notifications CASCADE;
DROP TABLE IF EXISTS reports CASCADE;
DROP TYPE IF EXISTS notification_type_enum CASCADE;
DROP TYPE IF EXISTS report_target_enum CASCADE;
DROP TYPE IF EXISTS report_status_enum CASCADE;
-- +goose StatementEnd
