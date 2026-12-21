-- Supabase PostgreSQL cache schema for GenRank.com API v2.12.0 weekly snapshots
-- Stores normalized market signals + attribution metadata; never exposes API keys.

create table if not exists genrank_editions (
  edition_key text primary key,          -- e.g. 'ko:2026-12-20'
  language text not null default 'ko',
  week_start date not null,
  methodology_version text not null,
  run_status text not null default 'completed',
  fetched_at timestamptz not null default now(),
  etag text
);

create table if not exists genrank_snapshots (
  id bigserial primary key,
  edition_key text not null references genrank_editions(edition_key) on delete cascade,
  source_type text not null check (source_type in ('category', 'question')),
  source_key text not null,              -- GenRank category key or question slug
  region_id text not null default 'national',
  payload_json jsonb not null,           -- Normalized rankings, previous_rank, 6-AI matrix, citations
  source_url text not null,              -- Public GenRank.com page link for attribution
  fetched_at timestamptz not null default now(),
  unique (edition_key, source_type, source_key, region_id)
);

create index if not exists idx_genrank_snapshots_lookup
  on genrank_snapshots (source_type, source_key, region_id, fetched_at desc);
