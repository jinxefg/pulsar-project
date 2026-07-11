-- Pulsar sync schema — ONE table in the SHARED Supabase project (the same
-- project Marginalia / Read Later / Mutoscope / Emberkeep live in; free-tier
-- project cap, Allysa's 2026-07-11 call). The pulsar_ prefix keeps it clear
-- of every other app's tables.
--
-- Run once in the Supabase SQL editor (Dashboard → SQL Editor → New query →
-- paste → Run). Idempotent — safe to re-run.
--
-- Shape: (user_id, collection, id, data jsonb, updated_at, deleted).
-- updated_at is the CLIENT's logical timestamp (last-write-wins clock), not
-- a server write time — the app supplies it on every upsert. Row-level
-- security pins every row to its owner; the anon key alone can read nothing.
-- Letters live under collection 'letters'; the collection column is
-- headroom for future synced state.
--
-- Mirror of app/lib/sync/schema_sql.dart — keep the two in step.

create table if not exists public.pulsar_sync (
  user_id    uuid not null references auth.users (id) on delete cascade,
  collection text not null,
  id         text not null,
  data       jsonb,
  deleted    boolean not null default false,
  updated_at timestamptz not null,
  primary key (user_id, collection, id)
);

alter table public.pulsar_sync enable row level security;

drop policy if exists "own rows only" on public.pulsar_sync;
create policy "own rows only"
  on public.pulsar_sync
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
