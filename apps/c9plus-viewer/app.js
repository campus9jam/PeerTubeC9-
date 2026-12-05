(() => {
  const cards = [...document.querySelectorAll('.poster-card')]
  const chips = [...document.querySelectorAll('.filter-chip')]
  const grid = document.querySelector('#posterGrid')
  const empty = document.querySelector('#emptyState')
  const count = document.querySelector('#resultCount')
  const searchOverlay = document.querySelector('#searchOverlay')
  const searchInput = document.querySelector('#searchInput')
  const toast = document.querySelector('#toast')
  let activeFilter = 'All'
  let toastTimer

  function showToast(message) {
    toast.textContent = message
    toast.classList.add('show')
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2300)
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

  document.querySelectorAll('.add-button').forEach(button => button.addEventListener('click', () => {
    const added = button.classList.toggle('added')
    button.textContent = added ? '✓' : '+'
    showToast(added ? 'Added to your list' : 'Removed from your list')
  }))

  document.querySelectorAll('.poster-art').forEach(button => button.addEventListener('click', () => {
    showToast(button.dataset.title + ' · Title details will connect to the C9+ catalogue API.')
  }))
  document.querySelector('#playFeatured').addEventListener('click', () => showToast('Playback will be enabled when the C9+ playback service is connected.'))
  document.querySelector('#moreInfo').addEventListener('click', () => showToast('Title details will load from the C9+ catalogue.'))
  document.querySelector('.resume-button').addEventListener('click', () => showToast('Your watch progress is ready to connect to your C9+ profile.'))
  document.querySelectorAll('.nav-link').forEach(link => link.addEventListener('click', () => {
    document.querySelectorAll('.nav-link').forEach(item => item.classList.toggle('active', item === link))
  }))
  document.querySelector('.profile-button').addEventListener('click', () => showToast('Sign in will use your shared C9 account.'))
})()