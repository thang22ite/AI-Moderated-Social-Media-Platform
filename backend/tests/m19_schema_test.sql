-- Run on an initialized disposable local DB with a client that stops on SQL errors.
BEGIN;
DO $test$
DECLARE
    owner_id uuid := gen_random_uuid();
    post_key uuid := gen_random_uuid();
    story_key uuid := gen_random_uuid();
    chat_key uuid := gen_random_uuid();
    message_key uuid := gen_random_uuid();
    call_key uuid := gen_random_uuid();
BEGIN
    INSERT INTO users (id,email,password_hash) VALUES (owner_id, owner_id::text || '@example.test', 'fixture');
    INSERT INTO profiles (id,email) VALUES (owner_id, owner_id::text || '@example.test');
    INSERT INTO posts (id,user_id) VALUES (post_key,owner_id);
    INSERT INTO stories (id,user_id,content_type,content_url) VALUES (story_key,owner_id,'image','/fixture');
    INSERT INTO conversations (id,name) VALUES (chat_key,'M19 fixture');
    INSERT INTO messages (id,conversation_id,from_id,message) VALUES (message_key,chat_key,owner_id,'M19');
    INSERT INTO images (owner_id,post_id,url) VALUES (owner_id,post_key,'/fixture/image');
    INSERT INTO videos (owner_id,post_id,url,first_frame_url,blur_hash)
        VALUES (owner_id,post_key,'/fixture/video','/fixture/frame','fixture');
    INSERT INTO calls (id,conversation_id,caller_id,call_type,channel_name)
        VALUES (call_key,chat_key,owner_id,'audio','fixture');
    INSERT INTO attachments (message_id,title) VALUES (message_key,'A'),(message_key,'B');
    INSERT INTO story_interactions (story_id,user_id,widget_type) VALUES (story_key,owner_id,'poll');
    INSERT INTO media_moderation_results (target_type,target_id,post_id,media_url,media_type)
        VALUES ('post',post_key,post_key,'/fixture/image','image');

    BEGIN
        INSERT INTO attachments (message_id) VALUES (gen_random_uuid());
        RAISE EXCEPTION 'expected foreign_key_violation';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO story_interactions (story_id,user_id,widget_type) VALUES (story_key,owner_id,'poll');
        RAISE EXCEPTION 'expected unique_violation';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        UPDATE media_moderation_results SET media_type='unknown' WHERE target_id=post_key;
        RAISE EXCEPTION 'expected check_violation';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    IF (SELECT count(*) FROM attachments WHERE message_id=message_key) <> 2 OR
       (SELECT count(*) FROM story_interactions WHERE story_id=story_key) <> 1 OR
       NOT EXISTS (SELECT FROM media_moderation_results WHERE target_id=post_key AND media_type='image') THEN
        RAISE EXCEPTION 'unexpected rows after rejected operations';
    END IF;

    DELETE FROM posts WHERE id=post_key;
    DELETE FROM stories WHERE id=story_key;
    DELETE FROM conversations WHERE id=chat_key;
    IF EXISTS (SELECT FROM images WHERE post_id=post_key) OR
       EXISTS (SELECT FROM videos WHERE post_id=post_key) OR
       EXISTS (SELECT FROM media_moderation_results WHERE target_id=post_key) OR
       EXISTS (SELECT FROM story_interactions WHERE story_id=story_key) OR
       EXISTS (SELECT FROM attachments WHERE message_id=message_key) OR
       EXISTS (SELECT FROM calls WHERE id=call_key) THEN
        RAISE EXCEPTION 'cascade left rows for deleted fixture parents';
    END IF;
END $test$;
ROLLBACK;
