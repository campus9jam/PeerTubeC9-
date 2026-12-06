const SUPPORTED_PLATFORMS = new Set(['web', 'android', 'ios', 'tv'])

export function buildCatalogueUrl(config) {
  if (!config?.apiBaseUrl) throw new Error('C9+ API URL is not configured')
  const base = new URL(config.apiBaseUrl)
  if (base.protocol !== 'https:' && base.hostname !== 'localhost' && base.hostname !== '127.0.0.1') {
    throw new Error('C9+ API URL must use HTTPS')
  }

  const territory = String(config.territory || '').toUpperCase()
  const platform = String(config.platform || '').toLowerCase()
  if (!/^[A-Z]{2}$/.test(territory)) throw new Error('A two-letter territory code is required')
  if (!SUPPORTED_PLATFORMS.has(platform)) throw new Error('Unsupported C9+ platform')

  const url = new URL('/v1/catalogue', base)
  url.searchParams.set('territory', territory)
  url.searchParams.set('platform', platform)
  url.searchParams.set('limit', '50')
  return url
}

export async function fetchCatalogue(config, fetchImpl = globalThis.fetch) {
  const url = buildCatalogueUrl(config)
  const response = await fetchImpl(url, {
    method: 'GET',
    headers: { accept: 'application/json' },
    signal: AbortSignal.timeout(8000)
  })
  if (!response.ok) throw new Error(`C9+ catalogue request failed (${response.status})`)
  const payload = await response.json()
  if (!payload || !Array.isArray(payload.items)) throw new Error('Invalid C9+ catalogue response')
  return payload.items
}