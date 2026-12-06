import test from 'node:test'
import assert from 'node:assert/strict'
import { buildCatalogueUrl, fetchCatalogue } from '../catalogue-client.js'

test('catalogue URL carries explicit territory, platform and bounded limit', () => {
  const url = buildCatalogueUrl({ apiBaseUrl: 'https://api.example.test', territory: 'ng', platform: 'web' })
  assert.equal(url.origin, 'https://api.example.test')
  assert.equal(url.pathname, '/v1/catalogue')
  assert.equal(url.searchParams.get('territory'), 'NG')
  assert.equal(url.searchParams.get('platform'), 'web')
  assert.equal(url.searchParams.get('limit'), '50')
})

test('catalogue URL rejects insecure remote origins and invalid scopes', () => {
  assert.throws(() => buildCatalogueUrl({ apiBaseUrl: 'http://api.example.test', territory: 'NG', platform: 'web' }), /HTTPS/)
  assert.throws(() => buildCatalogueUrl({ apiBaseUrl: 'https://api.example.test', territory: 'NGA', platform: 'web' }), /territory/)
  assert.throws(() => buildCatalogueUrl({ apiBaseUrl: 'https://api.example.test', territory: 'NG', platform: 'browser' }), /platform/)
})

test('catalogue client returns the viewer-safe item list', async () => {
  let requestedUrl
  const items = [{ id: 'title-1', title: 'Test title' }]
  const result = await fetchCatalogue(
    { apiBaseUrl: 'https://api.example.test', territory: 'NG', platform: 'web' },
    async url => {
      requestedUrl = url
      return { ok: true, json: async () => ({ items }) }
    }
  )
  assert.equal(requestedUrl.pathname, '/v1/catalogue')
  assert.deepEqual(result, items)
})

test('catalogue client rejects upstream errors and malformed payloads', async () => {
  const config = { apiBaseUrl: 'https://api.example.test', territory: 'NG', platform: 'web' }
  await assert.rejects(() => fetchCatalogue(config, async () => ({ ok: false, status: 503 })), /503/)
  await assert.rejects(() => fetchCatalogue(config, async () => ({ ok: true, json: async () => ({}) })), /Invalid/)
})