// billet_premiere_bridge.jsx
// ============================================================================
// Billet Audio Works — Premiere Pro bridge (ExtendScript, ES3 + QE DOM).
//
// WHAT IT IS
//   A real bridge, not a stub. Transport is JSON job/result files — no
//   WebSocket, no COM:
//     gateway writes premiere_job.json
//       -> Billet Premiere CEP panel (inside Premiere) polls that file,
//          runs this script with $.evalFile()
//       -> this script reads the job, runs the action, writes
//          premiere_result.json
//       -> gateway polls the result file (matched by job id) and
//          returns the bridge's answer.
//   (No panel yet? Run it by hand: File > Scripts > Run Script File,
//   with a job file already written — see the job protocol below.)
//
// JOB PROTOCOL
//   Job file    : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\premiere_job.json
//                 (override with env BILLET_PREMIERE_JOB)
//   Result file : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\premiere_result.json
//                 (override with env BILLET_PREMIERE_RESULT)
//   Job shape   : {"id": "<job id>", "action": "<name>", "params": {...}}
//   Result shape: {"ok": true|false, "id": "<job id>", "action": "<name>",
//                  "result": {...}, "error": "<message or null>"}
//
// ACTIONS
//   project_info, import_media, create_sequence, insert_clip, trim_clip,
//   move_clip, remove_clip, add_marker, add_effect, add_caption_track,
//   export, run_script
//
// REQUIRES
//   Premiere Pro open with a project. QE DOM needs app.enableQE() —
//   available in CEP panels and in ExtendScript run from Premiere.
//   Premiere has NO headless mode and NO CLI: it must be open, and a modal
//   dialog (missing media, plugin prompt) stalls the bridge until someone
//   clicks it.
//
// CANNOT BE CONTROLLED (honest limits — do not claim otherwise)
//   * Change a timeline clip's speed or direction — there is no setter in
//     ExtendScript or in UXP. Speed changes are hand work in the UI.
//   * Remove an effect from a clip via script — no API for it.
//   * Generative Media / Generative Extend via script.
//   * Run headless — Premiere must be open with the project.
// ============================================================================

// ---------------------------------------------------------------------------
// Minimal JSON for ExtendScript (ES3 has no JSON object). Same parser as the
// AE bridge — kept self-contained so this file runs on its own.
// ---------------------------------------------------------------------------
function billet_parseJSON(text) {
    var i = 0, n = text.length;
    function err(msg) { throw new Error("JSON parse error at " + i + ": " + msg); }
    function skipWs() {
        while (i < n) {
            var c = text.charAt(i);
            if (c === " " || c === "\t" || c === "\r" || c === "\n") { i++; } else { break; }
        }
    }
    function parseValue() {
        skipWs();
        var c = text.charAt(i);
        if (c === "{") { return parseObject(); }
        if (c === "[") { return parseArray(); }
        if (c === '"') { return parseString(); }
        if (c === "t") { if (text.substr(i, 4) === "true") { i += 4; return true; } err("bad literal"); }
        if (c === "f") { if (text.substr(i, 5) === "false") { i += 5; return false; } err("bad literal"); }
        if (c === "n") { if (text.substr(i, 4) === "null") { i += 4; return null; } err("bad literal"); }
        return parseNumber();
    }
    function parseObject() {
        var o = {};
        i++;
        skipWs();
        if (text.charAt(i) === "}") { i++; return o; }
        while (true) {
            skipWs();
            var key = parseString();
            skipWs();
            if (text.charAt(i) !== ":") { err("expected ':'"); }
            i++;
            o[key] = parseValue();
            skipWs();
            var c = text.charAt(i);
            if (c === "}") { i++; return o; }
            if (c === ",") { i++; continue; }
            err("expected ',' or '}'");
        }
    }
    function parseArray() {
        var a = [];
        i++;
        skipWs();
        if (text.charAt(i) === "]") { i++; return a; }
        while (true) {
            a.push(parseValue());
            skipWs();
            var c = text.charAt(i);
            if (c === "]") { i++; return a; }
            if (c === ",") { i++; continue; }
            err("expected ',' or ']'");
        }
    }
    function parseString() {
        var s = "";
        i++;
        while (i < n) {
            var c = text.charAt(i);
            i++;
            if (c === '"') { return s; }
            if (c === "\\") {
                var e = text.charAt(i);
                i++;
                if (e === "n") { s += "\n"; }
                else if (e === "r") { s += "\r"; }
                else if (e === "t") { s += "\t"; }
                else if (e === "b") { s += "\b"; }
                else if (e === "f") { s += "\f"; }
                else if (e === "u") {
                    s += String.fromCharCode(parseInt(text.substr(i, 4), 16));
                    i += 4;
                } else { s += e; }
            } else { s += c; }
        }
        err("unterminated string");
        return s;
    }
    function parseNumber() {
        var start = i;
        while (i < n && "-+0123456789.eE".indexOf(text.charAt(i)) >= 0) { i++; }
        var num = parseFloat(text.substring(start, i));
        if (isNaN(num)) { err("bad number"); }
        return num;
    }
    var v = parseValue();
    skipWs();
    if (i < n) { err("trailing data"); }
    return v;
}

function billet_toJSON(v) {
    if (v === null || v === undefined) { return "null"; }
    var t = typeof v;
    if (t === "number") { return isFinite(v) ? String(v) : "null"; }
    if (t === "boolean") { return v ? "true" : "false"; }
    if (t === "string") {
        return '"' + v.replace(/\\/g, "\\\\").replace(/"/g, '\\"')
            .replace(/\n/g, "\\n").replace(/\r/g, "\\r").replace(/\t/g, "\\t") + '"';
    }
    if (v instanceof Array) {
        var parts = [];
        for (var a = 0; a < v.length; a++) { parts.push(billet_toJSON(v[a])); }
        return "[" + parts.join(",") + "]";
    }
    if (t === "object") {
        var kv = [];
        for (var k in v) {
            if (typeof v[k] === "function" || typeof v[k] === "undefined") { continue; }
            kv.push(billet_toJSON(String(k)) + ":" + billet_toJSON(v[k]));
        }
        return "{" + kv.join(",") + "}";
    }
    return "null";
}

// ---------------------------------------------------------------------------
// File helpers + job/result paths.
// ---------------------------------------------------------------------------
function billet_readFile(path) {
    var f = new File(path);
    if (!f.exists) { return null; }
    f.open("r");
    var t = f.read();
    f.close();
    return t;
}

function billet_writeFile(path, text) {
    var f = new File(path);
    var folder = new Folder(f.parent.fsName);
    if (!folder.exists) { folder.create(); }
    f.encoding = "UTF-8";
    f.open("w");
    f.write(text);
    f.close();
}

function billet_isMac() { return String($.os).indexOf("Mac") >= 0; }
var BILLET_SEP = billet_isMac() ? "/" : "\\";
function billet_jobsDir() {
    // Windows: %LOCALAPPDATA%\Billet Audio Works\MCP\jobs.
    // Mac: ~/Library/Application Support/Billet Audio Works/MCP/jobs (Folder.userData).
    if (billet_isMac()) { return Folder.userData.fsName + "/Billet Audio Works/MCP/jobs"; }
    var base = $.getenv("LOCALAPPDATA");
    if (!base || base === "") { base = Folder.userData.fsName; }
    return base + "\\Billet Audio Works\\MCP\\jobs";
}

var BILLET_JOB_PATH = $.getenv("BILLET_PREMIERE_JOB");
if (!BILLET_JOB_PATH || BILLET_JOB_PATH === "") {
    BILLET_JOB_PATH = billet_jobsDir() + BILLET_SEP + "premiere_job.json";
}
var BILLET_RESULT_PATH = $.getenv("BILLET_PREMIERE_RESULT");
if (!BILLET_RESULT_PATH || BILLET_RESULT_PATH === "") {
    BILLET_RESULT_PATH = billet_jobsDir() + BILLET_SEP + "premiere_result.json";
}

// QE DOM time is in ticks: 254016000000 ticks per second.
var BILLET_TICKS_PER_SECOND = 254016000000;
function billet_toTicks(seconds) {
    return Math.round(Number(seconds) * BILLET_TICKS_PER_SECOND);
}
function billet_fromTicks(ticks) {
    return Number(ticks) / BILLET_TICKS_PER_SECOND;
}

// ---------------------------------------------------------------------------
// Helpers.
// ---------------------------------------------------------------------------
function billet_requireProject() {
    if (!app.project) { throw new Error("no project open in Premiere Pro"); }
    return app.project;
}

function billet_qe() {
    try {
        return app.enableQE();
    } catch (e) {
        throw new Error("QE DOM unavailable (" + e.message +
            ") — run this bridge from inside Premiere (CEP panel) not from an outside script host");
    }
}

function billet_activeSequence() {
    var seq = app.project.activeSequence;
    if (!seq) { throw new Error("no active sequence — open a sequence in a timeline panel first"); }
    return seq;
}

// Recursively search the project panel for an item by name (clip, bin, seq).
function billet_findItemByName(root, name) {
    for (var i = 0; i < root.children.numItems; i++) {
        var child = root.children[i];
        if (child.name === name) { return child; }
        if (child.type === ProjectItemType.BIN) {
            var found = billet_findItemByName(child, name);
            if (found) { return found; }
        }
    }
    return null;
}

function billet_findBin(root, name) {
    if (!name) { return root; }
    for (var i = 0; i < root.children.numItems; i++) {
        var child = root.children[i];
        if (child.type === ProjectItemType.BIN) {
            if (child.name === name) { return child; }
            var deep = billet_findBin(child, name);
            if (deep && deep !== child) { return deep; }
        }
    }
    return null;
}

function billet_findPresetFile(name, kind) {
    // kind: "sequence" (.sqpreset) or "export" (.epr)
    var ext = (kind === "export") ? ".epr" : ".sqpreset";
    var roots = [];
    var pf = $.getenv("ProgramFiles");
    var appData = $.getenv("APPDATA");
    var docs = $.getenv("USERPROFILE") + "\\Documents";
    var years = ["2026", "2025", "2024", "2023"];
    var y;
    if (kind === "sequence") {
        for (y = 0; y < years.length; y++) {
            roots.push(pf + "\\Adobe\\Adobe Premiere Pro " + years[y] + "\\Settings\\SequencePresets");
        }
    } else {
        for (y = 0; y < years.length; y++) {
            roots.push(pf + "\\Adobe\\Adobe Media Encoder " + years[y] + "\\MediaIO\\systempresets");
            roots.push(appData + "\\Adobe\\Adobe Media Encoder\\" + years[y] + "\\Presets");
            roots.push(docs + "\\Adobe\\Adobe Media Encoder\\" + years[y] + "\\Presets");
        }
        roots.push(appData + "\\Adobe\\Common\\AME\\Presets");
    }
    if (billet_isMac()) {
        // Mac: presets live inside the app bundles and in ~/Documents/Adobe.
        var home = new Folder("~").fsName;
        roots = [];
        for (y = 0; y < years.length; y++) {
            if (kind === "sequence") {
                roots.push("/Applications/Adobe Premiere Pro " + years[y] + "/Adobe Premiere Pro " + years[y] + ".app/Contents/Settings/SequencePresets");
            } else {
                roots.push("/Applications/Adobe Media Encoder " + years[y] + "/Adobe Media Encoder " + years[y] + ".app/Contents/MediaIO/systempresets");
                roots.push(home + "/Documents/Adobe/Adobe Media Encoder/" + years[y] + "/Presets");
                roots.push(home + "/Library/Application Support/Adobe/Adobe Media Encoder/" + years[y] + "/Presets");
            }
        }
    }
    var searched = [];
    for (var r = 0; r < roots.length; r++) {
        var folder = new Folder(roots[r]);
        if (!folder.exists) { searched.push(roots[r] + " (absent)"); continue; }
        searched.push(roots[r]);
        var files = folder.getFiles("*" + ext);
        for (var f = 0; f < files.length; f++) {
            var base = String(files[f].name).replace(ext, "");
            if (base.toLowerCase() === String(name).toLowerCase() ||
                base.toLowerCase().indexOf(String(name).toLowerCase()) >= 0) {
                return { path: files[f].fsName, searched: searched };
            }
        }
    }
    return { path: null, searched: searched };
}

// TrackItem (QE) summary.
function billet_clipSummary(clip) {
    var s = { name: null, start: null, end: null, inPoint: null, outPoint: null };
    try { s.name = clip.name; } catch (e) {}
    try { s.start = billet_fromTicks(clip.start); } catch (e2) {}
    try { s.end = billet_fromTicks(clip.end); } catch (e3) {}
    try { s.inPoint = billet_fromTicks(clip.inPoint); } catch (e4) {}
    try { s.outPoint = billet_fromTicks(clip.outPoint); } catch (e5) {}
    return s;
}

function billet_trackClips(track) {
    var out = [];
    var count = 0;
    try { count = track.numItems; } catch (e) { count = 0; }
    for (var i = 0; i < count; i++) {
        try { out.push(billet_clipSummary(track.getItemAt(i))); } catch (e2) {}
    }
    return out;
}

// ---------------------------------------------------------------------------
// Actions.
// ---------------------------------------------------------------------------
function billet_project_info(p) {
    var proj = billet_requireProject();
    var seqs = [];
    for (var i = 0; i < proj.sequences.numSequences; i++) {
        var s = proj.sequences[i];
        seqs.push({ name: s.name, id: String(s.sequenceID),
                    videoTracks: s.videoTracks.numTracks,
                    audioTracks: s.audioTracks.numTracks });
    }
    var items = [];
    function walk(bin, prefix) {
        for (var j = 0; j < bin.children.numItems; j++) {
            var c = bin.children[j];
            var mediaPath = null;
            try { mediaPath = c.getMediaPath(); } catch (e) {}
            items.push({ name: c.name, type: String(c.type),
                         path: prefix + c.name, mediaPath: mediaPath });
            if (c.type === ProjectItemType.BIN) { walk(c, prefix + c.name + "/"); }
        }
    }
    walk(proj.rootItem, "");
    var active = null;
    try {
        var seq = proj.activeSequence;
        if (seq) {
            var qe = billet_qe();
            var qSeq = qe.project.getActiveSequence();
            var vTracks = [], aTracks = [];
            for (var v = 0; v < seq.videoTracks.numTracks; v++) {
                vTracks.push({ index: v, name: seq.videoTracks[v].name,
                               clips: billet_trackClips(qSeq.getVideoTrackAt(v)) });
            }
            for (var a = 0; a < seq.audioTracks.numTracks; a++) {
                aTracks.push({ index: a, name: seq.audioTracks[a].name,
                               clips: billet_trackClips(qSeq.getAudioTrackAt(a)) });
            }
            var markers = [];
            for (var m = 0; m < seq.markers.numMarkers; m++) {
                var mk = seq.markers.getMarkerAt(m);
                markers.push({ time: mk.start.seconds, name: mk.name, comments: mk.comments });
            }
            active = { name: seq.name, id: String(seq.sequenceID),
                       videoTracks: vTracks, audioTracks: aTracks, markers: markers };
        }
    } catch (e) {
        active = { error: "active sequence detail unavailable: " + e.message };
    }
    return {
        appVersion: app.version,
        projectName: proj.name,
        projectPath: proj.path,
        sequences: seqs, items: items, activeSequence: active
    };
}

function billet_import_media(p) {
    var proj = billet_requireProject();
    var bin = proj.rootItem;
    if (p.bin) {
        var found = billet_findBin(proj.rootItem, p.bin);
        if (found) { bin = found; }
        else { bin = proj.rootItem.createBin(p.bin); }
    }
    var files = p.files || [];
    if (files.length === 0) { throw new Error("import_media needs files: [paths]"); }
    for (var i = 0; i < files.length; i++) {
        if (!new File(files[i]).exists) {
            throw new Error("file not found: " + files[i]);
        }
    }
    proj.importFiles(files, true, bin, false);
    var imported = [];
    for (var j = 0; j < files.length; j++) {
        var base = files[j].replace(/^.*[\\\/]/, "");
        var item = billet_findItemByName(proj.rootItem, base);
        imported.push({ file: files[j], foundInProject: !!item,
                        name: item ? item.name : null });
    }
    return { bin: bin.name, imported: imported };
}

function billet_create_sequence(p) {
    var proj = billet_requireProject();
    var name = p.name || "Billet Sequence";
    var presetPath = p.presetPath || null;
    if (!presetPath && p.preset) {
        var found = billet_findPresetFile(p.preset, "sequence");
        if (found.path) { presetPath = found.path; }
        else {
            throw new Error("sequence preset '" + p.preset + "' not found. Searched: " +
                found.searched.join("; ") +
                ". Pass presetPath with the full path to a .sqpreset file.");
        }
    }
    if (!presetPath) {
        throw new Error("create_sequence needs a preset: pass preset (name, e.g. 'DSLR 1080p30') " +
            "or presetPath (full path to a .sqpreset file). Premiere cannot create a " +
            "sequence from nothing — it always copies a preset.");
    }
    var seq = proj.createNewSequence(name, presetPath);
    return { name: seq.name, id: String(seq.sequenceID), presetUsed: presetPath };
}

function billet_insert_clip(p) {
    var proj = billet_requireProject();
    var seq = billet_activeSequence();
    var qe = billet_qe();
    var qSeq = qe.project.getActiveSequence();
    var item = null;
    if (p.mediaPath) {
        var base = p.mediaPath.replace(/^.*[\\\/]/, "");
        item = billet_findItemByName(proj.rootItem, base);
        if (!item) { throw new Error("clip '" + base + "' is not in the project — import it first (premiere_import_media)"); }
    } else if (p.clip) {
        item = billet_findItemByName(proj.rootItem, p.clip);
        if (!item) { throw new Error("clip '" + p.clip + "' not found in the project"); }
    } else {
        throw new Error("insert_clip needs clip (project item name) or mediaPath");
    }
    var trackIndex = (p.track !== undefined) ? p.track : 0;
    var timeTicks = billet_toTicks(p.time || 0);
    var mode = (p.mode || "insert").toLowerCase();
    var track;
    if (p.audio) { track = qSeq.getAudioTrackAt(trackIndex); }
    else { track = qSeq.getVideoTrackAt(trackIndex); }
    if (!track) { throw new Error("track " + trackIndex + " does not exist on the active sequence"); }
    if (mode === "overwrite") { track.overwriteClip(item, timeTicks); }
    else { track.insertClip(item, timeTicks); }
    return { sequence: seq.name, clip: item.name, track: trackIndex,
             time: p.time || 0, mode: mode };
}

function billet_trim_clip(p) {
    var seq = billet_activeSequence();
    var qe = billet_qe();
    var qSeq = qe.project.getActiveSequence();
    var trackIndex = (p.track !== undefined) ? p.track : 0;
    var clipIndex = (p.clipIndex !== undefined) ? p.clipIndex : 0;
    var track = p.audio ? qSeq.getAudioTrackAt(trackIndex) : qSeq.getVideoTrackAt(trackIndex);
    if (!track) { throw new Error("track " + trackIndex + " does not exist"); }
    var clip = track.getItemAt(clipIndex);
    if (!clip) { throw new Error("no clip at index " + clipIndex + " on track " + trackIndex); }
    var before = billet_clipSummary(clip);
    var tried = [];
    if (p.inPoint !== undefined) {
        try { clip.setInPoint(billet_toTicks(p.inPoint), true); }
        catch (e) { tried.push("setInPoint failed: " + e.message); }
    }
    if (p.outPoint !== undefined) {
        try { clip.setOutPoint(billet_toTicks(p.outPoint), true); }
        catch (e2) { tried.push("setOutPoint failed: " + e2.message); }
    }
    if (tried.length > 0) {
        throw new Error("trim not fully applied: " + tried.join("; ") +
            " — this build of Premiere may not expose QE trim setters");
    }
    return { sequence: seq.name, track: trackIndex, clipIndex: clipIndex,
             before: before, after: billet_clipSummary(clip) };
}

function billet_move_clip(p) {
    var seq = billet_activeSequence();
    var qe = billet_qe();
    var qSeq = qe.project.getActiveSequence();
    var trackIndex = (p.track !== undefined) ? p.track : 0;
    var clipIndex = (p.clipIndex !== undefined) ? p.clipIndex : 0;
    var track = p.audio ? qSeq.getAudioTrackAt(trackIndex) : qSeq.getVideoTrackAt(trackIndex);
    if (!track) { throw new Error("track " + trackIndex + " does not exist"); }
    var clip = track.getItemAt(clipIndex);
    if (!clip) { throw new Error("no clip at index " + clipIndex + " on track " + trackIndex); }
    var before = billet_clipSummary(clip);
    var newTime = p.time;
    if (newTime === undefined) { throw new Error("move_clip needs time (seconds)"); }
    var moved = false;
    var method = null;
    try {
        clip.move(billet_toTicks(newTime));
        moved = true;
        method = "QE move()";
    } catch (e) {
        // Fallback: remove + re-insert at the new time.
        try {
            var src = null;
            try { src = clip.projectItem; } catch (e2) {}
            if (!src) { throw new Error("QE move() unavailable and the clip's source item is not readable, so remove+re-insert is not safe"); }
            var inPt = clip.inPoint, outPt = clip.outPoint;
            clip.remove();
            var inserted = track.insertClip(src, billet_toTicks(newTime));
            if (inserted) {
                try { inserted.setInPoint(inPt, true); } catch (e3) {}
                try { inserted.setOutPoint(outPt, true); } catch (e4) {}
            }
            moved = true;
            method = "remove + re-insert";
        } catch (e5) {
            throw new Error("move failed: QE move() error + fallback error: " + e5.message);
        }
    }
    return { sequence: seq.name, track: trackIndex, clipIndex: clipIndex,
             before: before, after: billet_clipSummary(track.getItemAt(clipIndex)),
             method: method, moved: moved };
}

function billet_remove_clip(p) {
    var seq = billet_activeSequence();
    var qe = billet_qe();
    var qSeq = qe.project.getActiveSequence();
    var trackIndex = (p.track !== undefined) ? p.track : 0;
    var clipIndex = (p.clipIndex !== undefined) ? p.clipIndex : 0;
    var track = p.audio ? qSeq.getAudioTrackAt(trackIndex) : qSeq.getVideoTrackAt(trackIndex);
    if (!track) { throw new Error("track " + trackIndex + " does not exist"); }
    var clip = track.getItemAt(clipIndex);
    if (!clip) { throw new Error("no clip at index " + clipIndex + " on track " + trackIndex); }
    var before = billet_clipSummary(clip);
    clip.remove();
    return { sequence: seq.name, track: trackIndex, clipIndex: clipIndex,
             removed: before };
}

function billet_run_script(p) {
    // Run another .jsx through this bridge. The gateway allowlists the
    // path first; this is the second check — the script must exist, end
    // in .jsx, and sit under one of the allowedRoots the gateway sent.
    var script = p.script;
    if (!script) { throw new Error("run_script needs script (full path to a .jsx file)"); }
    if (String(script).toLowerCase().slice(-4) !== ".jsx") {
        throw new Error("run_script only runs .jsx files, got: " + script);
    }
    var f = new File(script);
    if (!f.exists) { throw new Error("script file not found: " + script); }
    var roots = p.allowedRoots || [];
    var norm = String(script).toLowerCase().replace(/\//g, "\\");
    var allowed = false;
    for (var r = 0; r < roots.length; r++) {
        var root = String(roots[r]).toLowerCase().replace(/\//g, "\\");
        if (root !== "" && norm.indexOf(root) === 0) { allowed = true; break; }
    }
    if (!allowed) {
        throw new Error("script is outside the allowlist: " + script +
            ". Allowed roots: " + roots.join("; "));
    }
    $.evalFile(new File(script));
    return { script: script,
             note: "Ran via $.evalFile — the script's own output (if any) is in the Events panel / ExtendScript log, not in this result." };
}

function billet_add_marker(p) {
    var seq = billet_activeSequence();
    var time = p.seconds;
    if (time === undefined) { throw new Error("add_marker needs seconds"); }
    var marker = seq.markers.createMarker(time);
    if (p.name) { marker.name = p.name; }
    if (p.comments) { marker.comments = p.comments; }
    if (p.chapter) {
        try { marker.setTypeAsChapter(); } catch (e) {}
    }
    return { sequence: seq.name, time: time, name: marker.name,
             comments: marker.comments };
}

function billet_add_effect(p) {
    var proj = billet_requireProject();
    var seq = billet_activeSequence();
    var qe = billet_qe();
    var qSeq = qe.project.getActiveSequence();
    var trackIndex = (p.track !== undefined) ? p.track : 0;
    var clipIndex = (p.clipIndex !== undefined) ? p.clipIndex : 0;
    var track = p.audio ? qSeq.getAudioTrackAt(trackIndex) : qSeq.getVideoTrackAt(trackIndex);
    if (!track) { throw new Error("track " + trackIndex + " does not exist"); }
    var clip = track.getItemAt(clipIndex);
    if (!clip) { throw new Error("no clip at index " + clipIndex + " on track " + trackIndex); }
    var effect = null;
    try {
        effect = p.audio ? qe.project.getAudioEffectByName(p.effect)
                         : qe.project.getVideoEffectByName(p.effect);
    } catch (e) {
        throw new Error("effect '" + p.effect + "' not found by QE name lookup: " + e.message);
    }
    if (!effect) { throw new Error("effect '" + p.effect + "' not found — check the exact effect name as shown in the Effects panel"); }
    if (p.audio) { clip.addAudioEffect(effect); }
    else { clip.addVideoEffect(effect); }
    // Best-effort parameter set via the public Component API.
    var applied = {}, skipped = [];
    if (p.values) {
        try {
            var pubSeq = proj.activeSequence;
            var pubTrack = p.audio ? pubSeq.audioTracks[trackIndex] : pubSeq.videoTracks[trackIndex];
            var pubClip = pubTrack.clips[clipIndex];
            var comps = pubClip.components;
            var target = null;
            for (var c = 0; c < comps.numItems; c++) {
                if (comps[c].displayName === p.effect || comps[c].matchName === p.effect) {
                    target = comps[c]; break;
                }
            }
            if (target) {
                for (var k in p.values) {
                    var done = false;
                    for (var pr = 0; pr < target.properties.numItems; pr++) {
                        var prop = target.properties[pr];
                        if (prop.displayName === k || prop.matchName === k) {
                            try { prop.setValue(p.values[k], true); applied[k] = p.values[k]; done = true; }
                            catch (e2) { skipped.push(k + " (" + e2.message + ")"); done = true; }
                            break;
                        }
                    }
                    if (!done) { skipped.push(k + " (no such parameter on this effect)"); }
                }
            } else {
                skipped.push("(effect added, but its parameters were not reachable to set — set them in the Effect Controls panel)");
            }
        } catch (e3) {
            skipped.push("(parameter set skipped: " + e3.message + ")");
        }
    }
    return { sequence: seq.name, track: trackIndex, clipIndex: clipIndex,
             effect: p.effect, applied: applied, skipped: skipped,
             note: "Removing this effect later is NOT possible via script — delete it by hand in Effect Controls." };
}

function billet_add_caption_track(p) {
    var seq = billet_activeSequence();
    var file = p.file;
    if (!file) { throw new Error("add_caption_track needs file (path to a .srt or .vtt)"); }
    if (!new File(file).exists) { throw new Error("caption file not found: " + file); }
    var ext = String(file).split(".").pop().toLowerCase();
    if (ext !== "srt" && ext !== "vtt") {
        throw new Error("caption file must be .srt or .vtt, got ." + ext);
    }
    var tried = [];
    var track = null;
    // Route 1: Sequence.createCaptionTrack() (Premiere 24+) then import.
    try {
        if (typeof seq.createCaptionTrack === "function") {
            track = seq.createCaptionTrack();
            if (track && typeof track.importCaptionFile === "function") {
                track.importCaptionFile(new File(file));
                return { sequence: seq.name, file: file, method: "createCaptionTrack + importCaptionFile" };
            }
            tried.push("createCaptionTrack worked but the track has no importCaptionFile");
        } else {
            tried.push("Sequence.createCaptionTrack not present in this Premiere version");
        }
    } catch (e) { tried.push("createCaptionTrack route: " + e.message); }
    // Route 2: Sequence.importCaptionFile().
    try {
        if (typeof seq.importCaptionFile === "function") {
            seq.importCaptionFile(new File(file));
            return { sequence: seq.name, file: file, method: "Sequence.importCaptionFile" };
        }
        tried.push("Sequence.importCaptionFile not present");
    } catch (e2) { tried.push("importCaptionFile route: " + e2.message); }
    // Route 3: QE sequence importCaption.
    try {
        var qe = billet_qe();
        var qSeq = qe.project.getActiveSequence();
        if (typeof qSeq.importCaption === "function") {
            qSeq.importCaption(file);
            return { sequence: seq.name, file: file, method: "QE importCaption" };
        }
        tried.push("QE importCaption not present");
    } catch (e3) { tried.push("QE route: " + e3.message); }
    throw new Error("could not add captions in this Premiere version. Tried: " + tried.join(" | ") +
        ". Workaround: File > Import the .srt/.vtt, drag it to a track, or use the Text panel > Captions tab.");
}

function billet_export(p) {
    var seq = billet_activeSequence();
    var output = p.output;
    if (!output) { throw new Error("export needs output (full file path)"); }
    var presetPath = p.presetPath || null;
    if (!presetPath && p.preset) {
        var found = billet_findPresetFile(p.preset, "export");
        if (found.path) { presetPath = found.path; }
        else {
            throw new Error("export preset '" + p.preset + "' not found. Searched: " +
                found.searched.join("; ") +
                ". Pass presetPath with the full path to a .epr file.");
        }
    }
    if (!presetPath) {
        throw new Error("export needs a preset: pass preset (name, e.g. 'H.264 Match Source - High bitrate') " +
            "or presetPath (full path to a .epr file). Media Encoder presets live in " +
            "Documents\\Adobe\\Adobe Media Encoder\\<year>\\Presets or the AME install folder.");
    }
    var outDir = new Folder(output.replace(/[\\\/][^\\\/]*$/, ""));
    if (outDir && !outDir.exists) { outDir.create(); }
    try { app.encoder.launchEncoder(); } catch (e) {}
    var workArea = p.workArea ? true : false;
    var removeOnDone = (p.removeUponCompletion === undefined) ? 1 : (p.removeUponCompletion ? 1 : 0);
    var jobId = app.encoder.encodeSequence(seq, output, presetPath, workArea, removeOnDone);
    return { sequence: seq.name, output: output, presetUsed: presetPath,
             encoderJobId: String(jobId),
             note: "Queued in Adobe Media Encoder — watch it in the AME Queue panel. " +
                   "The file appears at the output path when AME finishes." };
}

// ---------------------------------------------------------------------------
// Dispatch.
// ---------------------------------------------------------------------------
function billet_run(job) {
    var action = job.action;
    var params = job.params || {};
    switch (action) {
        case "project_info": return billet_project_info(params);
        case "import_media": return billet_import_media(params);
        case "create_sequence": return billet_create_sequence(params);
        case "insert_clip": return billet_insert_clip(params);
        case "trim_clip": return billet_trim_clip(params);
        case "move_clip": return billet_move_clip(params);
        case "remove_clip": return billet_remove_clip(params);
        case "add_marker": return billet_add_marker(params);
        case "add_effect": return billet_add_effect(params);
        case "add_caption_track": return billet_add_caption_track(params);
        case "export": return billet_export(params);
        case "run_script": return billet_run_script(params);
        default: throw new Error("unknown action '" + action + "'");
    }
}

function billet_main() {
    var result = { ok: false, id: null, action: null, result: null, error: null,
                   bridge: "billet_premiere_bridge.jsx" };
    try {
        var raw = billet_readFile(BILLET_JOB_PATH);
        if (raw === null || raw === "") {
            throw new Error("no job file found at " + BILLET_JOB_PATH +
                " — the CEP panel / gateway must write the job first.");
        }
        var job = billet_parseJSON(raw);
        result.id = job.id || null;
        result.action = job.action || null;
        result.result = billet_run(job);
        result.ok = true;
    } catch (e) {
        result.ok = false;
        result.error = e.message;
    }
    try {
        billet_writeFile(BILLET_RESULT_PATH, billet_toJSON(result));
    } catch (e2) {
        $.writeln("BILLET PREMIERE BRIDGE: could not write result file: " + e2.message);
    }
    return result.ok;
}

billet_main();
