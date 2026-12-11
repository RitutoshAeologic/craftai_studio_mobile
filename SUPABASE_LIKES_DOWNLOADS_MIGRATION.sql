-- ====================================================================
-- CRAFTAI STUDIO — PER-USER LIKES & DOWNLOADS MIGRATION
-- Ensures industry-standard per-user tracking + atomic counters with RLS.
-- Run in Supabase SQL Editor:
--   Dashboard -> SQL Editor -> New Query -> Run
-- ====================================================================

-- 1. Per-user likes join table (prevents duplicate likes & hydrates is_liked)
CREATE TABLE IF NOT EXISTS public.prompt_likes (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    prompt_id UUID NOT NULL REFERENCES public.explore_prompts(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, prompt_id)
);

CREATE INDEX IF NOT EXISTS idx_prompt_likes_prompt_id
    ON public.prompt_likes (prompt_id);

ALTER TABLE public.prompt_likes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can view prompt likes" ON public.prompt_likes;
CREATE POLICY "Public can view prompt likes" ON public.prompt_likes
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Authenticated users manage own likes" ON public.prompt_likes;
CREATE POLICY "Authenticated users manage own likes" ON public.prompt_likes
    FOR ALL
    USING ((SELECT auth.uid()) = user_id)
    WITH CHECK ((SELECT auth.uid()) = user_id);

GRANT SELECT ON public.prompt_likes TO anon, authenticated;
GRANT INSERT, DELETE ON public.prompt_likes TO authenticated;
GRANT ALL ON public.prompt_likes TO service_role;

-- 2. Atomic per-user toggle_prompt_like RPC
CREATE OR REPLACE FUNCTION public.toggle_prompt_like(prompt_id UUID, is_liked BOOLEAN)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_changed BOOLEAN := FALSE;
    v_new_count INT;
BEGIN
    IF v_uid IS NOT NULL THEN
        IF is_liked THEN
            INSERT INTO public.prompt_likes (user_id, prompt_id)
            VALUES (v_uid, toggle_prompt_like.prompt_id)
            ON CONFLICT (user_id, prompt_id) DO NOTHING;
            v_changed := FOUND;
        ELSE
            DELETE FROM public.prompt_likes
            WHERE user_id = v_uid
              AND prompt_likes.prompt_id = toggle_prompt_like.prompt_id;
            v_changed := FOUND;
        END IF;

        IF v_changed THEN
            UPDATE public.explore_prompts
            SET likes_count = GREATEST(0, COALESCE(likes_count, 0) + (CASE WHEN is_liked THEN 1 ELSE -1 END))
            WHERE id = toggle_prompt_like.prompt_id
            RETURNING likes_count INTO v_new_count;
        ELSE
            SELECT COALESCE(likes_count, 0) INTO v_new_count
            FROM public.explore_prompts
            WHERE id = toggle_prompt_like.prompt_id;
        END IF;
    ELSE
        UPDATE public.explore_prompts
        SET likes_count = GREATEST(0, COALESCE(likes_count, 0) + (CASE WHEN is_liked THEN 1 ELSE -1 END))
        WHERE id = toggle_prompt_like.prompt_id
        RETURNING likes_count INTO v_new_count;
    END IF;

    RETURN COALESCE(v_new_count, 0);
END;
$$;
GRANT EXECUTE ON FUNCTION public.toggle_prompt_like(UUID, BOOLEAN) TO anon, authenticated, service_role;

-- 3. Downloads counter on explore_prompts + per-user prompt_downloads log
ALTER TABLE public.explore_prompts
    ADD COLUMN IF NOT EXISTS downloads_count INT NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS public.prompt_downloads (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    prompt_id UUID NOT NULL REFERENCES public.explore_prompts(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_prompt_downloads_prompt_id
    ON public.prompt_downloads (prompt_id);

CREATE INDEX IF NOT EXISTS idx_prompt_downloads_user_prompt
    ON public.prompt_downloads (user_id, prompt_id)
    WHERE user_id IS NOT NULL;

ALTER TABLE public.prompt_downloads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users view own prompt downloads" ON public.prompt_downloads;
CREATE POLICY "Users view own prompt downloads" ON public.prompt_downloads
    FOR SELECT USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS "Authenticated users log own downloads" ON public.prompt_downloads;
CREATE POLICY "Authenticated users log own downloads" ON public.prompt_downloads
    FOR INSERT WITH CHECK ((SELECT auth.uid()) = user_id OR user_id IS NULL);

GRANT SELECT, INSERT ON public.prompt_downloads TO authenticated;
GRANT ALL ON public.prompt_downloads TO service_role;

-- 4. Atomic increment_prompt_download RPC
CREATE OR REPLACE FUNCTION public.increment_prompt_download(prompt_id UUID)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_new_count INT;
BEGIN
    INSERT INTO public.prompt_downloads (user_id, prompt_id)
    VALUES (v_uid, increment_prompt_download.prompt_id);

    UPDATE public.explore_prompts
    SET downloads_count = COALESCE(downloads_count, 0) + 1
    WHERE id = increment_prompt_download.prompt_id
    RETURNING downloads_count INTO v_new_count;

    RETURN COALESCE(v_new_count, 0);
END;
$$;
GRANT EXECUTE ON FUNCTION public.increment_prompt_download(UUID) TO anon, authenticated, service_role;

-- Refresh PostgREST schema cache so REST/RPC endpoints see new columns, tables, and RPCs immediately
NOTIFY pgrst, 'reload schema';
