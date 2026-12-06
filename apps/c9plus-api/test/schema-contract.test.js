import test from 'node:test'
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'

const sql = await readFile(new URL('../supabase/migrations/0001_c9plus_core.sql', import.meta.url), 'utf8')
const openapi = await readFile(new URL('../openapi.yaml', import.meta.url), 'utf8')
const readme = await readFile(new URL('../README.md', import.meta.url), 'utf8')

test('core C9+ catalogue and workflow tables are present', () => {
  for (const table of ['c9plus_titles','c9plus_seasons','c9plus_episodes','c9plus_providers','c9plus_assets','c9plus_rights','c9plus_availability','c9plus_editorial_reviews','c9plus_watchlists','c9plus_watch_history','c9plus_playback_sessions','c9plus_audit_logs']) {
    assert.ok(sql.includes(`create table public.${table}`), `missing table ${table}`)
  }
})

test('every business table enables row-level security', () => {
  const tables = [...sql.matchAll(/create table public\.(c9plus_[a-z_]+)/g)].map(match => match[1])
  for (const table of tables) assert.ok(sql.includes(`alter table public.${table} enable row level security`), `RLS missing for ${table}`)
})

test('playback session secrets are hashed and browser policies are absent', () => {
  assert.ok(sql.includes('token_hash text not null unique'))
  assert.ok(sql.includes('No direct client policies are created for c9plus_playback_sessions'))
  assert.ok(!/create policy[^;]+on public\.c9plus_playback_sessions/is.test(sql))
})

test('role boundaries and human editorial decisions are explicit', () => {
  assert.ok(sql.includes("'rights_manager'"))
  assert.ok(sql.includes("'reviewer'"))
  assert.ok(sql.includes('decided_by uuid references auth.users(id)'))
  assert.ok(sql.includes('verified_by uuid references auth.users(id)'))
  assert.ok(sql.includes('c9plus_guard_title_status'))
  assert.ok(sql.includes('trusted C9+ workflow operations'))
  assert.ok(sql.includes('c9plus_decide_editorial_review'))
  assert.ok(sql.includes('security invoker'))
  assert.ok(sql.includes('private.c9plus_has_workspace_role'))
  assert.ok(!sql.includes('auth.role()'))
  assert.ok(sql.includes('c9plus_reviews_decision_update'))
  assert.ok(sql.includes('c9plus_titles_workflow_update'))
  assert.ok(sql.includes('c9plus_audit_review_insert'))
  assert.ok(sql.includes('grant select on public.c9plus_workspaces, public.c9plus_titles'))
  assert.ok(sql.includes('title must be in editorial review before a decision is recorded'))
  assert.ok(sql.includes('c9plus_partner_titles_read'))
  assert.ok(sql.includes('c9plus_reviews_partner_read'))
  assert.ok(sql.includes('t.primary_provider_id = provider_id'))
  assert.ok(sql.includes('c9plus_memberships_partner_fk'))
  assert.ok(!sql.includes('c9plus_titles_published_read'))
  assert.ok(sql.includes('verified_at is null and verified_by is null'))
})

test('API contract includes playback and editorial controls', () => {
  for (const path of ['/v1/catalogue:', '/v1/titles/{titleId}:', '/ready:']) {
    assert.ok(openapi.includes(path), `missing API path ${path}`)
  }
  assert.ok(openapi.includes('verified rights'))
  assert.ok(openapi.includes('territory'))
  assert.ok(openapi.includes('platform'))
  assert.ok(!openapi.includes('playback/sessions'))
})

test('migration is gated from production until project verification', () => {
  assert.ok(readme.includes('Do not apply directly to production'))
  assert.ok(readme.includes('no project schema or data has been inspected or modified'))
  assert.ok(readme.includes('read-only catalogue service'))
})