import http from 'node:http'
import { isTitleAvailable, parseCatalogueRequest, toViewerTitle } from './catalogue.js'

const PORT = Number(process.env.PORT || 8080)
const SUPABASE_URL = process.env.SUPABASE_URL
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY
const allowedOrigins = new Set((process.env.C9PLUS_ALLOWED_ORIGINS || '').split(',').map(value => value.trim()).filter(Boolean))

let supabase

async function getSupabase() {
  if (supabase) return supabase
  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error('Supabase server credentials are not configured')
  }
  const { createClient } = await import('@supabase/supabase-js')
  supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }
  })
  return supabase
}

function send(response, status, payload, origin) {
  response.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'no-referrer',
    ...(origin && allowedOrigins.has(origin) ? {
      'access-control-allow-origin': origin,
      'vary': 'Origin',
      'access-control-allow-methods': 'GET, OPTIONS',
      'access-control-allow-headers': 'content-type, authorization'
    } : {})
  })
  response.end(JSON.stringify(payload))
}

async function loadAvailableTitles(client, { territory, platform, contentType, limit, titleId }) {
  const pageSize = titleId ? 1 : 100
  const maxScan = titleId ? 1 : 2000
  const visible = []
  let offset = 0

  while (visible.length < limit && offset < maxScan) {
    let titleQuery = client.from('c9plus_titles')
      .select('id,slug,title,synopsis,content_type,release_year,runtime_seconds,poster_url,hero_art_url,original_language')
      .eq('status', 'published')
      .order('published_at', { ascending: false })
      .range(offset, offset + pageSize - 1)

    if (titleId) titleQuery = titleQuery.eq('id', titleId)
    if (contentType) titleQuery = titleQuery.eq('content_type', contentType)
    const { data: titles, error: titleError } = await titleQuery
    if (titleError) throw titleError
    if (!titles?.length) break

    const ids = titles.map(title => title.id)
    const [rightsResult, availabilityResult] = await Promise.all([
      client.from('c9plus_rights')
        .select('title_id,territory_codes,platforms,starts_at,ends_at,verified_at,verified_by')
        .in('title_id', ids),
      client.from('c9plus_availability')
        .select('title_id,territory_codes,platforms,starts_at,ends_at')
        .in('title_id', ids)
    ])
    if (rightsResult.error) throw rightsResult.error
    if (availabilityResult.error) throw availabilityResult.error

    const now = Date.now()
    for (const title of titles) {
      if (isTitleAvailable(title.id, rightsResult.data || [], availabilityResult.data || [], { territory, platform, now })) {
        visible.push(toViewerTitle(title))
        if (visible.length >= limit) break
      }
    }

    if (titleId || titles.length < pageSize) break
    offset += titles.length
  }

  return visible.slice(0, limit)
}

const server = http.createServer(async (request, response) => {
  const origin = request.headers.origin
  const url = new URL(request.url || '/', 'http://localhost')

  if (request.method === 'OPTIONS') {
    if (origin && !allowedOrigins.has(origin)) return send(response, 403, { error: 'Origin not allowed' })
    response.writeHead(204, {
      ...(origin ? { 'access-control-allow-origin': origin, 'vary': 'Origin' } : {}),
      'access-control-allow-methods': 'GET, OPTIONS',
      'access-control-allow-headers': 'content-type, authorization',
      'access-control-max-age': '600'
    })
    return response.end()
  }

  if (origin && !allowedOrigins.has(origin)) {
    return send(response, 403, { error: 'Origin not allowed' })
  }

  if (request.method === 'GET' && url.pathname === '/health') {
    return send(response, 200, { status: 'ok', service: 'c9plus-api' }, origin)
  }

  if (request.method === 'GET' && url.pathname === '/ready') {
    try {
      const client = await getSupabase()
      const { error } = await client.from('c9plus_workspaces').select('id').limit(1)
      if (error) throw error
      return send(response, 200, { status: 'ready', service: 'c9plus-api' }, origin)
    } catch {
      return send(response, 503, { status: 'not_ready', service: 'c9plus-api' }, origin)
    }
  }

  if (request.method === 'GET' && (url.pathname === '/v1/catalogue' || /^\/v1\/titles\/[0-9a-f-]{36}$/i.test(url.pathname))) {
    const parsed = parseCatalogueRequest(url)
    if (parsed.error) return send(response, 400, { error: parsed.error }, origin)

    try {
      const client = await getSupabase()
      const titleId = url.pathname.startsWith('/v1/titles/') ? url.pathname.split('/').at(-1) : undefined
      const items = await loadAvailableTitles(client, { ...parsed, titleId, limit: titleId ? 1 : parsed.limit })
      if (titleId && !items.length) return send(response, 404, { error: 'Title not found or unavailable' }, origin)
      return send(response, 200, titleId ? { item: items[0] } : { items }, origin)
    } catch (error) {
      // Avoid returning provider details, SQL, keys or upstream response bodies.
      console.error('C9+ catalogue request failed:', error?.code || 'upstream_error')
      return send(response, 503, { error: 'Catalogue temporarily unavailable' }, origin)
    }
  }

  return send(response, 404, { error: 'Not found' }, origin)
})

server.requestTimeout = 10_000
server.headersTimeout = 12_000
server.listen(PORT, '0.0.0.0', () => {
  console.log(`C9+ API listening on port ${PORT}`)
})

function shutdown() {
  server.close(() => process.exit(0))
}
process.on('SIGTERM', shutdown)
process.on('SIGINT', shutdown)