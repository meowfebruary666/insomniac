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
// Someone is here. Said every few seconds at most, for the lock screen that comes by itself.
let said = 0
const here = () => { if (performance.now() - said > 3000) { said = performance.now(); post({ awake: true }) } }
for (const kind of ['pointerdown', 'pointermove', 'keydown', 'wheel']) addEventListener(kind, here, { capture: true, passive: true })

addEventListener('keydown', (e) => {
  if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) return
  const locked = app().dataset.locked
  if (locked) {
    // Nothing behind the lock hears a key. Escape always opens it, so nobody is ever locked out.
    if (e.target.closest?.('.lock') && e.key !== 'Escape') return
    e.preventDefault()
    e.stopImmediatePropagation()
    if (e.key === 'Escape' || locked === 'boot' || locked === 'touch') post({ unlock: true })
    return
  }
  const menu = document.querySelector('.own-menu')
  if (menu) {
    const all = [...menu.querySelectorAll('button')], at = all.indexOf(document.activeElement), step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key], number = Number(e.key)
    if (step) { e.preventDefault(); return all[(at + step + all.length) % all.length]?.focus() }
    if (number && all[number - 1]) { e.preventDefault(); return all[number - 1].click() }
  }
  if (app().dataset.chord) { e.preventDefault(); return post({ keys: combo(e) }) }
  const keys = combo(e), field = e.target.closest?.('input, textarea, select')
  if (field?.dataset.capture !== undefined) return
  const terminal = e.target.closest?.('.terminal')
  if (terminal && (terminal.dataset.shortcuts !== 'true' || keys === 'escape')) return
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
  if (e.target.closest?.('.terminal') && !e.ctrlKey) return
  if (e.target.closest?.('[data-wheel]')) return e.preventDefault()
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

// Opening the lock: anything, holding, or pushing it up.
let push = null
addEventListener('pointerdown', (e) => {
  const lock = e.target.closest?.('.lock')
  if (!lock) return
  const how = lock.dataset.opens, mine = push = { y: e.clientY }
  if (how === 'touch') post({ unlock: true })
  if (how === 'hold') setTimeout(() => { if (push === mine) post({ unlock: true }) }, 700)
}, true)
addEventListener('pointermove', (e) => {
  const lock = push && document.querySelector('.lock[data-opens=slide]')
  if (!lock) return
  const up = Math.max(0, push.y - e.clientY)
  lock.style.transform = `translateY(${-up}px)`
  if (up > innerHeight * 0.28) { push = null; post({ unlock: true }) }
}, true)
addEventListener('pointerup', () => { push = null; document.querySelector('.lock')?.style.removeProperty('transform') }, true)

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
// Where the mouse is, for backgrounds that move with it, and the pieces of a dock that grow when it comes near.
let near = false
addEventListener('mousemove', (e) => {
  if (near) return
  near = true
  requestAnimationFrame(() => {
    near = false
    if (document.getElementById('app')?.dataset.mouse) post({ mouse: [mouse.x / innerWidth, mouse.y / innerHeight] })
    for (const el of document.querySelectorAll('.scenery .whole[style*="--mouse-x"]')) {
      el.parentElement.style.setProperty('--mouse-x', (mouse.x / innerWidth - 0.5).toFixed(3))
      el.parentElement.style.setProperty('--mouse-y', (mouse.y / innerHeight - 0.5).toFixed(3))
    }
    for (const dock of document.querySelectorAll('.dock.grows')) {
      const box = dock.getBoundingClientRect(), tall = dock.classList.contains('tall'), most = Number(dock.style.getPropertyValue('--grow'))
      const inside = mouse.x > box.left - 4 && mouse.x < box.right + 4 && mouse.y > box.top - 4 && mouse.y < box.bottom + 4
      for (const piece of dock.querySelectorAll('.piece:not(.gap)')) {
        const own = piece.getBoundingClientRect(), far = tall ? mouse.y - (own.top + own.height / 2) : mouse.x - (own.left + own.width / 2), reach = Math.max(own.width, own.height, 40) * 2
        piece.firstElementChild?.style.setProperty('scale', inside ? (1 + (most - 1) * Math.max(0, 1 - (far / reach) ** 2)).toFixed(3) : '')
      }
    }
  })
}, { passive: true })
document.addEventListener('mouseleave', () => document.querySelectorAll('.dock.grows .piece > *').forEach((el) => el.style.removeProperty('scale')))

// Words too long for their place go past, if they are asked to. Short ones stay still.
setInterval(() => {
  for (const el of document.querySelectorAll('.marquee > i')) {
    const range = document.createRange()
    range.selectNodeContents(el)
    const long = range.getBoundingClientRect().width, goes = long > el.parentElement.clientWidth + 1
    if (goes) el.style.setProperty('--long', `${((long + 40) / Number(el.parentElement.dataset.speed || 40)).toFixed(2)}s`)
    if ((el.dataset.goes === 'true') !== goes) el.dataset.goes = goes
  }
}, 700)
addEventListener('focus', () => post({ focus: true }))
addEventListener('blur', () => setTimeout(() => document.hasFocus() || post({ focus: false })))
// A player takes the keyboard when its song starts. Unless the mouse is on it, whoever was typing gets it back.
let typedIn = null, over = null
addEventListener('focusin', (e) => { if (e.target.tagName !== 'IFRAME') typedIn = e.target })
addEventListener('pointerdown', () => setTimeout(() => { if (document.activeElement === document.body) typedIn = null }), true)
addEventListener('pointerover', (e) => over = e.target)
setInterval(() => {
  const thief = document.activeElement
  if (thief?.tagName !== 'IFRAME' || over === thief) return
  thief.blur()
  window.focus()
  if (typedIn?.isConnected) typedIn.focus({ preventScroll: true })
}, 150)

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

// Dioxus keeps every style an element ever had, so a setting that is taken away would stay until the next start.
const styles = new Map(), setAttribute = Element.prototype.setAttribute
Element.prototype.setAttribute = function (name, value) {
  setAttribute.call(this, name, value)
  if (name !== 'style') return
  if (!styles.size) queueMicrotask(() => { styles.forEach((style, el) => setAttribute.call(el, 'style', style)); styles.clear() })
  styles.set(this, value)
}

// Things that move at a certain moment: the mark comes off and goes on again, so the same animation can start over.
function mark(el, cue) {
  if (!el.style.getPropertyValue(`--on-${cue}`)) return
  const others = (el.dataset.cue ?? '').split(' ').filter((c) => c && c !== cue)
  el.dataset.cue = others.join(' ')
  void el.offsetWidth
  el.dataset.cue = [...others, cue].join(' ')
}
function cue(name) { requestAnimationFrame(() => document.querySelectorAll(`.moves[style*="--on-${name}"]`).forEach((el) => mark(el, name))) }
addEventListener('pointerdown', (e) => { for (let el = e.target; el?.closest; el = el.parentElement) if (el.classList?.contains('moves')) mark(el, 'tap') }, true)

// The lyrics glide to the line being sung. For a moment after someone scrolls them, they are left alone.
const glides = new Map()
let looked = 0
addEventListener('wheel', (e) => { if (e.target.closest?.('[data-lyrics]')) looked = performance.now() }, { passive: true })
function glide(order, tries = 0) {
  const el = document.getElementById(order.center), list = el?.closest('[data-lyrics]')
  // The order can be faster than the lines it is about.
  if (!list || !list.clientHeight) { if (tries < 40) setTimeout(() => glide(order, tries + 1), 50); return }
  const key = list.dataset.lyrics, turn = {}
  glides.set(key, turn)
  if (order.stop) return
  const from = list.scrollTop, start = performance.now(), length = Math.max(1, (order.seconds ?? 0.5) * 1000)
  const step = (now) => {
    if (glides.get(key) !== turn || !list.isConnected) return
    const part = Math.min(1, Math.max(0, (now - start) / length)), eased = order.even ? part : 1 - (1 - part) ** 3
    const to = el.offsetTop + el.offsetHeight / 2 - list.clientHeight * (order.at ?? 0.5)
    if (performance.now() - looked > 3000) list.scrollTop = from + (to - from) * eased
    if (part < 1) requestAnimationFrame(step)
  }
  requestAnimationFrame(step)
}

// The editor can be taken anywhere by its title.
addEventListener('pointerdown', (e) => {
  const head = e.target.closest?.('#editor header'), editor = head?.parentElement
  if (!head || e.button !== 0 || e.target.closest('button')) return
  const box = editor.getBoundingClientRect(), dx = e.clientX - box.x, dy = e.clientY - box.y, top = board.getBoundingClientRect().y
  let moved = false, x = box.x, y = box.y
  head.setPointerCapture(e.pointerId)
  const move = (e) => {
    if (!moved && Math.hypot(e.clientX - dx - box.x, e.clientY - dy - box.y) < 5) return
    moved = true
    x = Math.min(Math.max(0, e.clientX - dx), innerWidth - box.width)
    y = Math.min(Math.max(top, e.clientY - dy), innerHeight - box.height)
    Object.assign(editor.style, { left: `${x}px`, top: `${y}px`, right: 'auto' })
  }
  const done = () => {
    head.removeEventListener('pointermove', move)
    if (moved) post({ editor: [x / Math.max(1, innerWidth - box.width), (y - top) / Math.max(1, innerHeight - top - box.height)] })
  }
  head.addEventListener('pointermove', move)
  head.addEventListener('pointerup', done, { once: true })
  head.addEventListener('pointercancel', done, { once: true })
})

// Sound bars: what the computer plays, or, when that cannot be heard, a dance of their own.
let heard = { bars: [], when: -1e9 }
const danced = new WeakMap()
requestAnimationFrame(function draw(now) {
  requestAnimationFrame(draw)
  const all = document.querySelectorAll('canvas.sound')
  if (!all.length) return
  const plays = app().style.getPropertyValue('--beat').trim() === 'running', live = now - heard.when < 300
  for (const el of all) {
    const w = el.clientWidth, h = el.clientHeight, d = el.dataset, count = Number(d.count)
    if (!w || !h || el.closest('.page:not(.here)')) continue
    const scale = devicePixelRatio
    if (el.width !== Math.round(w * scale) || el.height !== Math.round(h * scale)) { el.width = Math.round(w * scale); el.height = Math.round(h * scale) }
    let was = danced.get(el)
    if (was?.length !== count) danced.set(el, was = new Array(count).fill(0))
    let still = true
    for (let n = 0; n < count; n++) {
      let to = 0
      if (plays && live) {
        const from = Math.floor(n * heard.bars.length / count), end = Math.max(from + 1, Math.floor((n + 1) * heard.bars.length / count))
        to = Math.max(...heard.bars.slice(from, end)) / 100
      } else if (plays) {
        const t = now / 1000, beat = Math.pow(Math.max(0, Math.sin(t * 6.2)), 6) * (1 - n / count)
        to = 0.16 + 0.3 * Math.abs(Math.sin(t * 2.1 + n * 1.7) * Math.sin(t * 3.7 + n * 0.6)) + 0.42 * beat + 0.12 * Math.abs(Math.sin(t * 9 + n * 2.9))
      }
      to = Math.min(1, to * Number(d.high))
      const next = to > was[n] ? was[n] + (to - was[n]) * 0.6 : Math.max(to, was[n] * (0.8 + Number(d.calm) * 0.19) - 0.002)
      if (Math.abs(next - was[n]) > 0.002) still = false
      was[n] = Math.max(0, next)
    }
    const colors = getComputedStyle(el), key = `${colors.color}${colors.caretColor}${el.width}${el.height}${d.look}${d.gap}${d.round}`
    if (still && el.drawn === key) continue
    el.drawn = key
    paint(el.getContext('2d'), was, w, h, scale, d, colors.color, colors.caretColor)
  }
})
function paint(c, all, w, h, scale, d, one, two) {
  c.setTransform(scale, 0, 0, scale, 0, 0)
  c.clearRect(0, 0, w, h)
  const fill = c.createLinearGradient(0, h, 0, 0)
  fill.addColorStop(0, one)
  fill.addColorStop(1, two)
  c.fillStyle = c.strokeStyle = fill
  const step = w / all.length, thick = Math.max(1, step * (1 - Number(d.gap))), round = thick / 2 * Number(d.round), look = d.look
  c.beginPath()
  if (look === 'wave') {
    const at = (n) => [n * w / (all.length - 1 || 1), h - 2 - all[n] * (h - 4)]
    c.moveTo(...at(0))
    for (let n = 1; n < all.length; n++) { const [x, y] = at(n), [px, py] = at(n - 1); c.bezierCurveTo((px + x) / 2, py, (px + x) / 2, y, x, y) }
    c.lineWidth = 2.5
    c.stroke()
    c.lineTo(w, h); c.lineTo(0, h); c.globalAlpha = 0.25; c.fill(); c.globalAlpha = 1
    return
  }
  if (look === 'ring') {
    const inside = Math.min(w, h) * 0.24, most = Math.min(w, h) * 0.25
    c.lineCap = Number(d.round) > 0.4 ? 'round' : 'butt'
    c.lineWidth = Math.max(1.5, inside * 2 * Math.PI / all.length * (1 - Number(d.gap)))
    all.forEach((v, n) => { const a = n / all.length * Math.PI * 2 - Math.PI / 2, far = inside + 1 + v * most; c.moveTo(w / 2 + Math.cos(a) * inside, h / 2 + Math.sin(a) * inside); c.lineTo(w / 2 + Math.cos(a) * far, h / 2 + Math.sin(a) * far) })
    c.stroke()
    return
  }
  all.forEach((v, n) => {
    const x = n * step + (step - thick) / 2, high = Math.max(2, v * h)
    if (look === 'bars') c.roundRect(x, h - high, thick, high, [Math.min(round, high), Math.min(round, high), 0, 0])
    else if (look === 'mirror') c.roundRect(x, (h - high) / 2, thick, high, Math.min(round, high / 2))
    else {
      const size = look === 'dots' ? Math.min(thick, h / 5) : Math.max(3, h / 14), space = size * 1.4
      for (let y = 0, k = 0; y < high && k < 60; y += space, k++) c.roundRect(look === 'dots' ? x + (thick - size) / 2 : x, h - y - size, look === 'dots' ? size : thick, size, look === 'dots' ? size / 2 : Math.min(round, size / 2, 2))
    }
  })
  c.fill()
}

// Hints of the app's own instead of the grey ones of the system.
let hinting
addEventListener('pointerover', (e) => {
  const wait = app().dataset.hints, hint = document.getElementById('hint')
  clearTimeout(hinting)
  hint?.removeAttribute('data-on')
  if (wait === undefined || !hint) return
  const el = e.target.closest?.('[title], [data-title]')
  if (!el) return
  if (el.title) { el.dataset.title = el.title; el.removeAttribute('title') }
  if (el.dataset.title) hinting = setTimeout(() => {
    if (!el.isConnected) return
    hint.textContent = el.dataset.title
    const box = el.getBoundingClientRect(), w = hint.offsetWidth, h = hint.offsetHeight, below = box.bottom + 8 + h < innerHeight
    hint.style.left = `${Math.min(Math.max(6, box.x + box.width / 2 - w / 2), innerWidth - w - 6)}px`
    hint.style.top = `${below ? box.bottom + 8 : Math.max(6, box.y - h - 8)}px`
    hint.dataset.on = ''
  }, Number(wait) * 1000)
})
addEventListener('pointerdown', () => { clearTimeout(hinting); document.getElementById('hint')?.removeAttribute('data-on') }, true)

// Sounds: made here from nothing, or the user's own files.
let speaker = null, sounds = [], soundsText = ''
const noise = (c, seconds) => {
  const made = c.createBuffer(1, Math.max(1, c.sampleRate * seconds), c.sampleRate), all = made.getChannelData(0)
  for (let n = 0; n < all.length; n++) all[n] = Math.random() * 2 - 1
  return Object.assign(c.createBufferSource(), { buffer: made })
}
function sound(it) {
  const pitch = it.pitch * (1 + (Math.random() - 0.5) * it.varies)
  if (it.tone === 'file') {
    if (!it.file) return
    const own = Object.assign(new Audio(it.file), { volume: Math.min(1, it.loud), playbackRate: Math.min(4, Math.max(0.25, pitch)), preservesPitch: false })
    return own.play().catch(() => {})
  }
  const c = speaker ??= new AudioContext(), now = c.currentTime + 0.005, out = c.createGain()
  c.resume()
  out.gain.value = it.loud
  out.connect(c.destination)
  const part = (from, start, seconds, loud, filter) => {
    const gain = c.createGain(), end = now + start + seconds * it.long
    gain.gain.setValueAtTime(0, now + start)
    gain.gain.linearRampToValueAtTime(loud, now + start + 0.004)
    gain.gain.exponentialRampToValueAtTime(0.0001, end)
    let last = from
    if (filter) { last = Object.assign(c.createBiquadFilter(), { type: filter[0] }); last.frequency.value = filter[1] * pitch; last.Q.value = filter[2] ?? 1; from.connect(last) }
    last.connect(gain).connect(out)
    from.start(now + start)
    from.stop(end + 0.02)
  }
  const note = (type, from, to, start, seconds, loud) => {
    const it2 = Object.assign(c.createOscillator(), { type })
    it2.frequency.setValueAtTime(from * pitch, now + start)
    if (to !== from) it2.frequency.exponentialRampToValueAtTime(to * pitch, now + start + seconds * it.long)
    part(it2, start, seconds, loud)
  }
  const hush = (start, seconds, loud, filter) => part(noise(c, seconds * it.long + 0.03), start, seconds, loud, filter)
  const made = {
    tick: () => hush(0, 0.025, 0.7, ['highpass', 3500]),
    blip: () => note('sine', 780, 1040, 0, 0.09, 0.5),
    drop: () => note('sine', 420, 1500, 0, 0.13, 0.6),
    bell: () => [[1, 0.5, 1.3], [2.76, 0.22, 0.9], [5.4, 0.1, 0.5]].forEach(([n, loud, seconds]) => note('sine', 660 * n, 660 * n, 0, seconds, loud)),
    wood: () => { note('triangle', 260, 190, 0, 0.07, 0.8); hush(0, 0.02, 0.3, ['bandpass', 1800]) },
    typewriter: () => { hush(0, 0.035, 0.9, ['bandpass', 2300, 0.8]); note('sine', 150, 90, 0, 0.06, 0.5) },
    hiss: () => hush(0, 0.35, 0.35, ['lowpass', 2400]),
    chord: () => [262, 330, 392, 523].forEach((n, at) => note('triangle', n, n, at * 0.035, 0.7, 0.22)),
    rise: () => note('sine', 330, 880, 0, 0.24, 0.45),
    fall: () => note('sine', 880, 300, 0, 0.26, 0.45),
    old: () => [440, 660, 550].forEach((n, at) => note('square', n, n, at * 0.07, 0.07, 0.16)),
  }
  made[it.tone]?.()
}
/// Everything that belongs to this moment. One that is asked for has a name.
function heardAt(when, name) {
  const text = app()?.dataset.sounds ?? ''
  if (text !== soundsText) { soundsText = text; sounds = text ? JSON.parse(text) : [] }
  for (const it of sounds) if (it.when === when && (name === undefined || it.name === name) || name && it.name === name) sound(it)
}
const pressable = 'button, select, .row, input[type=range], input[type=color], .handles'
addEventListener('pointerdown', (e) => { if (e.target.closest?.(pressable)) heardAt('click') }, true)
addEventListener('keydown', (e) => { if (!e.repeat && e.target.closest?.('input, textarea, .terminal')) heardAt('key') }, true)
let hovered = null
addEventListener('pointerover', (e) => {
  const el = e.target.closest?.('button, .row') ?? null
  if (el && el !== hovered) heardAt('hover')
  hovered = el
})

const site = document.getElementById('players')?.src.replace(/\/players\.html.*/, '')
const terminals = makeTerminals(post, () => performance.now() - heard.when < 300 ? heard.bars : null, () => document.head.append(Object.assign(document.createElement('script'), { src: `${site}/xterm.js` })))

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
  if (order.center) glide(order)
  if (order.cue) cue(order.cue)
  if (order.leave) document.querySelector(order.leave)?.blur()
  if (order.sound) heardAt(order.sound, order.sound === 'asked' ? order.name ?? '' : undefined)
  if (order.play) sound(order.play)
  if (order.term) {
    if (order.say) terminals.say(order.term, order.say)
    if (order.answer) terminals.answer(order.term, order.answer, order.value)
    if (order.press) terminals.press(order.term, order.press)
  }
  if (order.bars) heard = { bars: order.bars, when: performance.now() }
}
