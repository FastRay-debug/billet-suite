// Billet LUNA Bridge — main.js (DOM wiring only; engine logic is logic.js)
//
// Connects to LUNA, follows the focused session, renders the track list,
// and shows whether the Node bridge server (127.0.0.1:8790) is reachable
// so the Billet MCP Gateway can drive this session.

var $ = function (id) { return document.getElementById(id); };
var luna;
var session;
var releases = [];
var keep = function (u) { releases.push(u); };
var release = function () { for (var i = 0; i < releases.length; i++) { try { releases[i](); } catch (e) { /* ignore */ } } releases = []; };

function renderTracks() {
  var root = $('tracks');
  root.innerHTML = '';
  if (!session) return;
  var tracks = session.visibleTracks || [];
  for (var i = 0; i < tracks.length; i++) {
    (function (track) {
      var el = document.createElement('div');
      el.className = 'track';
      el.innerHTML = '<span class="name"></span><span class="gain"></span><button class="mute">M</button><button class="solo">S</button>';
      el.querySelector('.name').textContent = track.name.value || track.id;
      el.querySelector('.gain').textContent = track.gain && track.gain.display ? (track.gain.display.value || '') : '';
      el.querySelector('.mute').classList.toggle('on', track.mute ? !!track.mute.on : false);
      el.querySelector('.solo').classList.toggle('on', track.solo ? !!track.solo.on : false);
      el.querySelector('.mute').onclick = function () { track.mute.toggle(); };
      el.querySelector('.solo').onclick = function () { track.solo.toggle(); };
      root.appendChild(el);
    })(tracks[i]);
  }
}

async function bindSession() {
  release();
  session = luna.sessions.current();
  if (!session) {
    $('status').textContent = 'no session open';
    $('tracks').innerHTML = '';
    return;
  }
  await session.ready();
  $('status').textContent = session.name.value || session.uid;
  var t = session.transport;
  var paintTransport = function () {
    $('location').textContent = Luna.formatBarBeat(t.location.value ? t.location.value.bar_beat : undefined);
    $('play').classList.toggle('on', t.playing.value === true);
  };
  paintTransport();
  keep(t.location.onChange(paintTransport));
  keep(t.playing.onChange(paintTransport));
  $('play').onclick = function () { t.play(); };
  $('stop').onclick = function () { t.stop(); };
  await Promise.all(session.visibleTracks.map(function (track) {
    return Promise.all([track.loadStrip(), track.controls.load()]);
  }));
  renderTracks();
  keep(session.tracks.onChange(renderTracks));
  session.visibleTracks.forEach(function (track) {
    keep(track.name.onChange(renderTracks));
    keep(track.gain.display.onChange(renderTracks));
    keep(track.mute.real.onChange(renderTracks));
    keep(track.solo.real.onChange(renderTracks));
  });
}

async function checkBridge() {
  try {
    var r = await fetch('http://127.0.0.1:8790/health', { method: 'GET' });
    var j = await r.json();
    $('bridge-status').innerHTML = j.ok ? '<b>bridge up</b> — gateway can drive this session' : 'bridge answered but LUNA is not connected';
  } catch (e) {
    $('bridge-status').textContent = 'bridge server not running — start it with Start-Billet-LUNA-Bridge.ps1';
  }
}

async function connect() {
  for (;;) {
    try {
      luna = await Luna.connect();
      break;
    } catch (e) {
      $('status').textContent = e instanceof Luna.NotRunning ? 'waiting for LUNA...' : (e.message || String(e));
      await new Promise(function (r) { setTimeout(r, 1500); });
    }
  }
  Luna.bindShortcuts(luna);
  await luna.sessions.ready();
  luna.sessions.focused.onChange(bindSession);
  luna.sessions.items.onChange(bindSession);
  luna.status.onChange(function () {
    if (luna.status.value === 'disconnected') $('status').textContent = 'reconnecting...';
  });
  await bindSession();
  await checkBridge();
  setInterval(checkBridge, 10000);
}

connect();
