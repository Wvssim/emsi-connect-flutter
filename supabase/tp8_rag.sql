-- TP8, étapes 2 et 3 : à exécuter dans Supabase > SQL Editor.

CREATE EXTENSION IF NOT EXISTS vector
WITH SCHEMA extensions;

CREATE TABLE IF NOT EXISTS public.document_chunks (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source TEXT NOT NULL,
  page_number INTEGER NOT NULL,
  content TEXT NOT NULL,
  embedding extensions.vector(1024) NOT NULL
);

ALTER TABLE public.document_chunks
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.document_chunks
FROM anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
ON public.document_chunks TO service_role;

CREATE OR REPLACE FUNCTION public.match_documents(
  query_embedding extensions.vector(1024),
  match_count INTEGER DEFAULT 5
)
RETURNS TABLE (
  source TEXT,
  page_number INTEGER,
  content TEXT,
  similarity DOUBLE PRECISION
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions
AS $$
  SELECT
    d.source,
    d.page_number,
    d.content,
    1 - (d.embedding <=> query_embedding)
  FROM public.document_chunks d
  ORDER BY d.embedding <=> query_embedding
  LIMIT match_count;
$$;

REVOKE EXECUTE ON FUNCTION public.match_documents(
  extensions.vector, INTEGER
) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.match_documents(
  extensions.vector, INTEGER
) TO service_role;
