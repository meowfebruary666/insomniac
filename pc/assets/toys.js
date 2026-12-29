// Everything that is drawn by hand on a canvas: the toys people run in a terminal, what falls through the window, and the trail of the mouse.
const rand = (a = 1, b) => (b === undefined ? Math.random() * a : a + Math.random() * (b - a))
const pick = (all) => all[Math.floor(Math.random() * all.length)]
const mono = "'JetBrains Mono', 'Cascadia Code', Consolas, monospace"
const toys = {
  letters(c, s, t) {
    const n = Math.ceil(t.w / t.size), all = [...(t.text || '01')]
    s.drops ??= []
    while (s.drops.length < n) s.drops.push({ y: rand(-t.h * 1.5, 0), v: rand(5, 14), long: Math.floor(rand(6, 22)), seed: Math.floor(rand(999)) })
    c.clearRect(0, 0, t.w, t.h)
    c.font = `${t.size}px ${mono}`
    c.textAlign = 'center'
    for (let x = 0; x < n; x++) {
      const d = s.drops[x]
      d.y += d.v * t.size * t.pass
      const head = Math.floor(d.y / t.size)
      for (let k = 0; k < d.long; k++) {
        const row = head - k
        if (row < 0 || row * t.size > t.h + t.size) continue
        c.globalAlpha = k ? (1 - k / d.long) * 0.9 : 1
        c.fillStyle = k ? t.one : t.two
        c.fillText(all[(row * 7 + d.seed + (Math.floor(t.time * 3 + x) % 5 === 0 ? row : 0)) % all.length], (x + 0.5) * t.size, row * t.size)
      }
      if ((head - d.long) * t.size > t.h) Object.assign(d, { y: rand(-t.h * 0.6, 0), v: rand(5, 14), long: Math.floor(rand(6, 22)) })
    }
    c.globalAlpha = 1
  },
  pipes(c, s, t) {
    const g = t.size, cols = Math.max(2, Math.floor(t.w / g)), rows = Math.max(2, Math.floor(t.h / g))
    if (!s.heads || s.laid > cols * rows * 1.1) {
      c.clearRect(0, 0, t.w, t.h)
      s.laid = 0
      s.due = 0
      s.heads = [0, 1, 2].map((n) => ({ x: Math.floor(rand(cols)), y: Math.floor(rand(rows)), way: Math.floor(rand(4)), color: n }))
    }
    s.due += t.pass * 22
    for (; s.due > 1; s.due--) for (const p of s.heads) {
      const [ax, ay] = [(p.x + 0.5) * g, (p.y + 0.5) * g]
      if (rand() < 0.28) p.way = (p.way + pick([1, 3])) % 4
      p.x += [1, 0, -1, 0][p.way]; p.y += [0, 1, 0, -1][p.way]
      s.laid++
      if (p.x < 0 || p.y < 0 || p.x >= cols || p.y >= rows) { Object.assign(p, { x: (p.x + cols) % cols, y: (p.y + rows) % rows, color: Math.floor(rand(3)) }); continue }
      c.globalAlpha = 1
      c.strokeStyle = p.color === 0 ? t.one : p.color === 1 ? t.two : `color-mix(in srgb, ${t.one}, ${t.two})`
      c.lineWidth = Math.max(1.5, g * 0.34); c.lineCap = 'round'
      c.beginPath(); c.moveTo(ax, ay); c.lineTo((p.x + 0.5) * g, (p.y + 0.5) * g); c.stroke()
    }
  },
  bonsai(c, s, t) {
    if (!s.tips || s.rest > 9) {
      c.clearRect(0, 0, t.w, t.h)
      s.rest = 0; s.due = 0
      const u = Math.min(t.w / 1.5, t.h) / 100
      s.u = u
      s.tips = [{ x: t.w / 2, y: t.h - 18 * u, a: -Math.PI / 2, life: 34, wide: 5.5 * u }]
      c.fillStyle = t.two; c.globalAlpha = 0.75
      c.beginPath(); c.roundRect(t.w / 2 - 22 * u, t.h - 16 * u, 44 * u, 12 * u, [2 * u, 2 * u, 7 * u, 7 * u]); c.fill()
      c.globalAlpha = 1
    }
    s.due += t.pass * 26
    if (!s.tips.length) s.rest += t.pass
    for (; s.due > 1; s.due--) {
      const grown = []
      for (const p of s.tips) {
        const nx = p.x + Math.cos(p.a) * 2.1 * s.u, ny = p.y + Math.sin(p.a) * 2.1 * s.u
        c.strokeStyle = `color-mix(in srgb, ${t.two} 60%, #6b4a33)`; c.lineWidth = Math.max(1, p.wide); c.lineCap = 'round'
        c.beginPath(); c.moveTo(p.x, p.y); c.lineTo(nx, ny); c.stroke()
        Object.assign(p, { x: nx, y: ny, a: p.a + rand(-0.32, 0.32) + (-Math.PI / 2 - p.a) * 0.04, wide: p.wide * 0.965, life: p.life - 1 })
        if (p.life < 27 && rand() < 0.23 && s.tips.length + grown.length < 40) grown.push({ ...p, a: p.a + pick([-1, 1]) * rand(0.5, 1.1), life: Math.floor(p.life * 0.62), wide: p.wide * 0.7 })
        if (p.life < 9) { c.fillStyle = t.one; c.globalAlpha = rand(0.35, 0.85); c.beginPath(); c.arc(nx + rand(-6, 6) * s.u, ny + rand(-4, 4) * s.u, rand(1.2, 3.6) * s.u, 0, 7); c.fill(); c.globalAlpha = 1 }
      }
      s.tips = [...s.tips, ...grown].filter((p) => p.life > 0)
    }
  },
  stars(c, s, t) {
    s.all ??= Array.from({ length: 260 }, () => ({ x: rand(-1, 1), y: rand(-1, 1), z: rand(0.05, 1) }))
    c.clearRect(0, 0, t.w, t.h)
    for (const p of s.all) {
      p.z -= t.pass * 0.22
      if (p.z < 0.03) Object.assign(p, { x: rand(-1, 1), y: rand(-1, 1), z: 1 })
      const x = t.w / 2 + p.x / p.z * t.w * 0.4, y = t.h / 2 + p.y / p.z * t.h * 0.4
      c.globalAlpha = Math.min(1, (1 - p.z) * 1.2); c.fillStyle = p.z < 0.4 ? t.two : t.one
      c.beginPath(); c.arc(x, y, (1 - p.z) * t.size / 7 + 0.3, 0, 7); c.fill()
    }
    c.globalAlpha = 1
  },
  fire(c, s, t) {
    const g = Math.max(3, t.size / 2), cols = Math.min(240, Math.ceil(t.w / g)), rows = Math.min(160, Math.ceil(t.h / g)) + 1
    if (s.cols !== cols || s.rows !== rows) Object.assign(s, { cols, rows, heat: new Float32Array(cols * rows), due: 0 })
    s.due = Math.min(3, s.due + t.pass * 28)
    for (; s.due > 1; s.due--) {
      for (let x = 0; x < cols; x++) s.heat[(rows - 1) * cols + x] = rand() < 0.62 ? 1 : 0.3
      for (let y = 0; y < rows - 1; y++) for (let x = 0; x < cols; x++) {
        const from = (y + 1) * cols + Math.min(cols - 1, Math.max(0, x + Math.floor(rand(-1, 2))))
        s.heat[y * cols + x] = Math.max(0, s.heat[from] - rand(0, 2.5 / rows))
      }
    }
    c.clearRect(0, 0, t.w, t.h)
    for (let y = 0; y < rows - 1; y++) for (let x = 0; x < cols; x++) {
      const v = s.heat[y * cols + x]
      if (v < 0.12) continue
      c.globalAlpha = Math.min(1, v * 1.25); c.fillStyle = v > 0.72 ? t.two : t.one
      c.fillRect(x * g, y * g, g + 0.5, g + 0.5)
    }
    c.globalAlpha = 1
  },
  life(c, s, t) {
    const g = Math.max(4, t.size * 0.7), cols = Math.max(4, Math.floor(t.w / g)), rows = Math.max(4, Math.floor(t.h / g))
    if (s.cols !== cols || s.rows !== rows || s.age > 700) Object.assign(s, { cols, rows, age: 0, due: 0, cells: Array.from({ length: cols * rows }, () => (rand() < 0.27 ? 1 : 0)) })
    s.due += t.pass * 8
    if (s.due > 1) {
      s.due = 0
      s.age++
      const old = s.cells, at = (x, y) => (old[((y + rows) % rows) * cols + (x + cols) % cols] ? 1 : 0)
      let changed = 0
      s.cells = old.map((v, n) => {
        const x = n % cols, y = (n - x) / cols
        const near = at(x - 1, y - 1) + at(x, y - 1) + at(x + 1, y - 1) + at(x - 1, y) + at(x + 1, y) + at(x - 1, y + 1) + at(x, y + 1) + at(x + 1, y + 1)
        const next = near === 3 || (v && near === 2) ? Math.min(20, v + 1) : 0
        if (!next !== !v) changed++
        return next
      })
      if (changed < cols * rows * 0.004) s.age += 25
    }
    c.clearRect(0, 0, t.w, t.h)
    s.cells.forEach((v, n) => { if (v) { c.fillStyle = v > 3 ? t.one : t.two; c.fillRect((n % cols) * g + 0.5, Math.floor(n / cols) * g + 0.5, g - 1, g - 1) } })
  },
  fish(c, s, t) {
    const kinds = ["><(((º>", '><>', "><((('>", '>=>', '><{{{*>']
    const flip = (f) => [...f].reverse().map((l) => ({ '>': '<', '<': '>', '(': ')', ')': '(', '{': '}', '}': '{' })[l] ?? l).join('')
    const fish = () => { const right = rand() < 0.5, kind = pick(kinds); return { text: right ? kind : flip(kind), right, x: rand(-60, t.w), y: rand(0.12, 0.84) * t.h, v: rand(14, 60), one: rand() < 0.6, sway: rand(9) } }
    s.all ??= Array.from({ length: Math.max(3, Math.round(t.w * t.h / 16000)) }, fish)
    s.bubbles ??= []
    if (rand() < t.pass * 1.6) s.bubbles.push({ x: rand(t.w), y: t.h, r: rand(1.5, 4) })
    c.clearRect(0, 0, t.w, t.h)
    c.font = `${t.size}px ${mono}`; c.textAlign = 'left'
    c.fillStyle = c.strokeStyle = t.one; c.globalAlpha = 0.45
    for (let x = t.size; x < t.w; x += t.size * 4.3) for (let k = 0; k < 2 + (x * 7) % 4; k++) c.fillText((k + Math.floor(t.time * 1.4)) % 2 ? '(' : ')', x, t.h - k * t.size * 0.8 - 2)
    for (const b of s.bubbles) { b.y -= 34 * t.pass; c.beginPath(); c.arc(b.x + Math.sin(b.y / 14) * 3, b.y, b.r, 0, 7); c.stroke() }
    s.bubbles = s.bubbles.filter((b) => b.y > 0)
    c.globalAlpha = 1
    for (const f of s.all) {
      f.x += (f.right ? 1 : -1) * f.v * t.pass
      if (f.x < -110 || f.x > t.w + 110) Object.assign(f, fish(), { x: 0 }, (() => { const right = rand() < 0.5, kind = pick(kinds); return { right, text: right ? kind : flip(kind), x: right ? -90 : t.w + 20 } })())
      c.fillStyle = f.one ? t.one : t.two
      c.fillText(f.text, f.x, f.y + Math.sin(t.time * 1.6 + f.sway) * 4)
    }
  },
  donut(c, s, t) {
    s.a = (s.a ?? 0) + t.pass * 1.1; s.b = (s.b ?? 0) + t.pass * 0.55
    const g = Math.max(5, t.size * 0.62), cols = Math.floor(t.w / g), rows = Math.floor(t.h / (g * 1.7)), shades = '.,-~:;=!*#$@'
    if (cols < 4 || rows < 3) return
    const deep = new Float32Array(cols * rows), out = new Int8Array(cols * rows).fill(-1), k = Math.min(cols * g, rows * g * 1.7) * 0.33
    const [ca, sa, cb, sb] = [Math.cos(s.a), Math.sin(s.a), Math.cos(s.b), Math.sin(s.b)]
    for (let j = 0; j < 6.28; j += 0.09) for (let i = 0; i < 6.28; i += 0.03) {
      const [ct, st, cp, sp] = [Math.cos(j), Math.sin(j), Math.cos(i), Math.sin(i)], h = ct + 2, d = 1 / (sp * h * sa + st * ca + 5), q = sp * h * ca - st * sa
      const x = Math.floor((t.w / 2 + k * 1.95 * d * (cp * h * cb - q * sb)) / g), y = Math.floor((t.h / 2 + k * 1.95 * d * (cp * h * sb + q * cb)) / (g * 1.7)), n = y * cols + x
      if (x < 0 || y < 0 || x >= cols || y >= rows || d <= deep[n]) continue
      deep[n] = d
      out[n] = Math.max(0, Math.floor(8 * ((st * sa - sp * ct * ca) * cb - sp * ct * sa - st * ca - cp * ct * sb)))
    }
    c.clearRect(0, 0, t.w, t.h)
    c.font = `${g * 1.6}px ${mono}`; c.textAlign = 'left'
    out.forEach((v, n) => { if (v >= 0) { c.fillStyle = v > 6 ? t.two : t.one; c.fillText(shades[Math.min(11, v)], (n % cols) * g, (Math.floor(n / cols) + 0.85) * g * 1.7) } })
  },
  maze(c, s, t) {
    const g = Math.max(6, t.size), cols = Math.max(3, Math.floor(t.w / g)), rows = Math.max(3, Math.floor(t.h / g))
    if (!s.seen || s.cols !== cols || s.rows !== rows || s.rest > 5) {
      Object.assign(s, { cols, rows, seen: new Uint8Array(cols * rows), way: [[Math.floor(rand(cols)), Math.floor(rand(rows))]], rest: 0, due: 0 })
      c.clearRect(0, 0, t.w, t.h)
    }
    if (!s.way.length) s.rest += t.pass
    s.due += t.pass * 60
    c.lineWidth = g * 0.55; c.lineCap = 'round'; c.globalAlpha = 1
    const mid = (p) => [(p[0] + 0.5) * g, (p[1] + 0.5) * g]
    for (; s.due > 1; s.due--) {
      const now = s.way.at(-1)
      if (!now) { s.due = 0; break }
      s.seen[now[1] * cols + now[0]] = 1
      const free = [[1, 0], [0, 1], [-1, 0], [0, -1]].map((d) => [now[0] + d[0], now[1] + d[1]]).filter(([x, y]) => x >= 0 && y >= 0 && x < cols && y < rows && !s.seen[y * cols + x])
      const next = free.length ? pick(free) : null, to = next ?? s.way.at(-2)
      if (next) s.way.push(next); else s.way.pop()
      if (to) { c.strokeStyle = next ? t.two : t.one; c.beginPath(); c.moveTo(...mid(now)); c.lineTo(...mid(to)); c.stroke() }
    }
  },
}

const falling = {
  petals: { ways: 1, spin: 1.6, draw(c, r) { c.beginPath(); c.moveTo(0, -r); c.bezierCurveTo(r * 0.9, -r * 0.7, r * 0.6, r * 0.6, 0, r); c.bezierCurveTo(-r * 0.6, r * 0.6, -r * 0.9, -r * 0.7, 0, -r); c.fill() } },
  leaves: { ways: 1, spin: 1.1, draw(c, r) { c.beginPath(); c.moveTo(0, -r); c.quadraticCurveTo(r, 0, 0, r); c.quadraticCurveTo(-r, 0, 0, -r); c.fill(); c.lineWidth = r / 9; c.beginPath(); c.moveTo(0, -r); c.lineTo(0, r * 1.5); c.stroke() } },
  embers: { ways: -1, spin: 0, small: 0.22, glows: true, blinks: 5 },
  bubbles: { ways: -0.7, spin: 0, small: 0.8, draw(c, r) { c.lineWidth = Math.max(1, r / 8); c.beginPath(); c.arc(0, 0, r, 0, 7); c.stroke(); c.beginPath(); c.arc(-r * 0.35, -r * 0.35, r * 0.16, 0, 7); c.fill() } },
  fireflies: { ways: 0, spin: 0, small: 0.24, glows: true, blinks: 1.6, roams: 26 },
  dust: { ways: 0.12, spin: 0, small: 0.12, blinks: 0.6, roams: 9 },
  confetti: { ways: 1.3, spin: 5, mixed: true, draw(c, r) { c.fillRect(-r * 0.5, -r * 0.3, r, r * 0.6) } },
  own: { ways: 1, spin: 0.5, text: true },
}
function fall(c, s, t, d) {
  const kind = falling[d.kind] ?? falling.petals, many = Math.min(400, Number(d.many)), wind = Number(d.wind), size = Number(d.size), letters = [...(d.text || '🍂')].filter((l) => l !== '\ufe0f')
  s.all ??= []
  const born = (anywhere) => ({ x: rand(t.w), y: anywhere || !kind.ways ? rand(t.h) : kind.ways > 0 ? -size * 2 : t.h + size * 2, r: rand(0.55, 1.2), a: rand(7), v: rand(0.6, 1.3), p: rand(7), text: pick(letters), hue: rand(360) })
  while (s.all.length < many) s.all.push(born(true))
  s.all.length = Math.round(many)
  c.clearRect(0, 0, t.w, t.h)
  c.fillStyle = c.strokeStyle = t.one
  for (const p of s.all) {
    p.y += kind.ways * p.v * 62 * t.pass
    p.x += (wind * 46 * p.v + Math.sin(t.time * p.v + p.p) * (kind.roams ?? 15)) * t.pass
    if (kind.roams) p.y += Math.cos(t.time * 0.8 * p.v + p.p) * kind.roams * t.pass
    if (p.y > t.h + size * 3 || p.y < -size * 3) Object.assign(p, born(false))
    if (p.x > t.w + size * 2) p.x = -size; else if (p.x < -size * 2) p.x = t.w + size
    const r = p.r * size * (kind.small ?? 0.5), light = kind.blinks ? 0.25 + 0.75 * Math.abs(Math.sin(t.time * kind.blinks * 0.7 * p.v + p.p)) : 0.85
    c.save()
    c.translate(p.x, p.y)
    c.globalAlpha = light
    if (kind.spin) { c.rotate(p.a + t.time * kind.spin * 0.45 * p.v); if (!kind.text) c.scale(1, 0.45 + 0.55 * Math.abs(Math.sin(t.time * p.v + p.p))) }
    if (kind.mixed) c.fillStyle = `hsl(${p.hue} 85% 65%)`
    if (kind.text) { c.font = `${size * p.r * 1.3}px 'Segoe UI Emoji', ${mono}`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText(p.text, 0, 0) }
    else if (kind.draw) kind.draw(c, r)
    else { if (kind.glows) { c.save(); c.globalAlpha = light * 0.22; c.beginPath(); c.arc(0, 0, r * 3.2, 0, 7); c.fill(); c.restore() } c.beginPath(); c.arc(0, 0, r, 0, 7); c.fill() }
    c.restore()
  }
}

// Fits the canvas to its place and gives it a clear sheet when that changed.
const sheet = (el) => {
  const w = el.clientWidth, h = el.clientHeight, scale = Math.min(devicePixelRatio, 2)
  if (!w || !h) return null
  const c = el.getContext('2d'), wide = Math.round(w * scale), high = Math.round(h * scale), fresh = el.width !== wide || el.height !== high
  if (fresh) { el.width = wide; el.height = high }
  c.setTransform(scale, 0, 0, scale, 0, 0)
  return { c, w, h, fresh }
}
const played = new WeakMap()
let drew = performance.now()
const calm = matchMedia('(prefers-reduced-motion: reduce)')
requestAnimationFrame(function toy(now) {
  requestAnimationFrame(toy)
  // Thirty pictures a second are plenty for these.
  if (now - drew < 30) return
  const pass = Math.min(0.1, (now - drew) / 1000), root = document.getElementById('app')
  drew = now
  const plays = root?.style.getPropertyValue('--beat').trim() === 'running'
  for (const el of document.querySelectorAll('canvas.toy, canvas.falls')) {
    if (el.closest('.page:not(.here)')) continue
    const d = el.dataset, falls = el.classList.contains('falls'), key = `${d.kind}|${d.size}|${d.text}|${el.getAttribute('style')}`
    if (d.music === 'true' && !plays && played.has(el) || falls && calm.matches) continue
    const paper = sheet(el)
    if (!paper) continue
    let s = played.get(el)
    if (!s || s.key !== key || paper.fresh) { played.set(el, s = { key, time: s?.time ?? rand(50) }); paper.c.clearRect(0, 0, paper.w, paper.h) }
    const colors = getComputedStyle(el), quick = pass * Number(d.speed)
    s.time += quick
    const t = { w: paper.w, h: paper.h, size: Math.max(3, Number(d.size)), text: d.text, one: colors.color, two: colors.caretColor, pass: quick, time: s.time }
    if (falls) fall(paper.c, s, t, d)
    else toys[d.kind]?.(paper.c, s, t)
  }
})

const steps = []
addEventListener('mousemove', (e) => { if (document.getElementById('trail')) steps.push({ x: e.clientX, y: e.clientY, when: performance.now(), dx: rand(-40, 40), dy: rand(-60, 20) }) }, { passive: true })
let trailed = false
requestAnimationFrame(function trail(now) {
  requestAnimationFrame(trail)
  const el = document.getElementById('trail')
  if (!el || !steps.length && !trailed) return
  const paper = sheet(el)
  if (!paper) return
  const { c, w, h } = paper, long = Number(el.dataset.long) * 1000, size = Number(el.dataset.size), kind = el.dataset.kind
  while (steps.length && now - steps[0].when > long) steps.shift()
  c.clearRect(0, 0, w, h)
  trailed = steps.length > 0
  c.fillStyle = c.strokeStyle = getComputedStyle(el).color
  c.lineCap = 'round'
  steps.forEach((p, n) => {
    const left = 1 - (now - p.when) / long
    c.globalAlpha = kind === 'line' ? 0.85 * left : left * 0.7
    if (kind === 'line') {
      const q = steps[n + 1]
      if (!q) return
      c.lineWidth = Math.max(0.5, size * left); c.beginPath(); c.moveTo(p.x, p.y); c.lineTo(q.x, q.y); c.stroke()
    } else if (kind === 'sparks') { c.beginPath(); c.arc(p.x + p.dx * (1 - left), p.y + p.dy * (1 - left) + 60 * (1 - left) ** 2, size / 2 * left, 0, 7); c.fill() }
    else if (kind === 'ghosts') { if (n % 4 === 0) { c.beginPath(); c.moveTo(p.x, p.y); c.lineTo(p.x, p.y + size * 2.6); c.lineTo(p.x + size * 0.65, p.y + size * 2); c.lineTo(p.x + size * 1.8, p.y + size * 1.8); c.closePath(); c.fill() } }
    else { c.beginPath(); c.arc(p.x, p.y, size / 2 * (0.4 + left * 0.6), 0, 7); c.fill() }
  })
  c.globalAlpha = 1
})
