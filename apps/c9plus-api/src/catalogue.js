const ALLOWED_PLATFORMS = new Set(['web', 'android', 'ios', 'tv'])
const ALLOWED_TYPES = new Set(['film', 'series', 'documentary', 'comedy', 'live', 'other'])

function isWithinWindow(row, now) {
  const start = Date.parse(row.starts_at)
  const end = row.ends_at == null ? Number.POSITIVE_INFINITY : Date.parse(row.ends_at)
  return Number.isFinite(start) && start <= now && (row.ends_at == null || (Number.isFinite(end) && end > now))
}

function matchesScope(row, territory, platform) {
  return Array.isArray(row.territory_codes)
    && Array.isArray(row.platforms)
    && (row.territory_codes.includes('*') || row.territory_codes.includes(territory))
    && (row.platforms.includes('*') || row.platforms.includes(platform))
}

export function isTitleAvailable(titleId, rights, availability, { territory, platform, now = Date.now() }) {
  const verifiedRights = rights.some(row =>
    row.title_id === titleId
    && row.verified_at
    && row.verified_by
    && matchesScope(row, territory, platform)
    && isWithinWindow(row, now)
  )
  const publishedWindow = availability.some(row =>
    row.title_id === titleId
    && matchesScope(row, territory, platform)
    && isWithinWindow(row, now)
  )
  return verifiedRights && publishedWindow
}

export function parseCatalogueRequest(url) {
  const territory = (url.searchParams.get('territory') || '').toUpperCase()
  const platform = (url.searchParams.get('platform') || '').toLowerCase()
  const contentType = (url.searchParams.get('type') || '').toLowerCase()\n  const requestedLimit = Number(url.searchParams.get('limit') || 20)

  if (!/^[A-Z]{2}$/.test(territory)) {
    return { error: 'A two-letter territory code is required.' }
  }
  if (!ALLOWED_PLATFORMS.has(platform)) {
    return { error: 'A supported platform is required.' }
  }
  if (contentType && !ALLOWED_TYPES.has(contentType)) {\n    return { error: 'A supported content type is required.' }\n  }\n  if (!Number.isInteger(requestedLimit) || requestedLimit < 1 || requestedLimit > 50) {
    return { error: 'Limit must be an integer between 1 and 50.' }
  }

  return { territory, platform, contentType: contentType || undefined, limit: requestedLimit }
}

export function toViewerTitle(row) {
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    synopsis: row.synopsis,
    contentType: row.content_type,
    releaseYear: row.release_year,
    runtimeSeconds: row.runtime_seconds,
    posterUrl: row.poster_url,
    heroArtUrl: row.hero_art_url,
    originalLanguage: row.original_language
  }
}