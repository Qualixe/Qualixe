-- Stores each post's read time so list pages (/blog, home "Insights",
-- article "Keep reading") don't have to download every post body just to
-- show "N min read". Bodies can embed base64 images (~1MB+ total).
--
-- Run once in the Supabase SQL Editor. Safe to re-run.
-- Until this is applied, blogAPI.getPublishedList() falls back to the slow
-- path (fetching content and computing read time in Node).

ALTER TABLE blog_posts ADD COLUMN IF NOT EXISTS read_minutes integer;

-- Same formula as readMinutes() in lib/api/blog.ts:
-- strip HTML tags (this also drops inline base64 <img src>), count words, ~220 wpm, min 1.
CREATE OR REPLACE FUNCTION blog_posts_read_minutes(html text)
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN html IS NULL OR btrim(html) = '' THEN NULL
    ELSE GREATEST(
      1,
      round(
        coalesce(
          array_length(
            regexp_split_to_array(
              btrim(regexp_replace(regexp_replace(html, '<[^>]+>', ' ', 'g'), '\s+', ' ', 'g')),
              ' '
            ),
            1
          ),
          0
        ) / 220.0
      )::integer
    )
  END
$$;

-- Keep it in sync whenever a post is created or its content changes.
CREATE OR REPLACE FUNCTION blog_posts_set_read_minutes()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'INSERT' OR NEW.content IS DISTINCT FROM OLD.content THEN
    NEW.read_minutes := blog_posts_read_minutes(NEW.content);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS blog_posts_read_minutes_trg ON blog_posts;
CREATE TRIGGER blog_posts_read_minutes_trg
  BEFORE INSERT OR UPDATE OF content ON blog_posts
  FOR EACH ROW
  EXECUTE FUNCTION blog_posts_set_read_minutes();

-- Backfill existing posts. The updated_at trigger (blog-schema.sql) is paused
-- so this doesn't mark every post as "modified today" in its SEO dateModified.
ALTER TABLE blog_posts DISABLE TRIGGER update_blog_posts_updated_at;
UPDATE blog_posts SET read_minutes = blog_posts_read_minutes(content);
ALTER TABLE blog_posts ENABLE TRIGGER update_blog_posts_updated_at;
