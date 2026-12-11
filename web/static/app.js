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
const ed = { mode: 'Social', path: '', busy: false };
async function loadEditor() {
  if ($('ed-modes').children.length) return;
  const o = await api('/api/editor/options');
  $('ed-modes').replaceChildren(...o.modes.map((m) => {
    const b = el('button', { class: 'key sm mode', 'data-part': 'key', 'data-primary': m === ed.mode ? 'yes' : 'no', text: m });
    b.addEventListener('click', () => { ed.mode = m; document.querySelectorAll('.key.mode').forEach((k) => { k.dataset.primary = k.textContent === m ? 'yes' : 'no'; }); });
    return b;
  }));
  if (!o.engine) say('ed-msg', 'The Quick Editor engine is not installed next to the web app.');
  await browse(o.home);
}
async function browse(path) {
  let d;
  try { d = await api('/api/fs?path=' + encodeURIComponent(path)); } catch (e) { say('ed-msg', e.message); return; }
  ed.path = d.path; ed.parent = d.parent;
  $('fs-path').value = d.path;
  $('fs-up').disabled = !d.parent;
  const rows = (d.parent ? [] : d.roots).map((r) => pickRow(r, r));
  fill($('fs-dirs'), rows.concat(d.dirs.map((n) => pickRow(n, d.path + (d.path.endsWith('/') || d.path.endsWith('\\') ? '' : (d.path.includes('\\') ? '\\' : '/')) + n))), 'No folders inside this one.');
  say('fs-count', d.media.length + ' media file' + (d.media.length === 1 ? '' : 's') + ' in this folder');
  fill($('fs-media'), d.media.map((m) => el('div', { class: 'row' }, el('div', { text: m.name }), el('span', { class: 'tag grey', text: m.mb + ' MB' }))),
    'No video or audio here. Open the folder that holds your footage.');
}
const pickRow = (label, path) => { const r = el('div', { class: 'row pick' }, el('div', { text: '▸ ' + label })); r.addEventListener('click', () => browse(path)); return r; };
$('fs-up').addEventListener('click', () => ed.parent && browse(ed.parent));
$('fs-path').addEventListener('keydown', (e) => { if (e.key === 'Enter') browse($('fs-path').value); });
$('ed-build').addEventListener('click', async () => {
  if (ed.busy) return;
  ed.busy = true; $('ed-build').disabled = true; say('ed-msg', ''); say('ed-state', 'working');
  let p = 0.05; call('p-engine', 'set', p);
  const pump = setInterval(() => { p = Math.min(0.9, p + 0.07); call('p-engine', 'set', p); }, 300);
  try {
    const r = await api('/api/editor/plan', { mode: ed.mode, source_dir: ed.path, clip_count: +$('ed-count').value,
      clip_seconds: +$('ed-secs').value, project: $('ed-project').value });
    call('p-engine', 'set', 1); say('ed-state', 'done');
    const clips = (r.plan.clips || []);
    fill($('ed-timeline'), clips.slice(0, 60).map((c) => el('div', { class: 'clip', 'data-part': 'key', 'data-primary': c.index % 4 === 1 ? 'yes' : 'no' },
      el('b', { text: '#' + c.index + ' • ' + c.seconds + 's' }), el('span', { text: c.source_name || 'no file' }))), 'The plan has no clips.');
    const b = r.plan.beats || {};
    say('ed-honest', r.honest + ' Style ' + r.plan.mode + ', ' + clips.length + ' clips, tempo grid ' + (b.bpm || '?') + ' BPM, grade from ' + (r.plan.grade_source || '?') + '.');
    fill($('ed-queue'), (r.export_queue || []).map((q) => el('div', { class: 'row' }, el('div', { text: q.platform }, el('small', { text: q.size + ' • ' + q.aspect + ' • ' + q.codec })), el('span', { class: 'tag grey', text: q.status }))), 'No exports queued.');
    fill($('ed-files'), [el('p', { class: 'note', text: r.out_dir })].concat(r.files.map((f) => el('div', { class: 'row' }, el('div', { text: f })))), '');
  } catch (e) {
    call('p-engine', 'set', 0); say('ed-state', 'stopped'); say('ed-msg', e.message);
  }
  clearInterval(pump); ed.busy = false; $('ed-build').disabled = false;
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
  setInterval(() => { if (!document.hidden && !ed.busy) refresh(); }, 2500);
})();
