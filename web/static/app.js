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
  say('hdr-stats', up + ' of ' + s.services.length + ' services up • ' + (sys.platform || '') + ' • ' + (sys.cores || '?') + ' cores');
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
const ed = { mode: 'Social', path: '', busy: false, song: null, beats: null, edit: null, job: null };
async function loadEditor() {
  if ($('ed-modes').children.length) return;
  const o = await api('/api/editor/options');
  $('ed-modes').replaceChildren(...o.modes.map((m) => {
    const b = el('button', { class: 'key sm mode', 'data-part': 'key', 'data-primary': m === ed.mode ? 'yes' : 'no', text: m });
    b.addEventListener('click', () => { ed.mode = m; document.querySelectorAll('.key.mode').forEach((k) => { k.dataset.primary = k.textContent === m ? 'yes' : 'no'; }); });
    return b;
  }));
  for (const sh of o.shapes) $('ed-shape').append(el('option', { text: sh, value: sh }));
  for (const st of o.styles) $('ed-style').append(el('option', { text: st, value: st, selected: st === 'Social' }));
  if (!o.ffmpeg) say('ed-msg', 'FFmpeg is not installed on this machine, so edits cannot be rendered yet. Get it from ffmpeg.org or run the Billet dependency installer.');
  drawWave();
  if (!browseSeq) await browse(o.home);
}
let browseSeq = 0;
async function browse(path) {
  const mine = ++browseSeq;            // a slow older answer must never replace a newer folder
  let d;
  try { d = await api('/api/fs?path=' + encodeURIComponent(path)); } catch (e) { if (mine === browseSeq) say('ed-msg', e.message); return; }
  if (mine !== browseSeq) return;
  ed.path = d.path; ed.parent = d.parent;
  $('fs-path').value = d.path;
  $('fs-up').disabled = !d.parent;
  const sep = d.path.includes('\\') ? '\\' : '/';
  const rows = (d.parent ? [] : d.roots).map((r) => pickRow(r, r));
  fill($('fs-dirs'), rows.concat(d.dirs.map((n) => pickRow(n, d.path + (d.path.endsWith(sep) ? '' : sep) + n))), 'No folders inside this one.');
  const vids = d.media.filter((m) => m.kind === 'video').length;
  say('fs-count', vids + ' video' + (vids === 1 ? '' : 's') + ', ' + (d.media.length - vids) + ' audio in this folder');
  fill($('fs-media'), d.media.map((m) => {
    const isSong = ed.song === m.path;
    const r = el('div', { class: 'row' + (m.kind === 'audio' ? ' pick' : '') + (isSong ? ' song' : '') },
      el('div', { text: m.name }), el('span', { class: 'tag ' + (isSong ? '' : 'grey'), text: isSong ? 'song' : (m.kind === 'audio' ? 'use as song' : m.mb + ' MB') }));
    if (m.kind === 'audio') r.addEventListener('click', () => pickSong(m.path, m.name));
    return r;
  }), 'No video or audio here. Open the folder that holds your footage.');
  if (!ed.song) { const first = d.media.find((m) => m.kind === 'audio'); if (first && d.media.filter((m) => m.kind === 'audio').length === 1) pickSong(first.path, first.name); }
}
const pickRow = (label, path) => { const r = el('div', { class: 'row pick' }, el('div', { text: '▸ ' + label })); r.addEventListener('click', () => browse(path)); return r; };
$('fs-up').addEventListener('click', () => ed.parent && browse(ed.parent));
$('fs-path').addEventListener('keydown', (e) => { if (e.key === 'Enter') browse($('fs-path').value); });

async function pickSong(path, name) {
  ed.song = path; ed.beats = null; ed.edit = null;
  say('ed-song', name); say('ed-bpm', 'listening for the beat...'); drawWave();
  call('p-wheel', 'setBusy', true);
  try {
    const a = await api('/api/editor/analyze', { song: path });
    if (ed.song !== path) return;
    ed.beats = a;
    say('ed-bpm', a.bpm + ' BPM • ' + a.beats.length + ' beats • fit ' + Math.round(a.confidence * 100) + '%' + (a.confidence < 0.3 ? ' (low: the tempo may not be steady)' : '') + ' \u2022 bar start ' + (a.bar_confidence >= 0.3 ? 'found' : 'is a guess: if cuts feel early or late, change Bar start'));
  } catch (e) { say('ed-bpm', e.message); }
  drawWave(); browse(ed.path);
}

function drawWave() {
  const c = $('ed-wave'), dpr = Math.min(2, window.devicePixelRatio || 1);
  const W = c.clientWidth || 600, H = 110;
  if (c.width !== W * dpr) { c.width = W * dpr; c.height = H * dpr; }
  const g = c.getContext('2d'); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, W, H);
  const b = ed.beats;
  if (!b) { g.fillStyle = '#6d7076'; g.font = '13px Arial'; g.fillText(ed.song ? 'Listening...' : 'Pick a song to see its beats here.', 12, H / 2 + 4); return; }
  const x = (t) => t / b.duration * W;
  if (ed.edit) { g.fillStyle = 'rgba(255,107,26,.13)'; g.fillRect(x(ed.edit.song_offset), 0, x(ed.edit.seconds), H); }
  const wf = b.waveform, bw = W / wf.length;
  g.fillStyle = '#c96a2e';
  for (let i = 0; i < wf.length; i++) { const h = Math.max(1, wf[i] * (H - 26)); g.fillRect(i * bw, (H - h) / 2, Math.max(1, bw - 0.5), h); }
  g.fillStyle = 'rgba(255,255,255,.35)';
  for (const t of b.beats) g.fillRect(x(t), H - 9, 1, 9);
  if (ed.edit) {
    g.fillStyle = '#ff6b1a';
    let t = ed.edit.song_offset;
    for (const cl of ed.edit.clips) { g.fillRect(x(t), 0, 2, H); t += cl.seconds; }
    g.fillRect(x(t), 0, 2, H);
    const v = $('ed-video');
    if (!v.hidden) { g.fillStyle = '#fff'; g.fillRect(x(ed.edit.song_offset + v.currentTime) - 1, 0, 2, H); }
  }
}
window.addEventListener('resize', drawWave);
$('ed-video').addEventListener('timeupdate', drawWave);
(function playhead() { if (!$('ed-video').paused) drawWave(); requestAnimationFrame(playhead); })();
$('ed-wave').addEventListener('click', (e) => {
  const v = $('ed-video');
  if (!ed.edit || !ed.beats || v.hidden) return;
  const r = $('ed-wave').getBoundingClientRect();
  const t = (e.clientX - r.left) / r.width * ed.beats.duration - ed.edit.song_offset;
  if (t >= 0 && t <= ed.edit.seconds) v.currentTime = t;
});

function showEdit(job) {
  ed.edit = job.edit;
  fill($('ed-timeline'), job.edit.clips.slice(0, 80).map((c) => {
    const k = el('div', { class: 'clip', 'data-part': 'key', 'data-primary': c.punch ? 'yes' : 'no' },
      el('b', { text: '#' + c.index + ' • ' + c.seconds.toFixed(2) + 's' }), el('span', { text: c.source_name }));
    k.addEventListener('click', () => { const v = $('ed-video'); if (!v.hidden) v.currentTime = c.start + 0.01; });
    return k;
  }), '');
  drawWave();
}
async function watch(jid) {
  for (;;) {
    let j;
    try { j = await api('/api/editor/job?id=' + encodeURIComponent(jid)); } catch (e) { say('ed-msg', e.message); break; }
    call('p-engine', 'set', j.progress); say('ed-state', j.state === 'working' ? Math.round(j.progress * 100) + '%' : j.state);
    if (j.state === 'working') say('ed-msg', j.step);
    if (j.edit && !ed.edit) showEdit(j);
    if (j.state === 'done') {
      showEdit(j);
      const v = $('ed-video'); v.src = '/api/editor/video?id=' + encodeURIComponent(jid); v.hidden = false; $('ed-empty').hidden = true;
      say('ed-msg', 'Done: ' + j.output_name);
      say('ed-honest', j.edit.clips.length + ' clips, ' + j.edit.seconds.toFixed(1) + ' seconds, cut every ' + j.edit.beats_per_clip + ' beats at ' + j.edit.bpm + ' BPM, ' + j.edit.style + ' look, rendered on the ' + (j.edit.encoder || 'CPU') + '. Every cut is on a beat and the edit starts on ' + (j.edit.bar.shift ? 'the bar start you shifted by ' + j.edit.bar.shift : 'the bar start it found') + (j.edit.bar.confidence < 0.3 ? ' (a guess for this song)' : '') + '. ' + (j.edit.best_moments.files_checked ? 'Clips come from the liveliest parts of ' + j.edit.best_moments.files_checked + ' of ' + j.edit.best_moments.files + ' files (most movement, not too dark).' : 'Clips are taken in order from each file.') + ' Orange keys have a zoom punch.');
      fill($('ed-files'), [el('p', { class: 'note', text: j.output.slice(0, j.output.length - j.output_name.length) }),
        el('div', { class: 'row' }, el('div', { text: j.output_name }), el('span', { class: 'tag', text: 'video' })),
        el('div', { class: 'row' }, el('div', { text: 'edit.edl' }), el('span', { class: 'tag grey', text: 'for Studio' })),
        el('div', { class: 'row' }, el('div', { text: 'edit.json' }), el('span', { class: 'tag grey', text: 'cut list' }))], '');
      break;
    }
    if (j.state !== 'working') { call('p-engine', 'set', 0); say('ed-msg', j.state === 'stopped' ? 'Stopped.' : (j.error || 'It failed.')); break; }
    await new Promise((r) => setTimeout(r, 400));
  }
  ed.busy = false; ed.job = null; $('ed-render').disabled = false; $('ed-stop').disabled = true; call('p-wheel', 'setBusy', false);
}
$('ed-render').addEventListener('click', async () => {
  if (ed.busy) return;
  say('ed-msg', ''); say('ed-honest', '');
  try {
    const r = await api('/api/editor/render', { source_dir: ed.path, song: ed.song, beats_per_clip: +$('ed-bpc').value,
      clip_count: +$('ed-count').value, aspect: $('ed-shape').value, quality: $('ed-quality').value, project: $('ed-project').value,
      style: $('ed-style').value, bar_shift: +$('ed-bar').value, best_moments: $('ed-best').value === 'yes' });
    ed.busy = true; ed.job = r.job; ed.edit = null; $('ed-render').disabled = true; $('ed-stop').disabled = false;
    $('ed-video').hidden = true; $('ed-video').removeAttribute('src'); $('ed-empty').hidden = false; call('p-wheel', 'setBusy', true);
    watch(r.job);
  } catch (e) { say('ed-msg', e.message); }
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
