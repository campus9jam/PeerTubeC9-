import test from 'node:test'
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'

const html = await readFile(new URL('../index.html', import.meta.url), 'utf8')
const css = await readFile(new URL('../styles.css', import.meta.url), 'utf8')
const js = await readFile(new URL('../app.js', import.meta.url), 'utf8')

test('studio exposes distinct operational workspaces', () => {
  for (const view of ['overview','catalogue','ingest','rights','editorial','schedule','partners','analytics','audit']) {
    assert.ok(html.includes(`data-view="${view}"`), `missing navigation: ${view}`)
    assert.ok(html.includes(`id="view-${view}"`), `missing workspace: ${view}`)
  }
})

test('review dialog is accessible and explicitly demo-only', () => {
  assert.match(html, /role="dialog"/)
  assert.match(html, /aria-modal="true"/)
  assert.match(html, /DEMO ONLY/)
  assert.match(html, /cannot publish content/)
  assert.ok(js.includes('no approval or publication has been recorded'))
})

test('review queue provides human review actions and feedback', () => {
  assert.ok(html.includes('id="requestChanges"'))
  assert.ok(html.includes('id="approveDemo"'))
  assert.ok(html.includes('id="reviewFeedback"'))
  assert.ok(js.includes('openReview'))
})

test('server-only integration boundaries are documented in the UI', () => {
  assert.ok(html.includes('without exposing engine credentials in the browser'))
  assert.ok(html.includes('verified rights and human approval'))
})

test('local assets and responsive accessibility styles exist', () => {
  assert.match(html, /href="\.\/styles\.css"/)
  assert.match(html, /src="\.\/app\.js"/)
  assert.match(css, /@media\s*\(max-width:\s*700px\)/)
  assert.match(css, /prefers-reduced-motion:\s*reduce/)
  assert.ok(css.length > 5000)
})