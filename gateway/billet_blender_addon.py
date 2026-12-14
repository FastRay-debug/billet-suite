# Billet MCP Gateway — Blender add-on (tower)
# Stdlib only — Blender's bundled Python has neither `websockets` nor
# `pydantic`, so this is a plain-socket JSON server, like the public
# Blender MCP servers. It never imports the MCP SDK; the gateway
# (billet_mcp_server.py) never imports bpy. They meet at one JSON
# protocol over a socket on 127.0.0.1:9877.
#
# Install: NONE by hand. The Billet MCP Suite installer (v1.3.5)
# copies this file into every Blender version's user addons folder
# and runs Install-Billet-Blender-Addon.ps1, which enables it headless
# and saves the user preferences. No Preferences > Add-ons > Install
# from Disk, no enable click, no Start Server click. The server
# STARTS ITSELF when the add-on registers (see register() below)
# and again after every .blend file load (load_post handler), so
# opening Blender is enough. The sidebar (N) > Billet MCP Gateway tab
# still has Start / Stop for manual control, but Start is no longer
# required.
# All bpy work runs on Blender's main thread via bpy.app.timers —
# Blender is strict about thread safety, so the socket thread only
# queues work, it never touches bpy itself.
bl_info = {
    "name": "Billet MCP Gateway",
    "author": "Billet Audio Works",
    "version": (0, 3, 0),
    "blender": (4, 0, 0),
    "location": "View3D > Sidebar > Billet MCP Gateway",
    "description": "Billet MCP Gateway bridge: let Muse drive Blender (parts, renders, exports) via the Billet MCP Gateway on port 8001. Auto-starts its socket server on 127.0.0.1:9877 when Blender opens - no manual start needed.",
    "category": "Development",
}

import json
import math
import os
import queue
import socket
import threading
import traceback

import bpy

HOST, PORT = "127.0.0.1", 9877

_work = queue.Queue()
_results = {}
_server_thread = None
_server_socket = None
_running = False


def _do(action, params):
    """Runs on Blender's main thread. Returns a plain dict."""
    if action == "ping":
        return {"ok": True, "blender": bpy.app.version_string}
    if action == "scene_info":
        return {"ok": True, "objects": [o.name for o in bpy.data.objects],
                "collections": [c.name for c in bpy.data.collections],
                "active": bpy.context.active_object.name
                          if bpy.context.active_object else None,
                "render_engine": bpy.context.scene.render.engine,
                "resolution": [bpy.context.scene.render.resolution_x,
                               bpy.context.scene.render.resolution_y]}
    if action == "run_script":
        path = params.get("script", "")
        if not path or not os.path.isfile(path):
            return {"ok": False, "error": f"script not found: {path}"}
        # Run the file in Blender's Python, with its own globals.
        with open(path, "r", encoding="utf-8") as f:
            code = compile(f.read(), path, "exec")
        exec(code, {"__file__": path, "__name__": "__main__"})
        return {"ok": True, "script": path}
    if action == "exec_code":
        exec(compile(params.get("code", ""), "<billet-mcp>", "exec"),
             {"__name__": "__main__"})
        return {"ok": True}
    if action == "render":
        scene = bpy.context.scene
        if params.get("engine"):
            scene.render.engine = params["engine"]
        if params.get("resolution_x"):
            scene.render.resolution_x = int(params["resolution_x"])
        if params.get("resolution_y"):
            scene.render.resolution_y = int(params["resolution_y"])
        if params.get("output"):
            scene.render.filepath = params["output"]
        if params.get("blend_file"):
            bpy.ops.wm.open_mainfile(filepath=params["blend_file"])
        bpy.ops.render.render(write_still=True)
        return {"ok": True, "output": scene.render.filepath}
    if action == "export":
        fmt = params.get("format", "fbx").lower()
        out = params.get("output") or params.get("blend_file", "")
        if fmt == "fbx":
            bpy.ops.export_scene.fbx(filepath=out)
        elif fmt == "obj":
            bpy.ops.wm.obj_export(filepath=out)
        elif fmt == "gltf":
            bpy.ops.export_scene.gltf(filepath=out)
        else:
            return {"ok": False, "error": f"unknown export format: {fmt}"}
        return {"ok": True, "output": out, "format": fmt}
    if action == "create_object":
        prim = params.get("primitive", "CUBE").upper()
        loc = params.get("location", [0, 0, 0])
        scale = params.get("scale", [1, 1, 1])
        rot = params.get("rotation", [0, 0, 0])  # degrees
        ops = {
            "CUBE": bpy.ops.mesh.primitive_cube_add,
            "SPHERE": bpy.ops.mesh.primitive_uv_sphere_add,
            "CYLINDER": bpy.ops.mesh.primitive_cylinder_add,
            "CONE": bpy.ops.mesh.primitive_cone_add,
            "TORUS": bpy.ops.mesh.primitive_torus_add,
            "PLANE": bpy.ops.mesh.primitive_plane_add,
            "MONKEY": bpy.ops.mesh.primitive_monkey_add,
            "ICO_SPHERE": bpy.ops.mesh.primitive_ico_sphere_add,
        }
        if prim not in ops:
            return {"ok": False, "error": f"unknown primitive: {prim} "
                    f"(use CUBE/SPHERE/CYLINDER/CONE/TORUS/PLANE/MONKEY/ICO_SPHERE)"}
        ops[prim](location=loc)
        obj = bpy.context.active_object
        obj.scale = scale
        obj.rotation_euler = [math.radians(a) for a in rot]
        if params.get("name"):
            obj.name = params["name"]
        return {"ok": True, "object": obj.name, "primitive": prim,
                "location": list(obj.location), "scale": list(obj.scale)}
    if action == "delete_object":
        name = params.get("name", "")
        obj = bpy.data.objects.get(name)
        if obj is None:
            return {"ok": False, "error": f"object not found: {name}"}
        bpy.data.objects.remove(obj, do_unlink=True)
        return {"ok": True, "deleted": name}
    if action == "duplicate_object":
        name = params.get("name", "")
        obj = bpy.data.objects.get(name)
        if obj is None:
            return {"ok": False, "error": f"object not found: {name}"}
        copy = obj.copy()
        if obj.data is not None:
            copy.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(copy)
        copy.name = params.get("new_name") or (name + "_copy")
        return {"ok": True, "object": copy.name, "from": name}
    if action == "set_object_transform":
        name = params.get("name", "")
        obj = bpy.data.objects.get(name)
        if obj is None:
            return {"ok": False, "error": f"object not found: {name}"}
        if params.get("location") is not None:
            obj.location = params["location"]
        if params.get("scale") is not None:
            obj.scale = params["scale"]
        if params.get("rotation") is not None:  # degrees in, radians in bpy
            obj.rotation_euler = [math.radians(a) for a in params["rotation"]]
        return {"ok": True, "object": name,
                "location": list(obj.location), "scale": list(obj.scale),
                "rotation_degrees": [math.degrees(a)
                                     for a in obj.rotation_euler]}
    if action == "set_material":
        obj_name = params.get("object", "")
        obj = bpy.data.objects.get(obj_name)
        if obj is None:
            return {"ok": False, "error": f"object not found: {obj_name}"}
        mat_name = params.get("material") or (obj_name + "_Material")
        mat = bpy.data.materials.get(mat_name)
        if mat is None:
            mat = bpy.data.materials.new(name=mat_name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            return {"ok": False, "error": "no Principled BSDF in material"}
        colour = params.get("color") or params.get("colour") or [0.8, 0.3, 0.1]
        bsdf.inputs["Base Color"].default_value = (
            float(colour[0]), float(colour[1]), float(colour[2]), 1.0)
        if params.get("metallic") is not None:
            bsdf.inputs["Metallic"].default_value = float(params["metallic"])
        if params.get("roughness") is not None:
            bsdf.inputs["Roughness"].default_value = float(params["roughness"])
        if params.get("emission") is not None:
            em = params["emission"]
            bsdf.inputs["Emission Color"].default_value = (
                float(em[0]), float(em[1]), float(em[2]), 1.0)
            bsdf.inputs["Emission Strength"].default_value = float(
                params.get("emission_strength", 1.0))
        if len(obj.data.materials):
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
        return {"ok": True, "object": obj_name, "material": mat_name,
                "color": colour,
                "metallic": params.get("metallic"),
                "roughness": params.get("roughness")}
    if action == "add_modifier":
        obj = bpy.data.objects.get(params.get("object", ""))
        if obj is None:
            return {"ok": False,
                    "error": f"object not found: {params.get('object', '')}"}
        mtype = params.get("type", "SUBSURF").upper()
        mod = obj.modifiers.new(name=params.get("name") or mtype, type=mtype)
        applied, skipped = {}, []
        for key, value in (params.get("settings") or {}).items():
            if hasattr(mod, key):
                try:
                    setattr(mod, key, value)
                    applied[key] = value
                except Exception:
                    skipped.append(key)
            else:
                skipped.append(key)
        return {"ok": True, "object": obj.name, "modifier": mod.name,
                "type": mtype, "applied": applied, "skipped": skipped}
    if action == "set_render_settings":
        scene = bpy.context.scene
        if params.get("engine"):
            scene.render.engine = params["engine"]  # BLENDER_EEVEE_NEXT/CYCLES/BLENDER_WORKBENCH
        if params.get("resolution_x"):
            scene.render.resolution_x = int(params["resolution_x"])
        if params.get("resolution_y"):
            scene.render.resolution_y = int(params["resolution_y"])
        if params.get("resolution_percentage"):
            scene.render.resolution_percentage = int(
                params["resolution_percentage"])
        if params.get("samples"):
            if scene.render.engine == "CYCLES":
                scene.cycles.samples = int(params["samples"])
            else:
                try:
                    scene.eevee.taa_render_samples = int(params["samples"])
                except Exception:
                    pass
        if params.get("filepath"):
            scene.render.filepath = params["filepath"]
        if params.get("file_format"):
            scene.render.image_settings.file_format = params["file_format"]
        return {"ok": True, "engine": scene.render.engine,
                "resolution": [scene.render.resolution_x,
                               scene.render.resolution_y],
                "filepath": scene.render.filepath}
    if action == "render_animation":
        scene = bpy.context.scene
        if params.get("frame_start") is not None:
            scene.frame_start = int(params["frame_start"])
        if params.get("frame_end") is not None:
            scene.frame_end = int(params["frame_end"])
        if params.get("filepath"):
            scene.render.filepath = params["filepath"]
        bpy.ops.render.render(animation=True)
        return {"ok": True, "output": scene.render.filepath,
                "frames": [scene.frame_start, scene.frame_end]}
    if action == "import_file":
        path = params.get("path", "")
        if not path or not os.path.isfile(path):
            return {"ok": False, "error": f"file not found: {path}"}
        before = set(o.name for o in bpy.data.objects)
        ext = os.path.splitext(path)[1].lower()
        try:
            if ext == ".fbx":
                bpy.ops.import_scene.fbx(filepath=path)
            elif ext == ".obj":
                bpy.ops.wm.obj_import(filepath=path)
            elif ext in (".gltf", ".glb"):
                bpy.ops.import_scene.gltf(filepath=path)
            elif ext == ".stl":
                try:
                    bpy.ops.wm.stl_import(filepath=path)
                except AttributeError:
                    bpy.ops.import_mesh.stl(filepath=path)
            else:
                return {"ok": False, "error": f"unsupported import type: {ext} "
                        "(use .fbx / .obj / .gltf / .glb / .stl)"}
        except Exception as exc:
            return {"ok": False, "error": f"import failed: {exc}"}
        added = sorted(set(o.name for o in bpy.data.objects) - before)
        return {"ok": True, "file": path, "imported": added}
    if action == "list_materials":
        return {"ok": True, "materials": [
            {"name": m.name, "users": m.users}
            for m in bpy.data.materials]}
    if action == "set_camera":
        scene = bpy.context.scene
        name = params.get("name", "Camera")
        cam_obj = bpy.data.objects.get(name)
        if cam_obj is None or cam_obj.type != "CAMERA":
            cam_data = bpy.data.cameras.new(name=name)
            cam_obj = bpy.data.objects.new(name, cam_data)
            bpy.context.scene.collection.objects.link(cam_obj)
        if params.get("location") is not None:
            cam_obj.location = params["location"]
        if params.get("rotation") is not None:  # degrees in
            cam_obj.rotation_euler = [math.radians(a)
                                      for a in params["rotation"]]
        if params.get("lens") is not None:
            cam_obj.data.lens = float(params["lens"])
        scene.camera = cam_obj
        return {"ok": True, "camera": cam_obj.name,
                "location": list(cam_obj.location),
                "lens": cam_obj.data.lens}
    if action == "set_light":
        name = params.get("name", "Light")
        ltype = params.get("type", "SUN").upper()  # SUN/POINT/SPOT/AREA
        light_obj = bpy.data.objects.get(name)
        if light_obj is None or light_obj.type != "LIGHT":
            light_data = bpy.data.lights.new(name=name, type=ltype)
            light_obj = bpy.data.objects.new(name, light_data)
            bpy.context.scene.collection.objects.link(light_obj)
        if params.get("location") is not None:
            light_obj.location = params["location"]
        if params.get("energy") is not None:
            light_obj.data.energy = float(params["energy"])
        if params.get("color") is not None:
            c = params["color"]
            light_obj.data.color = (float(c[0]), float(c[1]), float(c[2]))
        return {"ok": True, "light": light_obj.name, "type": ltype,
                "energy": light_obj.data.energy}
    if action == "save_blend":
        path = params.get("filepath", "")
        if path:
            bpy.ops.wm.save_as_mainfile(filepath=path)
            return {"ok": True, "saved": path}
        bpy.ops.wm.save_mainfile()
        return {"ok": True, "saved": bpy.data.filepath}
    if action == "open_blend":
        path = params.get("filepath", "")
        if not path or not os.path.isfile(path):
            return {"ok": False, "error": f"blend file not found: {path}"}
        bpy.ops.wm.open_mainfile(filepath=path)
        return {"ok": True, "opened": path,
                "objects": [o.name for o in bpy.data.objects]}
    if action == "list_collections":
        return {"ok": True, "collections": [
            {"name": c.name, "objects": [o.name for o in c.objects],
             "children": [ch.name for ch in c.children]}
            for c in bpy.data.collections]}
    if action == "append_from_library":
        # Reuse first: search the Billet 3D Library for a .blend whose
        # filename matches the query, and append its objects. Never
        # generates anything — if nothing matches, say what was searched.
        root = params.get("library_root") \
            or os.environ.get("BILLET_3D_LIBRARY") \
            or r"C:\Rap Tyght\AI\3D Library"
        query = (params.get("query") or params.get("name") or "").lower()
        blend = params.get("blend_file", "")
        obj_name = params.get("object_name", "")
        searched = []
        if not blend:
            cats = ([params["category"]] if params.get("category") else
                    ["Dials", "Knobs", "Meters", "Panels", "Effects",
                     "Engine", "Characters", "Worlds", "Skins"])
            for cat in cats:
                d = os.path.join(root, cat)
                searched.append(d)
                if not os.path.isdir(d):
                    continue
                for f in sorted(os.listdir(d)):
                    if f.lower().endswith(".blend") and (
                            not query or query in f.lower()):
                        blend = os.path.join(d, f)
                        break
                if blend:
                    break
        if not blend or not os.path.isfile(blend):
            return {"ok": False, "error": "no matching library part found",
                    "library_root": root, "query": query,
                    "searched": searched}
        before = set(o.name for o in bpy.data.objects)
        with bpy.data.libraries.load(blend, link=False) as (data_from, data_to):
            if obj_name:
                data_to.objects = [n for n in data_from.objects
                                   if n == obj_name]
            else:
                data_to.objects = list(data_from.objects)
        appended = []
        for obj in data_to.objects:
            if obj is not None:
                bpy.context.scene.collection.objects.link(obj)
                appended.append(obj.name)
        return {"ok": True, "blend": blend, "appended": appended,
                "already_present": sorted(set(appended) & before)}
    return {"ok": False, "error": f"unknown action: {action}"}


def _timer():
    """Main-thread pump: run one queued job per tick, store its result."""
    try:
        job_id, action, params = _work.get_nowait()
    except queue.Empty:
        return 0.1
    try:
        _results[job_id] = _do(action, params)
    except Exception:
        _results[job_id] = {"ok": False,
                            "error": traceback.format_exc(limit=3)}
    return 0.1


def _serve():
    global _server_socket
    _server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    _server_socket.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    _server_socket.bind((HOST, PORT))
    _server_socket.listen(4)
    _server_socket.settimeout(0.5)
    while _running:
        try:
            conn, _ = _server_socket.accept()
        except socket.timeout:
            continue
        except OSError:
            break
        with conn:
            try:
                data = conn.recv(65536)
                if not data:
                    continue
                req = json.loads(data.decode())
                job_id = str(len(_results) + 1) + "-" + req.get("action", "")
                _work.put((job_id, req.get("action", ""),
                           req.get("params", {})))
                # Wait for the main-thread timer to finish it.
                for _ in range(600):
                    if job_id in _results:
                        break
                    import time
                    time.sleep(0.1)
                conn.sendall((json.dumps(
                    _results.pop(job_id, {"ok": False,
                                          "error": "timed out"})) + "\n").encode())
            except Exception:
                try:
                    conn.sendall((json.dumps(
                        {"ok": False, "error": traceback.format_exc(limit=3)})
                        + "\n").encode())
                except Exception:
                    pass


def _start_server():
    """Start the socket server + main-thread pump. Idempotent: a
    second call while it is already running is a no-op and returns
    True. Returns False only if the socket could not bind (for
    example a stale Blender process still holds port 9877)."""
    global _running, _server_thread
    if _running:
        # v0.6.7 FIX (2026-12-10): the main-thread timer can die on a file
        # load (open_mainfile run inside a timer callback unregisters it)
        # while the socket thread survives - the gateway then connects but
        # never gets a reply. Re-register the pump here so a load_post
        # (which calls _start_server after every .blend load) revives it.
        if not bpy.app.timers.is_registered(_timer):
            bpy.app.timers.register(_timer)
        return True
    _running = True
    try:
        _server_thread = threading.Thread(target=_serve, daemon=True)
        _server_thread.start()
    except Exception:
        _running = False
        return False
    if not bpy.app.timers.is_registered(_timer):
        bpy.app.timers.register(_timer)
    print(f"Billet MCP Gateway listening on {HOST}:{PORT}", flush=True)
    return True


def _stop_server():
    global _running, _server_socket
    _running = False
    try:
        if _server_socket:
            _server_socket.close()
    except Exception:
        pass
    _server_socket = None


@bpy.app.handlers.persistent
def _ensure_server_after_load(dummy):
    # Blender calls load_post handlers after every .blend load (and
    # after File > New). The socket thread survives a file load, but
    # if it ever died, restart it here - no user action needed.
    _start_server()


class BILLET_MCP_OT_start(bpy.types.Operator):
    bl_idname = "billet_mcp.start"
    bl_label = "Start Billet MCP Gateway Server"

    def execute(self, context):
        if _start_server():
            self.report({"INFO"}, f"Billet MCP Gateway listening on {HOST}:{PORT}")
        else:
            self.report({"ERROR"}, "Billet MCP Gateway could not bind 9877 - "
                        "another Blender may still hold the port")
        return {"FINISHED"}


class BILLET_MCP_OT_stop(bpy.types.Operator):
    bl_idname = "billet_mcp.stop"
    bl_label = "Stop Billet MCP Gateway Server"

    def execute(self, context):
        _stop_server()
        self.report({"INFO"}, "Billet MCP Gateway stopped")
        return {"FINISHED"}


class BILLET_MCP_PT_panel(bpy.types.Panel):
    bl_label = "Billet MCP Gateway"
    bl_idname = "BILLET_MCP_PT_panel"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Billet MCP Gateway"

    def draw(self, context):
        layout = self.layout
        layout.label(text=f"Socket: {HOST}:{PORT} (localhost only)")
        layout.label(text="Gateway: Billet MCP Gateway port 8001")
        layout.label(text="Server: RUNNING - auto-started on open"
                     if _running else
                     "Server: STOPPED - press Start below")
        layout.operator("billet_mcp.start")
        layout.operator("billet_mcp.stop")


CLASSES = (BILLET_MCP_OT_start, BILLET_MCP_OT_stop, BILLET_MCP_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)
    # AUTO-START (v0.3.0, Fast: "future proof this so users won't have
    # to do all this"): enabling the add-on is enough. The server starts
    # here, on every Blender open, with no Start Server click. If the
    # port is already held by another Blender, _start_server() fails
    # quietly and the panel shows STOPPED - the user is never lied to.
    _start_server()
    try:
        if _ensure_server_after_load not in bpy.app.handlers.load_post:
            bpy.app.handlers.load_post.append(_ensure_server_after_load)
    except Exception:
        pass


def unregister():
    _stop_server()
    try:
        if _ensure_server_after_load in bpy.app.handlers.load_post:
            bpy.app.handlers.load_post.remove(_ensure_server_after_load)
    except Exception:
        pass
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)


if __name__ == "__main__":
    register()
