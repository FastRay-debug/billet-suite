/* BilletCEP — minimal CEP host wrapper.
 *
 * The panel talks to Premiere through window.__adobe_cep__ directly
 * (evalScript + getSystemPath) and to the disk through window.cep.fs.
 * No CSInterface.js dependency: this file is the whole bridge, so the
 * panel ships as one folder with nothing else to fetch.
 *
 * API:
 *   BilletCEP.isInPremiere() -> bool
 *   BilletCEP.evalScript(script) -> Promise<{ok, result?, error?}>
 *   BilletCEP.getSystemPath(type) -> string|null
 *     type: "extension" | "userData" | "commonFiles" | "myDocuments" ...
 *   BilletCEP.fs.readFile(path) -> {ok, data?, error?}
 *   BilletCEP.fs.writeFile(path, data) -> {ok, error?}
 *   BilletCEP.fs.exists(path) -> bool
 *   BilletCEP.toNativePath(fileUrl) -> Windows path (strips file://)
 */
var BilletCEP = (function () {
    "use strict";

    function host() {
        return (typeof window !== "undefined" && window.__adobe_cep__) || null;
    }

    function evalScript(script) {
        return new Promise(function (resolve) {
            var h = host();
            if (!h || typeof h.evalScript !== "function") {
                resolve({ ok: false, error: "CEP host bridge (__adobe_cep__) is not available — this page is not running inside Premiere." });
                return;
            }
            try {
                h.evalScript(script, function (res) {
                    resolve({ ok: true, result: (res === undefined || res === null) ? "" : String(res) });
                });
            } catch (e) {
                resolve({ ok: false, error: String(e && e.message || e) });
            }
        });
    }

    function getSystemPath(type) {
        var h = host();
        if (!h || typeof h.getSystemPath !== "function") { return null; }
        try {
            var p = h.getSystemPath(type);
            return p ? String(p) : null;
        } catch (e) {
            return null;
        }
    }

    function toNativePath(p) {
        if (!p) { return null; }
        var s = String(p);
        if (s.indexOf("file:///") === 0) { s = s.slice(8); }
        else if (s.indexOf("file://") === 0) { s = s.slice(7); }
        return decodeURIComponent(s).replace(/\//g, "\\");
    }

    function cepFs() {
        return (typeof window !== "undefined" && window.cep && window.cep.fs) || null;
    }

    function readFile(path) {
        var fs = cepFs();
        if (!fs || typeof fs.readFile !== "function") {
            return { ok: false, error: "cep.fs is not available in this CEP version" };
        }
        try {
            var r = fs.readFile(path);
            if (!r || r.err !== 0) {
                return { ok: false, error: "read error " + (r ? r.err : "unknown") };
            }
            return { ok: true, data: r.data };
        } catch (e) {
            return { ok: false, error: String(e && e.message || e) };
        }
    }

    function writeFile(path, data) {
        var fs = cepFs();
        if (!fs || typeof fs.writeFile !== "function") {
            return { ok: false, error: "cep.fs is not available in this CEP version" };
        }
        try {
            var r = fs.writeFile(path, data);
            if (!r || r.err !== 0) {
                return { ok: false, error: "write error " + (r ? r.err : "unknown") };
            }
            return { ok: true };
        } catch (e) {
            return { ok: false, error: String(e && e.message || e) };
        }
    }

    function exists(path) {
        var fs = cepFs();
        if (!fs || typeof fs.stat !== "function") { return null; }
        try {
            var r = fs.stat(path);
            return !!(r && r.err === 0 && r.data);
        } catch (e) {
            return null;
        }
    }

    return {
        isInPremiere: function () { return !!host(); },
        evalScript: evalScript,
        getSystemPath: getSystemPath,
        toNativePath: toNativePath,
        fs: { readFile: readFile, writeFile: writeFile, exists: exists }
    };
})();
