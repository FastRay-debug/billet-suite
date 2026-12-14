#!/usr/bin/env python3
"""Tests for Billet MCP Suite Remote Control (billet_remote_server.py).

Runs on Linux (no Windows, no tower). The real screenshot / click
work is Windows-only and is expected to return an honest 503 here -
that IS the test: never a fake screenshot, never a fake click.

Run: python3 test_billet_remote.py
"""
import json
import sys
import time
import threading
import unittest
import urllib.request
import urllib.error
from http.server import ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import billet_remote_server as remote


def make_server(token="test-token-123"):
    srv = remote.RemoteServer(token)
    remote.Handler.remote = srv
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), remote.Handler)
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    return httpd, srv


def req(httpd, path, method="GET", body=None, token="test-token-123"):
    url = "http://127.0.0.1:%d%s" % (httpd.server_address[1], path)
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(url, data=data, method=method)
    if token is not None:
        r.add_header("Authorization", "Bearer " + token)
    if data:
        r.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(r, timeout=5) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


class TestAllowlist(unittest.TestCase):
    def test_tailscale_range(self):
        self.assertTrue(remote.is_tailscale_or_local("100.64.0.1"))
        self.assertTrue(remote.is_tailscale_or_local("100.127.255.255"))
        self.assertTrue(remote.is_tailscale_or_local("127.0.0.1"))
        self.assertTrue(remote.is_tailscale_or_local("::1"))

    def test_public_rejected(self):
        self.assertFalse(remote.is_tailscale_or_local("8.8.8.8"))
        self.assertFalse(remote.is_tailscale_or_local("192.168.1.10"))
        self.assertFalse(remote.is_tailscale_or_local("100.128.0.1"))
        self.assertFalse(remote.is_tailscale_or_local("not-an-ip"))


class TestHttp(unittest.TestCase):
    def setUp(self):
        self.httpd, self.srv = make_server()

    def tearDown(self):
        self.httpd.shutdown()
        self.httpd.server_close()

    def test_health_no_auth(self):
        code, body = req(self.httpd, "/health", token=None)
        self.assertEqual(code, 200)
        data = json.loads(body)
        self.assertEqual(data["server"], "BilletMCPProRemote")
        self.assertIn("Billet MCP Suite Remote Control", data["product"])
        # Health must not leak the token.
        self.assertNotIn("test-token", body.decode())

    def test_status_needs_auth(self):
        code, _ = req(self.httpd, "/api/status", method="POST",
                      body={}, token=None)
        self.assertEqual(code, 401)
        code, body = req(self.httpd, "/api/status", method="POST", body={})
        self.assertEqual(code, 200)
        data = json.loads(body)
        self.assertFalse(data["screenshot_available"])  # Linux: honest
        self.assertIn("Billet MCP Suite Setup", data["scope"])

    def test_bad_token_401(self):
        code, _ = req(self.httpd, "/api/status", method="POST",
                      body={}, token="wrong")
        self.assertEqual(code, 401)

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_screen_503_on_linux_not_fake(self):
        code, body = req(self.httpd, "/screen.jpg")
        self.assertEqual(code, 503)
        data = json.loads(body)
        self.assertFalse(data["ok"])
        self.assertIn("Windows", data["error"])

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_click_validation(self):
        # Bad coordinates: 400, not a click.
        code, _ = req(self.httpd, "/api/click", method="POST",
                      body={"x": -1, "y": 10})
        self.assertEqual(code, 400)
        code, _ = req(self.httpd, "/api/click", method="POST",
                      body={"x": 10})
        self.assertEqual(code, 400)
        # Valid coordinates on Linux: honest 503, never a fake click.
        code, body = req(self.httpd, "/api/click", method="POST",
                         body={"x": 100, "y": 200})
        self.assertEqual(code, 503)
        self.assertFalse(json.loads(body)["ok"])

    def test_click_button_validation_and_scope(self):
        code, _ = req(self.httpd, "/api/click_button", method="POST",
                      body={})
        self.assertEqual(code, 400)
        code, body = req(self.httpd, "/api/click_button", method="POST",
                         body={"name": "Retry", "window": "Notepad"})
        self.assertEqual(code, 403)
        self.assertIn("out of scope", body.decode())

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_key_validation(self):
        code, _ = req(self.httpd, "/api/key", method="POST",
                      body={"key": "F13"})
        self.assertEqual(code, 400)
        code, _ = req(self.httpd, "/api/key", method="POST",
                      body={"key": "ENTER", "modifiers": ["WIN"]})
        self.assertEqual(code, 400)
        code, body = req(self.httpd, "/api/key", method="POST",
                         body={"key": "ENTER"})
        self.assertEqual(code, 503)  # Linux: honest, no fake key press
        self.assertFalse(json.loads(body)["ok"])

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_mjpeg_503_on_linux_not_empty_stream(self):
        code, body = req(self.httpd, "/screen.mjpeg?fps=2")
        self.assertEqual(code, 503)
        self.assertIn("Windows", body.decode())

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_type_validation_and_no_text_in_response(self):
        code, _ = req(self.httpd, "/api/type", method="POST",
                      body={"text": ""})
        self.assertEqual(code, 400)
        code, body = req(self.httpd, "/api/type", method="POST",
                         body={"text": "secret-password-123"})
        self.assertEqual(code, 503)
        self.assertNotIn("secret-password", body.decode())

    @unittest.skipIf(remote.ON_MAC, "Linux-only: checks the honest 'no screen here' answers; the Mac has a screen (see the app self-test)")
    def test_audit_log_written(self):
        req(self.httpd, "/api/click", method="POST",
            body={"x": 100, "y": 200})
        log = self.srv.log_path.read_text()
        self.assertIn("CLICK", log)
        self.assertIn("x=100 y=200", log)

    def test_rate_limit(self):
        srv = self.srv
        srv._actions = []
        for _ in range(10):
            self.assertTrue(srv.check_rate_limit())
        self.assertFalse(srv.check_rate_limit())

    def test_state_written_and_read_back(self):
        remote.write_remote_state("on", "Fast", "tray")
        st = remote.read_remote_state()
        self.assertEqual(st.get("status"), "on")
        self.assertEqual(st.get("by"), "Fast")
        self.assertEqual(st.get("via"), "tray")
        self.assertTrue(st.get("at"))

    def test_shutdown_by_muse_turns_it_off(self):
        code, body = req(self.httpd, "/api/shutdown", method="POST",
                         body={"by": "Muse"})
        self.assertEqual(code, 200)
        self.assertTrue(json.loads(body).get("ok"))
        time.sleep(1.5)
        st = remote.read_remote_state()
        self.assertEqual(st.get("status"), "off")
        self.assertEqual(st.get("by"), "Muse")
        # Server is really down now: a new request must fail.
        with self.assertRaises(Exception):
            req(self.httpd, "/api/status", method="POST", body={})

    def test_unknown_path_404(self):
        code, _ = req(self.httpd, "/nope")
        self.assertEqual(code, 404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
