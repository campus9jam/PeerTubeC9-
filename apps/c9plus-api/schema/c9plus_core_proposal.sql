-- C9+ business data foundation. Apply only to the existing C9 Supabase project
-- after validating the target project and taking a backup.
-- PeerTube keeps its own PostgreSQL database; this migration never alters it.

create extension if not exists pgcrypto;

create schema if not exists c9plus_private;
revoke all on schema c9plus_private from public, anon;
grant usage on schema c9plus_private to authenticated;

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

alter table public.c9plus_providers
  add constraint c9plus_providers_id_workspace_unique unique (id, workspace_id);
alter table public.c9plus_memberships
  add constraint c9plus_memberships_partner_fk
  foreign key (partner_id, workspace_id) references public.c9plus_providers(id, workspace_id);
alter table public.c9plus_titles
  add column primary_provider_id uuid;
alter table public.c9plus_titles
  add constraint c9plus_titles_provider_workspace_fk
  foreign key (primary_provider_id, workspace_id) references public.c9plus_providers(id, workspace_id);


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
  check (ends_at is null or ends_at > starts_at),
  check ((verified_at is null and verified_by is null) or (verified_at is not null and verified_by is not null))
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

create or replace function c9plus_private.c9plus_audit_rights_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $c9plus$
declare
  target_workspace_id uuid;
begin
  select t.workspace_id into target_workspace_id
  from public.c9plus_titles t where t.id = new.title_id;
  insert into public.c9plus_audit_logs (
    workspace_id, actor_user_id, action, entity_type, entity_id, details
  ) values (
    target_workspace_id, auth.uid(),
    case when tg_op = 'INSERT' then 'rights.created' else 'rights.updated' end,
    'rights', new.id,
    jsonb_build_object(
      'verified', new.verified_at is not null,
      'territory_codes', new.territory_codes,
      'platforms', new.platforms,
      'starts_at', new.starts_at,
      'ends_at', new.ends_at
    )
  );
  return new;
end;
$c9plus$;

create trigger c9plus_rights_audit
after insert or update on public.c9plus_rights
for each row execute function c9plus_private.c9plus_audit_rights_change();

create or replace function c9plus_private.c9plus_audit_title_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $c9plus$
begin
  insert into public.c9plus_audit_logs (
    workspace_id, actor_user_id, action, entity_type, entity_id, details
  ) values (
    new.workspace_id, auth.uid(), 'title.status_changed',
    'title', new.id,
    jsonb_build_object('from', old.status, 'to', new.status)
  );
  return new;
end;
$c9plus$;

create trigger c9plus_title_status_audit
after update of status on public.c9plus_titles
for each row when (old.status is distinct from new.status)
execute function c9plus_private.c9plus_audit_title_status();

create or replace function c9plus_private.c9plus_has_workspace_role(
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

revoke all on function c9plus_private.c9plus_has_workspace_role(uuid, public.c9plus_member_role[]) from public, anon, authenticated, service_role;
grant execute on function c9plus_private.c9plus_has_workspace_role(uuid, public.c9plus_member_role[]) to authenticated;

create or replace function c9plus_private.c9plus_set_updated_at()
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
for each row execute function c9plus_private.c9plus_set_updated_at();
create trigger c9plus_profiles_updated_at before update on public.c9plus_profiles
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_titles_updated_at before update on public.c9plus_titles
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_providers_updated_at before update on public.c9plus_providers
for each row execute function public.c9plus_set_updated_at();
create trigger c9plus_assets_updated_at before update on public.c9plus_assets
for each row execute function public.c9plus_set_updated_at();

-- Prevent browser-side staff edits from jumping a title into an approved or
-- published state. Trusted API operations and the constrained editorial RPC
-- run under a database owner/service role and must still satisfy release gates.
create or replace function c9plus_private.c9plus_guard_title_status()
returns trigger
language plpgsql
set search_path = ''
as $c9plus$
begin
  if new.status is distinct from old.status then
    if coalesce(current_setting('c9plus.workflow_command', true), '') <> 'on' and coalesce((select auth.jwt() ->> 'role'), '') <> 'service_role' then
      raise exception 'title status changes must use trusted C9+ workflow operations' using errcode = '42501';
    end if;

    if new.status = 'published' then
      if old.status <> 'scheduled'
        or not exists (
          select 1 from public.c9plus_editorial_reviews r
          where r.title_id = old.id and r.decision = 'approved'
        )
        or not exists (
          select 1
          from public.c9plus_rights rights
          join public.c9plus_availability a on a.title_id = rights.title_id
          where rights.title_id = old.id
            and rights.verified_at is not null
            and rights.verified_by is not null
            and rights.starts_at <= now()
            and (rights.ends_at is null or rights.ends_at > now())
            and a.starts_at <= now()
            and (a.ends_at is null or a.ends_at > now())
            and (
              rights.territory_codes && a.territory_codes
              or '*' = any(rights.territory_codes)
              or '*' = any(a.territory_codes)
            )
            and (
              rights.platforms && a.platforms
              or '*' = any(rights.platforms)
              or '*' = any(a.platforms)
            )
        ) then
        raise exception 'publication requires scheduled state, approved editorial review, verified active rights and an active availability window' using errcode = '23514';
      end if;
    end if;

    if new.status = 'scheduled' and old.status <> 'approved' then
      raise exception 'only an approved title can be scheduled' using errcode = '23514';
    end if;

    if new.status = 'approved' and old.status <> 'editorial_review' then
      raise exception 'only a title in editorial review can be approved' using errcode = '23514';
    end if;
  end if;
  return new;
end;
$c9plus$;

create trigger c9plus_titles_guard_status
before update of status on public.c9plus_titles
for each row execute function c9plus_private.c9plus_guard_title_status();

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
for select to authenticated using (c9plus_private.c9plus_has_workspace_role(id));
create policy c9plus_memberships_member_read on public.c9plus_memberships
for select to authenticated using (user_id = (select auth.uid()) or c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin']::public.c9plus_member_role[]));

-- The public catalogue is served only through the C9+ API, which checks
-- territory, platform, verified rights and availability windows. Do not expose
-- published title rows directly through the browser Supabase client.
create policy c9plus_titles_staff_read on public.c9plus_titles
for select to authenticated using (
  c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
);
create policy c9plus_titles_staff_insert on public.c9plus_titles
for insert to authenticated with check (
  c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
  and created_by = (select auth.uid())
  and status = 'draft'
);
create policy c9plus_titles_staff_update on public.c9plus_titles
for update to authenticated
using (c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]))
with check (c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]));
create policy c9plus_titles_workflow_update on public.c9plus_titles
for update to authenticated
using (
  current_setting('c9plus.workflow_command', true) = 'on'
  and exists (
    select 1 from public.c9plus_memberships m
    where m.workspace_id = c9plus_titles.workspace_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner','admin','reviewer')
  )
)
with check (
  current_setting('c9plus.workflow_command', true) = 'on'
  and exists (
    select 1 from public.c9plus_memberships m
    where m.workspace_id = c9plus_titles.workspace_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner','admin','reviewer')
  )
);
create policy c9plus_partner_titles_read on public.c9plus_titles
for select to authenticated
using (exists (
  select 1 from public.c9plus_memberships m
  where m.workspace_id = c9plus_titles.workspace_id
    and m.user_id = (select auth.uid())
    and m.role = 'partner'
    and m.partner_id = primary_provider_id
    and primary_provider_id is not null
));

create policy c9plus_seasons_staff_read on public.c9plus_seasons
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_seasons_staff_write on public.c9plus_seasons
for all to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
))
with check (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
));
create policy c9plus_partner_seasons_read on public.c9plus_seasons
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t
  join public.c9plus_memberships m on m.workspace_id = t.workspace_id
  where t.id = title_id and t.primary_provider_id = m.partner_id
    and m.user_id = (select auth.uid()) and m.role = 'partner'
));

create policy c9plus_episodes_staff_read on public.c9plus_episodes
for select to authenticated
using (exists (
  select 1 from public.c9plus_seasons s join public.c9plus_titles t on t.id = s.title_id
  where s.id = season_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_episodes_staff_write on public.c9plus_episodes
for all to authenticated
using (exists (
  select 1 from public.c9plus_seasons s join public.c9plus_titles t on t.id = s.title_id
  where s.id = season_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
))
with check (exists (
  select 1 from public.c9plus_seasons s join public.c9plus_titles t on t.id = s.title_id
  where s.id = season_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
));
create policy c9plus_partner_episodes_read on public.c9plus_episodes
for select to authenticated
using (exists (
  select 1 from public.c9plus_seasons s
  join public.c9plus_titles t on t.id = s.title_id
  join public.c9plus_memberships m on m.workspace_id = t.workspace_id
  where s.id = season_id and t.primary_provider_id = m.partner_id
    and m.user_id = (select auth.uid()) and m.role = 'partner'
));

create policy c9plus_providers_staff_read on public.c9plus_providers
for select to authenticated
using (c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor','rights_manager']::public.c9plus_member_role[]));
create policy c9plus_providers_staff_write on public.c9plus_providers
for all to authenticated
using (c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]))
with check (c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','editor']::public.c9plus_member_role[]));
create policy c9plus_providers_partner_read on public.c9plus_providers
for select to authenticated
using (exists (
  select 1 from public.c9plus_memberships m
  where m.partner_id = c9plus_providers.id
    and m.workspace_id = c9plus_providers.workspace_id
    and m.user_id = (select auth.uid())
    and m.role = 'partner'
));

-- Internal staff can inspect/manage workspace assets. Partners are isolated to
-- assets and titles explicitly attributed to their own provider record.
create policy c9plus_assets_staff_read on public.c9plus_assets
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_assets_staff_write on public.c9plus_assets
for all to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
))
with check (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor']::public.c9plus_member_role[])
));
create policy c9plus_partner_assets_read on public.c9plus_assets
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t
  join public.c9plus_memberships m on m.workspace_id = t.workspace_id
  where t.id = title_id and m.user_id = (select auth.uid())
    and m.role = 'partner' and m.partner_id = provider_id
    and t.primary_provider_id = provider_id and provider_id is not null
));
create policy c9plus_partner_assets_submit on public.c9plus_assets
for insert to authenticated
with check (
  state = 'created'
  and peertube_video_id is null
  and source_object_key is null
  and technical_metadata = '{}'::jsonb
  and exists (
    select 1 from public.c9plus_titles t
    join public.c9plus_memberships m on m.workspace_id = t.workspace_id
    where t.id = title_id and m.user_id = (select auth.uid())
      and m.role = 'partner' and m.partner_id = provider_id
      and t.primary_provider_id = provider_id and provider_id is not null
  )
);

create policy c9plus_rights_staff_read on public.c9plus_rights
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_rights_managers_insert on public.c9plus_rights
for insert to authenticated
with check (
  exists (select 1 from public.c9plus_titles t where t.id = title_id and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[]))
  and (verified_at is null or (verified_at <= now() and verified_by = (select auth.uid())))
);
create policy c9plus_rights_managers_update on public.c9plus_rights
for update to authenticated
using (exists (select 1 from public.c9plus_titles t where t.id = title_id and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])))
with check (
  exists (select 1 from public.c9plus_titles t where t.id = title_id and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[]))
  and (verified_at is null or (verified_at <= now() and verified_by = (select auth.uid())))
);

create policy c9plus_availability_staff_read on public.c9plus_availability
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_availability_managers_write on public.c9plus_availability
for all to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])
))
with check (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','rights_manager']::public.c9plus_member_role[])
) and (published_by is null or published_by = (select auth.uid())));

create policy c9plus_reviews_internal_read on public.c9plus_editorial_reviews
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t where t.id = title_id
    and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
));
create policy c9plus_reviews_partner_read on public.c9plus_editorial_reviews
for select to authenticated
using (exists (
  select 1 from public.c9plus_titles t
  join public.c9plus_memberships m on m.workspace_id = t.workspace_id
  where t.id = title_id and t.primary_provider_id = m.partner_id
    and m.user_id = (select auth.uid()) and m.role = 'partner'
));
create policy c9plus_reviews_submit on public.c9plus_editorial_reviews
for insert to authenticated
with check (
  submitted_by = (select auth.uid())
  and assigned_to is null
  and decision = 'pending'
  and decided_by is null
  and decided_at is null
  and exists (
    select 1 from public.c9plus_titles t
    where t.id = title_id
      and c9plus_private.c9plus_has_workspace_role(t.workspace_id, array['owner','admin','editor','rights_manager','reviewer']::public.c9plus_member_role[])
  )
);
create policy c9plus_reviews_decision_update on public.c9plus_editorial_reviews
for update to authenticated
using (
  current_setting('c9plus.review_command', true) = 'on'
  and exists (
    select 1 from public.c9plus_titles t
    join public.c9plus_memberships m on m.workspace_id = t.workspace_id
    where t.id = title_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner','admin','reviewer')
      and (assigned_to is null or assigned_to = (select auth.uid()))
  )
)
with check (
  current_setting('c9plus.review_command', true) = 'on'
  and decision <> 'pending'
  and decided_by = (select auth.uid())
  and decided_at is not null
  and exists (
    select 1 from public.c9plus_titles t
    join public.c9plus_memberships m on m.workspace_id = t.workspace_id
    where t.id = title_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner','admin','reviewer')
      and (assigned_to is null or assigned_to = (select auth.uid()))
  )
);

-- Decisions are made through a constrained RPC below, not unrestricted row updates.
-- RLS intentionally has no UPDATE policy on editorial reviews.
create or replace function public.c9plus_decide_editorial_review(
  target_review_id uuid,
  new_decision public.c9plus_review_decision,
  decision_feedback text default null
)
returns public.c9plus_editorial_reviews
language plpgsql
security invoker
set search_path = ''
as $c9plus$
declare
  current_user_id uuid := auth.uid();
  review_row public.c9plus_editorial_reviews;
  title_workspace_id uuid;
  title_status public.c9plus_title_status;
begin
  if current_user_id is null then
    raise exception 'authentication required' using errcode = '28000';
  end if;
  if new_decision = 'pending' then
    raise exception 'cannot decide a review as pending' using errcode = '22023';
  end if;

  select r.* into review_row
  from public.c9plus_editorial_reviews r
  where r.id = target_review_id
  for update;
  if not found then
    raise exception 'review not found' using errcode = 'P0002';
  end if;
  if review_row.decision <> 'pending' then
    raise exception 'review is no longer pending' using errcode = '40001';
  end if;

  select t.workspace_id, t.status into title_workspace_id, title_status
  from public.c9plus_titles t
  where t.id = review_row.title_id;

  if title_status <> 'editorial_review' then
    raise exception 'title must be in editorial review before a decision is recorded' using errcode = '23514';
  end if;

  if not exists (
    select 1 from public.c9plus_memberships m
    where m.workspace_id = title_workspace_id
      and m.user_id = current_user_id
      and m.role in ('owner','admin','reviewer')
      and (review_row.assigned_to is null or review_row.assigned_to = current_user_id)
  ) then
    raise exception 'reviewer role required or review assigned to another user' using errcode = '42501';
  end if;

  if new_decision = 'approved' and not exists (
    select 1 from public.c9plus_rights rights
    where rights.title_id = review_row.title_id
      and rights.verified_at is not null
      and rights.verified_by is not null
      and rights.starts_at <= now()
      and (rights.ends_at is null or rights.ends_at > now())
  ) then
    raise exception 'verified active rights are required before editorial approval' using errcode = '23514';
  end if;

  perform set_config('c9plus.review_command', 'on', true);
  perform set_config('c9plus.workflow_command', 'on', true);

  update public.c9plus_editorial_reviews
  set decision = new_decision,
      feedback = decision_feedback,
      decided_by = current_user_id,
      decided_at = now()
  where id = target_review_id
  returning * into review_row;

  perform set_config('c9plus.workflow_command', 'on', true);

  if new_decision = 'approved' then
    update public.c9plus_titles
    set status = 'approved', updated_at = now()
    where id = review_row.title_id and status = 'editorial_review';
  elsif new_decision = 'changes_requested' then
    update public.c9plus_titles
    set status = 'changes_requested', updated_at = now()
    where id = review_row.title_id and status = 'editorial_review';
  elsif new_decision = 'rejected' then
    update public.c9plus_titles
    set status = 'rejected', updated_at = now()
    where id = review_row.title_id and status = 'editorial_review';
  end if;

  insert into public.c9plus_audit_logs (
    workspace_id, actor_user_id, action, entity_type, entity_id, details
  ) values (
    title_workspace_id, current_user_id, 'editorial_review.' || new_decision::text,
    'editorial_review', review_row.id,
    jsonb_build_object('title_id', review_row.title_id, 'feedback', decision_feedback)
  );

  return review_row;
end;
$c9plus$;

revoke all on function public.c9plus_decide_editorial_review(uuid, public.c9plus_review_decision, text) from public, anon, authenticated, service_role;
grant execute on function public.c9plus_decide_editorial_review(uuid, public.c9plus_review_decision, text) to authenticated;

create policy c9plus_watchlists_self on public.c9plus_watchlists
for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy c9plus_history_self on public.c9plus_watch_history
for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Playback sessions are intentionally inaccessible to browser roles. The trusted API
-- uses a server-only service credential and rechecks rights/entitlement on each grant.
create policy c9plus_audit_staff_read on public.c9plus_audit_logs
for select to authenticated using (
  workspace_id is not null and c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin']::public.c9plus_member_role[])
);
create policy c9plus_audit_review_insert on public.c9plus_audit_logs
for insert to authenticated
with check (
  current_setting('c9plus.review_command', true) = 'on'
  and actor_user_id = (select auth.uid())
  and action like 'editorial_review.%'
  and workspace_id is not null
  and c9plus_private.c9plus_has_workspace_role(workspace_id, array['owner','admin','reviewer']::public.c9plus_member_role[])
);

-- Explicit Data API grants: Supabase no longer guarantees that new public
-- tables are automatically exposed. RLS remains the row-level authorization layer.
grant usage on schema public to authenticated, service_role;
grant select on public.c9plus_workspaces, public.c9plus_memberships, public.c9plus_profiles,
  public.c9plus_titles, public.c9plus_seasons, public.c9plus_episodes,
  public.c9plus_providers, public.c9plus_assets, public.c9plus_rights,
  public.c9plus_availability, public.c9plus_editorial_reviews,
  public.c9plus_watchlists, public.c9plus_watch_history, public.c9plus_audit_logs
to authenticated;
grant insert, update on public.c9plus_profiles to authenticated;
grant insert, update on public.c9plus_titles to authenticated;
grant insert, update, delete on public.c9plus_seasons, public.c9plus_episodes,
  public.c9plus_providers, public.c9plus_assets, public.c9plus_availability,
  public.c9plus_watchlists, public.c9plus_watch_history to authenticated;
grant insert, update on public.c9plus_rights, public.c9plus_editorial_reviews to authenticated;
grant insert on public.c9plus_audit_logs to authenticated;
grant usage on sequence public.c9plus_audit_logs_id_seq to authenticated;
grant select on public.c9plus_workspaces, public.c9plus_titles,
  public.c9plus_rights, public.c9plus_availability to service_role;

-- Privileged trigger helpers remain in the non-exposed c9plus_private schema.
revoke all on function c9plus_private.c9plus_set_updated_at() from public, anon, authenticated, service_role;
revoke all on function c9plus_private.c9plus_guard_title_status() from public, anon, authenticated, service_role;
revoke all on function c9plus_private.c9plus_audit_rights_change() from public, anon, authenticated, service_role;
revoke all on function c9plus_private.c9plus_audit_title_status() from public, anon, authenticated, service_role;

-- No direct client policies are created for c9plus_playback_sessions.
