// test_premiere_bridge.js — drives the REAL billet_premiere_bridge.jsx
// with a fake Premiere Pro app (ExtendScript File/Folder/$, app + QE DOM).
//
// Run: node test_premiere_bridge.js
// No Premiere Pro needed. Each job runs the .jsx fresh in a vm context
// (as the CEP panel would with $.evalFile), sharing one fake app so a
// scenario can import -> insert -> trim -> move -> remove across jobs.
//
// What this does NOT prove: the real Premiere DOM (QE method names,
// preset search paths, Media Encoder queueing). Those need the live
// Windows test with Premiere open (see CEP_INSTALL.md).
"use strict";
const fs = require("fs");
const os = require("os");
const path = require("path");
const vm = require("vm");

const HERE = __dirname;
const JSX = path.join(HERE, "billet_premiere_bridge.jsx");
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), "billet-premiere-"));
const JOB = path.join(TMP, "premiere_job.json");
const RESULT = path.join(TMP, "premiere_result.json");

process.env.BILLET_PREMIERE_JOB = JOB;
process.env.BILLET_PREMIERE_RESULT = RESULT;
process.env.LOCALAPPDATA = TMP;
process.env.APPDATA = TMP;
process.env.ProgramFiles = TMP;
process.env.USERPROFILE = TMP;

let passed = 0, failed = 0;
function check(name, ok, detail) {
    if (ok) { passed++; console.log("  PASS " + name); }
    else { failed++; console.log("  FAIL " + name + " " + (detail || "")); }
}

// ---------------------------------------------------------------------------
// ExtendScript File / Folder backed by real fs.
// ---------------------------------------------------------------------------
class FakeFile {
    constructor(p) { this.fsName = String(p); this.name = this.fsName.split(/[\\/]/).pop(); this.encoding = ""; }
    get exists() { return fs.existsSync(this.fsName); }
    get parent() { return new FakeFolder(path.dirname(this.fsName)); }
    open(mode) {
        this._mode = mode;
        if (mode === "w") { this._buf = ""; }
        else { this._buf = fs.readFileSync(this.fsName, "utf8"); }
        return true;
    }
    read() { return this._buf; }
    write(t) { this._buf = (this._buf || "") + t; return true; }
    close() {
        if (this._mode === "w") {
            fs.mkdirSync(path.dirname(this.fsName), { recursive: true });
            fs.writeFileSync(this.fsName, this._buf, "utf8");
        }
        return true;
    }
}

class FakeFolder {
    constructor(p) { this.fsName = String(p); }
    get exists() { return fs.existsSync(this.fsName); }
    create() { fs.mkdirSync(this.fsName, { recursive: true }); return true; }
    getFiles(pattern) {
        if (!this.exists) return [];
        const ext = pattern.startsWith("*") ? pattern.slice(1) : pattern;
        return fs.readdirSync(this.fsName)
            .filter((f) => f.endsWith(ext))
            .map((f) => new FakeFile(path.join(this.fsName, f)));
    }
}
FakeFolder.userData = new FakeFolder(TMP);

const $ = {
    getenv: (n) => process.env[n] || "",
    writeln: () => {},
    evalFile: (file) => {
        const p = file instanceof FakeFile ? file.fsName : String(file);
        vm.runInContext(fs.readFileSync(p, "utf8"), currentCtx, { filename: p });
        return true;
    },
};
let currentCtx = null;

// ---------------------------------------------------------------------------
// Fake Premiere app.
// ---------------------------------------------------------------------------
const ProjectItemType = { BIN: 2, CLIP: 1 };
const TICKS = 254016000000;

function trackItems(arr) {
    Object.defineProperty(arr, "numItems", { get() { return arr.length; } });
    return arr;
}
function withNumTracks(arr) {
    Object.defineProperty(arr, "numTracks", { get() { return arr.length; } });
    return arr;
}

function makeClip(name, startSec, endSec, inSec, outSec) {
    const clip = {
        name,
        start: startSec * TICKS, end: endSec * TICKS,
        inPoint: inSec * TICKS, outPoint: outSec * TICKS,
        projectItem: null, components: trackItems([]), _removed: false,
        _moveThrows: false, _track: null,
        setInPoint(t) { this.inPoint = t; },
        setOutPoint(t) { this.outPoint = t; },
        move(t) {
            if (this._moveThrows) throw new Error("QE move() not available in this build");
            const dur = this.end - this.start;
            this.start = t; this.end = t + dur;
        },
        remove() {
            this._removed = true;
            if (this._track) {
                const i = this._track._items.indexOf(this);
                if (i >= 0) this._track._items.splice(i, 1);
            }
        },
        addVideoEffect(eff) {
            this.components.push({
                displayName: eff.name, matchName: eff.name,
                properties: trackItems([{
                    displayName: "Exposure", matchName: "Exposure", _v: null,
                    setValue(v) { this._v = v; },
                }]),
            });
        },
        addAudioEffect(eff) {
            this.components.push({ displayName: eff.name, matchName: eff.name, properties: trackItems([]) });
        },
    };
    return clip;
}

function makeQETrack(items) {
    const track = {
        _items: items,
        get numItems() { return this._items.length; },
        getItemAt(i) { return this._items[i] || null; },
        insertClip(item, ticks) {
            const c = makeClip(item.name, ticks / TICKS, ticks / TICKS + 4, 0, 4);
            c.projectItem = item; c._track = track;
            this._items.push(c);
            return c;
        },
        overwriteClip(item, ticks) {
            const c = this.insertClip(item, ticks);
            c._overwritten = true;
            return c;
        },
    };
    items.forEach((c) => { c._track = track; });
    return track;
}

function makeMarkers() {
    const list = [{ start: { seconds: 2.5 }, name: "M1", comments: "first" }];
    return {
        get numMarkers() { return list.length; },
        getMarkerAt(i) { return list[i]; },
        createMarker(time) {
            const m = { start: { seconds: time }, name: "", comments: "",
                        setTypeAsChapter() { this._chapter = true; } };
            list.push(m);
            return m;
        },
    };
}

function makeSequence(name, id) {
    const v0 = [makeClip("a.mp4", 0, 4, 0, 4), makeClip("b.mp4", 4, 9.5, 0, 5.5)];
    const v1 = [];
    const a0 = [];
    const qeV = [makeQETrack(v0), makeQETrack(v1)];
    const qeA = [makeQETrack(a0)];
    const seq = {
        name, sequenceID: id,
        videoTracks: withNumTracks([
            { name: "V1", clips: v0 }, { name: "V2", clips: v1 },
        ]),
        audioTracks: withNumTracks([{ name: "A1", clips: a0 }]),
        markers: makeMarkers(),
        createCaptionTrack() {
            return { importCaptionFile(f) { this._imported = f.fsName; } };
        },
        importCaptionFile(f) { this._imported = f.fsName; },
        _qeVideo: qeV, _qeAudio: qeA,
    };
    return seq;
}

function makeProjectItem(name, type, mediaPath) {
    return {
        name, type,
        children: trackItems([]),
        getMediaPath() { if (!mediaPath) throw new Error("no media path"); return mediaPath; },
    };
}

const seq1 = makeSequence("Sequence 01", "seq-1");
const binMedia = makeProjectItem("Media", ProjectItemType.BIN, null);
binMedia.children.push(makeProjectItem("a.mp4", ProjectItemType.CLIP, "C:\\media\\a.mp4"));
binMedia.children.push(makeProjectItem("b.mp4", ProjectItemType.CLIP, "C:\\media\\b.mp4"));
const rootItem = makeProjectItem("Root", ProjectItemType.BIN, null);
rootItem.children.push(binMedia);
rootItem.children.push(makeProjectItem("c.mp4", ProjectItemType.CLIP, "C:\\media\\c.mp4"));
rootItem.createBin = function (name) {
    const b = makeProjectItem(name, ProjectItemType.BIN, null);
    this.children.push(b);
    return b;
};

const project = {
    name: "Test Project", path: path.join(TMP, "Test.prproj"),
    rootItem,
    sequences: (() => {
        const arr = [seq1];
        Object.defineProperty(arr, "numSequences", { get() { return arr.length; } });
        return arr;
    })(),
    activeSequence: seq1,
    importFiles(files, _a, bin, _b) {
        files.forEach((f) => {
            bin.children.push(makeProjectItem(path.basename(f), ProjectItemType.CLIP, f));
        });
    },
    createNewSequence(name, presetPath) {
        const s = makeSequence(name, "seq-" + (this.sequences.length + 1));
        s._presetUsed = presetPath;
        this.sequences.push(s);
        this.activeSequence = s;
        return s;
    },
};

const qSeq = {
    getVideoTrackAt(i) { return project.activeSequence._qeVideo[i] || null; },
    getAudioTrackAt(i) { return project.activeSequence._qeAudio[i] || null; },
    importCaption(file) { this._imported = file; },
};

const app = {
    version: "25.0.0",
    project,
    enableQE() {
        return {
            project: {
                getActiveSequence() { return qSeq; },
                getVideoEffectByName(n) { return n === "Lumetri Color" ? { name: n } : null; },
                getAudioEffectByName(n) { return n === "DeNoise" ? { name: n } : null; },
            },
        };
    },
    encoder: {
        launchEncoder() {},
        encodeSequence(_seq, _out, _preset, _wa, _rem) { return "job-123"; },
    },
};

// ---------------------------------------------------------------------------
// Runner: write a job, run the REAL .jsx fresh, read the result.
// ---------------------------------------------------------------------------
const jsxSrc = fs.readFileSync(JSX, "utf8");

function runJob(action, params, opts) {
    opts = opts || {};
    const id = opts.id || ("job-" + Math.random().toString(36).slice(2, 8));
    if (opts.noJobFile) { try { fs.unlinkSync(JOB); } catch (e) {} }
    else {
        fs.writeFileSync(JOB, JSON.stringify({ id, action, params: params || {} }), "utf8");
    }
    try { fs.unlinkSync(RESULT); } catch (e) {}
    if (opts.project === null) app.project = null;
    const sandbox = { $, File: FakeFile, Folder: FakeFolder, app, ProjectItemType, console };
    currentCtx = vm.createContext(sandbox);
    vm.runInContext(jsxSrc, currentCtx, { filename: JSX });
    if (opts.project === null) app.project = project;
    if (!fs.existsSync(RESULT)) return { ok: false, error: "no result file written", ctx: sandbox };
    const result = JSON.parse(fs.readFileSync(RESULT, "utf8"));
    // Non-enumerable: JSON.stringify(r) in a check detail must not hit
    // the fake app's circular clip <-> track references.
    Object.defineProperty(result, "ctx", { value: sandbox, enumerable: false });
    return result;
}

// ---------------------------------------------------------------------------
// Test cases.
// ---------------------------------------------------------------------------
console.log("== Premiere .jsx bridge (fake Premiere app) ==");

const mediaFile = path.join(TMP, "shot1.mp4");
fs.writeFileSync(mediaFile, "fake video");
const srtFile = path.join(TMP, "subs.srt");
fs.writeFileSync(srtFile, "1\n00:00:01,000 --> 00:00:02,000\nHello\n");
const txtFile = path.join(TMP, "notes.txt");
fs.writeFileSync(txtFile, "not captions");
const presetFile = path.join(TMP, "test.sqpreset");
fs.writeFileSync(presetFile, "fake preset");
const eprFile = path.join(TMP, "test.epr");
fs.writeFileSync(eprFile, "fake export preset");
const helperJsx = path.join(TMP, "helper.jsx");
fs.writeFileSync(helperJsx, "globalThis.__ran_helper = true;\n");
const outsideJsx = path.join(os.tmpdir(), "billet-outside.jsx");
fs.writeFileSync(outsideJsx, "globalThis.__ran_outside = true;\n");

let r = runJob("project_info", {});
check("project_info: project + sequences + items + active sequence",
    r.ok === true && r.result.projectName === "Test Project"
    && r.result.sequences.length === 1
    && r.result.items.some((i) => i.name === "a.mp4")
    && r.result.activeSequence.name === "Sequence 01", JSON.stringify(r).slice(0, 300));
check("project_info: active sequence V1 has 2 clips with seconds, marker M1",
    r.result.activeSequence.videoTracks[0].clips.length === 2
    && r.result.activeSequence.videoTracks[0].clips[0].start === 0
    && r.result.activeSequence.videoTracks[0].clips[1].end === 9.5
    && r.result.activeSequence.markers[0].name === "M1"
    && r.result.activeSequence.markers[0].time === 2.5, JSON.stringify(r.result.activeSequence).slice(0, 400));

r = runJob("import_media", { files: [mediaFile], bin: "NewBin" });
check("import_media into a new bin: imported + foundInProject",
    r.ok === true && r.result.bin === "NewBin"
    && r.result.imported[0].foundInProject === true, JSON.stringify(r).slice(0, 300));
r = runJob("import_media", { files: [path.join(TMP, "missing.mp4")] });
check("import_media with a missing file is an honest error",
    r.ok === false && /not found/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("create_sequence", { name: "Billet Test Seq", presetPath: presetFile });
check("create_sequence with a presetPath works",
    r.ok === true && r.result.name === "Billet Test Seq"
    && r.result.presetUsed === presetFile, JSON.stringify(r).slice(0, 200));
project.activeSequence = seq1; // the new sequence became active; go back to seq1
r = runJob("create_sequence", { name: "No Preset Seq" });
check("create_sequence without a preset is an honest error",
    r.ok === false && /needs a preset/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("insert_clip", { clip: "a.mp4", track: 0, time: 2.0 });
check("insert_clip by clip name, mode insert",
    r.ok === true && r.result.clip === "a.mp4" && r.result.mode === "insert"
    && r.result.time === 2.0, JSON.stringify(r).slice(0, 200));
r = runJob("insert_clip", { mediaPath: "C:\\media\\a.mp4", track: 0, time: 6.0 });
check("insert_clip by mediaPath works",
    r.ok === true && r.result.clip === "a.mp4", JSON.stringify(r).slice(0, 200));
r = runJob("insert_clip", { clip: "b.mp4", track: 0, time: 0, mode: "overwrite" });
check("insert_clip overwrite mode works",
    r.ok === true && r.result.mode === "overwrite", JSON.stringify(r).slice(0, 200));
r = runJob("insert_clip", { clip: "nope.mp4", track: 0, time: 0 });
check("insert_clip with a clip not in the project is an honest error",
    r.ok === false && /not in the project|not found/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("trim_clip", { track: 0, clipIndex: 1, inPoint: 5.0, outPoint: 8.0 });
check("trim_clip sets in/out points (before/after differ)",
    r.ok === true && r.result.before.inPoint === 0 && r.result.after.inPoint === 5.0
    && r.result.after.outPoint === 8.0, JSON.stringify(r).slice(0, 300));
r = runJob("trim_clip", { track: 0, clipIndex: 99, inPoint: 1.0 });
check("trim_clip with no clip at the index is an honest error",
    r.ok === false && /no clip at index/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("move_clip", { track: 0, clipIndex: 0, time: 12.0 });
check("move_clip via QE move()",
    r.ok === true && r.result.method === "QE move()"
    && r.result.after.start === 12.0, JSON.stringify(r).slice(0, 300));
// Fallback path: QE move() throws, clip has a projectItem -> remove + re-insert.
const movedClip = qSeq.getVideoTrackAt(0).getItemAt(0);
movedClip._moveThrows = true;
movedClip.projectItem = binMedia.children[0];
r = runJob("move_clip", { track: 0, clipIndex: 0, time: 20.0 });
const trackNow = qSeq.getVideoTrackAt(0);
const hasAt20 = trackNow._items.some((c) => c.start === 20.0 * TICKS);
check("move_clip falls back to remove + re-insert when QE move() throws",
    r.ok === true && r.result.method === "remove + re-insert" && hasAt20,
    JSON.stringify(r).slice(0, 300));

r = runJob("remove_clip", { track: 0, clipIndex: 0 });
check("remove_clip removes and reports the clip",
    r.ok === true && r.result.removed.name === "b.mp4", JSON.stringify(r).slice(0, 200));

r = runJob("add_marker", { seconds: 7.5, name: "Hook", comments: "chorus starts" });
check("add_marker creates the marker with name/comments",
    r.ok === true && r.result.time === 7.5 && r.result.name === "Hook"
    && r.result.comments === "chorus starts", JSON.stringify(r).slice(0, 200));
r = runJob("add_marker", {});
check("add_marker without seconds is an honest error",
    r.ok === false && /needs seconds/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("add_effect", { effect: "Lumetri Color", track: 0, clipIndex: 0, values: { Exposure: 0.5 } });
check("add_effect adds the effect and sets its Exposure parameter",
    r.ok === true && r.result.effect === "Lumetri Color"
    && r.result.applied.Exposure === 0.5, JSON.stringify(r).slice(0, 300));
r = runJob("add_effect", { effect: "No Such Effect", track: 0, clipIndex: 0 });
check("add_effect with an unknown effect is an honest error",
    r.ok === false && /not found/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("add_caption_track", { file: srtFile });
check("add_caption_track imports a real .srt",
    r.ok === true && r.result.file === srtFile
    && /createCaptionTrack/.test(r.result.method), JSON.stringify(r).slice(0, 200));
r = runJob("add_caption_track", { file: txtFile });
check("add_caption_track refuses a non .srt/.vtt file",
    r.ok === false && /must be .srt or .vtt/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("export", { output: path.join(TMP, "out.mp4"), presetPath: eprFile });
check("export queues into Media Encoder and returns the encoder job id",
    r.ok === true && r.result.encoderJobId === "job-123"
    && r.result.output === path.join(TMP, "out.mp4"), JSON.stringify(r).slice(0, 300));
r = runJob("export", { output: path.join(TMP, "out.mp4") });
check("export without a preset is an honest error",
    r.ok === false && /needs a preset/.test(r.error), JSON.stringify(r).slice(0, 200));
r = runJob("export", { output: path.join(TMP, "out.mp4"), preset: "No Such Preset" });
check("export with a preset name that is not found is an honest error",
    r.ok === false && /not found/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("run_script", { script: helperJsx, allowedRoots: [TMP] });
check("run_script runs an allowlisted .jsx via evalFile",
    r.ok === true && r.ctx.__ran_helper === true, JSON.stringify(r).slice(0, 200));
r = runJob("run_script", { script: txtFile, allowedRoots: [TMP] });
check("run_script refuses a non-.jsx file",
    r.ok === false && /only runs .jsx/.test(r.error), JSON.stringify(r).slice(0, 200));
r = runJob("run_script", { script: outsideJsx, allowedRoots: [TMP] });
check("run_script refuses a script outside the allowlist",
    r.ok === false && /outside the allowlist/.test(r.error), JSON.stringify(r).slice(0, 200));
r = runJob("run_script", { script: path.join(TMP, "gone.jsx"), allowedRoots: [TMP] });
check("run_script refuses a missing script file",
    r.ok === false && /not found/.test(r.error), JSON.stringify(r).slice(0, 200));

r = runJob("explode", {}, { id: "echo-test-1" });
check("unknown action is an honest error",
    r.ok === false && /unknown action/.test(r.error), JSON.stringify(r).slice(0, 200));
check("result echoes the job id and action",
    r.id === "echo-test-1" && r.action === "explode", JSON.stringify(r).slice(0, 200));
r = runJob("project_info", {}, { noJobFile: true });
check("no job file -> honest 'no job file found' error",
    r.ok === false && /no job file found/.test(r.error), JSON.stringify(r).slice(0, 200));
r = runJob("project_info", {}, { project: null });
check("no project open -> honest 'no project open' error",
    r.ok === false && /no project open/.test(r.error), JSON.stringify(r).slice(0, 200));

console.log("\n" + passed + " passed, " + failed + " failed");
process.exit(failed ? 1 : 0);
