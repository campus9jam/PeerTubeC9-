import http from 'node:http'
import { isTitleAvailable, parseCatalogueRequest, toViewerTitle } from './catalogue.js'

const PORT = Number(process.env.PORT || 8080)
const SUPABASE_URL = process.env.SUPABASE_URL
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY
const allowedOrigins = new Set((process.env.C9PLUS_ALLOWED_ORIGINS || '').split(',').map(value => value.trim()).filter(Boolean))

let database

async function getDatabase() {
  if (database) return database
  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error('Supabase server credentials are not configured')
  }

  const projectUrl = new URL(SUPABASE_URL)
  if (projectUrl.protocol !== 'https:' && projectUrl.hostname !== 'localhost' && projectUrl.hostname !== '127.0.0.1') {
    throw new Error('Supabase URL must use HTTPS')
  }
  const restBase = new URL('/rest/v1/', projectUrl)

  database = {
    async selectRows(table, filters) {
      const url = new URL(encodeURIComponent(table), restBase)
      for (const [key, value] of Object.entries(filters)) {
        url.searchParams.set(key, String(value))
      }

      const response = await fetch(url, {
        method: 'GET',
        headers: {
          apikey: SUPABASE_SERVICE_ROLE_KEY,
          authorization: `Bearer ${SUPABASE_SERVICE_ROLE_KEY}`,
          accept: 'application/json'
        },
        signal: AbortSignal.timeout(8000)
      })
      if (!response.ok) {
        const error = new Error('Supabase Data API request failed')
        error.code = `supabase_http_${response.status}`
        throw error
      }
      return response.json()
    }
  }
  return database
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
    const titleFilters = {
      select: 'id,slug,title,synopsis,content_type,release_year,runtime_seconds,poster_url,hero_art_url,original_language',
      status: 'eq.published',
      order: 'published_at.desc',
      limit: pageSize,
      offset
    }
    if (titleId) titleFilters.id = `eq.${titleId}`
    if (contentType) titleFilters.content_type = `eq.${contentType}`
    const titles = await client.selectRows('c9plus_titles', titleFilters)
    if (!titles?.length) break

    const ids = titles.map(title => title.id)
    const inFilter = `in.(${ids.join(',')})`
    const [rights, availability] = await Promise.all([
      client.selectRows('c9plus_rights', {
        select: 'title_id,territory_codes,platforms,starts_at,ends_at,verified_at,verified_by',
        title_id: inFilter
      }),
      client.selectRows('c9plus_availability', {
        select: 'title_id,territory_codes,platforms,starts_at,ends_at',
        title_id: inFilter
      })
    ])

    const now = Date.now()
    for (const title of titles) {
      if (isTitleAvailable(title.id, rights || [], availability || [], { territory, platform, now })) {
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
      const client = await getDatabase()
      await client.selectRows('c9plus_workspaces', { select: 'id', limit: 1 })
      return send(response, 200, { status: 'ready', service: 'c9plus-api' }, origin)
    } catch {
      return send(response, 503, { status: 'not_ready', service: 'c9plus-api' }, origin)
    }
  }

  if (request.method === 'GET' && (url.pathname === '/v1/catalogue' || /^\/v1\/titles\/[0-9a-f-]{36}$/i.test(url.pathname))) {
    const parsed = parseCatalogueRequest(url)
    if (parsed.error) return send(response, 400, { error: parsed.error }, origin)

    try {
      const client = await getDatabase()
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