// Billet LUNA Bridge server — server/luna-bridge-server.mjs
//
// Node server (Node 22+) that loads the LUNA Builder SDK, connects to
// LUNA's engine on localhost:4718, and serves the HTTP endpoints in
// luna_tools_spec.json on 127.0.0.1:8790 for the Billet MCP Gateway
// ONLY. This is the same shape as UA's own Spark MCP example: its
// server/ folder is a Node server that loads the SDK from vendor/.
//
//   Muse (Tailscale) -> Billet MCP Gateway :8001 (Python)
//     -> this server :8790 (Node, localhost only)
//     -> LUNA engine :4718 (WebSocket, via the SDK)
//     -> LUNA session
//
// The Add On panel (index.html) is a web page — it CANNOT listen on a
// port, so it cannot be the server. The panel is the human UI (transport
// buttons, track list, bridge status); this server is the machine API.
//
// SDK resolution, in order (Fast already installed the SDK on the tower
// with Claude Code + the terminal — do NOT download it again):
//   1. BILLET_LUNA_SDK env var (a folder holding the SDK, or the
//      dist/index.js file itself)
//   2. server/vendor-sdk/index.js — the SDK build bundled with Billet
//      (Apache 2.0, see vendor/LICENSE-UA-SDK.txt). This is the normal
//      path: the server works even if the tower SDK is somewhere else.
//   3. node_modules/@uaudio/luna-builder-sdk/dist/index.js next to
//      this file (an `npm install` in the Add On folder)
//   4. Common tower locations (checked, listed in the error if none
//      is found — never a silent failure, never a guessed path).
//
// Run:  node luna-bridge-server.mjs [--port 8790]
// Start it from Start-Billet-LUNA-Bridge.ps1, which also checks that
// LUNA is running first. Kill it with the Billet Kill Switch or Ctrl+C.
//
// Test mode (no LUNA needed — MockEngine, for `npm test` / CI):
//   node luna-bridge-server.mjs --mock [--port 8790]
//   --engine-port=N : connect to a MockEngine / engine on port N instead
//     of LUNA's default 4718.

import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = Number(process.argv.find((a) => a.startsWith('--port='))?.split('=')[1] || process.env.BILLET_LUNA_PORT || 8790);
const HOST = '127.0.0.1';
const MOCK = process.argv.includes('--mock');
const ENGINE_PORT = Number(process.argv.find((a) => a.startsWith('--engine-port='))?.split('=')[1] || process.env.BILLET_LUNA_ENGINE_PORT || 0) || null;

const SDK_CANDIDATES = [
  process.env.BILLET_LUNA_SDK ? path.resolve(process.env.BILLET_LUNA_SDK) : null,
  path.join(__dirname, 'vendor-sdk', 'index.js'),
  path.join(__dirname, 'node_modules', '@uaudio', 'luna-builder-sdk', 'dist', 'index.js'),
  path.join(process.env.LOCALAPPDATA || '', 'Billet Audio Works', 'MCP', 'luna-sdk', 'dist', 'index.js'),
  path.join(process.env.USERPROFILE || '', 'luna-builder-sdk', 'dist', 'index.js'),
  path.join(process.env.USERPROFILE || '', 'Documents', 'luna-builder-sdk', 'dist', 'index.js'),
  path.join(process.env.USERPROFILE || '', 'Downloads', 'luna-builder-sdk', 'dist', 'index.js'),
].filter(Boolean);

function resolveSdk() {
  const checked = [];
  for (const c of SDK_CANDIDATES) {
    checked.push(c);
    try {
      const st = fs.statSync(c);
      if (st.isDirectory()) {
        const f = path.join(c, 'dist', 'index.js');
        if (fs.existsSync(f)) return { file: f, checked };
      } else if (st.isFile() && c.endsWith('.js')) {
        return { file: c, checked };
      }
    } catch { /* not there — keep looking */ }
  }
  return { file: null, checked };
}

const { file: sdkFile, checked } = resolveSdk();
if (!sdkFile) {
  console.error('Billet LUNA Bridge: LUNA Builder SDK not found. Checked:');
  for (const c of checked) console.error('  - ' + c);
  console.error('Set BILLET_LUNA_SDK to the SDK folder, or put the SDK in server/vendor-sdk/.');
  console.error('The SDK is already installed on the tower (Claude Code + terminal) — find where it went and point BILLET_LUNA_SDK at it.');
  process.exit(2);
}
console.log(`Billet LUNA Bridge: SDK from ${sdkFile}`);

const { Luna } = await import(pathToFileURL(sdkFile).href);
// logic.js is a classic script: load it, it sets globalThis.BilletLunaLogic.
const logicSrc = fs.readFileSync(path.join(__dirname, '..', 'logic.js'), 'utf8');
const logicFn = new Function('globalThis', logicSrc + '\n;return globalThis.BilletLunaLogic;');
const Logic = logicFn(globalThis);

let luna = null;
let lunaStatus = 'not_connected';
let mockEngine = null;

async function getLuna() {
  if (luna && lunaStatus === 'connected') return luna;
  try {
    if (MOCK && !mockEngine) {
      mockEngine = new Luna.MockEngine();
      mockEngine.addSession('abc', { name: 'Three Step', tracks: ['Lead Vocal', 'Bass', 'Drums'] });
      mockEngine.addPlugin('com.uaudio.uadx.1176', { name: 'UA 1176', categories: ['Compressor'] });
      await mockEngine.settled();
      console.log('[mock] MockEngine session "Three Step" ready (no LUNA needed)');
    }
    const connectOpts = {};
    if (MOCK && mockEngine) connectOpts.port_ = mockEngine.port();
    else if (ENGINE_PORT) connectOpts.port_ = ENGINE_PORT;
    luna = await Luna.connect(connectOpts); // localhost:4718, or ?port= — engine on this machine
    lunaStatus = 'connected';
    luna.status.onChange(() => {
      lunaStatus = luna.status.value === 'connected' ? 'connected' : 'disconnected';
      if (lunaStatus === 'disconnected') luna = null;
      console.log(`[${new Date().toISOString()}] LUNA status: ${lunaStatus}`);
    });
    console.log(`[${new Date().toISOString()}] Connected to LUNA engine (${luna.engine})`);
    return luna;
  } catch (e) {
    luna = null;
    lunaStatus = 'not_connected';
    const err = new Error(e instanceof Luna.NotRunning ? 'LUNA is not running. Open LUNA 3.1.2+ first, then retry.' : (e.message || String(e)));
    err.code = e instanceof Luna.NotRunning ? 'luna_not_running' : (e.code || 'luna_not_running');
    throw err;
  }
}

async function requireSession() {
  const l = await getLuna();
  return l;
}

function send(res, code, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(code, { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(body) });
  res.end(body);
}

function fail(res, e) {
  const code = (e && e.code) || 'error';
  const message = (e && e.message) || String(e);
  console.error(`[${new Date().toISOString()}] ERROR ${code}: ${message}`);
  send(res, 200, { ok: false, error: code, message });
}

async function readBody(req) {
  let raw = '';
  for await (const chunk of req) raw += chunk;
  if (!raw.trim()) return {};
  try { return JSON.parse(raw); } catch { return {}; }
}

// Route table: [method, path, handler(luna, args)]
const ROUTES = [
  ['GET', '/session_brief', (l, a) => Logic.sessionBrief(l)],
  ['GET', '/session_info', (l, a) => Logic.sessionInfo(l)],
  ['POST', '/transport', (l, a) => Logic.transport(l, a)],
  ['GET', '/track_list', (l, a) => Logic.trackList(l)],
  ['POST', '/set_track', (l, a) => Logic.setTrack(l, a)],
  ['POST', '/render', (l, a) => Logic.render(l, a)],
  ['POST', '/export_stems', (l, a) => Logic.exportStems(l, a)],
  ['POST', '/midi_edit', (l, a) => Logic.midiEdit(l, a)],
  ['POST', '/plugin_shootout', (l, a) => Logic.pluginShootout(l, a)],
  ['POST', '/close_session', (l, a) => Logic.closeSession(l, a)],
  ['POST', '/save_session', (l, a) => Logic.saveSession(l, a)],
  ['POST', '/create_track', (l, a) => Logic.createTrack(l, a)],
  ['POST', '/set_tempo', (l, a) => Logic.setTempo(l, a)],
  ['POST', '/add_clip', (l, a) => Logic.addClip(l, a)],
  ['POST', '/automation', (l, a) => Logic.automation(l, a)],
  ['GET', '/list_sessions', (l, a) => Logic.listSessions(l, a)],
  ['POST', '/open_session', (l, a) => Logic.openSession(l, a)],
];

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://${HOST}:${PORT}`);
  const pathname = url.pathname.replace(/\/$/, '') || '/';
  console.log(`[${new Date().toISOString()}] ${req.method} ${pathname}`);
  if (pathname === '/' || pathname === '/health') {
    let sessionName = null;
    try {
      const l = await getLuna();
      const s = await l.session().catch(() => null);
      if (s) { await s.ready().catch(() => undefined); sessionName = s.name.value || s.uid; }
    } catch { /* health must answer even when LUNA is down */ }
    return send(res, 200, {
      ok: lunaStatus === 'connected',
      service: 'Billet LUNA Bridge',
      version: '1.0.0',
      luna_connected: lunaStatus === 'connected',
      session: sessionName,
      endpoints: ROUTES.map(([m, p]) => `${m} ${p}`),
    });
  }
  const route = ROUTES.find(([m, p]) => m === req.method && p === pathname);
  if (!route) return send(res, 404, { ok: false, error: 'not_found', message: `No route ${req.method} ${pathname}` });
  try {
    const args = req.method === 'POST' ? await readBody(req) : Object.fromEntries(url.searchParams.entries());
    const l = await requireSession();
    const out = await route[2](l, args);
    send(res, 200, out && out.ok !== false ? { ok: true, ...out } : out);
  } catch (e) {
    fail(res, e);
  }
});

server.on('error', (e) => {
  if (e.code === 'EADDRINUSE') {
    console.error(`Port ${PORT} is already in use. Is 'ua-builder serve' running? It also defaults to 8790 — stop it, the bridge owns 8790 in production. Or start the bridge with --port=<other> and set luna.bridge_port in billet_mcp_config.json to match.`);
  } else {
    console.error('Bridge server error:', e);
  }
  process.exit(1);
});

server.listen(PORT, HOST, () => {
  console.log(`Billet LUNA Bridge listening on http://${HOST}:${PORT} (gateway only, localhost)`);
  console.log('Open LUNA 3.1.2+, open a session, open Add Ons > Windows > Billet LUNA Bridge, then the gateway can drive it.');
});
