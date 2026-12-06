import test from 'node:test'
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'

const html = await readFile(new URL('../index.html', import.meta.url), 'utf8')
const css = await readFile(new URL('../styles.css', import.meta.url), 'utf8')
const js = await readFile(new URL('../app.js', import.meta.url), 'utf8')

test('entry page includes the main viewer landmarks and accessible search', () => {
  for (const landmark of ['<header', '<main', '<nav', '<footer', 'id="posterGrid"', 'id="searchInput"', 'aria-live="polite"']) {
    assert.ok(html.includes(landmark), `missing expected landmark: ${landmark}`)
  }
})

test('all linked local assets exist and are referenced', () => {
  assert.match(html, /href="\.\/styles\.css"/)
  assert.match(html, /src="\.\/app\.js"/)
  assert.ok(html.includes('src="./config.js"'))
  assert.ok(html.includes('type="module" src="./app.js"'))
  assert.ok(js.includes("from './catalogue-client.js'"))
  assert.ok(css.length > 5000)
  assert.ok(js.length > 1000)
})

test('catalogue contains all supported content categories', () => {
  for (const category of ['Film', 'Series', 'Documentary', 'Comedy']) {
    assert.ok(html.includes(`data-category="${category}"`), `missing category: ${category}`)
    assert.ok(html.includes(`data-filter="${category}"`), `missing filter: ${category}`)
  }
  assert.equal((html.match(/class="poster-card"/g) || []).length, 6)
})

test('interactive controls have corresponding client handlers', () => {
  for (const control of ['searchToggle', 'searchClose', 'playFeatured', 'moreInfo']) {
    assert.ok(html.includes(`id="${control}"`), `missing control: ${control}`)
  }
  for (const behavior of ['filterCards', 'searchInput.addEventListener', '.add-button', 'Escape', 'resume-button']) {
    assert.ok(js.includes(behavior), `missing interaction: ${behavior}`)
  }
})

test('responsive and reduced-motion styles are present', () => {
  assert.match(css, /@media\s*\(max-width:\s*700px\)/)
  assert.match(css, /prefers-reduced-motion:\s*reduce/)
})