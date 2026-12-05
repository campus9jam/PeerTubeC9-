(() => {
  const views = [...document.querySelectorAll('.page-view')]
  const nav = [...document.querySelectorAll('.side-link[data-view]')]
  const breadcrumb = document.querySelector('#breadcrumbCurrent')
  const toast = document.querySelector('#toast')
  const modal = document.querySelector('#reviewModal')
  const modalTitle = document.querySelector('#modalTitle')
  let toastTimer

  function notify(message) {
    toast.textContent = message
    toast.classList.add('show')
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => toast.classList.remove('show'), 2600)
  }

  function showView(name) {
    views.forEach(view => view.classList.toggle('active', view.id === 'view-' + name))
    nav.forEach(button => button.classList.toggle('active', button.dataset.view === name))
    const selected = nav.find(button => button.dataset.view === name)
    breadcrumb.textContent = selected ? selected.textContent.trim().replace(/\s+\d+$/, '') : name
    window.scrollTo({ top: 0, behavior: 'smooth' })
  }

  nav.forEach(button => button.addEventListener('click', () => showView(button.dataset.view)))
  document.querySelectorAll('[data-go]').forEach(button => button.addEventListener('click', () => showView(button.dataset.go)))

  function openReview(title) {
    modalTitle.textContent = title
    modal.hidden = false
    document.querySelector('#reviewFeedback').value = ''
    document.querySelector('#modalClose').focus()
  }
  document.querySelectorAll('[data-review]').forEach(button => button.addEventListener('click', () => openReview(button.dataset.review)))
  document.querySelector('#modalClose').addEventListener('click', () => { modal.hidden = true })
  modal.addEventListener('click', event => { if (event.target === modal) modal.hidden = true })
  document.addEventListener('keydown', event => { if (event.key === 'Escape') modal.hidden = true })

  document.querySelector('#requestChanges').addEventListener('click', () => {
    modal.hidden = true
    notify('Demo only: feedback is not saved or sent to the partner.')
  })
  document.querySelector('#approveDemo').addEventListener('click', () => {
    modal.hidden = true
    notify('Demo only: no approval or publication has been recorded.')
  })

  for (const id of ['newTitle','catalogueNew','uploadAsset','newAgreement','scheduleTitle','invitePartner']) {
    document.querySelector('#' + id)?.addEventListener('click', () => notify('This action will be enabled when the C9+ API and role permissions are connected.'))
  }
  document.querySelectorAll('.queue-tab').forEach(tab => tab.addEventListener('click', () => {
    document.querySelectorAll('.queue-tab').forEach(item => item.classList.toggle('active', item === tab))
    notify('Queue filters will be connected to live submissions.')
  }))
})()