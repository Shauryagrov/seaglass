const PIECES = [
  ['driftwood','Driftwood','Low and round','A mechanical keyboard',[189,219,209],3,'Xemptful',660387],
  ['spindrift','Spindrift','Crisp and clicky','Cherry MX Blue switches',[78,142,214],7,'EricsSoundschmiede',382057],
  ['kelp','Kelp','Soft and light','A mechanical keyboard',[46,132,92],19,'quasifandango',581070],
  ['whitecap','Whitecap','Bright and clicky','Blue switches',[118,208,216],23,'rhinenux',631609],
  ['frost','Frost','Crisp and glassy','A custom keyboard',[190,212,246],47,'Reina0613',709460],
  ['lantern','Lantern','Springy, with a ping','A buckling spring keyboard',[172,150,212],37,'nakkivene66',551404],
  ['purser','Purser','Heavy and mechanical','A manual typewriter',[190,72,64],41,'PerMagnusLindborg',335898],
  ['pearl','Pearl','Creamy and cushioned','A Rainy 75',[242,200,210],43,'Techrul',815614],
].map(([id,name,feel,src,rgb,seed,by,fs]) => ({id,name,feel,src,rgb,seed,by,fs}));
const ABOUT = {
  driftwood:'A rounded knock from a mechanical keyboard. Easy to leave on all day.',
  spindrift:'Cherry MX Blue switches. Every press gives you a crisp, clear click.',
  kelp:'A mechanical keyboard with a light touch. Quick, gentle taps that stay out of your way.',
  whitecap:'Blue switches again, but splashier. The click is bright and right up front.',
  frost:'A custom board with hand-lubed switches. Crisp and glassy, then gone in an instant.',
  lantern:'A buckling spring keyboard. Each key snaps down and leaves a small ping.',
  purser:'A manual typewriter. Solid, heavy strikes for when you want to sound busy.',
  pearl:'Shaped from a real Rainy 75. Warm and soft, with a small pop at the bottom.',
};
// Shown under each sound. To change one, edit the names between the brackets.
const DESIGNERS = {
  driftwood:['Shaurya Grover'],
  spindrift:['Shaurya Grover'],
  kelp:['Shaurya Grover'],
  whitecap:['Shaurya Grover'],
  frost:['Shaurya Grover', 'Om Nagre'],
  lantern:['Shaurya Grover'],
  purser:['Shaurya Grover'],
  pearl:['Shaurya Grover', 'Om Nagre'],
};
const $ = id => document.getElementById(id);
const rng = seed => { let s = seed; return () => (s = s * 48271 % 2147483647) / 2147483647; };

/* ---------- sound ---------- */
const state = {pack:'driftwood', volume:.6, tone:0, spread:.5, reverb:0, releases:true, muted:false};
const buffers = {}, held = new Map();
let ctx, out, wet, low, high, map, last = -1;
const mapReady = fetch('sounds/map.json?v=11').then(r => r.json()).then(m => map = m);
const raw = {};
const grab = id => raw[id] ||= fetch(`sounds/${id}.wav`).then(r => { if (!r.ok) throw Error(r.status); return r.arrayBuffer(); }).catch(e => { delete raw[id]; throw e; });
grab('driftwood').catch(() => {});

async function load(id) {
  if (!buffers[id]) { const data = await grab(id); await mapReady; buffers[id] ||= await ctx.decodeAudioData(data.slice(0)); }
}
function hall() { // a soft 1.4 second room: noise that fades and darkens
  const n = Math.round(ctx.sampleRate * 1.4), b = ctx.createBuffer(2, n, ctx.sampleRate);
  for (let c = 0; c < 2; c++) { const d = b.getChannelData(c); let y = 0;
    for (let i = 0; i < n; i++) { const t = i / ctx.sampleRate; y += (Math.random() * 2 - 1 - y) * (.12 + .5 * Math.exp(-t / .2)); d[i] = y * Math.exp(-t / .24) * Math.min(1, t / .008); } }
  return b;
}
function wake() {
  if (!ctx) {
    ctx = new (window.AudioContext || webkitAudioContext)({latencyHint:'interactive'});
    out = ctx.createGain(); low = ctx.createBiquadFilter(); high = ctx.createBiquadFilter();
    low.type = 'lowpass'; high.type = 'highshelf'; high.frequency.value = 2500;
    low.connect(high).connect(out).connect(ctx.destination);
    const conv = ctx.createConvolver(); conv.buffer = hall(); wet = ctx.createGain(); // the room sits beside the dry sound, so it never delays a key
    out.connect(conv).connect(wet).connect(ctx.destination); tune();
  }
  if (ctx.state !== 'running') ctx.resume();
}
function tune() {
  if (!ctx) return;
  out.gain.value = state.muted ? 0 : state.volume * 1.3;
  wet.gain.value = state.reverb * .9;
  low.frequency.value = state.tone < 0 ? 20000 * Math.pow(.06, -state.tone) : 20000;
  high.gain.value = Math.max(0, state.tone) * 7;
}
function play([at, len], pan, weight, gain) {
  const s = ctx.createBufferSource(), g = ctx.createGain(), p = ctx.createStereoPanner();
  s.buffer = buffers[state.pack]; s.playbackRate.value = weight * (.97 + Math.random() * .06);
  g.gain.value = gain; p.pan.value = pan * state.spread;
  s.connect(g).connect(p).connect(low); s.start(0, at, len);
}
function down(key, pan = 0, weight = 1) {
  if (held.has(key)) return;
  wake();
  const id = state.pack, hit = () => {
    const d = map[id].down; let n = Math.floor(Math.random() * d.length);
    if (n === last) n = (n + 1) % d.length;
    last = n; if (held.has(key)) held.get(key).n = n;
    if (state.pack !== id) return;
    play(d[n], pan, weight, .86 + Math.random() * .14);
    // The key came back up while its sound was still loading, so its release is still owed.
    if (!held.has(key) && state.releases) { const u = map[id].up; setTimeout(() => state.pack === id && play(u[n % u.length], pan, weight, .9), 80); }
  };
  held.set(key, {pan, weight, n:0});
  if (buffers[id]) hit(); else load(id).then(hit).catch(() => $('say').textContent = 'That sound didn’t load. Check your connection and try again.');
}
function up(key) {
  const h = held.get(key); if (!h) return; held.delete(key);
  if (state.releases && buffers[state.pack]) { const u = map[state.pack].up; play(u[h.n % u.length], h.pan, h.weight, .9); }
}

/* ---------- keyboard ---------- */
const board = $('board'), keys = {};
const rows = [
  [...'QWERTYUIOP'].map(c => ['Key' + c, c]).concat([['Backspace','delete',1.3,.92,1]]),
  [...'ASDFGHJKL'].map(c => ['Key' + c, c]).concat([['Enter','return',1.7,.86,1]]),
  [['ShiftLeft','shift',1.5,.92,1]].concat([...'ZXCVBNM'].map(c => ['Key' + c, c]), [['Comma',',',1,1,1],['Period','.',1,1,1]]),
  [['Space','space',5.6,.8]]];
const r = rng(77);
const ACCENT = {KeyE:'46,132,92', KeyP:'78,142,214', KeyA:'118,208,216', KeyJ:'46,132,92', KeyV:'172,150,212', Enter:'214,130,46'};
rows.forEach(row => {
  const el = document.createElement('div'); el.className = 'row';
  row.forEach(([code, label, w = 1, weight = 1, extra], i) => {
    const b = document.createElement('button'); b.type = 'button'; b.className = 'key' + (extra ? ' x' : ''); b.tabIndex = -1; b.dataset.c = code;
    const q = () => 36 + Math.round(r() * 24), a = [q(), q(), q(), q()], c = [q(), q(), q(), q()];
    if (w > 2) b.style.setProperty('--r', '34px 42px 36px 46px/44px 36px 46px 38px');
    else b.style.setProperty('--r', `${a[0]}% ${100 - a[0]}% ${a[1]}% ${100 - a[1]}%/${c[0]}% ${c[1]}% ${100 - c[1]}% ${100 - c[0]}%`);
    b.style.setProperty('--a', (r() * 8 - 4) / w + 'deg'); b.style.setProperty('--w', w);
    if (ACCENT[code]) b.style.setProperty('--kt', ACCENT[code]);
    b.innerHTML = `<i></i><b>${label}</b>`; if (label.length > 1) b.style.fontSize = 'calc(var(--u)*.2)';
    const pan = row.length < 2 ? 0 : i / (row.length - 1) * 2 - 1;
    keys[code] = {b, pan, weight};
    b.addEventListener('pointerdown', e => { e.preventDefault(); b.setPointerCapture(e.pointerId); press(code); });
    for (const t of ['pointerup','pointercancel']) b.addEventListener(t, () => release(code));
    el.append(b);
  });
  board.append(el);
});
let heroSeen = true, shelfSeen = false;
new IntersectionObserver(([e]) => heroSeen = e.isIntersecting, {threshold:.5}).observe(board);
new IntersectionObserver(([e]) => shelfSeen = e.isIntersecting, {threshold:.25}).observe($('shelf'));
const SIDE = {RockL:-1, RockR:1};
function press(code) {
  const k = keys[code]; if (held.has(code)) return;
  down(code, k?.pan ?? SIDE[code] ?? 0, k?.weight ?? 1);
  dip(true);
  if (!k) return;
  k.b.classList.add('on');
  if (!heroSeen) return;
  const a = k.b.getBoundingClientRect(), h = $('top').getBoundingClientRect(), ring = document.createElement('div');
  ring.className = 'ring'; ring.style.left = a.x + a.width / 2 - h.x + 'px'; ring.style.top = a.y + a.height / 2 - h.y + 'px';
  $('top').insertBefore(ring, board); ring.onanimationend = () => ring.remove();
}
function release(code) { keys[code]?.b.classList.remove('on'); up(code); if (!held.size) dip(false); }
addEventListener('keydown', e => {
  if (e.metaKey || e.ctrlKey || e.altKey || e.repeat || e.code === 'Tab') { if (e.repeat && e.code === 'Space' && (heroSeen || shelfSeen) && e.target === document.body) e.preventDefault(); return; }
  const free = e.target === document.body;
  if (!free && (e.target.matches('input') || ['Space','Enter'].includes(e.code))) return;
  if (free && e.code === 'Space' && (heroSeen || shelfSeen)) e.preventDefault();
  press(e.code);
});
addEventListener('keyup', e => release(e.code));
addEventListener('blur', () => { for (const c of [...held.keys()]) { keys[c]?.b.classList.remove('on'); held.delete(c); } dip(false); });

/* ---------- rocks ---------- */
const rocks = [], still = matchMedia('(prefers-reduced-motion:reduce)');
const cursor = {x:-1e4, y:-1e4};
addEventListener('pointermove', e => { if (e.pointerType !== 'touch') { cursor.x = e.clientX; cursor.y = e.clientY; } }, {passive:true});
document.documentElement.addEventListener('pointerleave', () => cursor.x = cursor.y = -1e4);
const N = 440; // sprite size; rocks are drawn down from this

function outline(seed) { // same family of outlines the Mac app draws
  const f = rng(seed); f(); f(); f();
  const n = 7, w = N * .47, h = N * .37, p = Array.from({length:n}, (_, i) => { const t = i / n * 2 * Math.PI, k = .82 + f() * .18; return [N/2 + Math.cos(t) * w * k, N/2 + Math.sin(t) * h * k]; });
  const path = new Path2D(); path.moveTo(...p[0]);
  for (let i = 0; i < n; i++) { const a = p[(i+n-1)%n], b = p[i], c = p[(i+1)%n], e = p[(i+2)%n];
    path.bezierCurveTo(b[0]+(c[0]-a[0])/6, b[1]+(c[1]-a[1])/6, c[0]-(e[0]-b[0])/6, c[1]-(e[1]-b[1])/6, c[0], c[1]); }
  path.closePath(); return path;
}
function sprite(seed, rgb) { // colour, cloudiness and frost grain: everything that turns with the glass
  const cv = document.createElement('canvas'); cv.width = cv.height = N;
  const g = cv.getContext('2d'), f = rng(seed * 7 + 1), path = outline(seed);
  g.save(); g.clip(path);
  g.fillStyle = `rgb(${rgb})`; g.fillRect(0, 0, N, N);
  for (let i = 0; i < 7; i++) { // uneven thickness
    const x = N * (.15 + f() * .7), y = N * (.2 + f() * .6), R = N * (.1 + f() * .2), q = g.createRadialGradient(x, y, 0, x, y, R);
    const tone = i % 2 ? '255,255,255' : rgb.map(v => Math.round(v * .55)).join(); q.addColorStop(0, `rgba(${tone},.26)`); q.addColorStop(1, `rgba(${tone},0)`);
    g.fillStyle = q; g.fillRect(0, 0, N, N);
  }
  for (let i = 0; i < 9000; i++) { g.fillStyle = f() > .3 ? `rgba(255,255,255,${.06 + f() * .24})` : `rgba(0,40,40,${f() * .12})`; const s = .8 + f() * 1.5; g.fillRect(f() * N, f() * N, s, s); }
  for (let i = 0; i < 9; i++) { // tumbling scuffs
    g.strokeStyle = `rgba(255,255,255,${.14 + f() * .2})`; g.lineWidth = 1 + f() * 1.6; const x = f() * N, y = f() * N, t = f() * 7, R = 8 + f() * 22;
    g.beginPath(); g.arc(x, y, R, t, t + .5 + f()); g.stroke(); }
  g.lineWidth = 16; g.strokeStyle = 'rgba(255,255,255,.2)'; g.stroke(path);
  g.lineWidth = 6; g.strokeStyle = 'rgba(255,255,255,.42)'; g.stroke(path);
  g.restore(); return cv;
}
function rock(host, seed, rgb) {
  const cv = document.createElement('canvas'); host.append(cv);
  const o = {host, cv, g:cv.getContext('2d'), body:sprite(seed, rgb), angle:seed * .7, dir:rocks.length % 2 ? -1 : 1, rate:1.15, base:.1 + (seed % 5) * .015, speed:.12, dip:0, want:0, seen:false, drawn:false, px:0};
  host._rock = o; rocks.push(o); watch.observe(host); return o;
}
const watch = new IntersectionObserver(es => es.forEach(e => { e.target._rock.seen = e.isIntersecting; }), {rootMargin:'60px'});
function paint(o, w) {
  const px = Math.max(1, Math.round(w * Math.min(devicePixelRatio || 1, 2)));
  if (o.px !== px) { o.cv.width = o.cv.height = o.px = px; const g = o.g;
    o.lit = g.createRadialGradient(px*.36, px*.26, 0, px*.36, px*.26, px*.4); o.lit.addColorStop(0, 'rgba(255,255,255,.68)'); o.lit.addColorStop(.5, 'rgba(255,255,255,.2)'); o.lit.addColorStop(1, 'rgba(255,255,255,0)');
    o.shade = g.createRadialGradient(px*.42, px*.36, px*.18, px*.44, px*.4, px*.52); o.shade.addColorStop(0, 'rgba(4,46,50,0)'); o.shade.addColorStop(.6, 'rgba(4,46,50,.1)'); o.shade.addColorStop(1, 'rgba(4,46,50,.5)'); }
  const g = o.g, s = px * (1 - o.dip * .09);
  g.globalCompositeOperation = 'source-over'; g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, px, px);
  g.translate(px / 2, px / 2 + o.dip * px * .025); g.rotate(o.angle); g.drawImage(o.body, -s / 2, -s / 2, s, s);
  g.setTransform(1, 0, 0, 1, 0, 0); g.globalCompositeOperation = 'source-atop'; // light stays put while the glass turns
  g.fillStyle = o.shade; g.fillRect(0, 0, px, px); g.fillStyle = o.lit; g.fillRect(0, 0, px, px);
  o.drawn = true;
}
const scroll = {y:scrollY, v:0, p:0}, photo = document.querySelector('figure img');
let before = 0;
function glide(dt) { // scroll position moves the sea, scroll speed rolls the rocks
  const y = scrollY, v = Math.abs(y - scroll.y) / Math.max(dt, .008); scroll.y = y;
  scroll.v += (Math.min(v / 1500, 1.2) - scroll.v) * (1 - Math.exp(-dt * 7));
  if (still.matches) return;
  const p = Math.min(1, Math.max(0, y / innerHeight));
  if (p !== scroll.p) { scroll.p = p; $('top').style.setProperty('--p', p.toFixed(3)); }
  const b = photo.parentNode.getBoundingClientRect();
  if (b.top < innerHeight && b.bottom > 0) photo.style.objectPosition = `28% ${(50 + (b.top + b.height / 2 - innerHeight / 2) / innerHeight * 60).toFixed(1)}%`;
}
function frame(t) {
  const dt = Math.min(.05, (t - before) / 1000 || 0); before = t;
  glide(dt);
  let stir = ring.cue ? .72 : 0, near = null;
  const live = rocks.filter(o => o.seen), boxes = live.map(o => o.host.getBoundingClientRect());
  live.forEach((o, i) => {
    const b = boxes[i], d = Math.hypot(cursor.x - b.x - b.width / 2, cursor.y - b.y - b.height / 2) / b.width;
    const n = o.hold > t ? 1 : Math.min(1, Math.max(0, (1.7 - d) / 1.15)), calm = n * n * (3 - 2 * n); // 1 on the stone, 0 well clear of it
    if (o.at !== undefined) { stir = Math.max(stir, calm); if ((d < .56 || o.hold > t) && (!near || d < near.d)) near = {o, d}; }
    const goal = still.matches ? 0 : o.rate + o.base - calm * (o.rate - .1 + o.base) + scroll.v;
    o.speed += (goal - o.speed) * (1 - Math.exp(-dt * (goal < o.speed ? 7 : 1.6))); // catches quickly, picks up again gently
    const old = o.dip; o.dip += (o.want - o.dip) * (1 - Math.exp(-dt * (o.want ? 45 : 14)));
    if (!still.matches) o.angle += o.speed * o.dir * dt;
    if (!still.matches || !o.drawn || Math.abs(old - o.dip) > .001 || Math.round(b.width * Math.min(devicePixelRatio || 1, 2)) !== o.px) paint(o, b.width);
  });
  if (ring.pts.length && !still.matches && live.some(o => o.at !== undefined)) { // the whole circle slows together, so stones never bump
    const goal = FAST + (SLOW - FAST) * stir; ring.speed += (goal - ring.speed) * (1 - Math.exp(-dt * (goal < ring.speed ? 9 : 1.6)));
    ring.turn = (ring.turn + ring.speed * dt) % 1; place();
  }
  if (ring.near !== (near?.o ?? null)) { ring.near?.host.classList.remove('near'); ring.near = near?.o ?? null; if (ring.near) { uncue(); ring.near.host.classList.add('near'); } }
  requestAnimationFrame(frame);
}
let dipped = 0, lift;
function dip(on) { // a quick tap still shows: the rock stays down for at least 80 ms
  clearTimeout(lift);
  if (on) { dipped = performance.now(); rocks.forEach(o => o.want = o.id === state.pack ? 1 : 0); }
  else lift = setTimeout(() => rocks.forEach(o => o.want = 0), Math.max(0, 80 - performance.now() + dipped));
}

/* ---------- sound shelf ---------- */
PIECES.forEach(p => {
  const b = document.createElement('button'); b.className = 'piece'; b.type = 'button'; b.dataset.id = p.id;
  b.innerHTML = `<span class="rock" aria-hidden="true"></span><strong>${p.name}</strong><span class="feel">${p.feel}</span><span class="about">${ABOUT[p.id]}</span><span class="by">Sound designer${DESIGNERS[p.id].length > 1 ? 's' : ''}<b>${DESIGNERS[p.id].join('<br>')}</b></span><em aria-hidden="true"><span class="desk">Type now</span><span class="touch">Tap to play</span></em>`;
  rock(b.firstChild, p.seed, p.rgb).id = p.id;
  // The rock behaves like a key: down when you press it, up when you let go.
  b.addEventListener('pointerdown', e => { if (e.button) return; choose(p); press('Rock'); });
  for (const t of ['pointerup','pointercancel','pointerleave']) b.addEventListener(t, () => release('Rock'));
  b.addEventListener('click', e => { if (e.detail) b.blur(); else { choose(p); tap(); } }); // detail 0 = keyboard or assistive tech
  $('shelf').append(b);
  const li = document.createElement('li');
  li.innerHTML = `${p.name}: <a href="https://freesound.org/people/${p.by}/sounds/${p.fs}/">${p.by}</a>`; $('credits').append(li);
});
// The sounds circle the sea, evenly spaced along a rounded track so they never cut across the words.
const FAST = .06, SLOW = .0012; // laps per second
const ring = {pts:[], turn:0, speed:FAST, near:null};
[[4,148],[0,116],[1,138],[5,122],[2,144],[3,118],[7,132],[6,130]].forEach(([i, s], n, all) => {
  const el = document.createElement('span'), p = PIECES[i]; el.className = 'rock'; el.style.setProperty('--z', s);
  el.innerHTML = `<span class="tag"><b>${p.name}</b><span class="desk">Click to hear it</span><span class="touch">Tap to hear it</span></span>`;
  $('orbit').append(el); const o = rock(el, p.seed, p.rgb); o.at = n / all.length; o.id = p.id;
  el.addEventListener('pointerdown', e => { if (e.button) return; e.preventDefault(); ring.learned = true; uncue(); el.setPointerCapture(e.pointerId); o.hold = performance.now() + (e.pointerType === 'touch' ? 1800 : 0); choose(p); press('Rock'); });
  for (const t of ['pointerup','pointercancel']) el.addEventListener(t, () => release('Rock'));
});
function track() {
  const W = $('orbit').clientWidth, H = $('orbit').clientHeight, phone = W < 821, size = rocks.find(o => o.at !== undefined).host.offsetWidth, top = phone ? 118 : 80 + size * .5, low = H - size * (phone ? .6 : .5);
  const rx = phone ? W / 2 + 18 : Math.min(W / 2 - 104, 760), ry = (low - top) / 2, cy = (low + top) / 2, bend = v => Math.sign(v) * Math.abs(v) ** (phone ? .72 : .5);
  const raw = Array.from({length:361}, (_, i) => { const t = i * Math.PI / 180; return [W / 2 + rx * bend(Math.cos(t)), cy + ry * bend(Math.sin(t))]; });
  const run = [0]; for (let i = 1; i < 361; i++) run[i] = run[i-1] + Math.hypot(raw[i][0] - raw[i-1][0], raw[i][1] - raw[i-1][1]);
  ring.mid = [W / 2, cy];
  let j = 0; ring.pts = Array.from({length:361}, (_, i) => { const d = run[360] * i / 360; while (j < 359 && run[j+1] < d) j++;
    const f = Math.min(1, (d - run[j]) / (run[j+1] - run[j] || 1)); return [raw[j][0] + (raw[j+1][0] - raw[j][0]) * f, raw[j][1] + (raw[j+1][1] - raw[j][1]) * f]; });
  place();
}
function place() {
  for (const o of rocks) { if (o.at === undefined) continue;
    const u = ((o.at + ring.turn) % 1) * 360, i = Math.floor(u), f = u - i, a = ring.pts[i], b = ring.pts[i+1];
    const x = a[0] + (b[0] - a[0]) * f, y = a[1] + (b[1] - a[1]) * f, k = scroll.p * .3; // they drift apart as you scroll away
    o.host.style.transform = `translate(${(x + (x - ring.mid[0]) * k).toFixed(2)}px,${(y + (y - ring.mid[1]) * k).toFixed(2)}px) translate(-50%,-50%)`; }
}
new ResizeObserver(track).observe($('orbit'));
/* ---------- stones further down the page ---------- */
function stone(host, p, rate, pick = () => p, code = 'Rock') { // a playable stone: turns at its own pace, sounds when pressed
  host.classList.add('rock', 'play'); const o = rock(host, p.seed, p.rgb); o.rate = rate; o.id = p.id;
  host.addEventListener('pointerdown', e => { if (e.button) return; e.preventDefault(); host.setPointerCapture(e.pointerId); choose(pick()); press(code); });
  for (const t of ['pointerup','pointercancel']) host.addEventListener(t, () => release(code));
  return o;
}
const stage = $('stage'), current = () => PIECES.find(p => p.id === state.pack);
const staged = [...stage.querySelectorAll(':scope > span')].map(el => { const d = +el.dataset.side || 0; el.style.setProperty('--d', d);
  return stone(el, PIECES[0], d ? .5 : .3, current, d < 0 ? 'RockL' : d ? 'RockR' : 'Rock'); });
function setStage() { // louder is bigger, muffled is frostier, wider is further apart, reverb spreads ripples
  stage.style.setProperty('--echo', state.reverb);
  stage.style.setProperty('--v', (.55 + state.volume * .68).toFixed(3)); stage.style.setProperty('--gap', Math.round(70 + state.spread * 170) + 'px');
  stage.style.setProperty('--tone', state.tone < -.02 ? `blur(${(-state.tone * 7).toFixed(1)}px)` : state.tone > .02 ? `contrast(${(1 + state.tone * .45).toFixed(2)}) saturate(${(1 + state.tone * .5).toFixed(2)})` : 'none');
}
[1, 2, 6].forEach((n, i) => { const el = document.querySelectorAll('.step')[i]; stone(el, PIECES[n], .35); el.insertAdjacentHTML('beforeend', `<b>${i + 1}</b>`); });
document.querySelectorAll('.pip').forEach((el, i) => { el.className = 'pip rock'; const p = PIECES[[3, 5, 4, 2][i]], o = rock(el, p.seed, p.rgb); o.rate = .3;
  el.closest('details').addEventListener('toggle', () => { if (!still.matches) o.speed = 9; }); });
[[0,120,6],[4,150,0],[3,108,20],[1,158,4],[5,122,24],[2,150,0],[6,134,2],[7,126,12]].forEach(([n, z, y]) => { const el = document.createElement('span');
  el.style.setProperty('--z', z); el.style.setProperty('--y', y); $('beach').append(el); stone(el, PIECES[n], .3); });
setStage();

/* ---------- Download: count the press, then show what to do next ---------- */
const COUNTER = 'https://seaglass-counter.shauryag1511.workers.dev/press', next = $('next');
const onMac = /Mac/.test(navigator.platform) && navigator.maxTouchPoints < 2;
document.querySelectorAll('.next .dot').forEach((el, i) => { el.classList.add('rock'); const p = PIECES[[1, 2, 6][i]]; rock(el, p.seed, p.rgb).rate = .3; el.insertAdjacentHTML('beforeend', `<b>${i + 1}</b>`); });
if (!onMac) { $('next-title').textContent = 'Seaglass needs a Mac'; $('next-lead').textContent = 'Open this site on your Mac to download it, then:'; }
document.querySelectorAll('a[data-from]').forEach(a => a.addEventListener('click', () => {
  let first = 'new'; try { if (localStorage.gotSeaglass) first = 'repeat'; localStorage.gotSeaglass = 1; } catch {} // only remembers "pressed before", never sent as an id
  fetch(COUNTER, {method:'POST', body:`${a.dataset.from} ${first}`, keepalive:true}).catch(() => {});
  if (!next.open) next.showModal();
}));
$('next-done').addEventListener('click', () => next.close());
next.addEventListener('click', e => { if (e.target === next) next.close(); });
requestAnimationFrame(frame);
function choose(p) {
  if (staged[0].id !== p.id) { const body = sprite(p.seed, p.rgb); staged.forEach(o => { o.body = body; o.id = p.id; o.drawn = false; }); }
  state.pack = p.id; document.documentElement.style.setProperty('--tint', p.rgb);
  $('now').textContent = $('pname').textContent = p.name;
  document.querySelectorAll('.piece').forEach(b => b.setAttribute('aria-pressed', b.dataset.id === p.id));
}
function tap() { press('Rock'); setTimeout(() => release('Rock'), 90); }
choose(PIECES[0]);
addEventListener('load', () => setTimeout(() => PIECES.forEach(p => grab(p.id).catch(() => {})), 1200));

/* ---------- controls ---------- */
for (const id of ['volume','tone','spread','reverb']) {
  $(id).addEventListener('input', e => { state[id] = +e.target.value; tune(); setStage(); });
  $(id).addEventListener('change', tap);
}
$('releases').addEventListener('change', e => { state.releases = e.target.checked; tap(); });
$('mute').addEventListener('click', e => { state.muted = !state.muted; tune(); e.target.textContent = state.muted ? 'Sound off' : 'Sound on'; e.target.setAttribute('aria-pressed', state.muted); e.target.blur(); });

/* ---------- small touches ---------- */
function frost() { // line the blurred photo inside each key up with the sea behind it
  const s = document.querySelector('.sea'), W = s.offsetWidth, H = s.offsetHeight, w = Math.max(W, H * 16 / 9), h = w * 9 / 16;
  const x0 = s.offsetLeft + (W - w) / 2, y0 = s.offsetTop + (H - h) * .3;
  board.style.setProperty('--bs', `${w}px ${h}px`);
  for (const k in keys) { const b = keys[k].b, i = b.firstChild; i.style.setProperty('--bx', x0 - board.offsetLeft - b.offsetLeft + 'px'); i.style.setProperty('--by', y0 - board.offsetTop - b.offsetTop + 'px'); }
}
new ResizeObserver(frost).observe($('top')); new ResizeObserver(frost).observe(board);

/* ---------- now and then a stone says it can be pressed ---------- */
let cueEnd, lastCue;
function uncue() { clearTimeout(cueEnd); ring.cue?.host.classList.remove('cue'); ring.cue = null; }
const clear = (t, h) => t.right + 16 < h.left || t.left - 16 > h.right || t.bottom + 8 < h.top || t.top - 8 > h.bottom; // label stays off the headline
function fits(host, h) { // no room below: put the label above the stone
  const tag = host.querySelector('.tag'), ok = () => clear(tag.getBoundingClientRect(), h);
  host.classList.remove('up'); if (ok()) return true;
  host.classList.add('up'); return ok();
}
function cue() {
  if (ring.learned) return; // someone has pressed one: no more hints
  setTimeout(cue, 5200 + Math.random() * 2600);
  if (ring.near || ring.cue || held.size || document.hidden || scrollY > innerHeight * .3) return;
  const words = document.createRange(); words.selectNodeContents(document.querySelector('h1')); const h = words.getBoundingClientRect();
  const able = rocks.filter(o => { if (o.at === undefined || o === lastCue) return false; const b = o.host.getBoundingClientRect(), x = b.x + b.width / 2;
    return x > 62 && x < innerWidth - 62 && b.top > 60 && b.bottom < innerHeight - 24 && fits(o.host, h); });
  if (!able.length) return;
  ring.cue = lastCue = able[Math.floor(Math.random() * able.length)]; ring.cue.host.classList.add('cue');
  cueEnd = setTimeout(uncue, 2300);
}
setTimeout(cue, 1800);

/* ---------- gentle glide for in-page links ---------- */
let gliding = 0;
function glideTo(goal) {
  const from = scrollY, far = goal - from, id = ++gliding, long = Math.min(2000, 900 + Math.abs(far) * .55); let t0;
  const step = t => { if (id !== gliding) return; t0 ??= t; const k = Math.min(1, (t - t0) / long);
    scrollTo({top:from + far * (k < .5 ? 4 * k ** 3 : 1 - (2 - 2 * k) ** 3 / 2), behavior:'instant'}); if (k < 1) requestAnimationFrame(step); };
  requestAnimationFrame(step);
}
for (const t of ['wheel','touchstart','keydown']) addEventListener(t, () => gliding++, {passive:true}); // your own scrolling always wins
document.querySelectorAll('a[href^="#"]').forEach(l => l.addEventListener('click', e => {
  const to = document.querySelector(l.hash); if (!to || still.matches || l.classList.contains('skip')) return;
  e.preventDefault(); history.replaceState(null, '', l.hash); if (e.detail) l.blur();
  const lead = to.id === 'top' ? 0 : parseFloat(getComputedStyle(to).paddingTop) - 56; // land on the heading, not the gap above it
  glideTo(to.id === 'top' ? 0 : Math.min(to.getBoundingClientRect().top + scrollY + lead, document.documentElement.scrollHeight - innerHeight));
}));

/* ---------- scroll reveals ---------- */
if (!still.matches) {
  const show = new IntersectionObserver(es => es.forEach(e => { if (!e.isIntersecting) return; show.unobserve(e.target); e.target.classList.add('in');
    const o = e.target.querySelector('.rock')?._rock; if (o) o.speed = 2; }), {threshold:.12});
  const add = (sel, kind, step = 1) => document.querySelectorAll(sel).forEach((el, i) => { el.classList.add('rv'); if (kind) el.classList.add(kind); el.style.setProperty('--i', step ? i % 4 : 0); show.observe(el); });
  document.querySelectorAll('.piece').forEach((el, i) => { const left = i % 4 < 2; el.style.setProperty('--from', left ? '-48px' : '48px'); el.style.setProperty('--tilt', left ? '-6deg' : '6deg'); });
  add('.head > *'); add('.piece', 'roll'); add('figure', 'float'); add('.stage', 'float'); add('.copy > h2, .copy > p, .copy dl > *'); add('.install h2'); add('.steps li'); add('.install .cta'); add('.faq h2'); add('details'); add('.home > *'); add('.credits > *');
}
