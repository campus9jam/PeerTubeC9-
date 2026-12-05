import test from 'node:test'
import assert from 'node:assert/strict'
import { isTitleAvailable, parseCatalogueRequest, toViewerTitle } from '../src/catalogue.js'

const now = Date.parse('2026-12-05T12:00:00.000Z')
const rights = [{ title_id: 'title-1', territory_codes: ['NG'], platforms: ['web'], starts_at: '2026-01-01T00:00:00Z', ends_at: null, verified_at: '2026-01-01T00:00:00Z', verified_by: 'rights-manager-1' }]
const availability = [{ title_id: 'title-1', territory_codes: ['NG'], platforms: ['web'], starts_at: '2026-01-01T00:00:00Z', ends_at: null }]

test('title is available only when verified rights and publication window both match', () => {
  assert.equal(isTitleAvailable('title-1', rights, availability, { territory: 'NG', platform: 'web', now }), true)
  assert.equal(isTitleAvailable('title-1', rights, availability, { territory: 'GB', platform: 'web', now }), false)
  assert.equal(isTitleAvailable('title-1', rights, availability, { territory: 'NG', platform: 'android', now }), false)
})

test('missing, expired or unverified rights deny catalogue visibility', () => {
  assert.equal(isTitleAvailable('title-1', [], availability, { territory: 'NG', platform: 'web', now }), false)
  assert.equal(isTitleAvailable('title-1', [{ ...rights[0], verified_at: null }], availability, { territory: 'NG', platform: 'web', now }), false)
  assert.equal(isTitleAvailable('title-1', [{ ...rights[0], verified_by: null }], availability, { territory: 'NG', platform: 'web', now }), false)
  assert.equal(isTitleAvailable('title-1', [{ ...rights[0], ends_at: '2026-12-01T00:00:00Z' }], availability, { territory: 'NG', platform: 'web', now }), false)
  assert.equal(isTitleAvailable('title-1', rights, [{ ...availability[0], ends_at: '2026-12-01T00:00:00Z' }], { territory: 'NG', platform: 'web', now }), false)
})

test('wildcard scopes work only with active, verified rights and availability', () => {
  const allTerritories = [{ ...rights[0], territory_codes: ['*'], platforms: ['*'] }]
  const allPlatforms = [{ ...availability[0], territory_codes: ['*'], platforms: ['*'] }]
  assert.equal(isTitleAvailable('title-1', allTerritories, allPlatforms, { territory: 'NG', platform: 'tv', now }), true)
})

test('catalogue request validates territory, platform and bounded page size', () => {
  assert.deepEqual(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=ng&platform=web&limit=10')), { territory: 'NG', platform: 'web', contentType: undefined, limit: 10 })
  assert.ok(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?platform=web')).error)
  assert.ok(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=NGA&platform=web')).error)
  assert.ok(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=NG&platform=browser')).error)
  assert.ok(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=NG&platform=web&limit=1000')).error)\n  assert.equal(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=NG&platform=web&type=film')).contentType, 'film')\n  assert.ok(parseCatalogueRequest(new URL('https://api.test/v1/catalogue?territory=NG&platform=web&type=invalid')).error)
})

test('viewer serialization never exposes internal engine or rights fields', () => {
  const result = toViewerTitle({ id:'id', slug:'slug', title:'Title', synopsis:'Synopsis', content_type:'film', release_year:2026, runtime_seconds:100, poster_url:null, hero_art_url:null, original_language:'en', peertube_video_id:'secret', token_hash:'secret' })
  assert.equal(result.contentType, 'film')
  assert.equal('peertube_video_id' in result, false)
  assert.equal('token_hash' in result, false)
})