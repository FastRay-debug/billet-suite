"""Billet Remote Control - the Mac side: screen, clicks, keys, typing, window lookup.

The same jobs the PowerShell helpers do on the Windows tower, done with macOS's own
APIs (Quartz events and window list, Accessibility for buttons, screencapture for the
screen). Coordinates are SCREENSHOT PIXELS, exactly like on Windows: on a Retina Mac
the screenshot has 2x pixels and every click is mapped back to screen points here.

macOS asks the owner once for two permissions, which no app can grant itself:
  * Screen Recording - to see the screen and read window titles,
  * Accessibility   - to click, press keys and type.
permissions() says which are on; ask_permissions() shows macOS's own prompts.
Main display only (the one with the menu bar).
"""
import os
import subprocess
import tempfile
import time

try:
    import Quartz
    from AppKit import NSWorkspace
    import ApplicationServices as AS
    AVAILABLE, WHY_NOT = True, ""
except Exception as _exc:          # not a Mac, or the app was built without PyObjC
    AVAILABLE, WHY_NOT = False, "macOS frameworks are not available here (%s)" % _exc

KEYCODES = {
    "ENTER": 36, "ESC": 53, "TAB": 48, "SPACE": 49, "BACKSPACE": 51, "DELETE": 117,
    "INSERT": 114, "HOME": 115, "END": 119, "PGUP": 116, "PGDN": 121,
    "UP": 126, "DOWN": 125, "LEFT": 123, "RIGHT": 124,
    "F1": 122, "F2": 120, "F3": 99, "F4": 118, "F5": 96, "F6": 97, "F7": 98, "F8": 100,
    "F9": 101, "F10": 109, "F11": 103, "F12": 111,
    "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9,
    "B": 11, "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17, "1": 18, "2": 19,
    "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29, "O": 31,
    "U": 32, "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46,
}
MODIFIER_FLAGS = {"SHIFT": 1 << 17, "CTRL": 1 << 18, "ALT": 1 << 19, "CMD": 1 << 20}


# ---------------------------------------------------------------- permissions
def permissions():
    if not AVAILABLE:
        return {"screen_recording": False, "accessibility": False, "why": WHY_NOT}
    try:
        screen = bool(Quartz.CGPreflightScreenCaptureAccess())
    except Exception:
        screen = False
    try:
        access = bool(AS.AXIsProcessTrusted())
    except Exception:
        access = False
    return {"screen_recording": screen, "accessibility": access}


def ask_permissions():
    """Show macOS's own prompts for whichever permission is still off."""
    if not AVAILABLE:
        return permissions()
    p = permissions()
    if not p["screen_recording"]:
        try:
            Quartz.CGRequestScreenCaptureAccess()
        except Exception:
            pass
    if not p["accessibility"]:
        try:
            AS.AXIsProcessTrustedWithOptions({AS.kAXTrustedCheckOptionPrompt: True})
        except Exception:
            pass
    return permissions()


def open_settings(which):
    """Open the right page of System Settings > Privacy & Security."""
    page = {"screen": "Privacy_ScreenCapture", "accessibility": "Privacy_Accessibility"}[which]
    subprocess.run(["/usr/bin/open", "x-apple.systempreferences:com.apple.preference.security?" + page],
                   capture_output=True, timeout=10)


SCREEN_FIX = ("Screen Recording is off for Billet MCP Gateway. On the Mac: System Settings > Privacy & "
              "Security > Screen Recording (called 'Screen & System Audio Recording' on newer macOS) > turn on "
              "Billet MCP Gateway, then quit and reopen it from the menu bar. The Billet menu has 'Allow Screen "
              "Recording...' which opens that page.")
ACCESS_FIX = ("Accessibility is off for Billet MCP Gateway, so it cannot click or type. On the Mac: System "
              "Settings > Privacy & Security > Accessibility > turn on Billet MCP Gateway. The Billet menu has "
              "'Allow Accessibility...' which opens that page.")


# ---------------------------------------------------------------- geometry
def _main_display():
    return Quartz.CGMainDisplayID()


def scale():
    """Screenshot pixels per screen point on the main display (2.0 on most Retina Macs)."""
    try:
        mode = Quartz.CGDisplayCopyDisplayMode(_main_display())
        px, pt = Quartz.CGDisplayModeGetPixelWidth(mode), Quartz.CGDisplayModeGetWidth(mode)
        return float(px) / float(pt) if px and pt else 1.0
    except Exception:
        return 1.0


def screen_pixels():
    try:
        mode = Quartz.CGDisplayCopyDisplayMode(_main_display())
        return int(Quartz.CGDisplayModeGetPixelWidth(mode)), int(Quartz.CGDisplayModeGetPixelHeight(mode))
    except Exception:
        return 0, 0


def _to_points(x, y):
    s = scale()
    return x / s, y / s


# ---------------------------------------------------------------- screen
def screenshot_jpeg(keep=None):
    """(bytes, None) or (None, plain reason). Main display, full resolution.
    keep: None = the whole screen (the owner allowed it). Otherwise a function(label) -> bool:
    only windows it accepts stay visible, everything else (other apps, desktop, menu bar,
    notifications) is painted black. The picture keeps full-screen size, so click
    coordinates still mean the same pixels."""
    if not AVAILABLE:
        return None, WHY_NOT
    if not permissions()["screen_recording"]:
        return None, "SCREEN RECORDING NOT ALLOWED: " + SCREEN_FIX
    fd, path = tempfile.mkstemp(prefix="billet-screen-", suffix=".jpg")
    os.close(fd)
    try:
        r = subprocess.run(["/usr/sbin/screencapture", "-x", "-m", "-t", "jpg", path],
                           capture_output=True, text=True, timeout=20)
        data = open(path, "rb").read() if os.path.isfile(path) else b""
        if r.returncode != 0 or len(data) < 500:
            return None, "screenshot failed: %s" % ((r.stderr or r.stdout or "no picture").strip()[:300])
        if keep is not None:
            masked, err = mask_to_windows(data, keep)
            if err:
                return None, "screenshot withheld: could not hide the windows outside the allowed list (%s)" % err
            return masked, None
        return data, None
    except Exception as exc:
        return None, "screenshot failed: %s" % exc
    finally:
        try:
            os.unlink(path)
        except OSError:
            pass


def mask_to_windows(jpeg, keep):
    """Black out every part of the screenshot that is not an allowed window (front-most wins).
    Returns (jpeg_bytes, None) or (None, reason). Fails closed: no picture rather than too much."""
    try:
        from Foundation import NSData, NSMutableData
        data = NSData.dataWithBytes_length_(jpeg, len(jpeg))
        src = Quartz.CGImageSourceCreateWithData(data, None)
        img = Quartz.CGImageSourceCreateImageAtIndex(src, 0, None)
        w, h = Quartz.CGImageGetWidth(img), Quartz.CGImageGetHeight(img)
        pts = Quartz.CGDisplayBounds(_main_display())
        s = float(w) / float(pts.size.width) if pts.size.width else 1.0
        ctx = Quartz.CGBitmapContextCreate(None, w, h, 8, 0, Quartz.CGColorSpaceCreateDeviceRGB(),
                                           Quartz.kCGImageAlphaPremultipliedLast)
        full = Quartz.CGRectMake(0, 0, w, h)
        Quartz.CGContextSetRGBFillColor(ctx, 0, 0, 0, 1)
        Quartz.CGContextFillRect(ctx, full)
        shown = 0
        for win in reversed(list(_window_list())):          # back to front: front windows paint last
            if float(win.get(Quartz.kCGWindowAlpha, 1.0) or 0) <= 0.01:
                continue
            b = win.get(Quartz.kCGWindowBounds) or {}
            x, y = float(b.get("X", 0)) * s, float(b.get("Y", 0)) * s
            ww, wh = float(b.get("Width", 0)) * s, float(b.get("Height", 0)) * s
            r = Quartz.CGRectMake(x, h - y - wh, ww, wh)        # Quartz counts y from the bottom
            if keep(_label(win)):
                Quartz.CGContextSaveGState(ctx)
                Quartz.CGContextClipToRect(ctx, r)
                Quartz.CGContextDrawImage(ctx, full, img)
                Quartz.CGContextRestoreGState(ctx)
                shown += 1
            else:
                Quartz.CGContextFillRect(ctx, r)
        out = Quartz.CGBitmapContextCreateImage(ctx)
        buf = NSMutableData.data()
        dest = Quartz.CGImageDestinationCreateWithData(buf, "public.jpeg", 1, None)
        Quartz.CGImageDestinationAddImage(dest, out, {Quartz.kCGImageDestinationLossyCompressionQuality: 0.8})
        if not Quartz.CGImageDestinationFinalize(dest):
            return None, "JPEG encode failed"
        return bytes(buf), None
    except Exception as exc:
        return None, str(exc)[:200]


# ---------------------------------------------------------------- windows
def _window_list():
    opts = Quartz.kCGWindowListOptionOnScreenOnly | Quartz.kCGWindowListExcludeDesktopElements
    return Quartz.CGWindowListCopyWindowInfo(opts, Quartz.kCGNullWindowID) or []


def _label(w):
    owner = str(w.get(Quartz.kCGWindowOwnerName) or "")
    name = str(w.get(Quartz.kCGWindowName) or "")
    return (owner + (" - " + name if name and name != owner else "")).strip()


def window_title_at(x, y):
    """'App - Window title' of the front-most window under a screenshot-pixel point.
    '' for empty desktop, None when it cannot be told."""
    if not AVAILABLE:
        return None
    try:
        px, py = _to_points(x, y)
        for w in _window_list():                       # front to back
            if float(w.get(Quartz.kCGWindowAlpha, 1.0) or 0) <= 0.01:
                continue
            b = w.get(Quartz.kCGWindowBounds) or {}
            bx, by = float(b.get("X", 0)), float(b.get("Y", 0))
            bw, bh = float(b.get("Width", 0)), float(b.get("Height", 0))
            if bx <= px < bx + bw and by <= py < by + bh:
                return _label(w)
        return ""
    except Exception:
        return None


def foreground_title():
    """'App - Window title' of the app in front (the one that gets keys and typing)."""
    if not AVAILABLE:
        return None
    try:
        app = NSWorkspace.sharedWorkspace().frontmostApplication()
        if app is None:
            return ""
        pid = app.processIdentifier()
        for w in _window_list():
            if w.get(Quartz.kCGWindowOwnerPID) == pid and w.get(Quartz.kCGWindowLayer, 0) == 0:
                return _label(w)
        return str(app.localizedName() or "")
    except Exception:
        return None


# ---------------------------------------------------------------- input
def _need_access():
    if not AVAILABLE:
        return WHY_NOT
    if not permissions()["accessibility"]:
        return "ACCESSIBILITY NOT ALLOWED: " + ACCESS_FIX
    return ""


def _post(ev):
    Quartz.CGEventPost(Quartz.kCGHIDEventTap, ev)


def click(x, y):
    err = _need_access()
    if err:
        return False, err
    pt = _to_points(x, y)
    for kind in (Quartz.kCGEventMouseMoved, Quartz.kCGEventLeftMouseDown, Quartz.kCGEventLeftMouseUp):
        ev = Quartz.CGEventCreateMouseEvent(None, kind, pt, Quartz.kCGMouseButtonLeft)
        _post(ev)
        time.sleep(0.03)
    return True, "clicked at %d,%d (screen point %.0f,%.0f)" % (x, y, pt[0], pt[1])


def key(name, modifiers=()):
    err = _need_access()
    if err:
        return False, err
    code = KEYCODES.get(name.upper())
    if code is None:
        return False, "that key does not exist on a Mac keyboard: %s" % name
    flags = 0
    for m in modifiers or ():
        flags |= MODIFIER_FLAGS[m]
    for down in (True, False):
        ev = Quartz.CGEventCreateKeyboardEvent(None, code, down)
        Quartz.CGEventSetFlags(ev, flags)
        _post(ev)
        time.sleep(0.02)
    return True, "pressed " + "+".join(list(modifiers or ()) + [name.upper()])


def type_text(text):
    err = _need_access()
    if err:
        return False, err
    for i in range(0, len(text), 16):
        chunk = text[i:i + 16]
        for down in (True, False):
            ev = Quartz.CGEventCreateKeyboardEvent(None, 0, down)
            Quartz.CGEventKeyboardSetUnicodeString(ev, len(chunk), chunk)
            _post(ev)
        time.sleep(0.02)
    return True, "typed %d characters" % len(text)


def _ax(el, attr):
    err, value = AS.AXUIElementCopyAttributeValue(el, attr, None)
    return value if err == 0 else None


def click_button(name, window="", timeout=5):
    """Press a button by its text (Accessibility), in the front app or the app/window named."""
    err = _need_access()
    if err:
        return False, err
    target = name.strip().lower()
    deadline = time.time() + max(1, int(timeout))
    while True:
        apps = NSWorkspace.sharedWorkspace().runningApplications()
        if window:
            apps = [a for a in apps if window.lower() in str(a.localizedName() or "").lower()]
        else:
            front = NSWorkspace.sharedWorkspace().frontmostApplication()
            apps = [front] if front is not None else []
        for app in apps:
            root = AS.AXUIElementCreateApplication(app.processIdentifier())
            stack, seen = [(root, 0)], 0
            while stack and seen < 4000:
                el, depth = stack.pop()
                seen += 1
                role = _ax(el, "AXRole")
                if role == "AXButton":
                    title = str(_ax(el, "AXTitle") or _ax(el, "AXDescription") or "").strip().lower()
                    if title == target:
                        AS.AXUIElementPerformAction(el, "AXPress")
                        return True, "pressed '%s' in %s" % (name, app.localizedName())
                if depth < 12:
                    for child in (_ax(el, "AXChildren") or []):
                        stack.append((child, depth + 1))
        if time.time() > deadline:
            return False, "no button '%s' found%s" % (name, " in " + window if window else " in the front app")
        time.sleep(0.4)
