// Billet LUNA Bridge — logic.js
//
// Engine logic with NO DOM in it, so the same file is shared by:
//   1. the LUNA Add On panel (index.html -> main.js), and
//   2. the Node bridge server (server/luna-bridge-server.mjs), which is
//      what the Billet MCP Gateway talks to on 127.0.0.1:8790.
//
// Everything here takes SDK objects (a Luna client, a Luna.Session) and
// returns plain JSON or performs one engine action. Tests run this file
// against Luna.MockEngine — no LUNA needed.
//
// Architecture (verified against the real SDK, @uaudio/luna-builder-sdk):
//   * An Add On panel is a web page. It CANNOT listen on a port.
//   * LUNA's engine listens on port 4718; the SDK talks to it over
//     WebSocket (Luna.connect()).
//   * So the bridge is a small Node server that loads the SDK, connects
//     to the engine on 4718, and serves the HTTP endpoints in
//     luna_tools_spec.json on 127.0.0.1:8790 for the gateway only.
//     That is the same shape as UA's own Spark MCP example (its server/
//     folder is a Node MCP server that loads the SDK from vendor/).
//   * `ua-builder serve` ALSO defaults to port 8790 — that is the dev
//     server for the panel page. Do not run `ua-builder serve` and the
//     bridge server at the same time; the bridge owns 8790 in production.
//
// Honest limits (SDK, LUNA 3.1.2):
//   * No audio streaming — the SDK carries MIDI/control only, not audio.
//     No live metering / live listening from an Add On or the bridge.
//   * No DSP plug-ins can be built — plugin_shootout loads EXISTING UADx
//     plug-ins and prints them; it does not build a plug-in.
//   * exportMain() renders the whole session as MP3 into the package's
//     "Exported Files" folder (LUNA names the file "<session> - Main
//     Output.wav" although it is an MP3, SDK fact 252). bounceMain()
//     writes a real 32-bit float WAV to a path you give it.
//   * Windows is UNTESTED for this bridge until it passes the checklist
//     in README-Billet-LUNA-Bridge.md on Fast's tower. Do not claim it
//     works on Windows until then.

(function (root) {
  'use strict';

  var TICKS_PER_BEAT = 96e9; // Luna.TICKS_PER_BEAT — keep in sync with the SDK

  function err(code, message) {
    var e = new Error(message || code);
    e.code = code;
    return e;
  }

  function isNoSession(e) {
    return e && (e.code === 'no_session' || /no session/i.test(e.message || ''));
  }

  async function requireSession(luna) {
    var session;
    try {
      session = await luna.session();
    } catch (e) {
      if (isNoSession(e)) throw err('no_session_open', 'No session is open in LUNA.');
      throw e;
    }
    if (!session) throw err('no_session_open', 'No session is open in LUNA.');
    await session.ready();
    return session;
  }

  function findTrack(session, nameOrIndex) {
    var tracks = session.visibleTracks || session.tracksInOrder || [];
    if (typeof nameOrIndex === 'number' || /^\d+$/.test(String(nameOrIndex))) {
      var idx = Number(nameOrIndex);
      if (tracks[idx]) return tracks[idx];
    }
    var want = String(nameOrIndex).toLowerCase();
    var found = tracks.find(function (t) { return (t.name.value || '').toLowerCase() === want; });
    if (found) return found;
    found = tracks.find(function (t) { return (t.name.value || '').toLowerCase().indexOf(want) !== -1; });
    if (found) return found;
    throw err('track_not_found', 'No track named "' + nameOrIndex + '" in this session.');
  }

  async function loadStrip(track) {
    try { await track.loadStrip(); } catch (e) { /* strip may already be loaded */ }
    try { await track.controls.load(); } catch (e) { /* optional */ }
  }

  function trackRow(track) {
    var gain = track.gain ? track.gain : null;
    return {
      id: track.id,
      name: track.name.value || track.id,
      type: track.trackType ? (track.trackType.value || null) : null,
      colour: track.color ? (track.color.value ?? null) : null,
      level: gain && gain.normalized ? (gain.normalized.value ?? null) : null,
      gain_db: gain && gain.real ? (gain.real.value ?? null) : null,
      pan: track.pan && track.pan.normalized ? (track.pan.normalized.value ?? null) : null,
      mute: track.mute ? !!track.mute.on : null,
      solo: track.solo ? !!track.solo.on : null,
    };
  }

  function markerRow(m) {
    return {
      name: m.name ? (m.name.value || null) : null,
      tick: m.location ? (m.location.value ?? null) : null,
      bar_beat: m.barBeat ? (m.barBeat.value || null) : null,
    };
  }

  function beatsToTicks(beats) { return Math.round(Number(beats) * TICKS_PER_BEAT); }

  // Resolve a render range: {start,end} in beats, a marker name, or null (whole session).
  async function resolveRange(session, selection) {
    if (!selection || selection === 'whole' || selection === 'whole mix') return null;
    if (typeof selection === 'object' && selection.start !== undefined) {
      return { startTick: beatsToTicks(selection.start), stopTick: beatsToTicks(selection.end) };
    }
    var markers = (session.markers && session.markers.sorted) || [];
    var m = markers.find(function (x) { return (x.name.value || '').toLowerCase() === String(selection).toLowerCase(); });
    if (!m) throw err('marker_not_found', 'No marker named "' + selection + '".');
    var start = m.location.value || 0;
    var next = markers.filter(function (x) { return (x.location.value || 0) > start; })[0];
    return { startTick: start, stopTick: next ? (next.location.value || start + TICKS_PER_BEAT * 8) : start + TICKS_PER_BEAT * 8 };
  }

  function exportsDir(outputDir) {
    return outputDir || 'C:\\Rap Tyght\\LUNA Exports';
  }

  function safeFileName(name) {
    return String(name || 'Billet').replace(/[\\/:*?"<>|]/g, '-').replace(/\s+/g, ' ').trim() || 'Billet';
  }

  var BilletLunaLogic = {
    TICKS_PER_BEAT: TICKS_PER_BEAT,

    async sessionBrief(luna) {
      var session = await requireSession(luna);
      await Promise.all(session.visibleTracks.map(loadStrip));
      var inserts = [];
      for (var i = 0; i < session.visibleTracks.length; i++) {
        var t = session.visibleTracks[i];
        try {
          await t.effects.load();
          inserts.push(t.effects.items.filter(function (s) { return s.isEffectSlot && !s.isEmpty; }).map(function (s) { return s.pluginId ? s.pluginId.value : null; }).filter(Boolean));
        } catch (e) { inserts.push([]); }
      }
      return {
        ok: true,
        session: session.name.value || session.uid,
        tempo_bpm: session.transport && session.transport.tempo ? (session.transport.tempo.value ?? null) : null,
        transport: session.transport && session.transport.playing ? (session.transport.playing.value ? 'playing' : 'stopped') : null,
        loop: session.transport ? { enabled: session.transport.looping ? !!session.transport.looping.value : null, start: null, end: null } : null,
        markers: (session.markers.sorted || []).map(markerRow),
        tracks: session.visibleTracks.map(function (t, idx) {
          var row = trackRow(t);
          row.inserts = inserts[idx] || [];
          row.free_slots = null;
          return row;
        }),
      };
    },

    async sessionInfo(luna) {
      var session = await requireSession(luna);
      var sampleRate = null;
      try { sampleRate = luna.system && luna.system.sampleRate ? (luna.system.sampleRate.value ?? null) : null; } catch (e) { sampleRate = null; }
      var clips = 0;
      for (var i = 0; i < session.visibleTracks.length; i++) {
        try {
          var lane = session.playlistFor(session.visibleTracks[i]);
          await lane.clips.load();
          clips += lane.clips.items.length;
        } catch (e) { /* count what we can */ }
      }
      return {
        ok: true,
        session: session.name.value || session.uid,
        tempo_bpm: session.transport && session.transport.tempo ? (session.transport.tempo.value ?? null) : null,
        transport: session.transport && session.transport.playing ? (session.transport.playing.value ? 'playing' : 'stopped') : 'stopped',
        sample_rate: sampleRate,
        tracks: session.visibleTracks.map(function (t) {
          return { name: t.name.value || t.id, type: t.trackType ? (t.trackType.value || null) : null, clips: null };
        }),
        clips_total: clips,
      };
    },

    async transport(luna, args) {
      args = args || {};
      var session = await requireSession(luna);
      var t = session.transport;
      var action = String(args.action || '').toLowerCase();
      if (action === 'play') await t.play();
      else if (action === 'stop') await t.stop();
      else if (action === 'record') await t.record();
      else if (action === 'loop_on') { await t.looping.set(true); }
      else if (action === 'loop_off') { await t.looping.set(false); }
      else throw err('unknown_action', 'Unknown transport action "' + args.action + '" (play | stop | record | loop_on | loop_off).');
      if (args.marker) {
        var markers = session.markers.sorted || [];
        var m = markers.find(function (x) { return (x.name.value || '').toLowerCase() === String(args.marker).toLowerCase(); });
        if (!m) throw err('marker_not_found', 'No marker named "' + args.marker + '".');
        await t.seek(m.location.value || 0);
      }
      return { ok: true, transport: t.playing.value ? 'playing' : 'stopped', looping: t.looping ? !!t.looping.value : null };
    },

    async trackList(luna) {
      var session = await requireSession(luna);
      await Promise.all(session.visibleTracks.map(loadStrip));
      return { ok: true, tracks: session.visibleTracks.map(trackRow) };
    },

    async setTrack(luna, args) {
      args = args || {};
      if (!args.track && args.track !== 0) throw err('track_not_found', 'set_track needs args.track (name or index).');
      var session = await requireSession(luna);
      var track = findTrack(session, args.track);
      await loadStrip(track);
      var applied = {};
      await session.transaction('Billet: set track ' + (track.name.value || track.id), async function () {
        if (args.fader !== undefined && args.fader !== null) {
          await track.gain.normalized.set(Math.max(0, Math.min(1, Number(args.fader))));
          applied.fader = Math.max(0, Math.min(1, Number(args.fader)));
        }
        if (args.pan !== undefined && args.pan !== null) {
          // pan is -1..1 in the gateway API, 0..1 normalized in LUNA.
          var p = (Math.max(-1, Math.min(1, Number(args.pan))) + 1) / 2;
          await track.pan.normalized.set(p);
          applied.pan = Number(args.pan);
        }
        if (args.mute !== undefined && args.mute !== null) { await track.mute.real.set(!!args.mute); applied.mute = !!args.mute; }
        if (args.solo !== undefined && args.solo !== null) { await track.solo.real.set(!!args.solo); applied.solo = !!args.solo; }
      });
      return { ok: true, track: track.name.value || track.id, applied: applied };
    },

    async render(luna, args) {
      args = args || {};
      var session = await requireSession(luna);
      var range = await resolveRange(session, args.selection);
      var outDir = exportsDir(args.output_dir);
      var name = safeFileName(args.name || (session.name.value || 'Billet') + ' - Main');
      if ((args.format || 'wav').toLowerCase() === 'mp3') {
        // LUNA's own export: whole session only, MP3 into the package's
        // "Exported Files" folder (file is named .wav although it is MP3).
        var exp = await session.exportMain({ name: name });
        if (args.wait === false) return { ok: true, file: exp.file || null, format: 'mp3', state: exp.render.state.value || 'running', note: 'Render started, not waited for (wait:false). LUNA exportMain: whole session, MP3 in the package Exported Files folder.' };
        await exp.render.done();
        return { ok: true, file: exp.file || null, format: 'mp3', note: 'LUNA exportMain: whole session, MP3 in the package Exported Files folder.' };
      }
      var outPath = outDir.replace(/\\$/, '') + '\\' + name + '.wav';
      var bounce = await session.bounceMain({ outputPath: outPath, name: name, ...(range ? { range: range } : {}) });
      if (args.wait === false) return { ok: true, file: outPath, format: 'wav', state: bounce.render.state.value || 'running', note: 'Render started, not waited for (wait:false).' };
      await bounce.render.done();
      return { ok: true, file: outPath, format: 'wav' };
    },

    async exportStems(luna, args) {
      args = args || {};
      var session = await requireSession(luna);
      var versions = args.versions && args.versions.length ? args.versions : ['mix', 'instrumental', 'acapella', 'tv_mix', 'stems'];
      var outDir = exportsDir(args.output_dir);
      var base = safeFileName(session.name.value || 'Billet');
      var files = [];
      var tracks = session.visibleTracks;
      function isVocal(t) { return /vocal|vox|voice|lead/i.test(t.name.value || ''); }
      async function bounceChannels(uids, fileName) {
        var outPath = outDir.replace(/\\$/, '') + '\\' + fileName + '.wav';
        var r = await session.bounce({ channelUids: uids, outputPaths: [outPath], name: fileName });
        if (args.wait !== false) await r.render.done();
        files.push(outPath);
        return outPath;
      }
      if (versions.indexOf('mix') !== -1) {
        var mix = await session.bounceMain({ outputPath: outDir.replace(/\\$/, '') + '\\' + base + ' - Mix.wav', name: base + ' - Mix' });
        if (args.wait !== false) await mix.render.done();
        files.push(mix.file);
      }
      if (versions.indexOf('instrumental') !== -1) {
        var inst = tracks.filter(function (t) { return !isVocal(t); });
        if (inst.length) await bounceChannels(inst.map(function (t) { return t.id; }), base + ' - Instrumental');
      }
      if (versions.indexOf('acapella') !== -1) {
        var vox = tracks.filter(isVocal);
        if (vox.length) await bounceChannels(vox.map(function (t) { return t.id; }), base + ' - Acapella');
      }
      if (versions.indexOf('tv_mix') !== -1) {
        var tv = tracks.filter(function (t) { return !isVocal(t); });
        if (tv.length) await bounceChannels(tv.map(function (t) { return t.id; }), base + ' - TV Mix');
      }
      if (versions.indexOf('stems') !== -1) {
        for (var i = 0; i < tracks.length; i++) {
          await bounceChannels([tracks[i].id], base + ' - ' + safeFileName(tracks[i].name.value || tracks[i].id));
        }
      }
      return {
        ok: true,
        files: files,
        note: 'Instrumental = all tracks except ones named vocal/vox/voice/lead; acapella = only those tracks. Rename a track if the split is wrong.',
      };
    },

    async midiEdit(luna, args) {
      args = args || {};
      if (!args.track) throw err('track_not_found', 'midi_edit needs args.track.');
      if (!args.notes || !args.notes.length) throw err('out_of_range', 'midi_edit needs args.notes (at least one note).');
      var session = await requireSession(luna);
      var track = findTrack(session, args.track);
      var lane = session.playlistFor(track);
      await lane.clips.load();
      var notes = args.notes.map(function (n) {
        return { pitch: Number(n.pitch), startTick: beatsToTicks(n.start), stopTick: beatsToTicks(Number(n.start) + Number(n.duration || 1)), velocity: Number(n.velocity || 100) };
      });
      var firstStart = notes[0].startTick;
      var existing = lane.clips.items.find(function (c) {
        return (c.start.value || 0) <= firstStart && (c.stop.value || 0) > firstStart;
      });
      if (existing) {
        await existing.midi.ready();
        var rel = notes.map(function (n) {
          return { pitch: n.pitch, tick: n.startTick - (existing.start.value || 0), lengthTicks: n.stopTick - n.startTick, velocity: n.velocity, channel: 0 };
        });
        await existing.addNotes(rel);
        return { ok: true, track: track.name.value || track.id, notes_written: notes.length, clip: existing.id };
      }
      var made = await lane.createNotes(notes.map(function (n) {
        return { pitch: n.pitch, startTick: n.startTick, stopTick: n.stopTick, velocity: n.velocity };
      }));
      return { ok: true, track: track.name.value || track.id, notes_written: made.notes.length, clip: made.clip.id };
    },

    async pluginShootout(luna, args) {
      args = args || {};
      if (!args.track) throw err('track_not_found', 'plugin_shootout needs args.track.');
      if (!args.candidates || !args.candidates.length) throw err('plugin_not_found', 'plugin_shootout needs args.candidates (up to 3 UADx plug-in names).');
      if (args.candidates.length > 3) throw err('too_many_candidates', 'plugin_shootout takes at most 3 candidates.');
      var session = await requireSession(luna);
      var track = findTrack(session, args.track);
      await luna.plugins.load();
      var outDir = exportsDir(args.output_dir);
      var prints = [];
      for (var i = 0; i < args.candidates.length; i++) {
        var name = args.candidates[i];
        var found = luna.plugins.find(name);
        if (!found || !found.length) throw err('plugin_not_found', 'No installed plug-in matches "' + name + '".');
        var slot = await track.insert(found[0].id);
        var outPath = outDir.replace(/\\$/, '') + '\\' + safeFileName((track.name.value || 'Track') + ' - ' + name) + '.wav';
        var r = await session.bounce({ channelUids: [track.id], outputPaths: [outPath], name: name });
        if (args.wait !== false) await r.render.done();
        prints.push({ plugin: name, file: outPath });
        try { await slot.clear(); } catch (e) { /* leave the slot if clear fails */ }
      }
      return { ok: true, track: track.name.value || track.id, prints: prints, note: 'Listen to the prints and pick by ear in LUNA — the last candidate is NOT left loaded.' };
    },

    async closeSession(luna, args) {
      args = args || {};
      var session = await requireSession(luna);
      var name = session.name.value || session.uid;
      if (args.save_first) await session.save();
      await session.close();
      return { ok: true, closed: name };
    },

    async saveSession(luna) {
      var session = await requireSession(luna);
      await session.save();
      return { ok: true, saved: session.name.value || session.uid };
    },

    async createTrack(luna, args) {
      args = args || {};
      var session = await requireSession(luna);
      var type = String(args.type || 'audio').toLowerCase();
      var count = Number(args.count || 1);
      var created = [];
      if (type === 'bus') {
        var bus = await session.newBus({ name: args.name || 'Bus' });
        created.push(bus.name ? (bus.name.value || bus.id) : bus.id);
      } else {
        var trackType = type === 'midi' ? 'midi_matrix' : (type === 'instrument' ? 'instrument' : 'audio');
        var made = await session.newTrack({ name: args.name || 'Untitled', trackType: trackType, count: count });
        created = made.map(function (t) { return t.name.value || t.id; });
      }
      return { ok: true, created: created };
    },

    async setTempo(luna, args) {
      args = args || {};
      var bpm = Number(args.bpm);
      if (!Number.isFinite(bpm) || bpm < 20 || bpm > 300) throw err('tempo_out_of_range', 'Tempo must be 20-300 BPM.');
      var session = await requireSession(luna);
      await session.musical.ready();
      await session.musical.setTempoInEffectAt(bpm, session.transport.tick);
      return { ok: true, tempo_bpm: bpm };
    },

    async addClip(luna, args) {
      args = args || {};
      if (!args.track) throw err('track_not_found', 'add_clip needs args.track.');
      if (!args.type) throw err('type_mismatch', 'add_clip needs args.type (audio | midi).');
      var session = await requireSession(luna);
      var track = findTrack(session, args.track);
      var startTick = beatsToTicks(args.position || 0);
      if (args.type === 'midi') {
        var lane = session.playlistFor(track);
        var notes = (args.notes || []).map(function (n) {
          return { pitch: Number(n.pitch), startTick: startTick + beatsToTicks(n.start || 0), stopTick: startTick + beatsToTicks((n.start || 0) + (n.duration || 1)), velocity: Number(n.velocity || 100) };
        });
        if (!notes.length) notes = [{ pitch: 60, startTick: startTick, stopTick: startTick + TICKS_PER_BEAT, velocity: 100 }];
        var made = await lane.createNotes(notes);
        return { ok: true, track: track.name.value || track.id, clip: made.clip.id };
      }
      if (!args.file) throw err('file_not_found', 'add_clip (audio) needs args.file — an absolute audio file path.');
      var imported = await session.importPath(args.file);
      var lengthTicks = beatsToTicks(args.length || 4);
      var clip = await session.insertClip({ trackUid: track.id, sourceUid: imported.uid, startTick: startTick, stopTick: startTick + lengthTicks });
      return { ok: true, track: track.name.value || track.id, clip: clip.id };
    },

    async automation(luna, args) {
      args = args || {};
      if (!args.track) throw err('track_not_found', 'automation needs args.track.');
      if (!args.parameter) throw err('parameter_not_found', 'automation needs args.parameter (volume | pan).');
      var session = await requireSession(luna);
      var track = findTrack(session, args.track);
      await loadStrip(track);
      var param = String(args.parameter).toLowerCase();
      var control = null;
      if (param === 'volume' || param === 'gain' || param === 'level') control = track.gain;
      else if (param === 'pan') control = track.pan;
      else throw err('parameter_not_found', 'automation supports volume and pan. Plug-in parameters are not wired yet — got "' + args.parameter + '".');
      var lane = control.automation;
      await lane.load();
      if ((args.mode || 'read') === 'read') {
        return {
          ok: true, track: track.name.value || track.id, parameter: param,
          points: lane.breakpoints.map(function (b) { return { time: (b.start ? b.start.value : b.tick) / TICKS_PER_BEAT, value: b.value ? b.value.value : b.value }; }),
        };
      }
      if (!args.points || !args.points.length) throw err('out_of_range', 'automation write needs args.points [{time (beats), value}].');
      var points = args.points.map(function (p) {
        // volume is dB (native), pan is -1..1 in the gateway API -> 0..1 normalized.
        var v = param === 'pan' ? (Math.max(-1, Math.min(1, Number(p.value))) + 1) / 2 : Number(p.value);
        return { tick: beatsToTicks(p.time), value: v };
      });
      await lane.insert(points);
      return { ok: true, track: track.name.value || track.id, parameter: param, points: args.points };
    },

    async listSessions(luna, args) {
      args = args || {};
      var recent = [];
      try { recent = await luna.workspace.recentList(args.limit || 50); } catch (e) { recent = []; }
      var list = (recent.items || recent || []).map(function (r) {
        return { name: r.name || null, path: r.path || null, uid: r.uid || null, package_uid: r.uid || null, last_opened: r.lastOpened || null, tempo_bpm: null, tracks: null };
      });
      return { ok: true, sessions: list };
    },

    async openSession(luna, args) {
      args = args || {};
      if (!args.path && !args.uid) throw err('file_not_found', 'open_session needs args.path (a .luna path) or args.uid (a session package uid).');
      var uid = args.uid || null;
      if (!uid) {
        var recent = await luna.workspace.recentList(100);
        var items = recent.items || recent || [];
        var want = String(args.path).toLowerCase();
        var hit = items.find(function (r) { return (r.path || '').toLowerCase() === want || (r.name || '').toLowerCase() === want; });
        if (!hit) throw err('file_not_found', 'No recent LUNA session matches "' + args.path + '". Open it once in LUNA, or pass its package uid.');
        uid = hit.uid; // package uid — luna.sessions.open() takes the package uid
      }
      var session = await luna.sessions.open(uid);
      await session.ready();
      return { ok: true, session: session.name.value || session.uid };
    },
  };

  root.BilletLunaLogic = BilletLunaLogic;
  if (typeof module !== 'undefined' && module.exports) module.exports = BilletLunaLogic;
})(typeof globalThis !== 'undefined' ? globalThis : this);
