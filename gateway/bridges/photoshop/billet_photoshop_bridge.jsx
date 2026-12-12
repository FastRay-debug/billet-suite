// billet_photoshop_bridge.jsx
// ============================================================================
// Billet Audio Works — Photoshop bridge (ExtendScript, ES3).
//
// WHAT IT IS
//   A real bridge, not a stub. The Billet MCP Gateway (tower, port 8001)
//   writes a JSON job file, runs this script in Photoshop (COM:
//   Photoshop.Application -> app.DoJavaScriptFile), and reads the JSON
//   result file this script writes back. Every action reports ok:true/false
//   with what it actually did — it never pretends success.
//
// JOB PROTOCOL
//   Job file    : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\photoshop_job.json
//                 (override with env BILLET_PHOTOSHOP_JOB)
//   Result file : %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\photoshop_result.json
//                 (override with env BILLET_PHOTOSHOP_RESULT)
//   Job shape   : {"action": "<name>", "params": {...}}
//   Result shape: {"ok": true|false, "action": "<name>",
//                  "result": {...}, "error": "<message or null>"}
//
// ACTIONS
//   document_info, new_document, open_document, add_text_layer,
//   add_adjustment_layer, apply_filter, resize_canvas, export, batch_export
//
// REQUIRES
//   Photoshop open. No special preference is needed for COM-driven scripts,
//   but "Edit > Preferences > Plug-Ins > Allow Extensions to Connect to the
//   Internet" is NOT required — this bridge uses local files only.
//   Photoshop must be the app running the script; it cannot run headless.
//
// CANNOT BE CONTROLLED (honest limits — do not claim otherwise)
//   * Generative Fill / Generative Expand / Generative Upscale via this
//     ExtendScript bridge — those need the UXP bridge panel loaded and spend
//     Firefly credits. See billet_photoshop_uxp.psjs (generative_fill).
//   * Neural Filters need the UXP bridge panel loaded (batchPlay).
//   * Anything without Photoshop open.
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

var BILLET_JOB_PATH = $.getenv("BILLET_PHOTOSHOP_JOB");
if (!BILLET_JOB_PATH || BILLET_JOB_PATH === "") {
    BILLET_JOB_PATH = billet_jobsDir() + BILLET_SEP + "photoshop_job.json";
}
var BILLET_RESULT_PATH = $.getenv("BILLET_PHOTOSHOP_RESULT");
if (!BILLET_RESULT_PATH || BILLET_PHOTOSHOP_RESULT === "") {
    BILLET_RESULT_PATH = billet_jobsDir() + BILLET_SEP + "photoshop_result.json";
}

// ---------------------------------------------------------------------------
// Helpers.
// ---------------------------------------------------------------------------
function billet_solidColor(rgb) {
    var c = new SolidColor();
    var a = rgb || [255, 255, 255];
    c.rgb.red = a[0] > 1 ? a[0] : a[0] * 255;
    c.rgb.green = a[1] > 1 ? a[1] : a[1] * 255;
    c.rgb.blue = a[2] > 1 ? a[2] : a[2] * 255;
    return c;
}

function billet_activeDoc() {
    if (app.documents.length === 0) {
        throw new Error("no document open in Photoshop");
    }
    return app.activeDocument;
}

function billet_layerSummary(layer) {
    var s = { name: layer.name, kind: String(layer.kind),
              visible: layer.visible, opacity: layer.opacity };
    try { s.bounds = [layer.bounds[0].as("px"), layer.bounds[1].as("px"),
                       layer.bounds[2].as("px"), layer.bounds[3].as("px")]; } catch (e) {}
    return s;
}

function billet_docSummary(doc) {
    var layers = [];
    for (var i = 0; i < doc.layers.length; i++) {
        layers.push(billet_layerSummary(doc.layers[i]));
    }
    return {
        name: doc.name,
        path: doc.path ? doc.path.fsName : null,
        width: doc.width.as("px"), height: doc.height.as("px"),
        resolution: doc.resolution,
        mode: String(doc.mode),
        bitDepth: String(doc.bitsPerChannel),
        numLayers: doc.layers.length, layers: layers
    };
}

function billet_findLayer(doc, ref) {
    if (typeof ref === "number") {
        if (ref < 0 || ref >= doc.layers.length) {
            throw new Error("no layer index " + ref);
        }
        return doc.layers[ref];
    }
    for (var i = 0; i < doc.layers.length; i++) {
        if (doc.layers[i].name === ref) { return doc.layers[i]; }
    }
    throw new Error("no layer named '" + ref + "'");
}

// ---------------------------------------------------------------------------
// Actions.
// ---------------------------------------------------------------------------
function billet_document_info(p) {
    var doc = billet_activeDoc();
    return billet_docSummary(doc);
}

function billet_new_document(p) {
    var width = p.width || 1920;
    var height = p.height || 1080;
    var resolution = p.resolution || 72;
    var name = p.name || "Billet Document";
    var mode = NewDocumentMode.RGB;
    if (p.mode === "grayscale") { mode = NewDocumentMode.GRAYSCALE; }
    if (p.mode === "cmyk") { mode = NewDocumentMode.CMYK; }
    var fill = DocumentFill.WHITE;
    if (p.fill === "transparent") { fill = DocumentFill.TRANSPARENT; }
    if (p.fill === "black") { fill = DocumentFill.BLACK; }
    if (p.fill === "background") { fill = DocumentFill.BACKGROUNDCOLOR; }
    var doc = app.documents.add(width, height, resolution, name, mode, fill, 1);
    return billet_docSummary(doc);
}

function billet_open_document(p) {
    if (!p.path) { throw new Error("open_document needs path"); }
    var f = new File(p.path);
    if (!f.exists) { throw new Error("file not found: " + p.path); }
    var doc = app.open(f);
    return billet_docSummary(doc);
}

function billet_add_text_layer(p) {
    var doc = billet_activeDoc();
    var layer = doc.artLayers.add();
    layer.kind = LayerKind.TEXT;
    layer.name = p.layerName || p.text || "Text";
    var ti = layer.textItem;
    ti.contents = p.text || "";
    if (p.font) {
        try { ti.font = p.font; } catch (e) { /* font not installed; keep default */ }
    }
    if (p.size) { ti.size = new UnitValue(p.size, "px"); }
    if (p.color) { ti.color = billet_solidColor(p.color); }
    if (p.position) { ti.position = [p.position[0], p.position[1]]; }
    if (p.justification === "center") { ti.justification = Justification.CENTER; }
    if (p.justification === "right") { ti.justification = Justification.RIGHT; }
    if (p.justification === "left") { ti.justification = Justification.LEFT; }
    if (p.tracking !== undefined) {
        try { ti.tracking = p.tracking; } catch (e2) {}
    }
    if (p.leading !== undefined) {
        try { ti.leading = new UnitValue(p.leading, "px"); } catch (e3) {}
    }
    return { document: doc.name, layer: billet_layerSummary(layer) };
}

// Adjustment layer kinds the ExtendScript DOM supports directly.
var BILLET_ADJ_KINDS = {
    levels: "LEVELS", curves: "CURVES", brightness_contrast: "BRIGHTNESSANDCONTRAST",
    hue_saturation: "HUESATURATION", color_balance: "COLORBALANCE",
    black_and_white: "BLACKANDWHITE", photo_filter: "PHOTOFILTER",
    channel_mixer: "CHANNELMIXER", gradient_map: "GRADIENTMAP",
    invert: "INVERSION", threshold: "THRESHOLD", posterize: "POSTERIZE",
    selective_color: "SELECTIVECOLOR", vibrance: "VIBRANCE",
    solid_fill: "SOLIDFILL", gradient_fill: "GRADIENTFILL",
    pattern_fill: "PATTERNFILL"
};

function billet_add_adjustment_layer(p) {
    var doc = billet_activeDoc();
    var kindName = BILLET_ADJ_KINDS[(p.type || "levels").toLowerCase()];
    if (!kindName) {
        var known = [];
        for (var k in BILLET_ADJ_KINDS) { known.push(k); }
        throw new Error("unknown adjustment type '" + p.type + "'. Known: " + known.join(", "));
    }
    var layer = doc.artLayers.add();
    layer.kind = LayerKind[kindName];
    layer.name = p.layerName || (p.type || "levels") + " adjustment";
    var valuesNote = "created with Photoshop defaults";
    // Best-effort value setting via Action Manager, reported honestly.
    // Levels: input black/white + gamma. Hue/Saturation: hue/sat/lightness.
    try {
        if (p.type === "levels" && p.values) {
            var idSet = charIDToTypeID("set ");
            var desc = new ActionDescriptor();
            var ref = new ActionReference();
            ref.putProperty(charIDToTypeID("Lyr "), charIDToTypeID("Adjs"));
            ref.putEnumerated(charIDToTypeID("Lyr "), charIDToTypeID("Ordn"), charIDToTypeID("Trgt"));
            desc.putReference(charIDToTypeID("null"), ref);
            var lvlDesc = new ActionDescriptor();
            var lvlList = new ActionList();
            var oneLvl = new ActionDescriptor();
            var inList = new ActionList();
            inList.putInteger(p.values.inputBlack !== undefined ? p.values.inputBlack : 0);
            inList.putInteger(p.values.inputWhite !== undefined ? p.values.inputWhite : 255);
            oneLvl.putList(charIDToTypeID("Inpt"), inList);
            var outList = new ActionList();
            outList.putInteger(p.values.outputBlack !== undefined ? p.values.outputBlack : 0);
            outList.putInteger(p.values.outputWhite !== undefined ? p.values.outputWhite : 255);
            oneLvl.putList(charIDToTypeID("Otpt"), outList);
            oneLvl.putDouble(charIDToTypeID("Gmm "), p.values.gamma !== undefined ? p.values.gamma : 1.0);
            lvlList.putObject(charIDToTypeID("Lvl "), oneLvl);
            lvlDesc.putList(charIDToTypeID("Lvls"), lvlList);
            desc.putObject(charIDToTypeID("T   "), charIDToTypeID("Lvls"), lvlDesc);
            executeAction(idSet, desc, DialogModes.NO);
            valuesNote = "levels values applied";
        } else if (p.type === "hue_saturation" && p.values) {
            var idSet2 = charIDToTypeID("set ");
            var desc2 = new ActionDescriptor();
            var ref2 = new ActionReference();
            ref2.putProperty(charIDToTypeID("Lyr "), charIDToTypeID("Adjs"));
            ref2.putEnumerated(charIDToTypeID("Lyr "), charIDToTypeID("Ordn"), charIDToTypeID("Trgt"));
            desc2.putReference(charIDToTypeID("null"), ref2);
            var hsDesc = new ActionDescriptor();
            var hsList = new ActionList();
            var oneHs = new ActionDescriptor();
            oneHs.putInteger(charIDToTypeID("H   "), p.values.hue !== undefined ? p.values.hue : 0);
            oneHs.putInteger(charIDToTypeID("Strt"), p.values.saturation !== undefined ? p.values.saturation : 0);
            oneHs.putInteger(charIDToTypeID("Lght"), p.values.lightness !== undefined ? p.values.lightness : 0);
            hsList.putObject(charIDToTypeID("HStr"), oneHs);
            hsDesc.putList(charIDToTypeID("Adjs"), hsList);
            desc2.putObject(charIDToTypeID("T   "), charIDToTypeID("HStr"), hsDesc);
            executeAction(idSet2, desc2, DialogModes.NO);
            valuesNote = "hue/saturation values applied";
        }
    } catch (e) {
        valuesNote = "layer created, but values could not be applied (" + e.message +
            ") — adjust them by hand in the Properties panel";
    }
    return { document: doc.name, layer: billet_layerSummary(layer), values: valuesNote };
}

function billet_apply_filter(p) {
    var doc = billet_activeDoc();
    var layer = p.layer ? billet_findLayer(doc, p.layer) : doc.activeLayer;
    var filter = (p.filter || "").toLowerCase();
    var v = p.values || {};
    var applied = null;
    switch (filter) {
        case "gaussian_blur":
            layer.applyGaussianBlur(v.radius !== undefined ? v.radius : 5);
            applied = "Gaussian Blur radius " + (v.radius !== undefined ? v.radius : 5);
            break;
        case "unsharp_mask":
            layer.applyUnSharpMask(v.amount !== undefined ? v.amount : 100,
                v.radius !== undefined ? v.radius : 1,
                v.threshold !== undefined ? v.threshold : 0);
            applied = "Unsharp Mask";
            break;
        case "sharpen":
            layer.applySharpen();
            applied = "Sharpen";
            break;
        case "sharpen_edges":
            layer.applySharpenEdges();
            applied = "Sharpen Edges";
            break;
        case "sharpen_more":
            layer.applySharpenMore();
            applied = "Sharpen More";
            break;
        case "high_pass":
            layer.applyHighPass(v.radius !== undefined ? v.radius : 10);
            applied = "High Pass radius " + (v.radius !== undefined ? v.radius : 10);
            break;
        case "median":
            layer.applyMedianNoise(v.radius !== undefined ? v.radius : 2);
            applied = "Median radius " + (v.radius !== undefined ? v.radius : 2);
            break;
        case "add_noise":
            layer.applyAddNoise(v.amount !== undefined ? v.amount : 5,
                NoiseDistribution.GAUSSIAN, !!v.monochromatic);
            applied = "Add Noise amount " + (v.amount !== undefined ? v.amount : 5);
            break;
        case "motion_blur":
            layer.applyMotionBlur(v.angle !== undefined ? v.angle : 0,
                v.distance !== undefined ? v.distance : 10);
            applied = "Motion Blur";
            break;
        case "blur":
            layer.applyBlur();
            applied = "Blur";
            break;
        case "blur_more":
            layer.applyBlurMore();
            applied = "Blur More";
            break;
        case "despeckle":
            layer.applyDespeckle();
            applied = "Despeckle";
            break;
        case "dust_and_scratches":
            layer.applyDustAndScratches(v.radius !== undefined ? v.radius : 1,
                v.threshold !== undefined ? v.threshold : 0);
            applied = "Dust & Scratches";
            break;
        case "average":
            layer.applyAverage();
            applied = "Average";
            break;
        default:
            throw new Error("unknown filter '" + p.filter + "'. Known: gaussian_blur, " +
                "unsharp_mask, sharpen, sharpen_edges, sharpen_more, high_pass, median, " +
                "add_noise, motion_blur, blur, blur_more, despeckle, dust_and_scratches, average. " +
                "Anything else needs the UXP bridge (batchPlay) — see billet_photoshop_uxp.psjs.");
    }
    return { document: doc.name, layer: layer.name, filter: applied,
             note: "Filter applied to the layer's pixels. Use an adjustment layer or a Smart Object if Fast wants it non-destructive." };
}

function billet_resize_canvas(p) {
    var doc = billet_activeDoc();
    var width = p.width;
    var height = p.height;
    if (width === undefined || height === undefined) {
        throw new Error("resize_canvas needs width and height (pixels)");
    }
    var anchor = AnchorPosition.MIDDLECENTER;
    if (p.anchor === "top_left") { anchor = AnchorPosition.TOPLEFT; }
    if (p.anchor === "top_center") { anchor = AnchorPosition.TOPCENTER; }
    if (p.anchor === "top_right") { anchor = AnchorPosition.TOPRIGHT; }
    if (p.anchor === "bottom_left") { anchor = AnchorPosition.BOTTOMLEFT; }
    if (p.anchor === "bottom_center") { anchor = AnchorPosition.BOTTOMCENTER; }
    if (p.anchor === "bottom_right") { anchor = AnchorPosition.BOTTOMRIGHT; }
    if (p.anchor === "middle_left") { anchor = AnchorPosition.MIDDLELEFT; }
    if (p.anchor === "middle_right") { anchor = AnchorPosition.MIDDLERIGHT; }
    doc.resizeCanvas(new UnitValue(width, "px"), new UnitValue(height, "px"), anchor);
    return { document: doc.name, width: doc.width.as("px"), height: doc.height.as("px") };
}

function billet_export(p) {
    var doc = billet_activeDoc();
    var output = p.output;
    if (!output) { throw new Error("export needs output (full file path)"); }
    var format = (p.format || "png").toLowerCase();
    var outFile = new File(output);
    var outDir = new Folder(outFile.parent.fsName);
    if (!outDir.exists) { outDir.create(); }
    if (format === "png") {
        var pngOpts = new ExportOptionsSaveForWeb();
        pngOpts.format = SaveDocumentType.PNG;
        pngOpts.PNG8 = false;
        pngOpts.transparency = true;
        pngOpts.quality = 100;
        doc.exportDocument(outFile, ExportType.SAVEFORWEB, pngOpts);
    } else if (format === "jpg" || format === "jpeg") {
        var jpgOpts = new ExportOptionsSaveForWeb();
        jpgOpts.format = SaveDocumentType.JPEG;
        jpgOpts.quality = (p.quality !== undefined) ? p.quality : 80;
        doc.exportDocument(outFile, ExportType.SAVEFORWEB, jpgOpts);
    } else if (format === "psd") {
        var psdOpts = new PhotoshopSaveOptions();
        doc.saveAs(outFile, psdOpts, true, Extension.LOWERCASE);
    } else {
        throw new Error("unknown export format '" + format + "' — use png, jpg or psd");
    }
    return { document: doc.name, output: output, format: format,
             bytes: outFile.exists ? outFile.length : null };
}

function billet_batch_export(p) {
    var folder = p.folder;
    var outputDir = p.output_dir;
    if (!folder) { throw new Error("batch_export needs folder (PSD folder)"); }
    if (!outputDir) { throw new Error("batch_export needs output_dir"); }
    var srcFolder = new Folder(folder);
    if (!srcFolder.exists) { throw new Error("folder not found: " + folder); }
    var outFolder = new Folder(outputDir);
    if (!outFolder.exists) { outFolder.create(); }
    var format = (p.format || "png").toLowerCase();
    var files = srcFolder.getFiles("*.psd");
    var done = [], failed = [];
    for (var i = 0; i < files.length; i++) {
        var base = String(files[i].name).replace(/\.psd$/i, "");
        var out = outputDir.replace(/[\\\/]$/, "") + "\\" + base + "." + format;
        try {
            var doc = app.open(files[i]);
            try {
                billet_export({ output: out, format: format,
                                quality: p.quality });
                done.push({ source: files[i].fsName, output: out });
            } finally {
                doc.close(SaveOptions.DONOTSAVECHANGES);
            }
        } catch (e) {
            failed.push({ source: files[i].fsName, error: e.message });
        }
    }
    return { folder: folder, output_dir: outputDir, format: format,
             exported: done, failed: failed,
             total: files.length };
}

// ---------------------------------------------------------------------------
// Dispatch.
// ---------------------------------------------------------------------------
function billet_run(job) {
    var action = job.action;
    var params = job.params || {};
    switch (action) {
        case "document_info": return billet_document_info(params);
        case "new_document": return billet_new_document(params);
        case "open_document": return billet_open_document(params);
        case "add_text_layer": return billet_add_text_layer(params);
        case "add_adjustment_layer": return billet_add_adjustment_layer(params);
        case "apply_filter": return billet_apply_filter(params);
        case "resize_canvas": return billet_resize_canvas(params);
        case "export": return billet_export(params);
        case "batch_export": return billet_batch_export(params);
        default: throw new Error("unknown action '" + action + "'");
    }
}

function billet_main() {
    var result = { ok: false, action: null, result: null, error: null,
                   bridge: "billet_photoshop_bridge.jsx" };
    try {
        var raw = billet_readFile(BILLET_JOB_PATH);
        if (raw === null || raw === "") {
            throw new Error("no job file found at " + BILLET_JOB_PATH +
                " — the gateway must write the job first.");
        }
        var job = billet_parseJSON(raw);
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
        $.writeln("BILLET PHOTOSHOP BRIDGE: could not write result file: " + e2.message);
    }
    return result.ok;
}

billet_main();
