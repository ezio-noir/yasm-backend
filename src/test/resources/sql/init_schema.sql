CREATE OR REPLACE FUNCTION set_last_modified_at() RETURNS TRIGGER AS
$$
BEGIN
    new.last_modified_at = NOW();
    RETURN new;
END;
$$ LANGUAGE plpgsql;

/* ================================================================
 * Users
 *   - Delete: soft
 * ================================================================ */
CREATE TABLE IF NOT EXISTS users
(
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username         TEXT        NOT NULL,
    email            TEXT        NOT NULL,
    is_admin         BOOL        NOT NULL DEFAULT FALSE,
    display_name     TEXT,
    avatar_url       TEXT,
    password_hash    TEXT        NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at       TIMESTAMPTZ,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uniq_users_username UNIQUE (username),
    CONSTRAINT uniq_users_email UNIQUE (email),
    CONSTRAINT ck_users_valid_username CHECK (username ~ '^[A-Za-z0-9_]{3,20}$')
);

CREATE OR REPLACE TRIGGER trig_users_modified
    BEFORE UPDATE
    ON users
    FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

CREATE INDEX IF NOT EXISTS idx_users_display_name
    ON users (display_name)
    WHERE display_name IS NOT NULL;

/* ================================================================
 * Communities
 *   - Delete: soft
 * ================================================================ */
CREATE TABLE IF NOT EXISTS communities
(
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name             TEXT        NOT NULL,
    display_name     TEXT,
    description      TEXT,
    creator_id       BIGINT,
    member_count     INT         NOT NULL DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at       TIMESTAMPTZ,
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uniq_communities_name UNIQUE (name),
    CONSTRAINT ck_communities_valid_name CHECK (name ~ '^[A-Za-z0-9_]{3,20}$'),
    CONSTRAINT ck_communities_member_count_non_negative CHECK (member_count >= 0),
    CONSTRAINT fk_communities_creator_id_users FOREIGN KEY (creator_id)
        REFERENCES users
);

CREATE OR REPLACE TRIGGER trig_communities_modified
    BEFORE UPDATE OF name, display_name, description, deleted_at
    ON communities
    FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

CREATE INDEX IF NOT EXISTS idx_communities_display_name
    ON communities (display_name)
    WHERE display_name IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_communities_creator_id
    ON communities (creator_id)
    WHERE creator_id IS NOT NULL;

/* ================================================================
 * Community membership
 *   - Delete: hard
 *   - Roles: table (may expand later)
 * ================================================================ */
CREATE TABLE IF NOT EXISTS community_roles
(
    name      TEXT PRIMARY KEY,
    privilege SMALLINT NOT NULL UNIQUE
);

INSERT INTO community_roles (name, privilege)
VALUES ('admin', 1000),
       ('moderator', 100),
       ('member', 1)
ON CONFLICT DO NOTHING;

CREATE TABLE IF NOT EXISTS community_members
(
    id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    community_id BIGINT      NOT NULL,
    user_id      BIGINT      NOT NULL,
    role         TEXT        NOT NULL,
    joined_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uniq_community_members_community_id_user_id UNIQUE (community_id, user_id),
    CONSTRAINT fk_community_members_community_id FOREIGN KEY (community_id)
        REFERENCES communities,
    CONSTRAINT fk_community_members_user_id FOREIGN KEY (user_id)
        REFERENCES users,
    CONSTRAINT fk_community_members_role_community_roles FOREIGN KEY (role)
        REFERENCES community_roles
);

CREATE INDEX IF NOT EXISTS idx_community_members_user_id_joined_at
    ON community_members (user_id, joined_at DESC);

/* ================================================================
 * Posts
 *   - Delete: soft
 *   - Nested comments: use closure table
 * ================================================================ */
CREATE TABLE IF NOT EXISTS posts
(
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    community_id     BIGINT      NOT NULL,
    author_id        BIGINT,
    depth            INT         NOT NULL,
    title            TEXT,
    body             TEXT        NOT NULL,

    score            INT         NOT NULL DEFAULT 0,
    comment_count    INT         NOT NULL DEFAULT 0,

    last_edited_at   TIMESTAMPTZ, -- edited by author
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_modified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at       TIMESTAMPTZ, -- deleted by author
    removed_at       TIMESTAMPTZ, -- removed by moderation
    removed_by       BIGINT,
    removal_reason   TEXT,

    -- Works even when title = NULL, as the whole statement becomes NULL (passes the check)
    CONSTRAINT ck_posts_title_in_top_level_posts CHECK (
        (depth = 0 AND title IS NOT NULL) OR (depth > 0 AND title IS NULL)),
    CONSTRAINT ck_posts_valid_title_length CHECK (CHAR_LENGTH(title) BETWEEN 1 AND 200),
    CONSTRAINT ck_posts_valid_body_length CHECK (CHAR_LENGTH(body) BETWEEN 1 AND 10000),
    CONSTRAINT ck_posts_depth_non_negative CHECK (depth >= 0),
    CONSTRAINT ck_posts_comment_count_non_negative CHECK (comment_count >= 0),
    CONSTRAINT fk_posts_community_id_communities FOREIGN KEY (community_id)
        REFERENCES communities,
    CONSTRAINT fk_posts_author_id_users FOREIGN KEY (author_id)
        REFERENCES users,
    CONSTRAINT fk_posts_removed_by_users FOREIGN KEY (removed_by)
        REFERENCES users
);

CREATE OR REPLACE TRIGGER trig_posts_modified
    BEFORE UPDATE OF title, body, last_edited_at, deleted_at, removed_at, removed_by, removal_reason
    ON posts
    FOR EACH ROW
EXECUTE FUNCTION set_last_modified_at();

CREATE INDEX IF NOT EXISTS idx_posts_community_new
    ON posts (community_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_posts_community_top
    ON posts (community_id, score DESC, id DESC);
CREATE INDEX IF NOT EXISTS idx_posts_author
    ON posts (author_id, created_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS post_closure_table
(
    ancestor_id   BIGINT NOT NULL,
    descendant_id BIGINT NOT NULL,
    depth         INT    NOT NULL,

    CONSTRAINT pk_posts_ct_aid_did PRIMARY KEY (ancestor_id, descendant_id),
    CONSTRAINT fk_post_ct_ancestor_id_posts FOREIGN KEY (ancestor_id)
        REFERENCES posts,
    CONSTRAINT fk_post_ct_descendant_id_posts FOREIGN KEY (descendant_id)
        REFERENCES posts
);

CREATE INDEX IF NOT EXISTS idx_post_ct_descendant_id_ancestor_id
    ON post_closure_table (descendant_id, ancestor_id);

/* ================================================================
 * Post votes
 *   - Delete: hard
 * ================================================================ */
DO
$$
    BEGIN
        CREATE TYPE POST_VOTE_TYPE AS ENUM ('upvote', 'downvote');
    EXCEPTION
        WHEN DUPLICATE_OBJECT THEN NULL;
    END;
$$;

CREATE TABLE IF NOT EXISTS post_votes
(
    post_id    BIGINT         NOT NULL,
    user_id    BIGINT         NOT NULL,
    type       POST_VOTE_TYPE NOT NULL,
    created_at TIMESTAMPTZ    NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_post_votes_post_id_user_id PRIMARY KEY (post_id, user_id),
    CONSTRAINT fk_post_votes_post_id_posts FOREIGN KEY (post_id)
        REFERENCES posts
        ON DELETE CASCADE,
    CONSTRAINT fk_post_votes_user_id_users FOREIGN KEY (user_id)
        REFERENCES users
        ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_post_votes_user_id
    ON post_votes (user_id);

/* ================================================================
 * Refresh tokens
 *   - Delete: hard expired rows are purged periodically)
 * ================================================================ */
CREATE TABLE IF NOT EXISTS refresh_tokens
(
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id    BIGINT      NOT NULL,
    token_hash BYTEA       NOT NULL,
    family_id  UUID        NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,

    CONSTRAINT uniq_refresh_tokens_token_hash UNIQUE (token_hash),
    CONSTRAINT ck_refresh_tokens_expires_after_created CHECK (expires_at > created_at),
    CONSTRAINT fk_refresh_tokens_user_id_users FOREIGN KEY (user_id)
        REFERENCES users
);

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_id
    ON refresh_tokens (user_id);
CREATE INDEX IF NOT EXISTS idx_refresh_tokens_family_id
    ON refresh_tokens (family_id);
CREATE INDEX IF NOT EXISTS idx_fresh_tokens_expires_at
    ON refresh_tokens (expires_at);
