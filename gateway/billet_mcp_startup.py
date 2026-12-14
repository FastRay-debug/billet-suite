# Billet MCP Gateway - Blender startup safety net (v0.3.0)
# Installed by Billet MCP Suite Setup v1.3.5 into every Blender version's
#   %APPDATA%\Blender Foundation\Blender\<major.minor>\scripts\startup\
# Purpose: if the Billet MCP Gateway add-on ever ends up disabled (fresh
# Blender version, userpref overwritten by a running Blender that was
# open during install, profile reset), this re-enables it on the next
# Blender open and starts its socket server - still no manual steps.
# It does NOTHING if the add-on file is not installed, and it never
# raises: any failure is printed to the Blender console and ignored.
# Stdlib / bpy only. Runs via a short timer so the add-on system has
# finished loading before we touch it.
import bpy


def _billet_mcp_autostart():
    try:
        prefs = bpy.context.preferences
        if "billet_blender_addon" not in prefs.addons:
            bpy.ops.preferences.addon_enable(module="billet_blender_addon")
            try:
                bpy.ops.wm.save_userpref()
            except Exception:
                pass
        # The add-on's register() auto-starts the server; if it is
        # already enabled but the server is stopped, start it here.
        try:
            bpy.ops.billet_mcp.start()
        except Exception:
            pass
    except Exception as exc:
        print("Billet MCP Gateway autostart skipped: %s" % (exc,))
    return None


try:
    bpy.app.timers.register(_billet_mcp_autostart, first_interval=1.0)
except Exception as exc:
    print("Billet MCP Gateway autostart could not register: %s" % (exc,))
