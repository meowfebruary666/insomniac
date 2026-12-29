// What the page itself has to do: passing messages to the players, keys, wheel, flicks and the cat that runs after the mouse.
// Everything is decided in Rust; this only reports what happened.
const app = () => document.getElementById('app')
const players = () => document.getElementById('players')
const post = (message) => dioxus.send(message)

addEventListener('message', (e) => { if (e.data?.player && e.source === players()?.contentWindow) post({ heard: e.data }) })

// This can start before the first picture is drawn.
while (!document.getElementById('board')) await new Promise((r) => setTimeout(r, 10))
const board = document.getElementById('board')
const measure = () => post({ size: [board.clientWidth, board.clientHeight, innerWidth, innerHeight] })
new ResizeObserver(measure).observe(board)
measure()

const names = { ' ': 'space', ArrowLeft: 'left', ArrowRight: 'right', ArrowUp: 'up', ArrowDown: 'down', '+': 'plus' }
const combo = (e) => {
  const key = names[e.key] ?? (e.code?.startsWith('Digit') ? e.code.slice(5) : e.code?.startsWith('Key') && (e.altKey || e.ctrlKey) ? e.code.slice(3) : e.key)
  return [e.ctrlKey && 'ctrl', e.altKey && 'alt', e.shiftKey && 'shift', e.metaKey && 'meta', key.toLowerCase()].filter(Boolean).join('+')
}
const editing = /^(ctrl\+(shift\+)?(left|right|up|down|a|c|v|x|y|z)|left|right|up|down)$/
addEventListener('keydown', (e) => {
  if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) return
  const keys = combo(e), field = e.target.closest?.('input, textarea, select')
  if (field?.dataset.capture !== undefined) return
  if (keys === 'escape') { field?.blur(); return post({ keys, typing: !!field }) }
  if (field && (editing.test(keys) || !(e.ctrlKey || e.altKey || /^f\d+$/.test(keys)))) return
  const arranging = app().dataset.arranging === 'true'
  const own = arranging && /^(delete|backspace|(shift\+)?(left|right|up|down))$/.test(keys)
  if (own || app().dataset.keys.split(' ').includes(keys)) { e.preventDefault(); post({ keys }) }
  // A button that was clicked keeps the focus, and space would press it again.
}, true)
addEventListener('click', (e) => e.detail && e.target.closest?.('button')?.blur())

const scrolls = (el, dx, dy) => {
  for (; el && el !== board; el = el.parentElement) {
    const style = getComputedStyle(el)
    if (dy && /auto|scroll/.test(style.overflowY) && el.scrollHeight > el.clientHeight + 1) return true
    if (dx && /auto|scroll/.test(style.overflowX) && el.scrollWidth > el.clientWidth + 1) return true
  }
  return false
}
let resting
addEventListener('wheel', (e) => {
  if (e.ctrlKey) e.preventDefault()
  if (!e.target.closest?.('#board')) return
  const strip = e.target.closest('.strip')
  if (strip && !e.ctrlKey && !scrolls(e.target, 0, e.deltaY)) {
    // An ordinary wheel only goes up and down, a strip goes sideways.
    if (!e.deltaX) strip.scrollBy({ left: e.deltaY })
    return
  }
  if (!e.ctrlKey && scrolls(e.target, e.deltaX, e.deltaY)) return
  e.preventDefault()
  const box = board.getBoundingClientRect()
  post({ wheel: [e.deltaX, e.deltaY], at: [e.clientX - box.x, e.clientY - box.y], ctrl: e.ctrlKey, widget: Number(e.target.closest('.widget')?.dataset.id) || null })
  clearTimeout(resting)
  resting = setTimeout(() => post({ rested: true }), 180)
}, { passive: false })

// Clicks, holds and flicks, on a widget that listens for them or on the empty places.
let press = null
const wants = (el, touch) => (el.dataset.binds ?? '').split(' ').includes(touch)
const report = (el, touch) => post({ touch, widget: Number(el.dataset.id) || null })
addEventListener('pointerdown', (e) => {
  pop(e)
  const el = e.target.closest?.('.widget[data-binds]') ?? (e.target.closest?.('.empty') ? board : null)
  if (!el || app().dataset.arranging === 'true') return
  if (e.button === 1 && wants(el, 'middle')) { e.preventDefault(); return report(el, 'middle') }
  if (e.button !== 0) return
  press = { el, x: e.clientX, y: e.clientY, done: false }
  const mine = press
  setTimeout(() => {
    if (press === mine && !mine.done && !mine.moved && wants(el, 'hold')) { mine.done = true; report(el, 'hold') }
  }, 550)
}, true)
addEventListener('pointermove', (e) => { if (press && Math.hypot(e.clientX - press.x, e.clientY - press.y) > 8) press.moved = true }, true)
addEventListener('pointerup', (e) => {
  const was = press
  press = null
  if (!was || was.done) return
  const dx = e.clientX - was.x, dy = e.clientY - was.y
  if (Math.hypot(dx, dy) < 50) return
  const touch = Math.abs(dx) > Math.abs(dy) ? (dx < 0 ? 'swipeLeft' : 'swipeRight') : dy < 0 ? 'swipeUp' : 'swipeDown'
  if (wants(was.el, touch)) { was.done = true; report(was.el, touch) }
}, true)

// Dragging belongs to whatever was pressed until the button is let go, also over the players and on a slow computer.
let held = null
const where = (e) => { const box = board.getBoundingClientRect(); return [e.clientX - box.x, e.clientY - box.y] }
addEventListener('pointerdown', (e) => {
  if (e.button > 1 || !e.target.matches?.('.handles, .handle, .empty')) return
  try { e.target.setPointerCapture(e.pointerId) } catch { return }
  held = { id: e.pointerId, last: null }
}, true)
const follow = () => {
  if (!held?.last) return
  post(held.last)
  held.last = null
}
addEventListener('pointermove', (e) => {
  if (held?.id !== e.pointerId) return
  // Once per picture is enough.
  if (!held.last) requestAnimationFrame(follow)
  held.last = { drag: where(e), shift: e.shiftKey }
}, true)
const release = (e) => {
  if (held?.id !== e.pointerId) return
  follow()
  held = null
  post({ drop: where(e), alt: e.altKey })
}
addEventListener('pointerup', release, true)
addEventListener('pointercancel', release, true)

let single
addEventListener('click', (e) => {
  const el = e.target.closest?.('.widget[data-binds]') ?? (e.target.closest?.('.empty') ? board : null)
  if (!el) return
  clearTimeout(single)
  if (e.detail === 2 && wants(el, 'doubleTap')) return report(el, 'doubleTap')
  // Its own buttons keep working, and a double click is not also a click.
  if (e.detail === 1 && wants(el, 'tap') && !e.target.closest('button, input, .row')) {
    single = setTimeout(() => report(el, 'tap'), wants(el, 'doubleTap') ? 260 : 0)
  }
})

let corner = ''
const mouse = { x: innerWidth / 2, y: innerHeight / 2, moved: 0 }
addEventListener('mousemove', (e) => {
  Object.assign(mouse, { x: e.clientX, y: e.clientY, moved: performance.now() })
  const y = e.clientY < 4 ? 'top' : e.clientY > innerHeight - 5 ? 'bottom' : '', x = e.clientX < 4 ? 'Left' : e.clientX > innerWidth - 5 ? 'Right' : ''
  const at = x && y ? y + x : ''
  if (at !== corner && (corner = at) && wants(board, at)) post({ touch: at, widget: null })
})
addEventListener('focus', () => post({ focus: true }))
addEventListener('blur', () => setTimeout(() => document.hasFocus() || post({ focus: false })))

function pop(e) {
  const shape = document.getElementById('pop')
  if (!shape?.firstElementChild) return
  const el = shape.firstElementChild.cloneNode(true)
  Object.assign(el.style, { left: `${e.clientX}px`, top: `${e.clientY}px` })
  el.addEventListener('animationend', () => el.remove())
  app().append(el)
}

// The cat walks to the mouse, sits down next to it and falls asleep there.
let last = performance.now()
const cat = { x: 80, y: innerHeight - 80 }
requestAnimationFrame(function walk(now) {
  const pet = document.getElementById('pet'), pass = Math.min(0.1, (now - last) / 1000)
  last = now
  if (pet) {
    const size = pet.offsetWidth, dx = mouse.x - cat.x, dy = mouse.y + size * 0.4 - cat.y, far = Math.hypot(dx, dy)
    const runs = far > size * 0.9
    if (runs) {
      const step = Math.min(far, pass * 320 * Number(pet.dataset.speed))
      cat.x += (dx / far) * step
      cat.y += (dy / far) * step
      pet.dataset.left = dx < 0
    }
    pet.className = runs ? 'runs' : now - mouse.moved > 6000 ? 'sleeps' : 'sits'
    pet.style.transform = `translate(${cat.x - size / 2}px, ${cat.y - size / 2}px)`
  }
  requestAnimationFrame(walk)
})

function copy(text) {
  const area = Object.assign(document.createElement('textarea'), { value: text })
  document.body.append(area)
  area.select()
  document.execCommand('copy')
  area.remove()
}

for (;;) {
  const order = await dioxus.recv()
  if (order.players) players()?.contentWindow?.postMessage(order.players, '*')
  if (order.copy) copy(order.copy)
  if (order.focus) requestAnimationFrame(() => document.querySelector(order.focus)?.focus())
  if (order.show) document.getElementById(order.show)?.scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' })
  if (order.center) {
    const el = document.getElementById(order.center), list = el?.parentElement
    list?.scrollTo({ top: el.offsetTop - list.clientHeight / 2 + el.offsetHeight / 2, behavior: 'smooth' })
  }
}
