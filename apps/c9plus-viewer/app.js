import { fetchCatalogue } from './catalogue-client.js'

(() => {
  const grid = document.querySelector('#posterGrid')
  const chips = [...document.querySelectorAll('.filter-chip')]
  const empty = document.querySelector('#emptyState')
  const count = document.querySelector('#resultCount')
  const catalogueStatus = document.querySelector('#catalogueStatus')
  const searchOverlay = document.querySelector('#searchOverlay')
  const searchInput = document.querySelector('#searchInput')
  const toast = document.querySelector('#toast')
  const config = window.C9PLUS_CONFIG || {}
  let cards = [...document.querySelectorAll('.poster-card')]
  let activeFilter = 'All'
  let catalogueEmpty = false
  let catalogueFailed = false
  let toastTimer

  function showToast(message) {
    toast.textContent = message
    toast.classList.add('show')
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2300)
  }

  function categoryFor(type) {
    return ({ film: 'Film', series: 'Series', documentary: 'Documentary', comedy: 'Comedy', live: 'Live', other: 'Other' })[type] || 'Other'
  }

  function formatRuntime(seconds) {
    if (!Number.isFinite(seconds) || seconds <= 0) return 'Runtime unavailable'
    const hours = Math.floor(seconds / 3600)
    const minutes = Math.round((seconds % 3600) / 60)
    return hours ? `${hours}h ${minutes}m` : `${minutes}m`
  }

  function safeImageUrl(value) {
    if (!value) return null
    try {
      const url = new URL(value)
      if (url.protocol === 'https:' || (url.protocol === 'http:' && ['localhost', '127.0.0.1'].includes(url.hostname))) return url.href
    } catch {}
    return null
  }

  function updateLiveHero(item) {
    const title = document.querySelector('#hero-title')
    const description = document.querySelector('.hero-description')
    const metadata = document.querySelector('.hero-meta')
    const eyebrow = document.querySelector('.hero-content .eyebrow')
    const artwork = document.querySelector('.hero-art')
    if (!item) {
      title.textContent = 'Your next story is on its way.'
      description.textContent = 'We are checking what is currently available for your region and device.'
      metadata.textContent = 'C9+ COLLECTION'
      eyebrow.textContent = 'C9+ · AVAILABLE CATALOGUE'
      artwork.style.backgroundImage = ''
      return
    }
    title.textContent = item.title || 'Discover your next story'
    description.textContent = item.synopsis || 'A story selected from the C9+ catalogue and available for your region.'
    metadata.textContent = `${categoryFor(item.contentType)} · ${formatRuntime(item.runtimeSeconds)}`
    eyebrow.textContent = `AVAILABLE IN ${String(config.territory || '').toUpperCase()}`
    const heroUrl = safeImageUrl(item.heroArtUrl || item.posterUrl)
    artwork.style.backgroundImage = heroUrl
      ? `linear-gradient(90deg, rgba(8,12,18,.94) 0%, rgba(8,12,18,.65) 48%, rgba(8,12,18,.12) 100%), url("${heroUrl}")`
      : ''
  }

  function createApiCard(item, index) {
    const category = categoryFor(item.contentType)
    const article = document.createElement('article')
    article.className = 'poster-card poster-card-api'
    article.dataset.category = category
    article.dataset.title = item.title || ''

    const art = document.createElement('button')
    art.className = 'poster-art poster-api'
    art.type = 'button'
    art.dataset.title = item.title || 'Untitled'
    art.dataset.id = item.id
    art.setAttribute('aria-label', `View ${item.title || 'title'}`)

    const imageUrl = safeImageUrl(item.posterUrl)
    if (imageUrl) {
      const image = document.createElement('img')
      image.className = 'poster-image'
      image.src = imageUrl
      image.alt = ''
      image.loading = 'lazy'
      image.decoding = 'async'
      image.referrerPolicy = 'no-referrer'
      art.append(image)
    }

    const indexLabel = document.createElement('span')
    indexLabel.className = 'poster-index'
    indexLabel.textContent = `${String(index + 1).padStart(2, '0')} / ${category.toUpperCase()}`
    const typeLabel = document.createElement('span')
    typeLabel.className = 'poster-type'
    typeLabel.textContent = 'C9+ COLLECTION'
    art.append(indexLabel, typeLabel)

    const info = document.createElement('div')
    info.className = 'poster-info'
    const copy = document.createElement('div')
    const title = document.createElement('h3')
    title.textContent = item.title || 'Untitled'
    const metadata = document.createElement('p')
    metadata.textContent = `${category} · ${formatRuntime(item.runtimeSeconds)}`
    copy.append(title, metadata)

    const add = document.createElement('button')
    add.className = 'add-button'
    add.type = 'button'
    add.textContent = '+'
    add.dataset.title = item.title || 'this title'
    add.setAttribute('aria-label', `Add ${item.title || 'title'} to My List`)
    info.append(copy, add)
    article.append(art, info)
    return article
  }

  function bindCardActions() {
    cards = [...grid.querySelectorAll('.poster-card')]
    grid.querySelectorAll('.add-button').forEach(button => button.addEventListener('click', () => {
      const added = button.classList.toggle('added')
      button.textContent = added ? '✓' : '+'
      showToast(added ? `${button.dataset.title} added to this demo list` : `${button.dataset.title} removed from this demo list`)
    }))
    grid.querySelectorAll('.poster-art').forEach(button => button.addEventListener('click', () => {
      showToast(`${button.dataset.title} · Title details will connect to the C9+ catalogue.`)
    }))
  }

  function filterCards(query = '') {
    let visible = 0
    cards.forEach(card => {
      const categoryMatch = activeFilter === 'All' || card.dataset.category === activeFilter
      const queryMatch = card.dataset.title.toLowerCase().includes(query.trim().toLowerCase())
      const show = categoryMatch && queryMatch
      card.hidden = !show
      if (show) visible += 1
    })
    count.textContent = String(visible).padStart(2, '0') + ' STORIES'
    empty.hidden = visible !== 0
    grid.hidden = visible === 0
    if (visible === 0 && !catalogueFailed && !catalogueEmpty) {
      empty.querySelector('h3').textContent = 'No stories found'
      empty.querySelector('p').textContent = 'Try another title or choose a different collection.'
    }
  }

  async function loadLiveCatalogue() {
    if (!config.apiBaseUrl) return
    catalogueStatus.hidden = false
    catalogueStatus.textContent = 'Loading titles available in your region…'
    grid.hidden = true
    empty.hidden = true
    try {
      const items = await fetchCatalogue(config)
      catalogueFailed = false
      catalogueEmpty = items.length === 0
      updateLiveHero(items[0])
      grid.replaceChildren(...items.map(createApiCard))
      bindCardActions()
      catalogueStatus.textContent = `Showing titles licensed for ${String(config.territory).toUpperCase()} · ${String(config.platform).toUpperCase()}`
      if (!items.length) {
        empty.querySelector('h3').textContent = 'Nothing to stream just yet'
        empty.querySelector('p').textContent = 'There are no titles currently available for this region and device.'
      }
      filterCards(searchInput.value)
    } catch {
      catalogueFailed = true
      catalogueEmpty = false
      updateLiveHero(null)
      grid.replaceChildren()
      cards = []
      grid.hidden = true
      empty.hidden = false
      empty.querySelector('h3').textContent = 'We can’t reach the catalogue'
      empty.querySelector('p').textContent = 'Please try again in a little while. Your region and account have not been changed.'
      count.textContent = '00 STORIES'
      catalogueStatus.textContent = 'Catalogue temporarily unavailable'
      showToast('C9+ catalogue is temporarily unavailable.')
    }
  }

  chips.forEach(chip => chip.addEventListener('click', () => {
    activeFilter = chip.dataset.filter
    chips.forEach(item => item.classList.toggle('selected', item === chip))
    filterCards(searchInput.value)
  }))

  document.querySelector('#searchToggle').addEventListener('click', () => {
    searchOverlay.hidden = false
    searchInput.focus()
  })
  document.querySelector('#searchClose').addEventListener('click', () => { searchOverlay.hidden = true })
  searchOverlay.addEventListener('click', event => {
    if (event.target === searchOverlay) searchOverlay.hidden = true
  })
  searchInput.addEventListener('input', () => filterCards(searchInput.value))
  document.addEventListener('keydown', event => {
    if (event.key === 'Escape') searchOverlay.hidden = true
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
      event.preventDefault()
      searchOverlay.hidden = false
      searchInput.focus()
    }
  })

  document.querySelector('#playFeatured').addEventListener('click', () => showToast('Playback will be enabled when the C9+ playback service is connected.'))
  document.querySelector('#moreInfo').addEventListener('click', () => showToast('Title details will load from the C9+ catalogue.'))
  document.querySelector('.resume-button').addEventListener('click', () => showToast('Your watch progress is ready to connect to your C9+ profile.'))
  document.querySelectorAll('.nav-link').forEach(link => link.addEventListener('click', () => {
    document.querySelectorAll('.nav-link').forEach(item => item.classList.toggle('active', item === link))
  }))
  document.querySelector('.profile-button').addEventListener('click', () => showToast('Sign in will use your shared C9 account.'))

  bindCardActions()
  loadLiveCatalogue()
})()
