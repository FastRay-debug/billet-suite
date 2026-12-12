// Billet Suite web app: three screens on the 3D look, talking to billet_web.py.
// All text from the machine goes in with textContent, never as HTML.
import { call, setGauge } from './look.js';

const $ = (id) => document.getElementById(id);
const el = (tag, attrs = {}, ...kids) => {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'text') n.textContent = v; else if (k === 'class') n.className = v;
    else if (k.startsWith('data-')) n.setAttribute(k, v); else n[k] = v;
  }
  for (const k of kids) if (k) n.append(k);
  return n;
};
const fill = (box, nodes, empty) => { box.replaceChildren(...(nodes.length ? nodes : [el('p', { class: 'note', text: empty })])); };

let session = '';
async function api(path, body) {
  const opt = body === undefined ? {} : {
    method: 'POST', body: JSON.stringify(body),
    headers: { 'Content-Type': 'application/json', 'X-Billet-Session': session },
  };
  let r;
  try { r = await fetch(path, opt); } catch (e) { throw new Error('Billet Web is not answering. Is it still running?'); }
  let data = {};
  try { data = await r.json(); } catch (e) { /* not JSON */ }
  if (!r.ok || data.ok === false) throw new Error(data.error || ('request failed (' + r.status + ')'));
  return data;
}
const say = (id, text) => { $(id).textContent = text || ''; };

// ---------------------------------------------------------------- views
const VIEWS = ['control', 'editor', 'bridge'];
let view = 'control';
function show(name) {
  if (!VIEWS.includes(name)) name = 'control';
  view = name;
  for (const v of VIEWS) $('view-' + v).hidden = v !== name;
  document.querySelectorAll('.key.nav').forEach((b) => { b.dataset.primary = b.dataset.view === name ? 'yes' : 'no'; });
  call('p-shift', 'set', VIEWS.indexOf(name));
  if (location.hash !== '#' + name) history.replaceState(null, '', '#' + name);
  refresh();
}
document.addEventListener('click', (e) => {
  const b = e.target.closest('[data-view]');
  if (b) show(b.dataset.view);
});
window.addEventListener('hashchange', () => show(location.hash.slice(1)));

// ---------------------------------------------------------------- control
function gauge(id, v) {
  if (v == null) { call(id, 'set', 0); $(id + '-val').textContent = '--'; } else setGauge(id, v);
}
async function loadState() {
  const s = await api('/api/state');
  const sys = s.system || {};
  gauge('g-cpu', sys.cpu); gauge('g-ram', sys.ram && sys.ram.pct); gauge('g-gpu', sys.gpu && sys.gpu.pct);
  call('p-turbo', 'setLoad', (sys.gpu && sys.gpu.pct) != null ? sys.gpu.pct : (sys.cpu || 0));
  call('p-vram', 'set', sys.gpu ? sys.gpu.vram_pct / 100 : 0);
  say('vram-txt', sys.gpu ? sys.gpu.vram_pct + '% of ' + sys.gpu.vram_gb + ' GB' : 'no NVIDIA GPU found');
  const missing = [];
  if (sys.cpu == null) missing.push('CPU'); if (!sys.ram) missing.push('RAM'); if (!sys.gpu) missing.push('GPU');
  say('sys-note', missing.length ? 'Not available on this machine yet: ' + missing.join(', ') + '. A gauge showing -- has no reading; it is not zero.' : (sys.gpu ? sys.gpu.name : ''));
  fill($('svc-list'), s.services.map((v) => el('div', { class: 'row' },
    el('div', { class: 'led', 'data-part': 'led', 'data-color': v.up ? 'green' : 'off' }),
    el('div', { text: v.name }, el('small', { text: 'Port ' + v.port + ' • ' + v.detail })),
    el('span', { class: 'tag ' + (v.up ? '' : 'grey'), text: v.up ? 'up' : 'down' }))), 'No services.');
  say('ctl-level', 'Agent control level: ' + s.control);
  const up = s.services.filter((v) => v.up).length;
  const pct = (v) => (v == null ? '--' : Math.round(v) + '%');
  const ram = sys.ram ? (sys.ram.total_gb * sys.ram.pct / 100).toFixed(1) + '/' + Math.round(sys.ram.total_gb) + 'GB' : '--';
  say('hdr-stats', 'CPU ' + pct(sys.cpu) + ' \u2022 GPU ' + pct(sys.gpu && sys.gpu.pct) + ' \u2022 RAM ' + ram + ' \u2022 ' + new Date().toLocaleTimeString() + '\n' + up + ' of ' + s.services.length + ' services up');
  $('foot-led').dataset.color = up ? 'green' : 'off';
  say('sum-tasks', s.bridge.open_tasks); say('sum-muse', s.bridge.unread.muse || 0);
  say('sum-claude', s.bridge.unread.claude || 0); say('sum-warn', s.bridge.warnings);
  $('foot-txt').replaceChildren(el('strong', { text: 'Billet Suite ' + s.version }), ' • running on this machine • nothing leaves it');
}
let killArmed = 0;
$('btn-kill').addEventListener('click', async () => {
  if (Date.now() - killArmed > 4000) { killArmed = Date.now(); say('kill-msg', 'Press Kill Switch again within 4 seconds to stop everything.'); return; }
  killArmed = 0; call('p-wheel', 'setBusy', true);
  try { await api('/api/kill', {}); say('kill-msg', 'Kill Switch started.'); } catch (e) { say('kill-msg', e.message); }
  setTimeout(() => call('p-wheel', 'setBusy', false), 1500);
});

// ---------------------------------------------------------------- editor
const TARGETS = [
  { name: 'TikTok', shape: '9:16', note: '1080 x 1920 vertical' },
  { name: 'Reels / Shorts', shape: '9:16', note: 'same vertical cut' },
  { name: 'YouTube', shape: '16:9', note: '1920 x 1080 wide' },
  { name: 'Square', shape: '1:1', note: '1080 x 1080' },
  { name: 'Feed post', shape: '4:5', note: '1080 x 1350' },
];
const FX_NAMES = { zoom: 'Zoom Punch', shake: 'Shake', flash: 'Flash', glitch: 'Glitch' };
const ed = { mode: 'Social', path: '', parent: null, busy: false, song: null, beats: null, edit: null, job: null,
  media: [], info: {}, pick: null, target: 0, fx: {}, styleFx: {}, effects: [], outs: [], opts: null };
const thumbUrl = (path, extra = '') => '/api/editor/thumb?w=224&path=' + encodeURIComponent(path) + extra;
const fmtTime = (s) => { s = Math.max(0, Math.round(s || 0)); return String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0'); };
const fmtSize = (mb) => (mb >= 1024 ? (mb / 1024).toFixed(1) + 'GB' : Math.round(mb) + 'MB');
function thumb(path, label, extra) {
  const img = el('img', { alt: '', loading: 'lazy', decoding: 'async' });
  img.src = thumbUrl(path, extra);
  img.addEventListener('error', () => { img.remove(); }, { once: true });
  return el('div', { class: 'thumb' }, img, label ? el('i', { text: label }) : null);
}

async function loadEditor() {
  if (ed.opts) return;
  const o = await api('/api/editor/options');
  ed.opts = o; ed.styleFx = o.style_effects; ed.effects = o.effects;
  $('ed-modes').replaceChildren(...o.modes.map((m) => {
    const b = el('button', { class: 'key sm mode', 'data-part': 'key', 'data-primary': m === ed.mode ? 'yes' : 'no', text: m });
    b.addEventListener('click', () => { ed.mode = m; document.querySelectorAll('.key.mode').forEach((k) => { k.dataset.primary = k.textContent === m ? 'yes' : 'no'; }); });
    return b;
  }));
  for (const st of o.styles) $('ed-style').append(el('option', { text: st, value: st, selected: st === 'Social' }));
  $('ed-style').addEventListener('change', () => { ed.fx = Object.assign({}, ed.styleFx[$('ed-style').value]); drawFx(); });
  ed.fx = Object.assign({}, ed.styleFx.Social);
  drawTargets(); drawFx();
  if (!o.ffmpeg) say('ed-msg', 'FFmpeg is not installed on this machine, so edits cannot be rendered yet. Get it from ffmpeg.org or run the Billet dependency installer.');
  drawWave();
  if (!browseSeq) await browse(o.home);
}

function drawTargets() {
  $('ed-targets').replaceChildren(...TARGETS.map((t, i) => {
    const b = el('div', { class: 'target', 'data-part': 'key', 'data-primary': i === ed.target ? 'yes' : 'no' }, el('span', { text: t.name }), el('small', { text: t.shape + ' • ' + t.note }));
    b.addEventListener('click', () => { ed.target = i; drawTargets(); });
    return b;
  }));
}
function drawFx() {
  const src = ed.pick || (ed.media.find((m) => m.kind === 'video') || {}).path;
  $('fx-cards').replaceChildren(...ed.effects.map((k) => {
    const on = !!ed.fx[k];
    const c = el('div', { class: 'fxcard', 'data-part': 'key', 'data-primary': on ? 'yes' : 'no', title: on ? 'On: click to turn off' : 'Off: click to turn on' },
      src ? thumb(src, '', '&style=' + encodeURIComponent($('ed-style').value || 'Social')) : el('div', { class: 'thumb' }), el('span', { text: FX_NAMES[k] || k }));
    c.addEventListener('click', () => { ed.fx[k] = !ed.fx[k]; drawFx(); });
    return c;
  }));
}

let browseSeq = 0;
async function browse(path) {
  const mine = ++browseSeq;            // a slow older answer must never replace a newer folder
  let d;
  try { d = await api('/api/fs?path=' + encodeURIComponent(path)); } catch (e) { if (mine === browseSeq) say('ed-msg', e.message); return; }
  if (mine !== browseSeq) return;
  ed.path = d.path; ed.parent = d.parent; ed.media = d.media;
  $('fs-path').value = d.path;
  $('fs-up').disabled = !d.parent;
  const sep = d.path.includes('\\') ? '\\' : '/';
  const rows = (d.parent ? [] : d.roots).map((r) => pickRow(r, r));
  fill($('fs-dirs'), rows.concat(d.dirs.map((n) => pickRow(n, d.path + (d.path.endsWith(sep) ? '' : sep) + n))), 'No folders inside this one.');
  if (!d.media.some((m) => m.kind === 'video')) $('fs-dirs').hidden = false;
  drawBins();
  const vids = d.media.filter((m) => m.kind === 'video').map((m) => m.path);
  if (vids.length) {
    try { const r = await api('/api/editor/media-info', { paths: vids.slice(0, 60) }); if (mine === browseSeq) { Object.assign(ed.info, r.files); drawBins(); } } catch (e) { /* lengths are a nicety */ }
  }
  if (!ed.song) { const a = d.media.filter((m) => m.kind === 'audio'); if (a.length === 1) pickSong(a[0].path, a[0].name); }
  drawFx();
}
function drawBins() {
  const q = $('bin-search').value.trim().toLowerCase();
  const vids = ed.media.filter((m) => m.kind === 'video' && (!q || m.name.toLowerCase().includes(q)));
  fill($('bin-list'), vids.map((m) => {
    const inf = ed.info[m.path];
    const used = inf && inf.used;
    const card = el('div', { class: 'clipcard' + (ed.pick === m.path ? ' on' : '') },
      thumb(m.path, inf ? fmtTime(inf.duration) : ''),
      el('div', {}, el('div', { class: 'nm', text: m.name }), el('span', { class: 'tag ' + (used ? '' : 'grey'), text: used ? 'USED' : fmtSize(m.mb) })));
    card.addEventListener('click', () => previewClip(m.path));
    return card;
  }), q ? 'No clips match that search.' : 'No video here. Press + Import and open the folder that holds your footage.');
  const songs = ed.media.filter((m) => m.kind === 'audio' && (!q || m.name.toLowerCase().includes(q)));
  fill($('song-list'), songs.map((m) => {
    const isSong = ed.song === m.path;
    const r = el('div', { class: 'row pick' + (isSong ? ' song' : '') }, el('div', { text: '♫ ' + m.name }), el('span', { class: 'tag ' + (isSong ? '' : 'grey'), text: isSong ? 'song' : 'use' }));
    r.addEventListener('click', () => pickSong(m.path, m.name));
    return r;
  }), 'No songs in this folder.');
  const all = ed.media.filter((m) => m.kind === 'video');
  const gb = all.reduce((t, m) => t + m.mb, 0) / 1024;
  const secs = all.reduce((t, m) => t + ((ed.info[m.path] || {}).duration || 0), 0);
  say('bin-foot', all.length + ' clip' + (all.length === 1 ? '' : 's') + ' • ' + gb.toFixed(1) + 'GB' + (secs ? ' • ' + fmtTime(secs) + ' total' : ''));
}
const pickRow = (label, path) => { const r = el('div', { class: 'row pick' }, el('div', { text: '▸ ' + label })); r.addEventListener('click', () => browse(path)); return r; };
$('fs-up').addEventListener('click', () => ed.parent && browse(ed.parent));
$('fs-import').addEventListener('click', () => { $('fs-dirs').hidden = !$('fs-dirs').hidden; });
$('fs-path').addEventListener('keydown', (e) => { if (e.key === 'Enter') browse($('fs-path').value); });
$('bin-search').addEventListener('input', drawBins);

function previewClip(path) {
  ed.pick = path; drawBins(); drawFx();
  const v = $('ed-video');
  v.src = '/api/editor/source?path=' + encodeURIComponent(path); v.hidden = false; $('ed-empty').hidden = true; $('ed-badge').hidden = true;
  v.dataset.mode = 'clip';
}

async function pickSong(path, name) {
  ed.song = path; ed.beats = null; ed.edit = null;
  say('ed-song', name); say('ed-bpm', 'Listening for the beat...'); say('tl-sync', 'listening'); drawWave(); drawBins();
  call('p-wheel', 'setBusy', true);
  try {
    const a = await api('/api/editor/analyze', { song: path });
    if (ed.song !== path) return;
    ed.beats = a;
    say('tl-sync', 'ON • ' + a.bpm + ' BPM');
    say('ed-bpm', a.beats.length + ' beats • grid fit ' + Math.round(a.confidence * 100) + '%' + (a.confidence < 0.3 ? ' (low: the tempo may not be steady)' : '') + ' • bar start ' + (a.bar_confidence >= 0.3 ? 'found' : 'is a guess: if cuts feel early or late, change Bar start in Cut settings'));
  } catch (e) { say('ed-bpm', e.message); say('tl-sync', 'off'); }
  drawWave();
}

function drawWave() {
  const c = $('ed-wave'), dpr = Math.min(2, window.devicePixelRatio || 1);
  const W = c.clientWidth || 600, H = 120;
  if (c.width !== W * dpr) { c.width = W * dpr; c.height = H * dpr; }
  const g = c.getContext('2d'); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H);
  const b = ed.beats;
  if (!b) { g.fillStyle = '#6d7076'; g.font = '13px Arial'; g.fillText(ed.song ? 'Listening...' : 'Pick a song to see its beats here.', 12, H / 2 + 4); return; }
  const x = (t) => t / b.duration * W;
  if (ed.edit) { g.fillStyle = 'rgba(255,107,26,.13)'; g.fillRect(x(ed.edit.song_offset), 0, x(ed.edit.seconds), H); }
  const wf = b.waveform, bw = W / wf.length;
  const grad = g.createLinearGradient(0, 0, 0, H); grad.addColorStop(0, '#ffb05c'); grad.addColorStop(0.5, '#ff7a1f'); grad.addColorStop(1, '#ffb05c');
  g.fillStyle = grad;
  for (let i = 0; i < wf.length; i++) { const h = Math.max(1, wf[i] * (H - 34)); g.fillRect(i * bw, (H - h) / 2, Math.max(1, bw - 0.5), h); }
  g.fillStyle = 'rgba(255,255,255,.35)';
  for (const t of b.beats) { g.fillRect(x(t), 0, 1, 7); g.fillRect(x(t), H - 7, 1, 7); }
  if (ed.edit) {
    let t = ed.edit.song_offset;
    const mark = (px) => { g.fillStyle = '#ff6b1a'; g.fillRect(px, 8, 2, H - 16); g.beginPath(); g.moveTo(px + 1, 2); g.lineTo(px + 6, 9); g.lineTo(px - 4, 9); g.fill(); g.beginPath(); g.moveTo(px + 1, H - 2); g.lineTo(px + 6, H - 9); g.lineTo(px - 4, H - 9); g.fill(); };
    for (const cl of ed.edit.clips) { mark(x(t)); t += cl.seconds; }
    mark(x(t));
    const v = $('ed-video');
    if (!v.hidden && v.dataset.mode === 'edit') { g.fillStyle = '#fff'; g.fillRect(x(ed.edit.song_offset + v.currentTime) - 1, 0, 2, H); }
  }
}
window.addEventListener('resize', drawWave);
$('ed-video').addEventListener('timeupdate', drawWave);
(function playhead() { if (!$('ed-video').paused) drawWave(); requestAnimationFrame(playhead); })();
$('ed-wave').addEventListener('click', (e) => {
  const v = $('ed-video');
  if (!ed.edit || !ed.beats || v.hidden || v.dataset.mode !== 'edit') return;
  const r = $('ed-wave').getBoundingClientRect();
  const t = (e.clientX - r.left) / r.width * ed.beats.duration - ed.edit.song_offset;
  if (t >= 0 && t <= ed.edit.seconds) v.currentTime = t;
});

function showEdit(job) {
  ed.edit = job.edit;
  say('tl-cuts', job.edit.clips.length);
  fill($('ed-timeline'), job.edit.clips.slice(0, 80).map((c) => {
    const k = el('div', { class: 'clip', 'data-part': 'key', 'data-primary': c.punch ? 'yes' : 'no' },
      el('b', { text: '#' + c.index + ' • ' + c.seconds.toFixed(2) + 's' }), el('span', { text: c.source_name }));
    k.addEventListener('click', () => { const v = $('ed-video'); if (!v.hidden && v.dataset.mode === 'edit') v.currentTime = c.start + 0.01; });
    return k;
  }), '');
  drawWave();
}
function showHook(h) {
  if (!h) { call('g-hook', 'set', 0); say('g-hook-val', '--'); say('hook-txt', 'Build an edit to score its first 3 seconds.'); return; }
  setGauge('g-hook', h.score);
  const level = h.score >= 75 ? 'high hook potential' : h.score >= 50 ? 'solid opening' : 'slow opening';
  say('hook-txt', h.score + ' — ' + level);
  const p = h.parts || {};
  $('hook-txt').title = Object.entries(p).map(([k, v]) => k + ' ' + Math.round(v * 100) + '%').join(', ') + '. Measured from the cut, not a prediction of views.';
}
function addOutput(j) {
  ed.outs.unshift(j);
  fill($('ed-files'), ed.outs.slice(0, 12).map((o) => {
    const card = el('div', { class: 'outcard' }, thumb(o.output, fmtTime(o.edit.seconds)),
      el('b', { text: o.output_name }),
      el('small', { text: o.edit.style + ' • ' + o.edit.bpm + ' BPM • hook ' + (o.edit.hook ? o.edit.hook.score : '--') + ' • ' + (o.edit.encoder || 'CPU') }),
      el('small', { text: 'Saved with edit.edl and edit.json in ' + o.output.slice(0, o.output.length - o.output_name.length) }));
    card.addEventListener('click', () => playEdit(o));
    return card;
  }), 'Nothing built yet.');
}
function playEdit(j) {
  ed.edit = j.edit; showEdit(j); showHook(j.edit.hook);
  const v = $('ed-video'); v.src = '/api/editor/video?id=' + encodeURIComponent(j.id); v.hidden = false; v.dataset.mode = 'edit'; $('ed-empty').hidden = true;
  $('ed-badge').hidden = !(j.edit.clips[0] && j.edit.clips[0].best_moment);
}
async function watch(jid) {
  for (;;) {
    let j;
    try { j = await api('/api/editor/job?id=' + encodeURIComponent(jid)); } catch (e) { say('ed-msg', e.message); break; }
    call('p-engine', 'set', j.progress); say('ed-state', j.state === 'working' ? Math.round(j.progress * 100) + '%' : j.state);
    if (j.state === 'working') say('ed-msg', j.step);
    if (j.edit && !ed.edit) showEdit(j);
    if (j.state === 'done') {
      playEdit(j); addOutput(j);
      ed.info = {}; drawBins();
      api('/api/editor/media-info', { paths: ed.media.filter((m) => m.kind === 'video').map((m) => m.path).slice(0, 60) }).then((r) => { Object.assign(ed.info, r.files); drawBins(); }).catch(() => {});
      say('ed-msg', 'Done: ' + j.output_name);
      const bm = j.edit.best_moments;
      say('ed-honest', j.edit.clips.length + ' clips, ' + j.edit.seconds.toFixed(1) + ' s, cut every ' + j.edit.beats_per_clip + ' beats at ' + j.edit.bpm + ' BPM, ' + j.edit.style + ' look, rendered on the ' + (j.edit.encoder || 'CPU') + '. Every cut is on a beat; the edit starts on ' + (j.edit.bar.shift ? 'the bar start shifted by ' + j.edit.bar.shift : 'the bar start it found') + (j.edit.bar.confidence < 0.3 ? ' (a guess for this song)' : '') + '. ' + (bm.files_checked ? 'Clips come from the best parts of ' + bm.files_checked + ' of ' + bm.files + ' files, judged by ' + bm.signals.join(', ') + (bm.faces ? ' (faces seen in ' + bm.faces + ')' : '') + '.' : 'Clips are taken in order from each file.') + (j.edit.log_clips ? ' ' + j.edit.log_clips + ' clips were camera log (S-Log3) and were converted to normal colour.' : '') + ' Orange keys have an effect hit.');
      break;
    }
    if (j.state !== 'working') { call('p-engine', 'set', 0); say('ed-msg', j.state === 'stopped' ? 'Stopped.' : (j.error || 'It failed.')); break; }
    await new Promise((r) => setTimeout(r, 400));
  }
  ed.busy = false; ed.job = null; for (const id of ['ed-render', 'ed-brainless', 'ed-export']) $(id).disabled = false; $('ed-stop').disabled = true; call('p-wheel', 'setBusy', false);
}
async function startEdit(over = {}) {
  if (ed.busy) return;
  say('ed-msg', ''); say('ed-honest', '');
  const body = Object.assign({ source_dir: ed.path, song: ed.song, beats_per_clip: +$('ed-bpc').value,
    clip_count: +$('ed-count').value, aspect: TARGETS[ed.target].shape, quality: $('ed-quality').value, project: $('ed-project').value,
    style: $('ed-style').value, bar_shift: +$('ed-bar').value, best_moments: $('ed-best').value === 'yes',
    effects: ed.fx, strength: +($('k-motion').dataset.value || 0.5), footage: $('ed-footage').value }, over);
  try {
    const r = await api('/api/editor/render', body);
    ed.busy = true; ed.job = r.job; ed.edit = null; for (const id of ['ed-render', 'ed-brainless', 'ed-export']) $(id).disabled = true; $('ed-stop').disabled = false;
    $('ed-video').pause(); $('ed-badge').hidden = true; call('p-wheel', 'setBusy', true); showHook(null);
    watch(r.job);
  } catch (e) { say('ed-msg', e.message); }
}
$('ed-render').addEventListener('click', () => startEdit());
$('ed-export').addEventListener('click', () => startEdit({ quality: '4k' }));
$('ed-brainless').addEventListener('click', async () => {
  // One press: a song (the biggest audio file here if none is picked), a cut length that suits the tempo,
  // best moments on, the look's own effects, a 30-second vertical preview.
  if (!ed.song) {
    const a = ed.media.filter((m) => m.kind === 'audio').sort((x, y) => y.mb - x.mb)[0];
    if (!a) { say('ed-msg', 'Brainless Mode needs a song in this folder (or tap one first).'); return; }
    await pickSong(a.path, a.name);
  }
  if (!ed.beats) { say('ed-msg', 'Still listening to the song: press Brainless Mode again in a moment.'); return; }
  const want = 2.0 * ed.beats.bpm / 60;                       // about two seconds a clip
  const bpc = [1, 2, 4, 8].reduce((p, c) => (Math.abs(c - want) < Math.abs(p - want) ? c : p), 4);
  ed.fx = Object.assign({}, ed.styleFx[$('ed-style').value]); drawFx();
  $('ed-bpc').value = String(bpc); $('ed-best').value = 'yes';
  startEdit({ beats_per_clip: bpc, best_moments: true, quality: 'preview', clip_count: 0, max_seconds: 30, aspect: '9:16', effects: ed.fx });
});
$('ed-stop').addEventListener('click', async () => { if (ed.job) try { await api('/api/editor/stop', { id: ed.job }); } catch (e) { say('ed-msg', e.message); } });
$('ed-build').addEventListener('click', async () => {
  say('ed-msg', '');
  try {
    const r = await api('/api/editor/plan', { mode: ed.mode, source_dir: ed.path, clip_count: Math.max(1, +$('ed-count').value || 10), project: $('ed-project').value });
    fill($('ed-queue'), [el('p', { class: 'note', text: 'Plan written to ' + r.out_dir + '. ' + r.honest })].concat(
      (r.export_queue || []).map((q) => el('div', { class: 'row' }, el('div', { text: q.platform }, el('small', { text: q.size + ' • ' + q.aspect })), el('span', { class: 'tag grey', text: q.status })))), '');
  } catch (e) { say('ed-msg', e.message); }
});

// ---------------------------------------------------------------- bridge
let digest = '';
async function loadBridge() {
  const v = await api('/api/bridge');
  digest = v.digest;
  fill($('tk-list'), v.tasks.map((t) => {
    const sel = el('select', { class: 'status' });
    for (const s of v.statuses) sel.append(el('option', { text: s, value: s, selected: s === t.status }));
    sel.addEventListener('change', async () => {
      const body = { id: t.id, status: sel.value };
      if (sel.value === 'approved') body.pin = $('ap-pin').value;
      try { await api('/api/bridge/task-status', body); say('tk-msg', ''); } catch (e) { say('tk-msg', e.message + (sel.value === 'approved' ? ' (type your PIN in the approvals box first)' : '')); }
      loadBridge();
    });
    return el('div', { class: 'row' }, el('div', { text: t.title }, el('small', { text: 'Owner: ' + (t.owner || 'nobody') + ' • ' + t.id })), sel);
  }), 'No tasks yet.');
  fill($('msg-list'), v.messages.map((m) => el('div', { class: 'row' },
    el('div', { text: m.subject }, el('small', { text: m.from + ' → ' + m.to + ' • ' + m.timestamp.replace('T', ' ').replace('Z', ' UTC') + (m.requires_approval ? ' • needs your approval' : '') }),
      m.body ? el('small', { text: m.body.length > 400 ? m.body.slice(0, 400) + '…' : m.body }) : null),
    el('span', { class: 'tag ' + (m.status === 'unread' ? '' : 'grey'), text: m.kind + ' • ' + m.status }))), 'No messages yet.');
  $('pin-setup').hidden = v.pin_set; $('pin-approve').hidden = !v.pin_set;
  if (!$('ap-action').children.length) for (const a of v.gated_actions) $('ap-action').append(el('option', { text: a, value: a }));
  fill($('ap-list'), v.approvals.map((a) => {
    const b = el('button', { class: 'key sm', 'data-part': 'key', text: 'Revoke' });
    b.addEventListener('click', async () => {
      try { await api('/api/bridge/revoke', { action: a.action, scope: a.scope, pin: $('ap-pin').value }); say('ap-msg', 'Revoked.'); } catch (e) { say('ap-msg', e.message); }
      loadBridge();
    });
    return el('div', { class: 'row' }, el('div', { text: a.action + ': ' + a.scope }, el('small', { text: 'good until ' + a.expires.replace('T', ' ').replace('Z', ' UTC') })), b);
  }), 'Nothing is approved.');
  fill($('hl-list'), v.health.map((w) => el('div', { class: 'row' }, el('div', { text: w }))), 'All clear.');
}
$('tk-add').addEventListener('click', async () => {
  try { await api('/api/bridge/task-add', { title: $('tk-title').value, owner: $('tk-owner').value }); $('tk-title').value = ''; say('tk-msg', ''); } catch (e) { say('tk-msg', e.message); }
  loadBridge();
});
$('pin-save').addEventListener('click', async () => {
  try { await api('/api/bridge/set-pin', { pin: $('pin-new').value }); $('pin-new').value = ''; say('ap-msg', 'PIN set.'); } catch (e) { say('ap-msg', e.message); }
  loadBridge();
});
$('ap-go').addEventListener('click', async () => {
  try { await api('/api/bridge/approve', { action: $('ap-action').value, scope: $('ap-scope').value, pin: $('ap-pin').value });
    $('ap-scope').value = ''; $('ap-pin').value = ''; say('ap-msg', 'Approved for 7 days.'); } catch (e) { say('ap-msg', e.message); }
  loadBridge();
});
$('dg-copy').addEventListener('click', async () => {
  try { await navigator.clipboard.writeText(digest); say('dg-msg', 'Copied.'); } catch (e) { say('dg-msg', 'Copy was blocked by the browser.'); }
});

let quitArmed = 0;
$('btn-quit').addEventListener('click', async () => {
  if (Date.now() - quitArmed > 4000) { quitArmed = Date.now(); $('btn-quit').textContent = 'Press again to quit'; setTimeout(() => { $('btn-quit').textContent = 'Quit Billet Suite'; }, 4000); return; }
  try { await api('/api/quit', {}); stopped = true; say('hdr-stats', 'Billet Suite has been closed. You can close this tab.'); $('foot-led').dataset.color = 'off'; } catch (e) { say('hdr-stats', e.message); }
});
let stopped = false;

// ---------------------------------------------------------------- loop
async function refresh() {
  try {
    await loadState();
    if (view === 'editor') await loadEditor();
    if (view === 'bridge') await loadBridge();
  } catch (e) { say('hdr-stats', e.message); $('foot-led').dataset.color = 'red'; }
}
(async () => {
  try { session = (await api('/api/session')).session; } catch (e) { say('hdr-stats', e.message); }
  show(location.hash.slice(1) || 'control');
  setInterval(() => { if (!document.hidden && !ed.busy && !stopped) refresh(); }, 2500);
})();
