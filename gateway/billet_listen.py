"""Where Billet's HTTP services listen.

host "tailnet" (the Mac default since gateway 0.9.0) means: listen ONLY on this computer
(127.0.0.1 and ::1) and on its Tailscale addresses (100.64.0.0/10, fd7a:115c:a1e0::/48) -
never on Wi-Fi, Ethernet or any other network. Tailscale can come up after the service
starts or change address, so a watcher adds new Tailscale addresses as they appear.
The IP allowlist and the token are still checked on every request: this is a second wall,
not a replacement.

Any other host value (for example "0.0.0.0" on Windows) keeps the old single listener.
"""
import ipaddress
import re
import socket
import socketserver
import subprocess
import sys
import threading
import time
from http.server import ThreadingHTTPServer

TAILNET = "tailnet"
TS_NETS = (ipaddress.ip_network("100.64.0.0/10"), ipaddress.ip_network("fd7a:115c:a1e0::/48"))
LOCAL = ("127.0.0.1", "::1")
WATCH_SECONDS = 20


def is_tailscale(ip_text):
    try:
        ip = ipaddress.ip_address(str(ip_text).split("%")[0])
    except ValueError:
        return False
    return any(ip in n for n in TS_NETS)


def tailscale_addrs():
    """This computer's Tailscale addresses, read from its network interfaces."""
    found = []
    try:
        if sys.platform == "darwin" or sys.platform.startswith("linux"):
            exe = "/sbin/ifconfig" if sys.platform == "darwin" else "/sbin/ip"
            args = [exe] if sys.platform == "darwin" else [exe, "-o", "addr"]
            out = subprocess.run(args, capture_output=True, text=True, timeout=5).stdout
            cands = re.findall(r"inet6?\s+([0-9a-fA-F:.]+)", out)
        else:
            cands = [i[4][0] for i in socket.getaddrinfo(socket.gethostname(), None)]
    except Exception:
        cands = []
    for c in cands:
        c = c.split("%")[0].split("/")[0]
        if is_tailscale(c) and c not in found:
            found.append(c)
    return found


class _Server4(ThreadingHTTPServer):
    address_family = socket.AF_INET
    daemon_threads = True


class _Server6(ThreadingHTTPServer):
    address_family = socket.AF_INET6
    daemon_threads = True

    def server_bind(self):
        try:
            self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
        except (AttributeError, OSError):
            pass
        socketserver.TCPServer.server_bind(self)


def _bind(addr, port, handler):
    cls = _Server6 if ":" in addr else _Server4
    return cls((addr, port), handler)


class Listeners:
    """Every listener for one port; `bound` is what is open right now."""

    def __init__(self, port, handler, log=print):
        self.port, self.handler, self.log = port, handler, log
        self.servers = {}
        self.lock = threading.Lock()

    def add(self, addr, required=False):
        with self.lock:
            if addr in self.servers:
                return True
            try:
                srv = _bind(addr, self.port, self.handler)
            except OSError as exc:
                if required:
                    raise
                self.log("could not listen on %s:%d (%s)" % (addr, self.port, exc))
                return False
            self.servers[addr] = srv
        threading.Thread(target=srv.serve_forever, daemon=True, name="listen-%s" % addr).start()
        self.log("listening on %s port %d" % (addr, self.port))
        return True

    def drop_gone(self, current):
        with self.lock:
            gone = [a for a in self.servers if a not in LOCAL and a not in current]
            for a in gone:
                srv = self.servers.pop(a)
                threading.Thread(target=srv.shutdown, daemon=True).start()
                self.log("stopped listening on %s (Tailscale address gone)" % a)

    @property
    def bound(self):
        with self.lock:
            return sorted(self.servers)


def serve(handler, port, host, log=None):
    """Run forever. host "tailnet": localhost + Tailscale only; anything else: one listener."""
    log = log or (lambda m: print(m, flush=True))
    if host != TAILNET:
        ThreadingHTTPServer((host, port), handler).serve_forever()
        return
    ls = Listeners(port, handler, log)
    ls.add("127.0.0.1", required=True)       # the menu app and the agent on this computer
    ls.add("::1")
    while True:
        cur = tailscale_addrs()
        for a in cur:
            ls.add(a)
        ls.drop_gone(cur)
        time.sleep(WATCH_SECONDS)


# ------------------------------------------------------------ TCP forwarder (Resolve bridge)
def _pipe(a, b):
    try:
        while True:
            data = a.recv(65536)
            if not data:
                break
            b.sendall(data)
    except OSError:
        pass
    finally:
        for s in (a, b):
            try:
                s.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass


def _forward_one(listen_addr, port, target_port, log, stop):
    fam = socket.AF_INET6 if ":" in listen_addr else socket.AF_INET
    srv = socket.socket(fam, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        srv.bind((listen_addr, port))
    except OSError as exc:
        log("could not forward %s:%d (%s)" % (listen_addr, port, exc))
        srv.close()
        return False
    srv.listen(32)
    srv.settimeout(1.0)
    log("forwarding %s:%d to 127.0.0.1:%d" % (listen_addr, port, target_port))

    def loop():
        while not stop.get(listen_addr):
            try:
                c, peer = srv.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            if not is_tailscale(peer[0]):          # only Tailscale callers ever reach this socket
                c.close()
                continue
            try:
                up = socket.create_connection(("127.0.0.1", target_port), timeout=10)
                up.settimeout(None)
                c.settimeout(None)
            except OSError:
                c.close()
                continue
            threading.Thread(target=_pipe, args=(c, up), daemon=True).start()
            threading.Thread(target=_pipe, args=(up, c), daemon=True).start()
        srv.close()

    threading.Thread(target=loop, daemon=True, name="fwd-%s" % listen_addr).start()
    return True


def forward_tailnet(port, target_port=None, log=None):
    """Background: make a localhost-only service reachable on this computer's Tailscale
    addresses (and nowhere else), following Tailscale as it comes and goes."""
    log = log or (lambda m: print(m, flush=True))
    target_port = target_port or port
    active, stop = set(), {}

    def watch():
        while True:
            cur = set(tailscale_addrs())
            for a in cur - active:
                stop[a] = False
                if _forward_one(a, port, target_port, log, stop):
                    active.add(a)
            for a in active - cur:
                stop[a] = True
                active.discard(a)
            time.sleep(WATCH_SECONDS)

    threading.Thread(target=watch, daemon=True, name="fwd-watch").start()
