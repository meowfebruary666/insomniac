// The terminal, for the computer and the phone. xterm.js draws it, and everything insomniac says in it is made here: lists,
// covers out of letters, big headings and the programs that fill the screen. `post` talks to the app, `sound` gives the bars.
// A `phone` is touched instead of clicked, and `phone.typed` may change what its keyboard types.
function makeTerminals(post, sound, load, phone = null) {
  const all = new Map(), E = '\x1b['
  const pause = (ms) => new Promise((r) => setTimeout(r, ms))

  // MARK: Letters

  const wide = (c) => /[\u1100-\u115f\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\ufe30-\ufe6f\uff00-\uff60\uffe0-\uffe6]|\p{Extended_Pictographic}/u.test(c) ? 2 : /[\p{M}\u200b-\u200f\ufe00-\ufe0f]/u.test(c) ? 0 : 1
  const bare = (text) => text.replace(/\x1b\[[\d;]*m/g, '')
  const long = (text) => [...bare(text)].reduce((n, c) => n + wide(c), 0)
  // Names of songs come from strangers, so nothing in them may steer the terminal.
  const clean = (text) => String(text ?? '').replace(/[\x00-\x1f\x7f-\x9f]/g, ' ')
  const cut = (text, most) => {
    if (long(text) <= most) return text
    let out = '', n = 0
    for (const c of text) { if (n + wide(c) > most - 1) break; out += c; n += wide(c) }
    return out + '…'
  }
  const fit = (text, most, right) => { const t = cut(text, most), space = ' '.repeat(Math.max(0, most - long(t))); return right ? space + t : t + space }
  const time = (s) => { s = Math.max(0, Math.floor(s || 0)); const two = (n) => String(n).padStart(2, '0'); return s >= 3600 ? `${Math.floor(s / 3600)}:${two(Math.floor(s / 60) % 60)}:${two(s % 60)}` : `${Math.floor(s / 60)}:${two(s % 60)}` }
  const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))
  const ink = (hex, text) => `${E}38;2;${rgb(hex).join(';')}m${text}${E}39m`
  const dim = (text) => `${E}2m${text}${E}22m`, bold = (text) => `${E}1m${text}${E}22m`, turned = (text) => `${E}7m${text}${E}27m`

  const FONT = (() => {
    const out = {}
    const put = (letters, rows) => { for (const l of letters) out[l] = rows.split('/') }
    put('AА', '.##./#..#/####/#..#/#..#'); put('BВ', '###./#..#/###./#..#/###.'); put('CС', '.###/#.../#.../#.../.###'); put('D', '###./#..#/#..#/#..#/###.')
    put('EЕЁ', '####/#.../###./#.../####'); put('F', '####/#.../###./#.../#...'); put('G', '.###/#.../#.##/#..#/.###'); put('HН', '#..#/#..#/####/#..#/#..#')
    put('IІЇ|', '#/#/#/#/#'); put('J', '..##/...#/...#/#..#/.##.'); put('KК', '#..#/#.#./##../#.#./#..#'); put('L', '#.../#.../#.../#.../####')
    put('MМ', '#...#/##.##/#.#.#/#...#/#...#'); put('N', '#...#/##..#/#.#.#/#..##/#...#'); put('OО0', '.##./#..#/#..#/#..#/.##.'); put('PР', '###./#..#/###./#.../#...')
    put('Q', '.##./#..#/#..#/#.#./.#.#'); put('R', '###./#..#/###./#.#./#..#'); put('S', '.###/#.../.##./...#/###.'); put('TТ', '#####/..#../..#../..#../..#..')
    put('U', '#..#/#..#/#..#/#..#/.##.'); put('V', '#...#/#...#/#...#/.#.#./..#..'); put('W', '#...#/#...#/#.#.#/##.##/#...#'); put('XХ', '#...#/.#.#./..#../.#.#./#...#')
    put('Y', '#...#/.#.#./..#../..#../..#..'); put('Z', '####/..#./.#../#.../####'); put('1', '.#/##/.#/.#/.#'); put('2', '###./...#/.##./#.../####'); put('3З', '###./...#/.##./...#/###.')
    put('4', '#..#/#..#/####/...#/...#'); put('5', '####/#.../###./...#/###.'); put('6', '.##./#.../###./#..#/.##.'); put('7', '####/...#/..#./.#../.#..'); put('8', '.##./#..#/.##./#..#/.##.')
    put('9', '.##./#..#/.###/...#/.##.'); put('-–—', '.../.../###/.../...'); put('.,', './././././#'.slice(2)); put('!', '#/#/#/./#'); put('?', '###./...#/.##./..../.#..'); put("'’`", '#/#/././.')
    put(':', './#/./#/.'); put('/', '..#/..#/.#./#../#..'); put('&', '.##../#..#./.##../#..#./.##.#'); put('+', '.../.#./###/.#./...'); put(' ', '../../../../..'); put('([', '.#/#./#./#./.#'); put(')]', '#./.#/.#/.#/#.'); put('"«»“”', '#.#/#.#/.../.../...')
    put('Б', '####/#.../###./#..#/###.'); put('ГҐ', '####/#.../#.../#.../#...'); put('Д', '.###./.#.#./.#.#./#####/#...#'); put('Ж', '#.#.#/#.#.#/.###./#.#.#/#.#.#'); put('И', '#...#/#..##/#.#.#/##..#/#...#')
    put('Й', '..#../#...#/#..##/#.#.#/##..#'); put('Л', '.###/.#.#/.#.#/.#.#/##.#'); put('П', '####/#..#/#..#/#..#/#..#'); put('У', '#..#/#..#/.###/...#/###.'); put('Ф', '.###./#.#.#/#.#.#/.###./..#..')
    put('Ц', '#..#./#..#./#..#./#####/....#'); put('Ч', '#..#/#..#/.###/...#/...#'); put('Ш', '#.#.#/#.#.#/#.#.#/#.#.#/#####'); put('Щ', '#.#.#./#.#.#./#.#.#./######/.....#'); put('Ъ', '##.../.#.../.###./.#..#/.###.')
    put('Ы', '#...#/#...#/##..#/#.#.#/##..#'); put('Ь', '#.../#.../###./#..#/###.'); put('Э', '###./...#/.###/...#/###.'); put('Ю', '#.##./##..#/##..#/##..#/#.##.'); put('Я', '.###/#..#/.###/.#.#/#..#'); put('Є', '.###/#.../##../#.../.###')
    return out
  })()
  /** Words three lines high, or the words themselves when a letter is missing or there is no room. */
  const big = (text, most) => {
    const letters = [...text.toUpperCase().normalize('NFD').replace(/(?<![ИІЕиіе])\p{M}/gu, '').normalize('NFC')]
    if (!letters.length || letters.some((l) => !FONT[l])) return null
    const rows = [0, 1, 2, 3, 4].map((y) => letters.map((l) => FONT[l][y]).join('.'))
    if (rows[0].length > most) return null
    return [0, 2, 4].map((y) => [...rows[y]].map((up, x) => { const low = rows[y + 1]?.[x]; return up === '#' ? low === '#' ? '█' : '▀' : low === '#' ? '▄' : ' ' }).join(''))
  }

  const BOX = { round: '╭╮╰╯─│', thin: '┌┐└┘─│', thick: '┏┓┗┛━┃', double: '╔╗╚╝═║', ascii: '++++-|', none: '      ' }
  /** Lines inside a frame with a name on it. */
  const box = (t, title, lines, width, note = '') => {
    if (t.plain) return lines
    const [a, b, c, d, h, v] = [...BOX[t.look.frame] ?? BOX.round], line = (text) => ink(t.look.accent, text)
    const name = title ? ` ${cut(title, width - 8)} ` : '', end = note ? ` ${cut(note, Math.max(0, width - long(name) - 8))} ` : ''
    return [
      line(a + h) + bold(name) + line(h.repeat(Math.max(0, width - 3 - long(name))) + b),
      ...lines.map((l) => line(v) + ' ' + fit(l, width - 4) + `${E}0m ` + line(v)),
      line(c + h.repeat(Math.max(0, width - 3 - long(end)))) + dim(end) + line(h + d),
    ]
  }
  const heading = (t, text, width) => {
    if (t.plain) return []
    const letters = t.look.banner && big(text, width)
    return letters ? letters.map((l) => ink(t.look.accent, l)) : [bold(ink(t.look.accent, text))]
  }
  const beside = (left, right, width) => Array.from({ length: Math.max(left.length, right.length) }, (_, n) => fit(left[n] ?? '', width) + `${E}0m` + (right[n] ?? ''))
  const progress = (t, part, width) => {
    const full = Math.round(Math.max(0, Math.min(1, part || 0)) * width), one = (text, n) => (text || ' ').repeat(n).slice(0, n)
    return ink(t.look.accent, one(t.look.barFull, full)) + dim(one(t.look.barEmpty, width - full))
  }

  /** A picture as letters. */
  const pictures = new Map()
  const picture = async (t, address, width) => {
    if (!address) return null
    const l = t.look, key = [address, width, l.artRamp, l.artInk, l.accent].join('|')
    if (pictures.has(key)) return pictures.get(key)
    const data = await t.ask('picture', { address })
    if (!data) return null
    const image = new Image()
    image.src = data
    try { await image.decode() } catch { return null }
    const high = Math.max(1, Math.round(width * image.height / image.width / 2.05)), sheet = Object.assign(document.createElement('canvas'), { width, height: high }), c = sheet.getContext('2d', { willReadFrequently: true })
    c.imageSmoothingQuality = 'high'
    c.drawImage(image, 0, 0, width, high)
    const dots = c.getImageData(0, 0, width, high).data, ramp = [...(l.artRamp || ' .:-=+*#%@')], light = []
    for (let i = 0; i < dots.length; i += 4) light.push((dots[i] * 0.3 + dots[i + 1] * 0.59 + dots[i + 2] * 0.11) / 255)
    // Dark covers would be nothing but spaces.
    const low = Math.min(...light), most = Math.max(...light), lines = []
    for (let y = 0; y < high; y++) {
      let line = '', last = ''
      for (let x = 0; x < width; x++) {
        const i = y * width + x, part = most - low < 0.02 ? 0.5 : (light[i] - low) / (most - low), letter = ramp[Math.min(ramp.length - 1, Math.floor(part * ramp.length))]
        // A little lighter than it is, because letters do not fill their place.
        const color = l.artInk === 'own' ? [0, 1, 2].map((n) => Math.min(255, Math.round((dots[i * 4 + n] * 1.25 + 24) / 12) * 12)).join(';') : l.artInk === 'accent' ? rgb(l.accent).join(';') : ''
        if (color !== last && letter !== ' ') { line += `${E}38;2;${color}m`; last = color }
        line += letter
      }
      lines.push(line + `${E}39m`)
    }
    if (pictures.size > 60) pictures.clear()
    pictures.set(key, lines)
    return lines
  }

  // MARK: Songs in lists

  const place = { yt: 'youtube', sc: 'soundcloud' }
  /** One line for every song, in the user's own order. */
  const songLines = (t, rows, width, from = 0, playing = null) => {
    // Where a song is from is the first thing a narrow terminal has no room for.
    const parts = (t.look.row || '{n} {title} {artist} {time} {from}').replace(width < 52 ? /\s*\{from\}/g : /$^/, '').split(/(\{\w+\})/).filter(Boolean)
    const fixed = { n: String(from + rows.length).length, time: 7, from: 10, liked: 1 }, loose = { title: 6, artist: 4, by: 3 }
    let rest = width, weight = 0
    for (const p of parts) { const key = p.slice(1, -1); if (fixed[key]) rest -= fixed[key]; else if (loose[key]) weight += loose[key]; else rest -= long(p) }
    const room = (key) => Math.max(4, Math.floor(rest * loose[key] / weight))
    return rows.map((s, n) => {
      const line = parts.map((p) => {
        switch (p) {
          case '{n}': return ink(t.look.accent, fit(String(from + n + 1), fixed.n, true))
          case '{title}': return fit(clean(s.title), room('title'))
          case '{artist}': return dim(fit(clean(s.artist) + (s.by && s.by !== s.artist && !parts.includes('{by}') ? ` · ${clean(s.by)}` : ''), room('artist')))
          case '{by}': return dim(fit(clean(s.by || s.artist), room('by')))
          case '{time}': return fit(s.preview ? 'preview' : time(s.time), fixed.time, true)
          case '{from}': return dim(fit(place[s.from] ?? '', fixed.from))
          case '{liked}': return s.liked ? ink(t.look.accent, '♥') : ' '
          default: return clean(p)
        }
      }).join('')
      return s.id === playing ? bold(line) : line
    })
  }
  /** As many as there is room for, so the first ones can still be seen. `more` goes on from there. */
  const showList = async (t, title, all, { from = 0, note = '', list }) => {
    if (t.plain) { t.last = { list, rows: all, shown: all.length, title }; return all.map((s, n) => [n + 1, clean(s.title), clean(s.artist), clean(s.by), time(s.time), place[s.from] ?? ''].join('\t')).join('\n') }
    const room = Math.max(5, Math.min(t.term.rows - (from ? 4 : 8), t.look.listArt === 'all' ? Math.floor(t.term.rows / 7) : 200)), rows = all.slice(0, from + room)
    t.last = { list, rows: all, shown: rows.length, title }
    if (rows.length < all.length) note = `more shows ${Math.min(room, all.length - rows.length)} more`
    if (!rows.length) return [...heading(t, title, t.width), dim(note || 'nothing here yet')].join('\n')
    const shown = rows.slice(from), out = from ? [] : heading(t, title, t.width)
    const art = Math.round(Math.min(t.look.artWide, t.width / 3)), playing = (await t.ask('now'))?.song?.id
    if (t.look.listArt === 'all') {
      const small = Math.max(8, Math.min(16, Math.round(art / 2))), width = t.width - small - 2
      const covers = await Promise.all(shown.map((s) => Promise.race([picture(t, s.thumb, small), pause(6000)])))
      shown.forEach((s, n) => {
        const lines = ['', ink(t.look.accent, `${from + n + 1}  `) + bold(cut(clean(s.title), width - 5)), `    ${dim(cut(clean(s.artist) + (s.by && s.by !== s.artist ? ` · ${clean(s.by)}` : ''), width - 6))}`, `    ${dim(`${s.preview ? 'preview' : time(s.time)}  ${place[s.from] ?? ''}`)}`]
        out.push(...beside(covers[n] ?? [], lines, small + 2), '')
      })
    } else {
      const cover = !from && t.look.listArt === 'first' && t.width > 76 ? await Promise.race([picture(t, shown[0].art || shown[0].thumb, art), pause(6000)]) : null
      const width = t.width - (cover ? art + 2 : 0), framed = box(t, from ? `${title}, ${from + 1} to ${rows.length}` : rows.length < all.length ? `${rows.length} of ${all.length} songs` : `${rows.length} songs`, songLines(t, shown, width - 4, from, playing), width, note)
      out.push(...(cover ? beside(cover, framed, art + 2) : framed))
    }
    return out.join('\n')
  }

  // MARK: Programs that fill the terminal

  const KEYS = { '\x1b[A': 'up', '\x1b[B': 'down', '\x1b[C': 'right', '\x1b[D': 'left', '\x1bOA': 'up', '\x1bOB': 'down', '\x1bOC': 'right', '\x1bOD': 'left', '\r': 'enter', '\x1b': 'escape', '\x03': 'escape', '\x7f': 'backspace', '\t': 'tab', '\x1b[5~': 'pageup', '\x1b[6~': 'pagedown', '\x1b[H': 'home', '\x1b[F': 'end' }
  /** Lies over the terminal until it is closed, so the shell below never notices. */
  const program = async (t, { draw, key, click, hint, every = 100, start }) => {
    t.close?.()
    const el = Object.assign(document.createElement('div'), { className: 'terminal-over' })
    t.el.append(el)
    const screen = new Terminal({ ...options(t.look), scrollback: 0, cursorBlink: false, disableStdin: false })
    screen.open(el)
    const over = { el, screen, open: true, scrolls: !!click }
    let timer, busy = false
    const paint = async () => {
      if (!over.open || busy) return
      busy = true
      measure(screen, el, t.look)
      const lines = await draw(screen.cols, screen.rows)
      if (over.open && lines) screen.write(`${E}?25l${E}H` + lines.slice(0, screen.rows).map((l) => l + `${E}0m${E}K`).join('\r\n') + `${E}J`)
      busy = false
    }
    t.close = () => {
      if (!over.open) return
      over.open = false
      clearInterval(timer)
      screen.dispose()
      el.remove()
      t.close = null
      t.over = null
      if (!phone) t.term.focus()
    }
    t.over = over
    screen.attachCustomKeyEventHandler((e) => shortcuts(t, screen, e))
    screen.onData(async (d) => {
      d = phone?.typed(d) ?? d
      const name = KEYS[d] ?? d
      if (await key?.(name) !== true && (name === 'escape' || name === 'q' || !key)) return t.close?.()
      paint()
    })
    el.addEventListener('click', async (e) => {
      const lines = el.querySelector('.xterm-screen')?.getBoundingClientRect()
      if (!lines) return
      const x = Math.floor((e.clientX - lines.x) / lines.width * screen.cols), y = Math.floor((e.clientY - lines.y) / lines.height * screen.rows), said = hint?.(x, y)
      if (said) {
        // A phone only opens its keyboard while the finger's own event is still being handled.
        if (said === '/' || !phone) screen.focus()
        return screen.input(said)
      }
      if (phone && !click) return t.close?.()
      if (!phone) screen.focus()
      if (click) { await click(x, y); paint() }
    })
    if (phone) document.activeElement?.blur()
    else screen.focus()
    await start?.()
    paint()
    timer = setInterval(paint, every)
  }
  /** The ones that are drawn on a canvas by toys.js. */
  const toy = (t, kind) => {
    t.close?.()
    const l = t.look, el = Object.assign(document.createElement('div'), { className: 'terminal-over', tabIndex: 0 }), sheet = Object.assign(document.createElement('canvas'), { className: 'toy' })
    sheet.style.cssText = `color: ${l.toyColor ?? l.accent}; caret-color: ${l.toyColor2 ?? l.ink};`
    Object.assign(sheet.dataset, { kind, size: l.toySize, speed: l.toySpeed, text: l.toyText, music: l.toyMusic })
    el.append(sheet)
    t.el.append(el)
    if (l.toyAscii && kind !== 'letters') return letters(t, el, sheet, kind)
    t.close = () => { el.remove(); t.close = t.over = null; if (!phone) t.term.focus() }
    t.over = { el, sheet }
    const away = (e) => { if (['Shift', 'Control', 'Alt', 'Meta'].includes(e.key) || shortcuts(t, t.term, e) === false) return; e.preventDefault(); t.close?.() }
    el.addEventListener('keydown', away)
    el.addEventListener('pointerdown', () => t.close?.())
    if (phone) document.activeElement?.blur()
    else if (document.activeElement === document.body || t.el.contains(document.activeElement)) el.focus({ preventScroll: true })
  }
  /** What toys.js draws, out of letters. The drawing itself is there, only nobody sees it. */
  const letters = (t, el, sheet) => {
    el.style.visibility = 'hidden'
    const small = document.createElement('canvas'), c = small.getContext('2d', { willReadFrequently: true })
    const done = program(t, {
      every: 60,
      draw: (cols, rows) => {
        const high = rows - 1
        if (small.width !== cols || small.height !== high) { small.width = cols; small.height = high }
        c.clearRect(0, 0, cols, high)
        c.imageSmoothingQuality = 'high'
        if (sheet.width) c.drawImage(sheet, 0, 0, cols, high)
        const dots = c.getImageData(0, 0, cols, high).data, ramp = [...(t.look.artRamp || ' .:-=+*#%@')], lines = []
        for (let y = 0; y < high; y++) {
          let line = '', last = ''
          for (let x = 0; x < cols; x++) {
            const i = (y * cols + x) * 4, part = Math.min(1, dots[i + 3] / 255 * (0.35 + Math.max(dots[i], dots[i + 1], dots[i + 2]) / 255 * 0.9)), letter = ramp[Math.min(ramp.length - 1, Math.round(part * (ramp.length - 1)))]
            if (letter !== ' ') { const color = `${dots[i] & 248};${dots[i + 1] & 248};${dots[i + 2] & 248}`; if (color !== last) { line += `${E}38;2;${color}m`; last = color } }
            line += letter
          }
          lines.push(line)
        }
        return lines
      },
      key: () => false,
    })
    const close = t.close
    t.el.append(el)
    t.close = () => { el.remove(); close() }
    t.over.screen.onKey(() => t.close?.())
    t.over.el.addEventListener('pointerdown', () => t.close?.())
    return done
  }
  const levels = (count) => {
    const real = sound?.()
    if (real?.length) return Array.from({ length: count }, (_, n) => (real[Math.floor(n / count * real.length)] ?? 0) / 100)
    const now = performance.now() / 1000
    return Array.from({ length: count }, (_, n) => Math.abs(Math.sin(now * (1.7 + n % 5 * 0.31) + n * 1.3) * Math.cos(now * 0.9 + n * 0.41)) * (1 - n / count * 0.45))
  }
  const soundLines = (t, playing, width, high) => {
    const steps = [...(t.look.soundLetters || '▁▂▃▄▅▆▇█')], bars = levels(Math.floor(width / 2)).map((v) => playing ? v * high * steps.length : 0)
    return Array.from({ length: high }, (_, row) => {
      const floor = (high - 1 - row) * steps.length
      return ink(t.look.accent, bars.map((v) => v <= floor ? row === high - 1 ? steps[0] + ' ' : '  ' : steps[Math.min(steps.length - 1, Math.floor(v - floor))] + ' ').join(''))
    })
  }
  /** What is playing, asked for only now and then. */
  const watcher = (t) => {
    let now = null, when = 0, asking = false
    return () => {
      if (!asking && performance.now() - when > 500) { asking = true; t.ask('now').then((n) => { now = n; when = performance.now(); asking = false }) }
      if (!now) return null
      const on = now.state === 'Playing'
      return { ...now, on, time: Math.min(now.length || 1e9, now.time + (on ? (performance.now() - when) / 1000 : 0)) }
    }
  }
  const centered = (lines, cols, rows) => [...Array(Math.max(0, Math.floor((rows - lines.length) / 2))).fill(''), ...lines.map((l) => ' '.repeat(Math.max(0, Math.floor((cols - long(l)) / 2))) + l)]
  const nowLines = (t, now, width) => {
    if (!now?.song) return [dim('nothing playing')]
    const side = Math.max(4, Math.min(t.look.barWide, width - 16))
    return [bold(cut(clean(now.song.title), width)), dim(cut(clean(now.song.artist), width)), '', `${now.on === false || now.state !== 'Playing' ? '‖' : '▶'} ${time(now.time)} ${progress(t, now.time / (now.length || 1), side)} ${time(now.length)}`]
  }
  /** The whole player as text: lists, the cover, the words being sung and the sound. */
  const player = async (t) => {
    const tabs = ['search', 'liked', 'recent', 'queue'], names = ['search', 'liked', 'recent', 'up next'], seen = watcher(t)
    let tab = t.last && tabs.includes(t.last.list) ? tabs.indexOf(t.last.list) : 0, rows = [], more = false, at = 0, top = 0, typing = null, note = '', high = 10, song = null, words = null, cover = null, first = 0
    const load = async () => { const r = await t.ask('list', { list: tabs[tab] }); rows = r?.rows ?? []; more = tab === 0 && r?.more; at = Math.max(0, Math.min(at, rows.length - 1)) }
    const search = async (text) => { note = 'searching…'; tab = 0; const r = await t.ask('search', { text }); rows = r?.rows ?? []; more = r?.more; at = top = 0; note = r?.note ?? '' }
    const act = (name, ...rest) => t.ask('act', { words: [name, ...rest.map(String)] })
    const HINTS = phone ? [['/', '/ search'], ['b', '|<'], [' ', 'play'], ['n', '>|'], ['m', 'more'], ['f', 'like'], ['a', 'add'], ['l', 'lyrics'], ['-', 'vol -'], ['+', 'vol +'], ['q', 'close']]
      : [['\r', 'enter play'], ['a', 'a add'], ['f', 'f like'], [' ', 'space pause'], ['n', 'n next'], ['b', 'b back'], ['', '← → seek'], ['', '+ − volume'], ['/', '/ search'], ['m', 'm more'], ['l', 'l lyrics'], ['q', 'q close']]
    let hints = [], hintsAt = 0
    /** The keys, in as many rows as they need. Each can be clicked. */
    const keysIn = (cols) => {
      const gap = phone ? '  ' : ' · ', rows = [[]]
      let x = 0
      for (const [key, name] of HINTS) {
        if (x && x + long(name) > cols) { if (!phone) break; rows.push([]); x = 0 }
        rows.at(-1).push({ key, name, from: x, to: x + long(name) })
        x += long(name) + gap.length
      }
      hints = rows
      return rows.map((r) => (phone ? (l) => l : dim)(r.map((h) => phone ? turned(h.name) : h.name).join(gap)))
    }
    const pick = (how) => rows[at] && t.ask('song', { list: tabs[tab], at, do: how })
    await program(t, {
      every: 125,
      start: load,
      draw: async (cols, rowsHigh) => {
        const now = seen(), side = cols > 88 ? Math.min(t.look.artWide, Math.floor(cols / 3)) : 0
        if (now?.song && now.song.id !== song) {
          song = now.song.id
          cover = words = null
          if (side) picture(t, now.song.art, side).then((c) => { cover = c })
          t.ask('lyrics').then((l) => { words = l })
          if (tab === 3) load()
        }
        const below = keysIn(cols - 1), width = cols - (side ? side + 2 : 0), line = words?.lines?.findLast?.((l) => l[0] <= (now?.time ?? 0) + 0.2)?.[1] ?? ''
        high = Math.max(3, rowsHigh - 9 - below.length)
        if (at < top) top = at
        if (at >= top + high) top = at - high + 1
        const bar = names.map((n, i) => i === tab ? turned(` ${i + 1} ${n} `) : dim(` ${i + 1} ${n} `)).join(' ')
        const list = songLines(t, rows.slice(top, top + high), width - 4, top, song).map((l, n) => top + n === at ? turned(bare(l)) : l)
        while (list.length < high) list.push('')
        first = 2
        const left = [bar, ...box(t, typing !== null ? `search: ${typing}▏` : names[tab], rows.length ? list : [dim(note || (tab ? 'nothing here yet' : 'press / and type what to look for')), ...list.slice(1)], width, more ? 'm searches more' : rows.length ? `${at + 1} of ${rows.length}` : '')]
        const right = [...(cover ?? Array(Math.round(side / 2)).fill('')), '', ...soundLines(t, now?.on, side, 3)]
        const all = [...(side ? beside(left, ['', ...right], width + 2) : left), '', ...nowLines(t, now, cols - 1).filter((l) => l !== ''), ink(t.look.accent, cut(clean(line), cols - 1))]
        hintsAt = all.length
        return [...all, ...below]
      },
      hint: (x, y) => hints[y - hintsAt]?.find((h) => x >= h.from && x < h.to)?.key,
      key: async (k) => {
        if (typing !== null) {
          if (k === 'enter') { const text = typing; typing = null; if (phone) document.activeElement?.blur(); if (text.trim()) search(text) } else if (k === 'escape') typing = null
          else if (k === 'backspace') typing = [...typing].slice(0, -1).join('')
          else if (![...k].some((c) => c < ' ')) typing += k.length > 1 && KEYS[k] === undefined && ['up', 'down', 'left', 'right', 'tab', 'home', 'end', 'pageup', 'pagedown'].includes(k) ? '' : k
          return true
        }
        const now = seen()
        if (/^[1-4]$/.test(k)) { tab = k - 1; at = top = 0; note = ''; await load() } else if (k === 'tab') { tab = (tab + 1) % 4; at = top = 0; await load() }
        else if (k === 'down' || k === 'j') at = Math.min(rows.length - 1, at + 1)
        else if (k === 'up' || k === 'k') at = Math.max(0, at - 1)
        else if (k === 'pagedown') at = Math.min(rows.length - 1, at + high)
        else if (k === 'pageup') at = Math.max(0, at - high)
        else if (k === 'home' || k === 'g') at = 0
        else if (k === 'end' || k === 'G') at = Math.max(0, rows.length - 1)
        else if (k === 'enter') await pick('play')
        else if (k === 'a') await pick('add')
        else if (k === 'f') { await pick('like'); await load() }
        else if (k === '/' || k === 's') { tab = 0; typing = '' }
        else if (k === 'm' && more) { note = 'searching…'; const r = await t.ask('more'); rows = r?.rows ?? rows; more = r?.more }
        else if (k === ' ') act('play')
        else if (k === 'n') act('next')
        else if (k === 'b') act('back')
        else if (k === 'left' || k === 'right') t.ask('seek', { to: (now?.time ?? 0) + (k === 'left' ? -10 : 10) })
        else if (k === '+' || k === '=' || k === '-') t.ask('volume', { to: (now?.volume ?? 50) + (k === '-' ? -5 : 5) })
        else if (k === 'l') { run(t, ['lyrics']); return true } else return false
        return true
      },
      click: async (x, y) => {
        if (y === 0) { let end = 0; for (let i = 0; i < 4; i++) { end += names[i].length + 5; if (x < end) { tab = i; at = top = 0; return load() } } }
        const row = top + y - first
        if (y < first || row >= rows.length || row >= top + high) return
        if (row === at) return pick('play')
        at = row
      },
    })
  }
  const lyrics = async (t) => {
    const seen = watcher(t)
    let song, words, shift = 0
    await program(t, {
      draw: (cols, rows) => {
        const now = seen()
        if (now && !now.song) return centered([dim('nothing playing')], cols, rows)
        if (now?.song && now.song.id !== song) { song = now.song.id; words = null; t.ask('lyrics').then((l) => { words = l }) }
        if (!words) return centered([dim('looking for lyrics')], cols, rows)
        if (words.missing || !words.lines?.length) return centered([dim(words.missing || 'no lyrics for this song')], cols, rows)
        const at = words.lines.findLastIndex((l) => l[0] <= now.time + 0.2 + shift), middle = Math.floor((rows - 2) / 2), letters = at >= 0 && t.look.banner ? big(clean(words.lines[at][1]), cols - 2) : null
        const line = (n) => clean(words.lines[n]?.[1] ?? ''), middleLines = letters ? letters.map((l) => ink(t.look.accent, l)) : [bold(ink(t.look.accent, cut(line(at), cols - 2)))]
        const far = (n) => { const text = cut(line(n), cols - 2); return Math.abs(n - at) > 3 ? dim(text) : text }
        const above = Math.max(0, middle - 1), out = []
        for (let n = above; n > 0; n--) out.push(far(at - n))
        out.push(...middleLines)
        for (let n = 1; out.length < rows - 2; n++) out.push(far(at + n))
        return [...out.map((l) => ' '.repeat(Math.max(0, Math.floor((cols - long(l)) / 2))) + l), '', dim(cut(`${clean(now.song.title)} · [ and ] move the words${shift ? ` (${shift.toFixed(1)} s)` : ''} · space pause · ${phone ? 'tap to close' : 'q close'}`, cols - 1))]
      },
      key: async (k) => { if (k === '[') shift -= 0.5; else if (k === ']') shift += 0.5; else if (k === ' ') t.ask('act', { words: ['play'] }); else return false; return true },
    })
  }

  // MARK: The words

  /** The phone app has no use for some words. */
  const known = (t, name) => COMMANDS[name] && !t.look.lacks?.includes(name)
  const pairs = (t, rows, width) => rows.flatMap(([a, b]) => width < 60 ? long(a) + long(b) + 5 <= width ? `  ${ink(t.look.accent, a)}  ${dim(b)}` : [`  ${ink(t.look.accent, cut(a, width - 3))}`, `    ${dim(cut(b, width - 5))}`] : `  ${ink(t.look.accent, fit(a, 27))} ${dim(cut(b, Math.max(10, width - 31)))}`)
  const HELP = [
    ['music', [['search a song', 'YouTube Music and SoundCloud, fans\' uploads too'], ['more', 'search more of the same'], ['play 3', 'a song from the last list, or play and pause'], ['play a song', 'search and play the first one'], ['next · back · seek 1:30', ''], ['vol 70 · mute', ''], ['shuffle · repeat', ''], ['queue · liked · recent', 'your lists. add 3 and like 3 work in all of them'], ['now · cover · lyrics', 'what plays, as text'], ['sleepin 30', 'stops the music in 30 minutes']]],
    ['fills the terminal', [['player', 'everything at once, with keys'], ['bars · clock · gauges', ''], ['matrix pipes bonsai stars', ''], ['fire life fish donut maze', 'any key closes them']]],
    ['make it yours', [['conf', 'every setting there is, in text'], ['conf corners', 'finds settings'], ['conf theme.radius 4', 'changes one'], ['theme · scheme · looks', 'colours, with a name after it'], ['desktop · moves · setup', 'also with a name'], ['mood · page · undo', ''], ['add clock', 'a widget next to the terminal. widgets lists them'], ['alone', 'only the terminal, or everything'], ['customise', phone ? 'the editor with buttons' : 'the editor with buttons (Ctrl+Shift+E)'], ['words', 'your own words']]],
    ['more', [['fetch · cal · banner hi · neko', ''], ...(phone ? [['clear', ''], ['ls cp mv rm mkdir cat', 'files, in insomniac\'s own folder'], ['grep sed awk sort tar', 'and many more. commands lists them all'], ['curl · ssh · ping · dig', 'the internet'], ['liked | grep love', 'pipes work, and so do > and >>']] : [['clear', 'and everything else your computer\'s terminal knows']])]],
  ]
  const helped = (t) => HELP.map(([title, rows]) => [title, rows.map(([a, b]) => [a.split(' · ').filter((w) => !t.look.lacks?.includes(w.split(' ')[0])).join(' · '), b]).filter(([a]) => a)])
  const named = (what, act) => async (t, args) => {
    const names = await t.ask('names', { of: what }) ?? [], name = args.join(' ')
    if (!name) return [...heading(t, what, t.width), ...columns(names, t.width), '', dim(`${what} and a name puts it on`)].join('\n')
    const found = names.find((n) => n.toLowerCase() === name.toLowerCase()) ?? names.find((n) => n.toLowerCase().startsWith(name.toLowerCase()))
    if (!found) return `there is no ${what} called ${name}`
    const wrong = await t.ask('act', { words: [act ?? what, found] })
    return wrong || `${what}: ${ink(t.look.accent, found)}`
  }
  const columns = (names, width) => {
    const wide = Math.max(8, ...names.map(long)) + 2, count = Math.max(1, Math.floor(width / wide)), rows = Math.ceil(names.length / count)
    return Array.from({ length: rows }, (_, y) => Array.from({ length: count }, (_, x) => fit(names[y + x * rows] ?? '', wide)).join(''))
  }
  const simple = (...words) => async (t, args) => await t.ask('act', { words: [...words, ...args] }) || ''
  const list = (which, title) => async (t) => { const r = await t.ask('list', { list: which }); return showList(t, title, r?.rows ?? [], { list: which }) }
  const seconds = (text) => String(text).split(':').reduce((n, p) => n * 60 + (parseFloat(p) || 0), 0)
  const COMMANDS = {
    help: async (t) => {
      const two = t.width > 110, width = two ? Math.floor(t.width / 2) - 1 : t.width, part = (from, to) => helped(t).slice(from, to).flatMap(([title, rows]) => ['', bold(title), ...pairs(t, rows, width)])
      return [...heading(t, 'insomniac', t.width), ...(two ? beside(part(0, 2), part(2), width + 1) : part(0))].join('\n')
    },
    hello: async (t) => {
      if (t.look.greeting) return (await t.ask('fill', { text: t.look.greeting })) ?? t.look.greeting
      return ['', ...heading(t, 'insomniac', t.width), '', `type ${ink(t.look.accent, 'search')} and a song, ${ink(t.look.accent, 'player')} for everything at once,`, `${ink(t.look.accent, 'customise')} for the options, or ${ink(t.look.accent, 'help')}.`, ''].join('\n')
    },
    search: async (t, args) => {
      if (!args.length) return 'search what? like: search molchat doma'
      const r = await t.ask('search', { text: args.join(' ') })
      return showList(t, args.join(' '), r?.rows ?? [], { list: 'search', note: r?.note || (r?.more ? 'play 1 plays it · more searches more' : 'play 1 plays it') })
    },
    more: async (t) => {
      const last = t.last
      if (last && last.shown < last.rows.length) return showList(t, last.title, last.rows, { list: last.list, from: last.shown, note: last.list === 'search' ? 'more searches more' : '' })
      if (last && last.list !== 'search') return 'that was everything'
      const r = await t.ask('more')
      if (!r?.rows?.length) return 'search for something first'
      return r.rows.length <= r.from ? 'that was everything' : showList(t, last?.title ?? 'more', r.rows, { list: 'search', from: r.from, note: r.more ? 'more searches more' : 'that was everything' })
    },
    found: list('search', 'found'), liked: list('liked', 'liked'), recent: list('recent', 'recent'), queue: list('queue', 'up next'),
    play: async (t, args) => {
      if (!args.length) return simple('play')(t, [])
      if (/^\d+$/.test(args[0]) && args.length === 1) return pickSong(t, args[0], 'play', '▶ ')
      const r = await t.ask('search', { text: args.join(' ') })
      if (!r?.rows?.length) return r?.note || 'nothing found'
      t.last = { list: 'search', rows: r.rows }
      return pickSong(t, 1, 'play', '▶ ')
    },
    add: async (t, args) => {
      if (/^\d+$/.test(args[0] ?? '')) return pickSong(t, args[0], 'add', '+ ')
      if (!args.length) return 'add 3 puts a song up next, add clock puts a widget next to the terminal'
      return await t.ask('add', { kind: args[0] }) ? `${args[0]} added` : `there is no widget called ${args[0]}. widgets lists them`
    },
    like: async (t, args) => args.length ? pickSong(t, args[0], 'like', '♥ ') : simple('like')(t, []),
    pause: simple('play'), next: simple('next'), back: simple('back'), mute: simple('mute'), shuffle: simple('shuffle'), repeat: simple('repeat'), surprise: simple('surprise'), undo: simple('undo'), sleepin: (t, a) => simple('sleep')(t, a.length ? a : ['30']), act: simple(),
    vol: async (t, args) => {
      if (args.length) await t.ask('volume', { to: parseFloat(args[0]) || 0 })
      const now = await t.ask('now')
      return `${progress(t, now.volume / 100, Math.min(t.look.barWide, t.width - 8))} ${Math.round(now.volume)}`
    },
    seek: async (t, args) => { await t.ask('seek', { to: seconds(args[0] ?? 0) }); return '' },
    now: async (t) => {
      const now = await t.ask('now')
      if (!now?.song) return dim('nothing playing')
      const width = Math.round(Math.min(t.look.artWide, t.width / 2.5)), art = t.width > 60 && t.look.listArt !== 'none' ? await picture(t, now.song.art, width) : null, room = t.width - (art ? width + 2 : 0)
      const about = [...(t.look.banner && big(clean(now.song.title), room) || []).map((l) => ink(t.look.accent, l)), ...nowLines(t, now, room), '', dim(`volume ${Math.round(now.volume)}${now.shuffle ? ' · shuffled' : ''}${now.repeat !== 'Off' ? ` · repeats ${now.repeat.toLowerCase()}` : ''} · ${place[now.playing] ?? ''}`)]
      return (art ? beside(art, about, width + 2) : about).join('\n')
    },
    cover: async (t, args) => {
      const now = await t.ask('now')
      return (await picture(t, now?.song?.art, Math.max(6, Math.min(t.width, parseInt(args[0]) || t.look.artWide * 2))))?.join('\n') ?? dim('no cover')
    },
    lyrics, player: player, bars: async (t) => { const seen = watcher(t); await program(t, { every: 33, draw: (c, r) => soundLines(t, seen()?.on, c, r) }) },
    clock: async (t) => program(t, { every: 500, draw: (c, r) => { const now = new Date(), text = now.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }); return centered([...(big(text, c) ?? [text]).map((l) => ink(t.look.accent, l)), '', dim(now.toLocaleDateString([], { weekday: 'long', day: 'numeric', month: 'long' }))], c, r) } }),
    gauges: async (t) => {
      let text = ''
      await program(t, { every: 1000, draw: async (c, r) => {
        text = await t.ask('fill', { text: '{cpu}\n{memory}\n{disk}\n{battery}' }) ?? text
        const wide = Math.min(t.look.barWide, c - 34)
        return centered(text.split('\n').map((v, n) => { const nums = (v.match(/[\d.]+/g) ?? []).map(Number), part = v.includes('%') ? nums[0] / 100 : nums.length > 1 ? nums[0] / nums[1] : 1; return `${fit(['processor', 'memory', 'disk', 'battery'][n], 10)} ${progress(t, part, wide)} ${fit(v, 18)}` }), c, r)
      } })
    },
    fetch: async (t) => {
      const f = await t.ask('facts'), art = (f?.art ?? '').split('\n'), width = Math.max(0, ...art.map(long)) + 3
      const facts = (f?.facts ?? '').split('\n').map((l) => l.replace(/^(\S+)(\s+)/, (_, a, b) => ink(t.look.accent, bold(a)) + b)), dots = [0, 8].map((n) => Array.from({ length: 8 }, (_, i) => `${E}48;5;${n + i}m   `).join('') + `${E}0m`)
      return beside(art.map((l) => ink(t.look.accent, l)), [...facts, '', ...dots].map((l) => cut(bare(l), 1e3) === bare(l) ? l : l), width).join('\n')
    },
    cal: async (t) => {
      const now = new Date(), first = new Date(now.getFullYear(), now.getMonth(), 1), skip = (first.getDay() + 6) % 7, days = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
      const cells = [...Array(skip).fill('  '), ...Array.from({ length: days }, (_, d) => d + 1 === now.getDate() ? turned(String(d + 1).padStart(2)) : String(d + 1).padStart(2))], rows = []
      while (cells.length) rows.push(cells.splice(0, 7).join(' '))
      return box(t, now.toLocaleDateString([], { month: 'long', year: 'numeric' }), [dim('mo tu we th fr sa su'), ...rows], 24).join('\n')
    },
    banner: async (t, args) => (big(args.join(' ') || 'insomniac', t.width) ?? [args.join(' ')]).map((l) => ink(t.look.accent, l)).join('\n'),
    neko: async (t, args) => { const says = args.join(' ') || ['meow', 'mrrp', 'you should sleep', 'play something', '...'][Math.floor(Math.random() * 5)]; return [` ${'_'.repeat(long(says) + 2)}`, `< ${says} >`, ` ${'-'.repeat(long(says) + 2)}`, '   \\', '    \\  /\\_/\\', '      ( o.o )  ___', '       > ^ <__/  /', '      /  |    __/', '     (___|___/'].map((l) => ink(t.look.accent, l)).join('\n') },
    theme: named('theme'), scheme: named('scheme'), looks: named('looks', 'rice'), desktop: named('desktop'), moves: named('moves'), setup: named('setup'), mood: named('mood'),
    pages: async (t) => (await t.ask('names', { of: 'page' }) ?? []).map((n, i) => `${ink(t.look.accent, String(i + 1))} ${clean(n)}`).join('\n'),
    page: async (t, args) => { const names = await t.ask('names', { of: 'page' }) ?? [], n = parseInt(args[0]) || names.findIndex((n) => n.toLowerCase() === args.join(' ').toLowerCase()) + 1; return n ? await t.ask('act', { words: ['page', String(n)] }) || '' : COMMANDS.pages(t) },
    widgets: async (t) => [...columns(await t.ask('names', { of: 'widget' }) ?? [], t.width), '', dim('add and a name puts one on the page')].join('\n'),
    conf: async (t, args) => {
      if (args.length > 1 && args[0].includes('.')) {
        const value = args.slice(1).join(' ').replace(/^= ?/, ''), r = await t.ask('set', { path: args[0], value })
        return r?.wrong ? r.wrong : `${args[0]} = ${ink(t.look.accent, clean(r.value))} ${dim(`(was ${clean(r.before)}, undo brings it back)`)}`
      }
      const r = await t.ask('settings', { find: args.join(' '), most: t.plain ? 9999 : Math.max(8, t.term.rows - (args.length ? 4 : 9)) })
      if (!r?.count) return 'no setting is called that'
      const width = t.width - 4, lines = r.rows.map((e) => `${ink(t.look.accent, cut(e.path, Math.floor(width * 0.44)))} = ${cut(clean(e.value), Math.floor(width * 0.2))}  ${dim(cut(e.choices.length ? `${clean(e.label)}: ${e.choices.join(' ')}` : clean(e.label) + (e.range ? ` (${e.range.join(' to ')})` : ''), Math.max(8, width - Math.min(long(e.path), Math.floor(width * 0.44)) - Math.min(long(e.value), Math.floor(width * 0.2)) - 6)))}`)
      return [...(args.length ? [] : [...heading(t, 'settings', t.width), '']), ...box(t, args.join(' ') || 'everything', lines, t.width, r.count > r.rows.length ? `${r.count - r.rows.length} more, add a word to find them` : `${r.count}`), dim('conf, a name and a value changes one: conf theme.radius 4')].join('\n')
    },
    customise: async (t) => { await t.ask('customise'); return '' },
    alone: async (t) => await t.ask('alone') ? 'only the terminal now. alone again brings the rest back' : 'the rest is back',
    commands: async (t) => t.look.tools?.length ? [...columns(t.look.tools, t.width), '', dim('a word and --help often says more')].join('\n') : 'your own shell knows them',
    words: async (t) => [...pairs(t, [...own(t)].map(([a, b]) => [a, b]), t.width), '', dim('your own words are under customise, one on each line: np = now')].join('\n'),
    sources: async (t) => 'search looks on YouTube Music and SoundCloud. conf habits. shows how to change that',
  }
  for (const [name, kind] of Object.entries({ matrix: 'letters', pipes: 'pipes', bonsai: 'bonsai', stars: 'stars', fire: 'fire', life: 'life', fish: 'fish', donut: 'donut', maze: 'maze' })) COMMANDS[name] = async (t) => { toy(t, kind) }
  COMMANDS['insomniac-help'] = COMMANDS.help
  const pickSong = async (t, n, how, sign) => {
    const last = t.last ?? { list: 'search' }, s = await t.ask('song', { list: last.list, at: n - 1, do: how })
    return s ? `${ink(t.look.accent, sign)}${clean(s.title)} ${dim(clean(s.artist))}` : `there is no song ${n} in the last list`
  }
  const own = (t) => new Map((t.look.myWords || '').split('\n').map((l) => l.split('=').map((p) => p.trim())).filter(([a, b]) => /^[\w-]+$/.test(a ?? '') && COMMANDS[(b ?? '').split(' ')[0]]))
  const split = (line) => [...line.matchAll(/"([^"]*)"|'([^']*)'|(\S+)/g)].map((m) => m[1] ?? m[2] ?? m[3])
  /** "a | b; c && d" in its steps, and what has to have happened before each. A single quote in a song's name is only a quote when it is closed. */
  const steps = (line) => {
    const out = []
    let now = '', quote = '', after = ';', turn = -1
    const end = (then) => { if (now.trim()) out.push({ line: now.trimEnd(), turn, after }); now = ''; turn = -1; after = then }
    for (let i = 0; i < line.length; i++) {
      const c = line[i]
      if (quote) { now += c; if (c === quote) quote = ''; else if (c === '\\' && quote === '"') now += line[++i] ?? '' }
      else if (c === '\\') now += c + (line[++i] ?? '')
      else if ((c === '"' || c === "'") && line.indexOf(c, i + 1) > 0) { quote = c; now += c }
      else if (c === ';') end(';')
      else if ((c === '&' || c === '|') && line[i + 1] === c) { i++; end(c) }
      else if (c !== ' ' || now) { if (turn < 0 && (c === '|' || c === '>')) turn = now.length; now += c }
    }
    end(';')
    return out
  }
  /** Text to show, or nothing when a program took the screen. */
  const run = async (t, words) => {
    const mine = own(t).get(words[0])
    if (mine) words = [...split(mine), ...words.slice(1)]
    const command = known(t, words[0]) && COMMANDS[words[0]]
    if (!command) return null
    try { return await command(t, words.slice(1)) ?? '' } catch (e) { return `that did not work: ${clean(e?.message ?? e)}` }
  }

  // MARK: The terminal itself

  const options = (l) => {
    const clear = '#00000000', names = ['black', 'red', 'green', 'yellow', 'blue', 'magenta', 'cyan', 'white', 'brightBlack', 'brightRed', 'brightGreen', 'brightYellow', 'brightBlue', 'brightMagenta', 'brightCyan', 'brightWhite']
    return {
      fontFamily: l.family, fontSize: l.size, fontWeight: String(Math.round(l.thick)), fontWeightBold: String(Math.round(l.bold)), lineHeight: l.high, letterSpacing: l.spacing, scrollback: Math.round(l.scrollback),
      cursorStyle: l.cursor, cursorBlink: l.cursorBlink, allowTransparency: true, allowProposedApi: true, macOptionIsMeta: true, drawBoldTextInBrightColors: false, minimumContrastRatio: 1,
      theme: { ...Object.fromEntries(names.map((n, i) => [n, l.colors[i]])), foreground: l.ink, background: clear, cursor: l.cursorColor ?? l.accent, cursorAccent: l.paper ?? l.colors[0], selectionBackground: l.chosen ?? `${l.accent.slice(0, 7)}55` },
    }
  }
  const measure = (term, el, l) => {
    const cell = term._core?._renderService?.dimensions?.css?.cell
    if (!cell?.width || !cell.height || !el.clientWidth) return false
    const cols = Math.max(2, Math.floor((el.clientWidth - l.space * 2) / cell.width)), rows = Math.max(1, Math.floor((el.clientHeight - l.space * 2) / cell.height))
    if (cols === term.cols && rows === term.rows) return false
    term.resize(cols, rows)
    return true
  }
  /** False keeps a key away from the terminal. */
  const shortcuts = (t, term, e) => {
    if (e.type !== 'keydown') return true
    const ctrl = e.ctrlKey || e.metaKey, key = e.key.toLowerCase()
    if (ctrl && e.shiftKey && key === 'e') { e.preventDefault(); e.stopPropagation(); t.ask('customise'); return false }
    if (ctrl && key === 'c' && term.hasSelection() && !e.altKey) { document.execCommand('copy'); term.clearSelection(); return false }
    if (ctrl && key === 'v' && !e.altKey) return false
    return true
  }

  class Term {
    constructor(el, id) {
      Object.assign(this, { el, id, asked: new Map(), count: 0, history: [], line: '', at: 0, look: JSON.parse(el.dataset.look) })
      this.start()
    }
    post(message) { post({ term: this.id, ...message }) }
    ask(what, withWhat = {}) { const n = ++this.count; this.post({ ask: n, what, with: withWhat }); return new Promise((r) => this.asked.set(n, r)) }
    get width() { return Math.max(20, this.term.cols - 1) }
    async start() {
      const l = this.look, family = l.family.split(',')[0]
      // Letters are measured once, so the font has to be there first.
      await Promise.race([Promise.all([l.thick, l.bold].flatMap((w) => ['a', 'я', '─█'].map((s) => document.fonts.load(`${Math.round(w)} ${l.size}px ${family}`, s)))).catch(() => {}), pause(3000)])
      this.sheet = Object.assign(document.createElement('div'), { className: 'terminal-sheet' })
      this.el.append(this.sheet)
      const term = this.term = new Terminal(options(l))
      term.open(this.sheet)
      term.attachCustomKeyEventHandler((e) => shortcuts(this, term, e))
      term.onData((d) => this.typed(phone?.typed(d) ?? d))
      term.onSelectionChange(() => { if (this.look.copies && term.hasSelection()) { clearTimeout(this.copying); this.copying = setTimeout(() => document.execCommand('copy'), 250) } })
      term.parser.registerOscHandler(7777, (text) => { this.ordered(text); return true })
      term.registerLinkProvider({ provideLinks: (y, done) => done(this.links(y)) })
      this.wear()
      this.watch = new ResizeObserver(() => this.sized())
      this.watch.observe(this.el)
      for (let n = 0; n < 40 && !measure(term, this.sheet, this.look); n++) { if (term.cols !== 80) break; await pause(25) }
      this.post({ open: [term.cols, term.rows] })
      if (!phone && (!document.activeElement || document.activeElement === document.body)) term.focus()
    }
    sized() { clearTimeout(this.sizing); this.sizing = setTimeout(() => { if (this.term && measure(this.term, this.sheet, this.look)) this.post({ size: [this.term.cols, this.term.rows] }) }, 60) }
    wear() {
      const l = this.look
      Object.assign(this.term.options, options(l))
      this.el.style.cssText = `--term-space: ${l.space}px; --term-paper: ${l.paper ?? 'transparent'}; --term-glow: ${l.glow > 0 ? `0 0 ${l.glow}px ${l.glowColor ?? 'currentColor'}` : 'none'};`
      this.sized()
    }
    /** The same terminal on another page or in another place. */
    seen(el) {
      if (el !== this.el) { this.watch?.unobserve(this.el); this.watch?.observe(el); this.el = el; if (this.sheet) el.append(this.sheet); if (this.over) el.append(this.over.el); if (this.term) this.wear(); if (document.activeElement === document.body) (this.over?.screen ?? this.term)?.focus() }
      if (this.said !== el.dataset.look) { this.said = el.dataset.look; this.look = JSON.parse(el.dataset.look); if (this.term) this.wear() }
    }
    links(y) {
      const text = this.term.buffer.active.getLine(y - 1)?.translateToString(true) ?? '', n = Number(text.match(/(?:^|\s)(\d{1,4}) +\S/)?.[1]), song = this.last?.rows?.[n - 1]
      if (!song || !text.includes(clean(song.title).slice(0, 10))) return undefined
      const x = text.search(/\d/) + 1
      return [{ range: { start: { x, y }, end: { x: this.term.cols, y } }, text, activate: () => this.order(`play ${n}`) }]
    }
    order(line) { if (this.own) { this.line = line; this.at = line.length; this.typed('\r') } else this.post({ typed: `${line}\r` }) }
    print(text) { this.term.write(text.replace(/\r?\n/g, '\r\n')) }

    say(what) {
      if (what.data) {
        const bytes = Uint8Array.from(atob(what.data), (c) => c.charCodeAt(0))
        this.term.write(bytes, () => this.post({ drawn: bytes.length }))
      } else if (what.started) {
        this.own = this.ended = false
        this.begin(what.words)
      } else if ('done' in what) {
        if (what.where) this.where = what.where
        // Everything it wrote has to be on the screen before the next prompt.
        this.term.write('', () => { const done = this.running; this.running = null; done?.(what.done) })
      } else if (what.own) {
        this.own = true
        if (what.where) this.where = what.where
        this.term.options.convertEol = true
        if (what.why) this.print(`${what.why}\n`)
        this.begin()
      } else if (what.ended) {
        this.ended = true
        this.busy = false
        this.close?.()
        this.print(`\n${dim('the shell is closed. enter opens a new one')}\n`)
      }
    }
    /** What the user wants to see first. It never goes to the computer's shell unless it is one of our own words. */
    async begin(inShell) {
      const words = split(this.look.starts || '')
      const known = words.length && (COMMANDS[words[0]] || own(this).has(words[0])) && !/[^\w .:=#%-]/.test(this.look.starts.replace(/["']/g, ''))
      if (this.own) { if (known || this.look.tools && words.length) { this.busy = true; await this.obey(this.look.starts); this.busy = false } return this.prompt() }
      if (known && inShell) this.post({ typed: `${this.look.starts}\r` })
    }
    /** One of our words was used in the shell. */
    async ordered(text) {
      const [, key, rest] = text.match(/^(\w+);([^]*)$/) ?? []
      if (!key || this.busy) return
      const n = ++this.count
      const right = await new Promise((r) => { this.asked.set(n, r); this.post({ key, check: n }) })
      if (!right) return
      let words
      if (rest.startsWith('raw:')) words = split(rest.slice(4))
      else { try { words = new TextDecoder().decode(Uint8Array.from(atob(rest), (c) => c.charCodeAt(0))).split('\x1f') } catch { words = [] } if (words.at(-1) === '') words.pop() }
      this.plain = words[0] === '--plain'
      if (this.plain) words.shift()
      if (words[0] === 'insomniac') words.shift()
      this.busy = true
      this.cancel = null
      const mine = this.turn = Symbol()
      const out = await Promise.race([run(this, words.length ? words : ['help']), new Promise((r) => { this.cancel = () => r('') })])
      if (this.turn !== mine) return
      this.busy = false
      const answer = out === null ? `insomniac does not know ${clean(words[0])}. try help` : out
      this.post({ reply: answer && (this.plain ? `${bare(answer)}\n` : `${answer}${E}0m\n`) })
      this.plain = false
    }
    typed(d) {
      if (this.ended) { if (d === '\r') { this.ended = false; this.post({ open: [this.term.cols, this.term.rows] }) } return }
      if (this.running) return this.fed(d)
      if (this.busy) { if (d === '\x03') this.cancel?.(); return }
      if (!this.own) return this.post({ typed: d })
      this.edit(d)
    }

    // A small shell of our own, where there is no other.

    /** What is typed while one of the Unix tools runs. */
    fed(d) {
      if (d === '\x03') { this.print('^C\n'); this.fedLine = ''; return this.post({ stop: true }) }
      // These have a computer at the other end that answers every key itself.
      if (this.raw) return this.post({ typed: d })
      const line = this.fedLine ?? '', b = this.term.buffer.active, before = b.getLine(b.baseY + b.cursorY)?.translateToString(true) ?? ''
      if (!line) this.hush = /(password|passphrase|passcode|pin)[^:]*:\s*$/i.test(before)
      if (d === '\x04') return line ? undefined : this.post({ end: true })
      if (d === '\r') { this.fedLine = ''; this.print('\n'); return this.post({ typed: `${line}\n` }) }
      if (d === '\x7f') { if (line) { this.fedLine = [...line].slice(0, -1).join(''); if (!this.hush) { const w = wide([...line].at(-1)); this.term.write('\b'.repeat(w) + ' '.repeat(w) + '\b'.repeat(w)) } } return }
      if (d.startsWith('\x1b')) return
      const text = d.replace(/\r\n?/g, '\n'), last = text.lastIndexOf('\n')
      if (!this.hush) this.print(clean(text.replace(/\n/g, '\u2028')).replace(/\u2028/g, '\n'))
      if (last >= 0) this.post({ typed: line + text.slice(0, last + 1) })
      this.fedLine = last >= 0 ? text.slice(last + 1) : line + text
    }
    unix(line) {
      this.raw = /^\s*(ssh|telnet)\s/.test(line)
      this.fedLine = ''
      return new Promise((r) => { this.running = r; this.post({ run: line, size: [this.term.cols, this.term.rows] }) })
    }
    /** One line, whoever's words are in it. */
    async obey(line) {
      let went = true
      for (const step of steps(line)) {
        if (step.after === '&' && !went || step.after === '|' && went) continue
        const first = step.turn < 0 ? step.line : step.line.slice(0, step.turn), words = split(first), mine = known(this, words[0]) || own(this).has(words[0])
        if (!mine && this.look.tools) { went = await this.unix(step.line) === 0; continue }
        const on = step.turn >= 0 && this.look.tools
        this.plain = on
        const out = await Promise.race([run(this, on ? words : split(step.line)), new Promise((r) => { this.cancel = () => r('') })])
        this.plain = false
        if (out === null) {
          const said = await this.ask('sh', { words: split(step.line), line: step.line })
          if (said?.where) this.where = said.where
          const text = said?.text ?? `insomniac does not know ${clean(words[0])}. try help`
          if (text) this.print(`${text}${E}0m\n`)
          went = false
        } else if (on) {
          const file = await this.ask('keep', { text: out ? `${bare(out)}\n` : '' })
          went = await this.unix(`cat ${file} ${step.line.slice(step.turn)}`) === 0
        } else { if (out) this.print(`${out}${E}0m\n`); went = true }
      }
    }

    async prompt() {
      const text = this.look.prompt || '{accent}❯ '
      const codes = { plain: 0, bold: 1, black: 30, red: 31, green: 32, yellow: 33, blue: 34, magenta: 35, cyan: 36, white: 37 }, now = new Date()
      const at = this.where || '~', known = { user: 'insomniac', computer: this.look.computer || 'here', path: at, folder: at.split('/').pop() || at, time: now.toTimeString().slice(0, 5) }
      const made = text.replace(/\{([^}]*)\}/g, (whole, name) => name === 'accent' ? `${E}38;2;${rgb(this.look.accent).join(';')}m` : name in codes ? `${E}${codes[name]}m` : name.startsWith('light ') && name.slice(6) in codes ? `${E}${codes[name.slice(6)] + 60}m` : known[name] ?? whole)
      if (this.term.buffer.active.cursorX) this.print('\n')
      const lines = clean(made.replace(/\x1b/g, '\u0001')).split('\n')
      this.sign = made.split('\n').at(-1) + `${E}0m`
      if (lines.length > 1 || made.includes('\n')) this.print(made.split('\n').slice(0, -1).join('\n') + '\n')
      this.line = ''
      this.at = 0
      this.redraw()
    }
    redraw() {
      const letters = [...this.line], before = long(this.sign) + long(letters.slice(0, this.at).join('')), cols = this.term.cols, whole = long(this.sign) + long(this.line), up = this.rows ?? 0
      this.term.write(`${up ? `${E}${up}A` : ''}\r${E}J${this.sign}${this.line}`)
      const end = Math.floor(Math.max(0, whole - 1) / cols), row = Math.floor(before / cols), full = whole > 0 && whole % cols === 0
      if (full) this.term.write('\r\n')
      const down = full ? end + 1 : end
      this.term.write(`${down > row ? `${E}${down - row}A` : ''}\r${before % cols ? `${E}${before % cols}C` : ''}`)
      this.rows = row
    }
    async edit(d) {
      const letters = [...this.line], put = (line, at) => { this.line = line; this.at = at; this.redraw() }
      const key = KEYS[d] ?? { '\x01': 'home', '\x05': 'end', '\x15': 'clear', '\x0c': 'wipe', '\x17': 'word', '\x0b': 'kill', '\x1b[3~': 'delete', '\x04': 'none' }[d]
      if (d === '\x03') { this.print('^C\n'); this.rows = 0; return this.prompt() }
      switch (key) {
        case 'left': return this.at && put(this.line, this.at - 1)
        case 'right': return this.at < letters.length && put(this.line, this.at + 1)
        case 'home': return put(this.line, 0)
        case 'end': return put(this.line, letters.length)
        case 'clear': return put(letters.slice(this.at).join(''), 0)
        case 'kill': return put(letters.slice(0, this.at).join(''), this.at)
        case 'word': { const kept = letters.slice(0, this.at).join('').replace(/\S+\s*$/, ''); return put(kept + letters.slice(this.at).join(''), [...kept].length) }
        case 'backspace': return this.at && put(letters.filter((_, n) => n !== this.at - 1).join(''), this.at - 1)
        case 'delete': return put(letters.filter((_, n) => n !== this.at).join(''), this.at)
        case 'wipe': this.term.write(`${E}2J${E}3J${E}H`); this.rows = 0; return this.redraw()
        case 'up': case 'down': {
          const to = Math.max(0, Math.min(this.history.length, (this.past ?? this.history.length) + (key === 'up' ? -1 : 1)))
          this.past = to
          const line = this.history[to] ?? ''
          return put(line, [...line].length)
        }
        case 'tab': {
          const start = letters.slice(0, this.at).join(''), from = start.search(/[^\s|;&>]*$/), word = start.slice(from), first = !/[^\s]/.test(start.slice(0, from)) || /[|;&]\s*$/.test(start.slice(0, from))
          let names = first ? [...new Set([...Object.keys(COMMANDS).filter((n) => known(this, n)), ...own(this).keys(), ...this.look.tools ?? [], 'clear', 'history'])].filter((n) => n.startsWith(word)).sort() : []
          if (this.look.tools && (!first || !names.length)) names = await this.ask('files', { word }) ?? []
          if (!names.length || !word && first) return
          // As far as all of them go.
          const same = names.reduce((a, b) => { let n = 0; while (n < a.length && a[n] === b[n]) n++; return a.slice(0, n) })
          const text = start.slice(0, from) + (names.length === 1 && !same.endsWith('/') ? `${same} ` : same)
          if (names.length === 1 || same.length > word.length) return put(text + letters.slice(this.at).join(''), [...text].length)
          this.print(`\n${columns(names, this.width).join('\n')}\n`)
          this.rows = 0
          return this.redraw()
        }
        case 'enter': return this.enter()
        case 'escape': case 'none': case 'pageup': case 'pagedown': return
      }
      if (d.startsWith('\x1b')) return
      // Pasted text can have more than one line. Only the first is run, and only when enter is pressed.
      const text = clean(d.split(/[\r\n]/)[0])
      put(letters.slice(0, this.at).join('') + text + letters.slice(this.at).join(''), this.at + [...text].length)
    }
    async enter() {
      const line = this.line.trim(), words = split(line)
      this.at = [...this.line].length
      this.redraw()
      this.print('\n')
      this.term.write('', () => { this.from?.dispose(); this.from = this.term.registerMarker(0) })
      this.rows = 0
      this.past = undefined
      if (line && this.history.at(-1) !== line) this.history.push(line)
      if (words.length) {
        this.busy = true
        if (words[0] === 'clear' || words[0] === 'cls') this.term.write(`${E}2J${E}3J${E}H`)
        else if (words[0] === 'history') this.print(`${this.history.map((l, n) => `${n + 1}  ${l}`).join('\n')}\n`)
        else await this.obey(line)
        this.busy = false
      }
      this.prompt()
    }
  }

  setInterval(() => {
    if (!window.Terminal) { if (load && document.querySelector('.terminal[data-term]')) { load(); load = null } return }
    for (const el of document.querySelectorAll('.terminal[data-term]')) {
      const id = Number(el.dataset.term), t = all.get(id)
      if (t) { if (t.el === el || !t.el.isConnected) t.seen(el) }
      else if (el.clientWidth > 20) { const made = new Term(el, id); made.said = el.dataset.look; all.set(id, made) }
    }
  }, 120)
  return {
    say: (id, what) => all.get(id)?.say(what),
    answer: (id, n, value) => { const t = all.get(id), done = t?.asked.get(n); t?.asked.delete(n); done?.(value) },
    press: (id, keys) => { const t = all.get(id); if (t?.over?.screen) t.over.screen.input(keys); else if (t?.over) t.close?.(); else t?.term?.input(keys) },
    /** A finger moved over so many lines. */
    wheel: (id, lines) => { const t = all.get(id); if (!t?.term || !lines) return; if (t.over) { const keys = lines < 0 ? '\x1b[A' : '\x1b[B'; if (t.over.scrolls) for (let n = 0; n < Math.min(40, Math.abs(lines)); n++) t.over.screen.input(keys) } else t.term.scrollLines(lines) },
    cell: (id) => { const t = all.get(id); return (t?.over?.screen ?? t?.term)?._core?._renderService?.dimensions?.css?.cell?.height || 16 },
    /** Whether a song lies under the finger, which then plays. */
    tap: (id, x, y, really) => {
      const t = all.get(id), lines = t && !t.over && t.sheet?.querySelector('.xterm-screen')?.getBoundingClientRect()
      if (!lines || t.busy) return false
      const row = Math.floor((y - lines.y) / lines.height * t.term.rows), link = t.links(t.term.buffer.active.viewportY + row + 1)?.[0]
      if (link && really) link.activate()
      return !!link
    },
    /** What the last thing that was asked for said. */
    last: (id) => { const t = all.get(id), b = t?.term?.buffer.active; if (!b) return ''; const out = []; for (let n = Math.max(0, t.from?.line ?? 0); n < b.length; n++) out.push(b.getLine(n)?.translateToString(true) ?? ''); return out.slice(0, out.findLastIndex((l) => l.trim())).join('\n').trimEnd() },
    focus: (id) => { const t = all.get(id) ?? all.values().next().value; (t?.over?.screen ?? t?.term)?.focus() },
    text: (id) => { const b = (all.get(id) ?? all.values().next().value)?.term?.buffer.active; return b ? Array.from({ length: b.length }, (_, n) => b.getLine(n)?.translateToString(true) ?? '').join('\n').trimEnd() : '' },
    test: { big, box, cut, fit, long, clean, songLines, split, steps },
  }
}
