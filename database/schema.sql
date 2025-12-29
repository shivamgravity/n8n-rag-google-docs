-- Enable the Vector extension to store embeddings
create extension if not exists vector;

-- Create a table to store document chunks
-- We use 384 dimensions because the free HuggingFace model (all-MiniLM-L6-v2) outputs 384-dim vectors.
create table documents (
  id bigserial primary key,
  content text,
  metadata jsonb,
  embedding vector(384)
);

-- Create a function to search for similar documents
-- This function calculates "cosine distance" to find the most relevant text chunks.
create or replace function match_documents (
  query_embedding vector(384),
  match_threshold float,
  match_count int
)
returns table (
  id bigint,
  content text,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select
    documents.id,
    documents.content,
    1 - (documents.embedding <=> query_embedding) as similarity
  from documents
  where 1 - (documents.embedding <=> query_embedding) > match_threshold
  order by documents.embedding <=> query_embedding
  limit match_count;
end;
$$;