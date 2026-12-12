// billet_ae_bridge.jsx
// ============================================================================
// Billet Audio Works — After Effects bridge (ExtendScript, ES3).
//
// WHAT IT IS
//   A real bridge, not a stub. The Billet MCP Gateway (tower, port 8001)
//   writes a JSON job file, runs this script in After Effects (COM:
//   AfterFX.Application -> app.DoScriptFile), and reads the JSON result
//   file this script writes back. Every action reports ok:true/false with
//   what it actually did — it never pretends success.
//
// JOB PROTOCOL
//   Job file    : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\ae_job.json
//                 (override with env BILLET_AE_JOB)
//   Result file : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\ae_result.json
//                 (override with env BILLET_AE_RESULT)
//   Job shape   : {"action": "<name>", "params": {...}}
//   Result shape: {"ok": true|false, "action": "<name>",
//                  "result": {...}, "error": "<message or null>"}
//
// ACTIONS
//   project_info, create_comp, add_text_layer, add_shape_layer, add_solid,
//   add_keyframe, set_effect, set_expression, import_media,
//   add_to_render_queue, render_queue_start, preview_frame
//
// REQUIRES
//   After Effects open (any project for most actions; a project must be open
//   for everything except project_info, which reports "no project").
//   Edit > Preferences > Scripting & Expressions:
//     [x] Allow Scripts to Write Files and Access Network
//   Without that checkbox this script cannot read the job file or write the
//   result file, and it will say so in the result.
//
// CANNOT BE CONTROLLED (honest limits — do not claim otherwise)
//   * Roto Brush / Object Matte — no scripting hooks at all. Fast (or an
//     editor) has to paint those by hand in the UI.
//   * Third-party plugin dialogs / any modal dialog — a dialog stalls the
//     bridge until someone clicks it. Keep effect parameters scriptable.
//   * The .aep file itself — undocumented binary, never edited without AE.
//   * Interactive tools (paint, puppet pins by hand, camera moves by hand).
// ============================================================================

// ---------------------------------------------------------------------------
// Minimal JSON for ExtendScript (ES3 has no JSON object).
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
        i++; // {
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
        i++; // [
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
        i++; // opening quote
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

var BILLET_JOB_PATH = $.getenv("BILLET_AE_JOB");
if (!BILLET_JOB_PATH || BILLET_JOB_PATH === "") {
    BILLET_JOB_PATH = billet_jobsDir() + BILLET_SEP + "ae_job.json";
}
var BILLET_RESULT_PATH = $.getenv("BILLET_AE_RESULT");
if (!BILLET_RESULT_PATH || BILLET_RESULT_PATH === "") {
    BILLET_RESULT_PATH = billet_jobsDir() + BILLET_SEP + "ae_result.json";
}

// ---------------------------------------------------------------------------
// Small helpers.
// ---------------------------------------------------------------------------
function billet_normColor(c) {
    // Accept [r,g,b] 0-255 or 0-1 (AE wants 0-1). Alpha added where needed.
    if (!(c instanceof Array) || c.length < 3) { return [1, 1, 1]; }
    var out = [];
    for (var i = 0; i < 3; i++) {
        var v = Number(c[i]);
        if (isNaN(v)) { v = 1; }
        if (v > 1) { v = v / 255; }
        if (v < 0) { v = 0; }
        if (v > 1) { v = 1; }
        out.push(v);
    }
    return out;
}

function billet_findComp(ref) {
    if (ref === null || ref === undefined || ref === "") {
        var active = app.project.activeItem;
        if (active && active instanceof CompItem) { return active; }
        throw new Error("no comp named and no comp is active");
    }
    if (typeof ref === "number") {
        for (var i = 1; i <= app.project.numItems; i++) {
            var it = app.project.item(i);
            if (it instanceof CompItem && it.id === ref) { return it; }
        }
        throw new Error("no comp with id " + ref);
    }
    for (var j = 1; j <= app.project.numItems; j++) {
        var it2 = app.project.item(j);
        if (it2 instanceof CompItem && it2.name === ref) { return it2; }
    }
    throw new Error("no comp named '" + ref + "'");
}

function billet_findLayer(comp, ref) {
    if (typeof ref === "number") {
        var byIndex = comp.layer(ref);
        if (!byIndex) { throw new Error("no layer index " + ref + " in comp '" + comp.name + "'"); }
        return byIndex;
    }
    for (var i = 1; i <= comp.numLayers; i++) {
        var l = comp.layer(i);
        if (l.name === ref) { return l; }
    }
    throw new Error("no layer named '" + ref + "' in comp '" + comp.name + "'");
}

// Resolve a property by name or "Group/Sub/Property" path.
function billet_findProperty(layer, path) {
    var parts = String(path).split("/");
    var current = layer;
    for (var i = 0; i < parts.length; i++) {
        var next = current.property(parts[i]);
        if (!next) {
            throw new Error("property '" + parts[i] + "' not found on " +
                (current.name || current.matchName || "layer"));
        }
        current = next;
    }
    return current;
}

function billet_requireProject() {
    if (!app.project) { throw new Error("no project open in After Effects"); }
    return app.project;
}

function billet_layerSummary(layer) {
    var kind = "av";
    try {
        if (layer instanceof TextLayer) { kind = "text"; }
        else if (layer instanceof ShapeLayer) { kind = "shape"; }
        else if (layer instanceof CameraLayer) { kind = "camera"; }
        else if (layer instanceof LightLayer) { kind = "light"; }
    } catch (e) { kind = "unknown"; }
    return {
        name: layer.name, index: layer.index, kind: kind,
        inPoint: layer.inPoint, outPoint: layer.outPoint,
        startTime: layer.startTime, enabled: layer.enabled,
        matchName: layer.matchName
    };
}

// ---------------------------------------------------------------------------
// Actions.
// ---------------------------------------------------------------------------
function billet_project_info(p) {
    var proj = billet_requireProject();
    var comps = [];
    var items = [];
    for (var i = 1; i <= proj.numItems; i++) {
        var it = proj.item(i);
        var entry = { name: it.name, id: it.id, type: String(it.typeName || it.type) };
        items.push(entry);
        if (it instanceof CompItem) {
            var layers = [];
            for (var l = 1; l <= it.numLayers; l++) {
                layers.push(billet_layerSummary(it.layer(l)));
            }
            comps.push({
                name: it.name, id: it.id,
                width: it.width, height: it.height,
                duration: it.duration, frameRate: it.frameRate,
                numLayers: it.numLayers, layers: layers
            });
        }
    }
    var rq = [];
    for (var r = 1; r <= proj.renderQueue.numItems; r++) {
        var qi = proj.renderQueue.item(r);
        rq.push({
            comp: qi.comp ? qi.comp.name : null,
            status: String(qi.status),
            outputPath: (qi.outputModule(1) && qi.outputModule(1).file) ?
                qi.outputModule(1).file.fsName : null
        });
    }
    return {
        appVersion: app.version,
        projectName: proj.file ? proj.file.fsName : "(unsaved project)",
        numItems: proj.numItems, items: items, comps: comps,
        renderQueue: rq
    };
}

function billet_create_comp(p) {
    var proj = billet_requireProject();
    var name = p.name || "Billet Comp";
    var width = p.width || 1920;
    var height = p.height || 1080;
    var duration = p.duration || 10;
    var fps = p.frameRate || 30;
    var comp = proj.items.addComp(name, width, height, 1, duration, fps);
    if (p.backgroundColor) {
        comp.bgColor = billet_normColor(p.backgroundColor);
    }
    return { comp: comp.name, id: comp.id, width: width, height: height,
             duration: duration, frameRate: fps };
}

function billet_add_text_layer(p) {
    var comp = billet_findComp(p.comp);
    var layer = comp.layers.addText(p.text || "");
    layer.name = p.layerName || p.text || "Text";
    var td = layer.property("Source Text").value;
    td.text = p.text || "";
    if (p.font) {
        try { td.font = p.font; } catch (e) { /* font not installed; keep default */ }
    }
    if (p.size) { td.fontSize = p.size; }
    if (p.color) { td.fillColor = billet_normColor(p.color); }
    if (p.justification) {
        try { td.justification = p.justification; } catch (e2) {}
    }
    if (p.tracking !== undefined) {
        try { td.tracking = p.tracking; } catch (e3) {}
    }
    layer.property("Source Text").setValue(td);
    if (p.position) { layer.property("Position").setValue(p.position); }
    if (p.startTime !== undefined) { layer.startTime = p.startTime; }
    if (p.inPoint !== undefined) { layer.inPoint = p.inPoint; }
    if (p.outPoint !== undefined) { layer.outPoint = p.outPoint; }
    return { comp: comp.name, layer: billet_layerSummary(layer) };
}

function billet_add_shape_layer(p) {
    var comp = billet_findComp(p.comp);
    var layer = comp.layers.addShape();
    layer.name = p.layerName || (p.shape || "rect") + " shape";
    var shapeType = (p.shape || "rect").toLowerCase();
    var contents = layer.property("ADBE Root Vectors Group");
    var group = contents.addProperty("ADBE Vector Group");
    group.name = "Shape";
    var vectors = group.property("ADBE Vectors Group");
    var w = p.width || 400;
    var h = p.height || 400;
    var shape;
    if (shapeType === "ellipse" || shapeType === "circle") {
        shape = vectors.addProperty("ADBE Vector Shape - Ellipse");
        shape.property("ADBE Vector Ellipse Size").setValue([w, h]);
    } else if (shapeType === "star" || shapeType === "polygon") {
        shape = vectors.addProperty("ADBE Vector Shape - Star");
        shape.property("ADBE Vector Star Points").setValue(p.points || 5);
        shape.property("ADBE Vector Star Outer Radius").setValue(p.radius || Math.min(w, h) / 2);
        if (p.innerRadius !== undefined) {
            shape.property("ADBE Vector Star Inner Radius").setValue(p.innerRadius);
        }
    } else {
        shape = vectors.addProperty("ADBE Vector Shape - Rect");
        shape.property("ADBE Vector Rect Size").setValue([w, h]);
        if (p.roundness !== undefined) {
            shape.property("ADBE Vector Rect Roundness").setValue(p.roundness);
        }
    }
    var fill = vectors.addProperty("ADBE Vector Graphic - Fill");
    var fc = billet_normColor(p.fillColor || [1, 0.5, 0]);
    fill.property("ADBE Vector Fill Color").setValue([fc[0], fc[1], fc[2], 1]);
    if (p.fillOpacity !== undefined) {
        fill.property("ADBE Vector Fill Opacity").setValue(p.fillOpacity);
    }
    if (p.strokeColor) {
        var stroke = vectors.addProperty("ADBE Vector Graphic - Stroke");
        var sc = billet_normColor(p.strokeColor);
        stroke.property("ADBE Vector Stroke Color").setValue([sc[0], sc[1], sc[2], 1]);
        stroke.property("ADBE Vector Stroke Width").setValue(p.strokeWidth || 4);
    }
    if (p.position) { layer.property("Position").setValue(p.position); }
    if (p.startTime !== undefined) { layer.startTime = p.startTime; }
    if (p.outPoint !== undefined) { layer.outPoint = p.outPoint; }
    return { comp: comp.name, layer: billet_layerSummary(layer), shape: shapeType };
}

function billet_add_solid(p) {
    var comp = billet_findComp(p.comp);
    var color = billet_normColor(p.color || [0, 0, 0]);
    var solid = comp.layers.addSolid(
        color, p.layerName || "Solid",
        p.width || comp.width, p.height || comp.height,
        1, p.duration || comp.duration);
    if (p.position) { solid.property("Position").setValue(p.position); }
    if (p.startTime !== undefined) { solid.startTime = p.startTime; }
    return { comp: comp.name, layer: billet_layerSummary(solid) };
}

function billet_add_keyframe(p) {
    var comp = billet_findComp(p.comp);
    var layer = billet_findLayer(comp, p.layer);
    var prop = billet_findProperty(layer, p.property);
    var time = (p.time !== undefined) ? p.time : comp.time;
    var value = p.value;
    if (p.valueColor) { value = billet_normColor(p.valueColor); }
    var keyIndex;
    if (prop.numKeys > 0 && prop.keyTime(prop.numKeys) === time) {
        prop.setValueAtTime(time, value);
        keyIndex = prop.numKeys;
    } else {
        keyIndex = prop.addKey(time);
        prop.setValueAtKey(keyIndex, value);
    }
    if (p.temporalEaseIn && prop.isTemporalEase) {
        try {
            prop.setTemporalEaseAtKey(keyIndex, [new KeyframeEase(0, 75)], [new KeyframeEase(0, 75)]);
        } catch (e) { /* ease is best-effort */ }
    }
    return { comp: comp.name, layer: layer.name, property: p.property,
             time: time, keyIndex: keyIndex, numKeys: prop.numKeys };
}

function billet_set_effect(p) {
    var comp = billet_findComp(p.comp);
    var layer = billet_findLayer(comp, p.layer);
    // p.effect is the effect match name (e.g. "ADBE Gaussian Blur 2")
    // or the display name (e.g. "Gaussian Blur").
    var fx = layer.property("Effects").addProperty(p.effect);
    var applied = {};
    var skipped = [];
    if (p.values) {
        for (var k in p.values) {
            var prop = fx.property(k);
            if (!prop) { skipped.push(k); continue; }
            try {
                prop.setValue(p.values[k]);
                applied[k] = p.values[k];
            } catch (e) { skipped.push(k + " (" + e.message + ")"); }
        }
    }
    return { comp: comp.name, layer: layer.name, effect: fx.name,
             matchName: fx.matchName, applied: applied, skipped: skipped };
}

function billet_set_expression(p) {
    var comp = billet_findComp(p.comp);
    var layer = billet_findLayer(comp, p.layer);
    var prop = billet_findProperty(layer, p.property);
    prop.expression = p.expression || "";
    prop.expressionEnabled = true;
    return { comp: comp.name, layer: layer.name, property: p.property,
             expression: prop.expression };
}

function billet_import_media(p) {
    var proj = billet_requireProject();
    var folder = null;
    if (p.folder) {
        for (var i = 1; i <= proj.numItems; i++) {
            var it = proj.item(i);
            if (it instanceof FolderItem && it.name === p.folder) { folder = it; break; }
        }
        if (!folder) { folder = proj.items.addFolder(p.folder); }
    }
    var imported = [];
    var failed = [];
    var files = p.files || [];
    for (var f = 0; f < files.length; f++) {
        try {
            var io = new ImportOptions(new File(files[f]));
            io.importAs = ImportAsType.FOOTAGE;
            var item = proj.importFile(io);
            if (folder) { item.parentFolder = folder; }
            imported.push({ name: item.name, id: item.id });
        } catch (e) {
            failed.push({ file: files[f], error: e.message });
        }
    }
    return { imported: imported, failed: failed };
}

function billet_add_to_render_queue(p) {
    var comp = billet_findComp(p.comp);
    var rqItem = app.project.renderQueue.items.add(comp);
    if (p.renderTemplate) {
        try { rqItem.applyTemplate(p.renderTemplate); } catch (e) { /* template name may not exist */ }
    }
    var om = rqItem.outputModule(1);
    if (p.output) {
        om.file = new File(p.output);
    }
    if (p.outputTemplate) {
        try { om.applyTemplate(p.outputTemplate); } catch (e2) {}
    }
    return { comp: comp.name, status: String(rqItem.status),
             output: om.file ? om.file.fsName : null };
}

function billet_render_queue_start(p) {
    var proj = billet_requireProject();
    if (proj.renderQueue.numItems === 0) {
        throw new Error("render queue is empty — add a comp first");
    }
    app.project.renderQueue.render();
    var items = [];
    for (var i = 1; i <= proj.renderQueue.numItems; i++) {
        var qi = proj.renderQueue.item(i);
        items.push({ comp: qi.comp ? qi.comp.name : null,
                     status: String(qi.status),
                     output: (qi.outputModule(1) && qi.outputModule(1).file) ?
                         qi.outputModule(1).file.fsName : null });
    }
    return { rendered: items };
}

function billet_preview_frame(p) {
    var comp = billet_findComp(p.comp);
    var time = (p.time !== undefined) ? p.time : comp.time;
    var out = p.output;
    if (!out) {
        out = billet_jobsDir() + BILLET_SEP + "ae_preview_" + comp.name.replace(/[^A-Za-z0-9_\-]/g, "_") + ".png";
    }
    comp.saveFrameToPng(time, new File(out));
    return { comp: comp.name, time: time, output: out };
}

// ---------------------------------------------------------------------------
// Dispatch.
// ---------------------------------------------------------------------------
function billet_run(job) {
    var action = job.action;
    var params = job.params || {};
    switch (action) {
        case "project_info": return billet_project_info(params);
        case "create_comp": return billet_create_comp(params);
        case "add_text_layer": return billet_add_text_layer(params);
        case "add_shape_layer": return billet_add_shape_layer(params);
        case "add_solid": return billet_add_solid(params);
        case "add_keyframe": return billet_add_keyframe(params);
        case "set_effect": return billet_set_effect(params);
        case "set_expression": return billet_set_expression(params);
        case "import_media": return billet_import_media(params);
        case "add_to_render_queue": return billet_add_to_render_queue(params);
        case "render_queue_start": return billet_render_queue_start(params);
        case "preview_frame": return billet_preview_frame(params);
        default: throw new Error("unknown action '" + action + "'");
    }
}

function billet_main() {
    var result = { ok: false, action: null, result: null, error: null,
                   bridge: "billet_ae_bridge.jsx" };
    try {
        var raw = billet_readFile(BILLET_JOB_PATH);
        if (raw === null || raw === "") {
            throw new Error("no job file found at " + BILLET_JOB_PATH +
                " — the gateway must write the job first. If this ran by hand, " +
                "check Edit > Preferences > Scripting & Expressions > " +
                "'Allow Scripts to Write Files and Access Network' is on.");
        }
        var job = billet_parseJSON(raw);
        result.action = job.action || null;
        app.beginUndoGroup("Billet MCP: " + (job.action || "job"));
        try {
            result.result = billet_run(job);
            result.ok = true;
        } finally {
            app.endUndoGroup();
        }
    } catch (e) {
        result.ok = false;
        result.error = e.message;
    }
    try {
        billet_writeFile(BILLET_RESULT_PATH, billet_toJSON(result));
    } catch (e2) {
        // Last resort: if we cannot write the result file, the usual cause
        // is the Scripting preference above being off.
        $.writeln("BILLET AE BRIDGE: could not write result file: " + e2.message);
    }
    return result.ok;
}

billet_main();
