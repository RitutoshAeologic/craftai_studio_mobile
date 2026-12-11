-- ====================================================================
-- CRAFTAI STUDIO — TRENDING SCORE & QUERY OPTIMIZATION MIGRATION
-- 1. Time-decay trending_score column + trigger + refresh RPC
-- 2. pg_trgm GIN index for fast ILIKE '%...%' title search
-- 3. Composite B-tree indexes for Explore / Category / Model / Trending
-- ====================================================================

-- Enable trigram extension for fast substring (ILIKE '%...%') search
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- 1. Add trending_score column to explore_prompts
ALTER TABLE public.explore_prompts
    ADD COLUMN IF NOT EXISTS trending_score DOUBLE PRECISION NOT NULL DEFAULT 0;

-- 2. Industry-standard time-decay scoring function:
--    score = (likes * 2 + remixes * 4 + downloads * 1.5) / ((age_hours + 2) ^ 1.5)
CREATE OR REPLACE FUNCTION public.compute_prompt_trending_score(
    p_likes INT,
    p_remixes INT,
    p_downloads INT,
    p_created_at TIMESTAMPTZ
) RETURNS DOUBLE PRECISION
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT (
        (GREATEST(COALESCE(p_likes, 0), 0) * 2.0) +
        (GREATEST(COALESCE(p_remixes, 0), 0) * 4.0) +
        (GREATEST(COALESCE(p_downloads, 0), 0) * 1.5)
    ) / POWER(
        GREATEST(EXTRACT(EPOCH FROM (NOW() - COALESCE(p_created_at, NOW()))) / 3600.0, 0.0) + 2.0,
        1.5
    );
$$;

-- 3. Trigger to keep trending_score up-to-date on engagement changes
CREATE OR REPLACE FUNCTION public.trg_update_prompt_trending_score()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.trending_score := public.compute_prompt_trending_score(
        NEW.likes_count,
        COALESCE(NEW.total_remixes, NEW.remixes_count, 0),
        NEW.downloads_count,
        NEW.created_at
    );
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_explore_prompts_trending_score ON public.explore_prompts;
CREATE TRIGGER trg_explore_prompts_trending_score
    BEFORE INSERT OR UPDATE OF likes_count, downloads_count
    ON public.explore_prompts
    FOR EACH ROW
    EXECUTE FUNCTION public.trg_update_prompt_trending_score();

-- 4. Batch refresh function (can be called by pg_cron every 15m so time-decay stays fresh)
CREATE OR REPLACE FUNCTION public.refresh_explore_trending_scores()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.explore_prompts
    SET trending_score = public.compute_prompt_trending_score(
        likes_count,
        COALESCE(total_remixes, remixes_count, 0),
        downloads_count,
        created_at
    );
END;
$$;
GRANT EXECUTE ON FUNCTION public.refresh_explore_trending_scores() TO service_role;

-- Backfill existing rows
SELECT public.refresh_explore_trending_scores();

-- Optional pg_cron schedule (safely ignored if pg_cron extension is not enabled)
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        PERFORM cron.schedule(
            'refresh-explore-trending-every-15m',
            '*/15 * * * *',
            'SELECT public.refresh_explore_trending_scores();'
        );
    END IF;
EXCEPTION WHEN OTHERS THEN
    NULL;
END $$;

-- 5. Query Optimization Indexes
-- Fast substring title search (makes ILIKE '%query%' use GIN index instead of seq scan)
CREATE INDEX IF NOT EXISTS idx_explore_prompts_title_trgm
    ON public.explore_prompts USING GIN (title gin_trgm_ops);

-- Trending feed sort
CREATE INDEX IF NOT EXISTS idx_explore_prompts_trending_created
    ON public.explore_prompts (trending_score DESC, created_at DESC);

-- Category & Model filtered feeds
CREATE INDEX IF NOT EXISTS idx_explore_prompts_category_created
    ON public.explore_prompts (category, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_explore_prompts_model_created
    ON public.explore_prompts (model_used, created_at DESC);

NOTIFY pgrst, 'reload schema';
