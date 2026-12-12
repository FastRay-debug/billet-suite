/* Billet Premiere panel — main.js.
 *
 * Polls %LOCALAPPDATA%\Billet Audio Works\MCP\jobs\premiere_job.json,
 * runs billet_premiere_bridge.jsx with $.evalFile() when a NEW job
 * appears, and shows the result. The gateway (port 8001) writes the
 * job and polls premiere_result.json — this panel is the piece inside
 * Premiere that makes the file move.
 *
 * Safety: a job file that already exists when the panel opens is
 * IGNORED (recorded as seen, never run) — the gateway already timed
 * out on it, and running a stale job could insert a clip nobody asked
 * for any more. Re-run the tool to make a fresh job.
 *
 * Plain ES5 + Promises (old CEP Chromium): no async/await, no
 * arrow functions, no String.includes.
 */
(function () {
    "use strict";

    var PANEL_VERSION = "1.0.0";
    var POLL_MS = 500;
    var HEARTBEAT_MS = 5000;

    var state = {
        jobsDir: null,
        jsxPath: null,
        jsxChecked: [],
        lastJobId: null,
        busy: false,
        logLines: []
    };

    function $(id) { return document.getElementById(id); }

    function now() {
        var d = new Date();
        function p(n) { return (n < 10 ? "0" : "") + n; }
        return p(d.getHours()) + ":" + p(d.getMinutes()) + ":" + p(d.getSeconds());
    }

    function log(msg) {
        state.logLines.push("[" + now() + "] " + msg);
        if (state.logLines.length > 40) { state.logLines.shift(); }
        var el = $("log");
        if (el) {
            el.textContent = state.logLines.join("\n");
            el.scrollTop = el.scrollHeight;
        }
    }

    function setStatus(kind, text) {
        var pill = $("status-pill");
        if (!pill) { return; }
        pill.className = "pill " + kind;
        pill.textContent = text;
    }

    function setText(id, text, cls) {
        var el = $(id);
        if (!el) { return; }
        el.textContent = text;
        if (cls) { el.className = cls; }
    }

    function resolvePaths() {
        var extDir = BilletCEP.toNativePath(BilletCEP.getSystemPath("extension"));
        var userData = BilletCEP.toNativePath(BilletCEP.getSystemPath("userData"));

        // Jobs dir: %LOCALAPPDATA%\Billet Audio Works\MCP\jobs.
        // userData is %APPDATA% (…\AppData\Roaming); Local is its sibling.
        var localAppData = null;
        if (userData) {
            if (userData.slice(-8).toLowerCase() === "\\roaming") {
                localAppData = userData.slice(0, -8) + "\\Local";
            } else if (userData.toLowerCase().indexOf("\\appdata\\roaming") >= 0) {
                localAppData = userData.replace(/\\appdata\\roaming/i, "\\AppData\\Local");
            }
        }
        // Mac: userData is ~/Library/Application Support (forward slashes).
        var isMac = !!(userData && userData.charAt(0) === "/");
        if (isMac) {
            state.jobsDir = userData + "/Billet Audio Works/MCP/jobs";
        } else if (localAppData) {
            state.jobsDir = localAppData + "\\Billet Audio Works\\MCP\\jobs";
        }

        // Bridge .jsx: inside this panel first, then the MCP install dir.
        var candidates = [];
        if (extDir) {
            candidates.push(extDir + (isMac ? "/jsx/billet_premiere_bridge.jsx" : "\\jsx\\billet_premiere_bridge.jsx"));
        }
        if (isMac) {
            candidates.push(userData + "/Billet Audio Works/MCP/bridges/premiere/billet_premiere_bridge.jsx");
        } else if (localAppData) {
            candidates.push(localAppData + "\\Billet Audio Works\\MCP\\bridges\\premiere\\billet_premiere_bridge.jsx");
        }
        state.jsxChecked = candidates;
        for (var i = 0; i < candidates.length; i++) {
            if (BilletCEP.fs.exists(candidates[i])) {
                state.jsxPath = candidates[i];
                break;
            }
        }

        setText("panel-path", extDir || "unknown (not in Premiere?)");
        setText("jobs-dir", state.jobsDir || "unknown — userData path not found");
        if (!state.jsxPath) {
            setStatus("error", "Bridge .jsx not found");
            log("ERROR: billet_premiere_bridge.jsx not found. Checked: " + candidates.join(" | "));
        }
        if (!state.jobsDir) {
            setStatus("error", "Jobs folder unknown");
            log("ERROR: could not derive %LOCALAPPDATA% from the CEP userData path (" + (userData || "none") + ").");
        }
    }

    function jobFile() { return state.jobsDir + (state.jobsDir.charAt(0) === "/" ? "/" : "\\") + "premiere_job.json"; }
    function resultFile() { return state.jobsDir + (state.jobsDir.charAt(0) === "/" ? "/" : "\\") + "premiere_result.json"; }
    function heartbeatFile() { return state.jobsDir + (state.jobsDir.charAt(0) === "/" ? "/" : "\\") + "premiere_panel_alive.json"; }

    function readJob() {
        if (!state.jobsDir) { return null; }
        var r = BilletCEP.fs.readFile(jobFile());
        if (!r.ok) { return null; }
        try {
            return JSON.parse(r.data);
        } catch (e) {
            log("Job file unreadable (probably mid-write), retrying: " + e.message);
            return null;
        }
    }

    function tick() {
        if (state.busy || !state.jobsDir || !state.jsxPath) { return; }
        var job = readJob();
        if (!job || !job.action) { return; }
        if (job.id && job.id === state.lastJobId) { return; }

        state.busy = true;
        setStatus("working", "Running: " + job.action + "…");
        setText("last-job", (job.id || "?") + " — " + job.action);
        log("Job " + (job.id || "?") + ": " + job.action);

        var evalCall = "$.evalFile(" + JSON.stringify(state.jsxPath) + ")";
        BilletCEP.evalScript(evalCall).then(function (res) {
            if (!res.ok) {
                setStatus("error", "evalScript failed");
                setText("last-result", "evalScript failed: " + res.error, "bad");
                log("ERROR evalScript: " + res.error);
                state.lastJobId = job.id || null;
                state.busy = false;
                return;
            }
            var rr = BilletCEP.fs.readFile(resultFile());
            if (!rr.ok) {
                setStatus("error", "No result file");
                setText("last-result", "bridge ran but wrote no result file", "bad");
                log("ERROR: bridge ran but " + resultFile() + " is missing (" + rr.error + ").");
                state.lastJobId = job.id || null;
                state.busy = false;
                return;
            }
            var result = null;
            try { result = JSON.parse(rr.data); } catch (e) {
                setStatus("error", "Bad result JSON");
                log("ERROR: result file is not JSON: " + e.message);
                state.lastJobId = job.id || null;
                state.busy = false;
                return;
            }
            state.lastJobId = job.id || null;
            if (result.ok) {
                setStatus("ready", "Ready — last job OK");
                setText("last-result", "ok: " + job.action, "ok");
                log("OK: " + job.action + " — " + JSON.stringify(result.result || {}).slice(0, 200));
            } else {
                setStatus("error", "Last job failed");
                setText("last-result", "failed: " + (result.error || "unknown"), "bad");
                log("FAILED: " + job.action + " — " + (result.error || "unknown error"));
            }
            state.busy = false;
        });
    }

    function heartbeat() {
        if (!state.jobsDir) { return; }
        var data = JSON.stringify({
            panel: "com.billetaudioworks.premiere",
            version: PANEL_VERSION,
            time: new Date().toISOString(),
            lastJobId: state.lastJobId,
            status: state.busy ? "working" : "ready",
            jobsDir: state.jobsDir
        });
        var r = BilletCEP.fs.writeFile(heartbeatFile(), data);
        if (!r.ok) {
            log("Heartbeat write failed (" + r.error + ") — premiere_status will report the panel as not loaded.");
        }
    }

    function testConnection() {
        setStatus("working", "Testing…");
        BilletCEP.evalScript("app.version").then(function (res) {
            if (!res.ok) {
                setStatus("error", "Panel <> Premiere failed");
                log("ERROR: cannot reach Premiere: " + res.error);
                return;
            }
            setText("premiere-version", res.result || "?");
            setStatus("ready", "Ready — panel <> Premiere OK");
            log("Panel <> Premiere OK: Premiere " + (res.result || "?"));
        });
    }

    function init() {
        if (!BilletCEP.isInPremiere()) {
            setStatus("error", "Not running inside Premiere");
            log("ERROR: __adobe_cep__ is missing — open this panel from Premiere (Window > Extensions > Billet Premiere), not in a browser.");
            return;
        }
        resolvePaths();

        // Ignore any job file that predates this panel opening (stale).
        var existing = readJob();
        if (existing && existing.id) {
            state.lastJobId = existing.id;
            log("Ignoring stale job " + existing.id + " (" + (existing.action || "?") + ") written before the panel opened — re-run the tool for a fresh job.");
        }

        setStatus("ready", "Ready — waiting for jobs");
        log("Billet Premiere panel v" + PANEL_VERSION + " loaded.");
        log("Jobs: " + (state.jobsDir || "?"));
        log("Bridge: " + (state.jsxPath || "NOT FOUND"));

        // Premiere version, for the status card.
        BilletCEP.evalScript("app.version").then(function (res) {
            if (res.ok) { setText("premiere-version", res.result || "?"); }
        });

        setInterval(tick, POLL_MS);
        setInterval(heartbeat, HEARTBEAT_MS);
        heartbeat();

        var btnCheck = $("btn-check");
        if (btnCheck) { btnCheck.addEventListener("click", function () { tick(); }); }
        var btnTest = $("btn-test");
        if (btnTest) { btnTest.addEventListener("click", testConnection); }
    }

    if (document.readyState === "loading") {
        document.addEventListener("DOMContentLoaded", init);
    } else {
        init();
    }
})();
