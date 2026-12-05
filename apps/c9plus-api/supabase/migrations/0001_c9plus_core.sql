-- C9+ business data foundation. Apply only to the existing C9 Supabase project
-- after validating the target project and taking a backup.
-- PeerTube keeps its own PostgreSQL database; this migration never alters it.

create extension if not exists pgcrypto;

create type public.c9plus_member_role as enum (
  'owner', 'admin', 'editor', 'rights_manager', 'reviewer', 'partner'
);
create type public.c9plus_title_status as enum (
  'draft', 'ingesting', 'processing', 'metadata_review', 'rights_review',
  'editorial_review', 'approved', 'scheduled', 'published',
  'changes_requested', 'rejected', 'suspended', 'unpublished'
);
create type public.c9plus_asset_kind as enum (
  'feature', 'episode', 'trailer', 'teaser', 'bonus', 'alternate_cut', 'dub'
);
create type public.c9plus_asset_state as enum (
  'created', 'uploading', 'uploaded', 'processing', 'ready', 'failed', 'archived'
);
create type public.c9plus_review_decision as enum (
  'pending', 'approved', 'changes_requested', 'rejected'
);

create table public.c9plus_workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.c9plus_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  avatar_url text,
  preferred_locale text not null default 'en',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.c9plus_memberships (
  workspace_id uuid not null references public.c9plus_workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.c9plus_member_role not null,
  partner_id uuid,
  created_at timestamptz not null default now(),
  primary key (workspace_id, user_id)
);
create index c9plus_memberships_user_idx on public.c9plus_memberships(user_id);

create table public.c9plus_titles (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.c9plus_workspaces(id),
  slug text not null,
  title text not null,
  synopsis text,
  content_type text not null check (content_type in ('film','series','documentary','comedy','live','other')),
  release_year integer check (release_year between 1888 and 2200),
  runtime_seconds integer check (runtime_seconds is null or runtime_seconds > 0),
  poster_url text,
  hero_art_url text,
  original_language text,
  status public.c9plus_title_status not null default 'draft',
  created_by uuid references auth.users(id),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (workspace_id, slug)
);
create index c9plus_titles_public_idx on public.c9plus_titles(status, published_at desc);
create index c9plus_titles_workspace_idx on public.c9plus_titles(workspace_id, updated_at desc);

create table public.c9plus_seasons (
  id uuid primary key default gen_random_uuid(),
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  season_number integer not null check (season_number > 0),
  name text,
  synopsis text,
  created_at timestamptz not null default now(),
  unique (title_id, season_number)
);

create table public.c9plus_episodes (
  id uuid primary key default gen_random_uuid(),
  season_id uuid not null references public.c9plus_seasons(id) on delete cascade,
  episode_number integer not null check (episode_number > 0),
  title text not null,
  synopsis text,
  runtime_seconds integer check (runtime_seconds is null or runtime_seconds > 0),
  created_at timestamptz not null default now(),
  unique (season_id, episode_number)
);

create table public.c9plus_providers (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.c9plus_workspaces(id),
  name text not null,
  contact_email text,
  status text not null default 'pending' check (status in ('pending','approved','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.c9plus_assets (
  id uuid primary key default gen_random_uuid(),
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  episode_id uuid references public.c9plus_episodes(id) on delete cascade,
  provider_id uuid references public.c9plus_providers(id),
  kind public.c9plus_asset_kind not null,
  state public.c9plus_asset_state not null default 'created',
  peertube_video_id text,
  source_object_key text,
  duration_seconds integer check (duration_seconds is null or duration_seconds > 0),
  language_code text,
  technical_metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (peertube_video_id is null or length(peertube_video_id) between 1 and 200),
  unique (peertube_video_id)
);
create index c9plus_assets_title_idx on public.c9plus_assets(title_id, created_at desc);

create table public.c9plus_rights (
  id uuid primary key default gen_random_uuid(),
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  provider_id uuid references public.c9plus_providers(id),
  territory_codes text[] not null,
  platforms text[] not null,
  starts_at timestamptz not null,
  ends_at timestamptz,
  license_reference text,
  evidence_object_key text,
  verified_by uuid references auth.users(id),
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  check (cardinality(territory_codes) > 0),
  check (cardinality(platforms) > 0),
  check (ends_at is null or ends_at > starts_at)
);
create index c9plus_rights_title_window_idx on public.c9plus_rights(title_id, starts_at, ends_at);

create table public.c9plus_availability (
  id uuid primary key default gen_random_uuid(),
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  territory_codes text[] not null,
  platforms text[] not null,
  starts_at timestamptz not null,
  ends_at timestamptz,
  published_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  check (cardinality(territory_codes) > 0),
  check (cardinality(platforms) > 0),
  check (ends_at is null or ends_at > starts_at)
);

create table public.c9plus_editorial_reviews (
  id uuid primary key default gen_random_uuid(),
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  asset_id uuid references public.c9plus_assets(id) on delete set null,
  submitted_by uuid references auth.users(id),
  assigned_to uuid references auth.users(id),
  decision public.c9plus_review_decision not null default 'pending',
  feedback text,
  decided_by uuid references auth.users(id),
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  check (
    (decision = 'pending' and decided_at is null and decided_by is null)
    or (decision <> 'pending' and decided_at is not null and decided_by is not null)
  )
);
create index c9plus_editorial_queue_idx on public.c9plus_editorial_reviews(decision, created_at);

create table public.c9plus_watchlists (
  user_id uuid not null references auth.users(id) on delete cascade,
  title_id uuid not null references public.c9plus_titles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, title_id)
);

create table public.c9plus_watch_history (
  user_id uuid not null references auth.users(id) on delete cascade,
  asset_id uuid not null references public.c9plus_assets(id) on delete cascade,
  position_seconds integer not null default 0 check (position_seconds >= 0),
  completed_at timestamptz,
  last_watched_at timestamptz not null default now(),
  primary key (user_id, asset_id)
);

-- Store only a hash of a short-lived playback session secret. Never store bearer tokens.
create table public.c9plus_playback_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title_id uuid not null references public.c9plus_titles(id),
  asset_id uuid not null references public.c9plus_assets(id),
  token_hash text not null unique,
  territory_code text not null,
  platform text not null,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at > created_at)
);
create index c9plus_playback_user_expiry_idx on public.c9plus_playback_sessions(user_id, expires_at);

create table public.c9plus_audit_logs (
  id bigint generated always as identity primary key,
  workspace_id uuid references public.c9plus_workspaces(id),
  actor_user_id uuid references auth.users(id),
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index c9plus_audit_workspace_time_idx on public.c9plus_audit_logs(workspace_id, created_at desc);

create or replace function public.c9plus_has_workspace_role(
  target_workspace_id uuid,
  allowed_roles public.c9plus_member_role[] default null
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.c9plus_memberships m
    where m.workspace_id = target_workspace_id
      and m.user_id = (select auth.uid())
      and (allowed_roles is null or m.role = any(allowed_roles))
  );
$$;

revoke all on function public.c9plus_has_workspace_role(uuid, public.c9plus_member_role[]) from public;
grant execute on function public.c9plus_has_workspace_role(uuid, public.c9plus_member_role[]) to authenticated;

create or replace function public.c9plus_set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger c9plus_workspaces_updated_at before update on public.c9plus_workspaces
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_profiles_updated_at before update on public.c9plus_profiles
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_titles_updated_at before update on public.c9plus_titles
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_providers_updated_at before update on public.c9plus_providers
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_assets_updated_at before update on public.c9plus_assets
for each row execute function public.c9plus_set_updated_at();

alter table public.c9plus_workspaces enable row level security;
alter table public.c9plus_profiles enable row level security;
alter table public.c9plus_memberships enable row level security;
alter table public.c9plus_titles enable row level security;
alter table public.c9plus_seasons enable row level security;
alter table public.c9plus_episodes enable row level security;
alter table public.c9plus_providers enable row level security;
alter table public.c9plus_assets enable row level security;
alter table public.c9plus_rights enable row level security;
alter table public.c9plus_availability enable row level security;
alter table public.c9plus_editorial_reviews enable row level security;
alter table public.c9plus_watchlists enable row level security;
alter table public.c9plus_watch_history enable row level security;
alter table public.c9plus_playback_sessions enable row level security;
alter table public.c9plus_audit_logs enable row level security;

create policy c9plus_profiles_select_self on public.c9plus_profiles
for select to authenticated using (user_id = (select auth.uid()));
create policy c9plus_profiles_insert_self on public.c9plus_profiles
for insert to authenticated with check (user_id = (select auth.uid()));
create policy c9plus_profiles_update_self on public.c9plus_profiles
for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy c9plus_workspaces_member_read on public.c9plus_workspaces
for select to authenticated using (public.c9plus_has_workspace_role(id));
create policy c9plus_memberships_member_read on public.c9plus_memberships
for select to authenticated using (user_id = (select auth.uid()) or public.c9plus_has_workspace_role(workspace_id, array['owner','admin']::public.c9plus_member_role[]));

create policy c9plus_titles_published_read on public.c9plus_titles
for select to anon, authenticated using (status = 'published');
create policy c9plus_titles_staff_read on public.c9plus_titles
for select to authenticated using (public.c9plus_has_workspace_role(workspace_id));
create policy c9plus_titles_staff_insert on public.c9plus_titles
for insert to authenticated with check (public.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]) and created_by = (select auth.uid()));
create policy c9plus_titles_staff_update on public.c9plus_titles
for update to authenticated
using (public.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]))
with check (public.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]));

create policy c9plus_seasons_staff_all on public.c9plus_seasons
for all to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)))
with check (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])));
create policy c9plus_episodes_staff_all on public.c9plus_episodes
for all to authenticated
using (exists (select 1 from public.c9plus_seasons s join public.c9plus_titles t on t.id = s.title_id where s.id = season_id and public.c9plus_has_workspace_role(t.workspace_id)))
with check (exists (select 1 from public.c9plus_seasons s join public.c9plus_titles t on t.id = s.title_id where s.id = season_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])));

create policy c9plus_providers_staff_all on public.c9plus_providers
for all to authenticated
using (public.c9plus_has_workspace_role(workspace_id))
with check (public.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]));
create policy c9plus_assets_staff_all on public.c9plus_assets
for all to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)))
with check (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','partner']::public.c9plus_member_role[])));

create policy c9plus_rights_staff_read on public.c9plus_rights
for select to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)));
create policy c9plus_rights_managers_write on public.c9plus_rights
for all to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])))
with check (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])));

create policy c9plus_availability_staff_all on public.c9plus_availability
for all to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)))
with check (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])));

create policy c9plus_reviews_staff_read on public.c9plus_editorial_reviews
for select to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)));
create policy c9plus_reviews_submit on public.c9plus_editorial_reviews
for insert to authenticated
with check (submitted_by = (select auth.uid()) and exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id)));
create policy c9plus_reviews_assigned_update on public.c9plus_editorial_reviews
for update to authenticated
using (assigned_to = (select auth.uid()) or exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','reviewer']::public.c9plus_member_role[])))
with check (assigned_to = (select auth.uid()) or exists (select 1 from public.c9plus_titles t where t.id = title_id and public.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','reviewer']::public.c9plus_member_role[])));

create policy c9plus_watchlists_self on public.c9plus_watchlists
for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy c9plus_history_self on public.c9plus_watch_history
for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Playback sessions are intentionally inaccessible to browser roles. The trusted API
-- uses a server-only service credential and rechecks rights/entitlement on each grant.
create policy c9plus_audit_staff_read on public.c9plus_audit_logs
for select to authenticated using (
  workspace_id is not null and public.c9plus_has_workspace_role(workspace_id, array['owner','admin']::public.c9plus_member_role[])
);

-- No direct client policies are created for c9plus_playback_sessions.
