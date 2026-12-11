# Billet GUI Frames v3 - build the ENTIRE Skin 1 look OUT OF the 3D parts.
# v3 fixes over v2 (found by viewing the v2 PNGs + projecting into camera space):
#   - ortho_scale was the landscape formula always: portrait frames rendered
#     only the middle of the panel (glow bars + bolts cropped out entirely).
#   - knob marker was placed INSIDE the knob body (invisible): now proud of
#     the face at the top rim as a thin pointer.
#   - glow bars were chunky peach slabs: now thin, emission 1.0, and the
#     emission colour is fixed sRGB->linear (#FF6B1A linear = 1.0,0.147,0.010).
#   - bolts were small + metallic-1.0 (dark in a dark scene): bigger, brighter.
# Rebuild of Billet-GUI-Frames-Build.py (v1, SHA 04f464d5) after Fast
# judged the v1 frames HORRIBLE (2026-12-10): flat, panels too smooth/dark,
# gauge wrong, mockup not a real GUI. What the v1 PNGs actually showed:
#   - plate invisible (near-black): gunmetal #1C1C22 + metallic 0.9 + dark
#     world (0.05) left the metal with nothing to reflect.
#   - one big WHITE hotspot (area light 150, disk, centre) + peach glow
#     bars (specular wash over the emissive orange).
#   - image VERTICALLY FLIPPED: glow strip placed at the TOP rendered at
#     the BOTTOM. Cause: camera used to_track_quat("-Z", "Z"); for a camera
#     the up axis is local Y, so up must be "Y". (A camera at +Y looking -Y
#     with up=+Z has image-right = world -X, so X placements are mirrored:
#     to appear LEFT in the image, put the knob at world +X.)
#   - bolts / frame bars invisible: same near-black material as the plate,
#     no edge definition.
#   - gauge render had a stray glow bar across the bottom (build_frame
#     added the strip unconditionally) and a peach ring.
# v2 fixes, all in this script (Blender 5.3, EEVEE, Skin 1 ONLY):
#   - camera: to_track_quat("-Z", "Y"); knob mirrored to +X (left on screen)
#   - brushed gunmetal: procedural noise (fast along Z = horizontal streaks)
#     driving roughness variation + bump + slight base-colour variation;
#     lighter base #2E2E35; brighter world (0.10, strength 1.0)
#   - lights: sun 3.0 + TWO low area lights (60 / 40) off-axis, no hot disk
#   - orange glow: Specular IOR 0 + roughness 1.0 (no white wash),
#     emission 0.7, pure #FF6B1A
#   - bolts: dedicated bright-steel material, bigger (0.42), proud of frame
#   - frame bars: lighter gunmetal than the plate, so the raised edge reads
#   - glow strips top AND bottom (v3 has the orange rim on both edges)
#   - gauge: no stray strip; dial face charcoal so it reads; thin needle
#   - NEW: real 3D knob close-up (library Knob Body + GlowRing) -> knob-1.png
#   - copies every render into the Editor install's branding\skin-textures\
#     on the tower, and writes build-v2.log next to the renders.
# LIVE-SCENE SAFETY: this script runs inside the LIVE Blender (tachometer
# scene, another agent's work). It saves that scene to a backup .blend
# FIRST, and reopens it in a finally: block, so the live scene is restored
# even if a render fails. Never run v1's script here - it deletes the scene.
# Run on the tower via the gateway: blender_run_script
#   script: C:\Rap Tyght\AI\3D Library\Billet-GUI-Frames-Build-v2.py
# Outputs:  C:\Rap Tyght\AI\3D Library\Renders\Skins\gui-frames\
#             skin1-header.png (1220x96)  skin1-left.png (300x640)
#             skin1-centre.png (600x640)  skin1-right.png (300x640)
#             skin1-footer.png (1220x44)  gauge-1.png (256x256)
#             knob-1.png (256x256, real 3D knob close-up)
#           + copies in %LOCALAPPDATA%\Billet Audio Works\Editor\
#             branding\skin-textures\ (what BilletQuickEditor.ps1 loads)
import bpy, math, os, shutil, sys, traceback

LIB = r"C:\Rap Tyght\AI\3D Library"
OUT = os.path.join(LIB, "Renders", "Skins", "gui-frames")
BACKUP = os.path.join(LIB, "Dials", "Billet-Tachometer-LIVE-2026-12-10.blend")
_local = os.environ.get("LOCALAPPDATA", r"C:\Users\Dell\AppData\Local")
EDITOR_TEX = os.path.join(_local, "Billet Audio Works", "Editor",
                          "branding", "skin-textures")
LOG = []

def log(msg):
    print("BILLET V2: " + msg)
    LOG.append(msg)

def _rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0,
            int(h[4:6], 16) / 255.0, 1.0)

ACCENT = "#FF6B1A"
ACCENT2 = "#FF8A3D"
PANEL = "#2E2E35"       # lighter than v1 #1C1C22: metal must read, not black
BAR = "#40404A"         # frame bars lighter still, so the raised edge reads
BOLT = (0.78, 0.78, 0.83, 1.0)   # v3: brighter steel, reads on gunmetal
DIALFACE = "#232328"

def _nodes(mat):
    if not mat.use_nodes:
        mat.use_nodes = True
    return mat.node_tree

def _brushed(mat):
    """Horizontal brushed streaks on a metal material: noise stretched so it
    varies fast along Z (vertical) and slow along X -> horizontal streaks.
    Drives roughness variation, a bump, and a slight base-colour variation.
    Idempotent: skips if the nodes are already there."""
    nt = _nodes(mat)
    if "BrushedNoise" in nt.nodes:
        return
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        return
    tc = nt.nodes.new("ShaderNodeTexCoord"); tc.name = "BrushedCoord"
    mp = nt.nodes.new("ShaderNodeMapping"); mp.name = "BrushedMap"
    mp.inputs["Scale"].default_value = (1.0, 1.0, 28.0)
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.name = "BrushedNoise"
    nz.inputs["Scale"].default_value = 4.0
    nz.inputs["Detail"].default_value = 2.0
    nz.inputs["Roughness"].default_value = 0.7
    ramp_r = nt.nodes.new("ShaderNodeValToRGB"); ramp_r.name = "BrushedRoughRamp"
    ramp_r.color_ramp.elements[0].position = 0.0
    ramp_r.color_ramp.elements[0].color = (0.30, 0.30, 0.30, 1.0)
    ramp_r.color_ramp.elements[1].position = 1.0
    ramp_r.color_ramp.elements[1].color = (0.62, 0.62, 0.62, 1.0)
    bump = nt.nodes.new("ShaderNodeBump"); bump.name = "BrushedBump"
    bump.inputs["Strength"].default_value = 0.25
    bump.inputs["Distance"].default_value = 0.04
    ramp_c = nt.nodes.new("ShaderNodeValToRGB"); ramp_c.name = "BrushedColorRamp"
    ramp_c.color_ramp.elements[0].color = (0.78, 0.78, 0.78, 1.0)
    ramp_c.color_ramp.elements[1].color = (1.05, 1.05, 1.05, 1.0)
    mix = nt.nodes.new("ShaderNodeMixRGB"); mix.name = "BrushedColorMix"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], nz.inputs["Vector"])
    nt.links.new(nz.outputs["Fac"], ramp_r.inputs["Fac"])
    nt.links.new(nz.outputs["Fac"], ramp_c.inputs["Fac"])
    nt.links.new(ramp_r.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    base = bsdf.inputs["Base Color"].default_value
    mix.inputs[1].default_value = (base[0], base[1], base[2], 1.0)
    nt.links.new(ramp_c.outputs["Color"], mix.inputs[2])
    nt.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])

def _fresh_mat(name, base, metallic, rough):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return m

def recolor():
    for m in bpy.data.materials:
        if not m.node_tree:
            continue
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        if m.name.startswith("Billet-Gunmetal"):
            bsdf.inputs["Base Color"].default_value = _rgb(PANEL)
            bsdf.inputs["Metallic"].default_value = 0.85
            bsdf.inputs["Roughness"].default_value = 0.42
            _brushed(m)
        elif m.name.startswith("Billet-OrangeGlow"):
            # Emission ONLY, no specular wash: base black, specular 0,
            # roughness 1.0. The v1 peach was white specular from the area
            # light over the emissive orange, not AgX clipping.
            bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
            # v3: _rgb() returns sRGB 0-1 values, but Emission Color is a
            # LINEAR socket - (1.0,0.42,0.10) as linear renders as tan
            # (measured 183,128,81). #FF6B1A in linear is (1.0,0.147,0.010).
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.147, 0.010, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.0
            try:
                bsdf.inputs["Specular IOR Level"].default_value = 0.0
            except Exception:
                pass
            bsdf.inputs["Roughness"].default_value = 1.0
        elif m.name.startswith("Billet-Gold"):
            # v3: same sRGB->linear fix: #FF8A3D linear = (1.0,0.25,0.047)
            bsdf.inputs["Base Color"].default_value = (1.0, 0.25, 0.047, 1.0)
            bsdf.inputs["Metallic"].default_value = 1.0
            bsdf.inputs["Roughness"].default_value = 0.25

def clean():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for coll in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights):
        for ob in list(coll):
            try:
                coll.remove(ob)
            except Exception:
                pass

def append_part(category, blend_name, obj_substr):
    path = os.path.join(LIB, category, blend_name + ".blend")
    if not os.path.isfile(path):
        log("SKIP: no %s" % path)
        return []
    with bpy.data.libraries.load(path, link=False) as (data_from, data_to):
        data_to.objects = [n for n in data_from.objects if obj_substr in n]
    out = []
    for ob in data_to.objects:
        if ob is None:
            continue
        bpy.context.scene.collection.objects.link(ob)
        out.append(ob)
    return out

def plate_at(name, w, h, x, y, z, mat=None):
    obs = append_part("Panels", "Billet-Panel", "Plate")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    o.scale = (w / 2.0, 1.0, h / 1.2)
    o.location = (x, y, z)
    if mat is not None:
        o.data.materials.clear()
        o.data.materials.append(mat)
    return o

def bolt_at(name, x, y, z, s=0.55):
    obs = append_part("Effects", "Billet-Bolt", "Head")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    o.rotation_euler = (math.radians(90), 0, 0)
    o.scale = (s, s, s)
    o.location = (x, y, z)
    m = _fresh_mat("Billet-BoltSteel", BOLT, 0.7, 0.3)
    o.data.materials.clear()
    o.data.materials.append(m)
    return o

def glow_bar(name, w, x, y, z, thin=False):
    obs = append_part("Meters", "Billet-Meter", "Bar3")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    o.scale = (w / 0.18, 1.0, 0.18 if thin else 0.35)
    o.location = (x, y, z)
    return o

def build_frame(w_units, h_units, with_knob=False, with_gauge=False, glow=True):
    """Assemble one GUI frame from real parts, centred at origin, front +Y.
    NOTE the camera mirror: image-right is world -X, image-top is world +Z,
    so the header knob goes at world +X to appear on the LEFT of the image."""
    clean()
    bar_mat = _fresh_mat("Billet-FrameBar", _rgb(BAR), 0.85, 0.38)
    _brushed(bar_mat)
    plate_at("Frame-Plate", w_units, h_units, 0, 0, 0)
    bar = 0.09
    plate_at("Frame-Top", w_units, bar, 0, 0.09, h_units / 2 - bar / 2, mat=bar_mat)
    plate_at("Frame-Bottom", w_units, bar, 0, 0.09, -h_units / 2 + bar / 2, mat=bar_mat)
    plate_at("Frame-Left", bar, h_units, -w_units / 2 + bar / 2, 0.09, 0, mat=bar_mat)
    plate_at("Frame-Right", bar, h_units, w_units / 2 - bar / 2, 0.09, 0, mat=bar_mat)
    mx, mz = w_units / 2 - 0.16, h_units / 2 - 0.16
    for i, (bx, bz) in enumerate([(-mx, mz), (mx, mz), (-mx, -mz), (mx, -mz)]):
        bolt_at("Frame-Bolt%d" % i, bx, 0.20, bz, s=0.42)
    if glow:
        glow_bar("Frame-GlowTop", w_units * 0.7, 0, 0.14, h_units / 2 - 0.24, thin=True)
        glow_bar("Frame-GlowBottom", w_units * 0.7, 0, 0.14, -h_units / 2 + 0.24, thin=True)
    if with_knob:
        obs = append_part("Knobs", "Billet-Knob", "Body")
        if obs:
            o = obs[0]
            o.name = "Frame-Knob"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.scale = (1.0, 1.0, 1.0)
            o.location = (w_units / 2 - 0.55, 0.28, 0)  # +X = LEFT on screen
        obs = append_part("Knobs", "Billet-Knob", "GlowRing")
        if obs:
            o = obs[0]
            o.name = "Frame-KnobRing"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.scale = (1.0, 1.0, 1.0)
            o.location = (w_units / 2 - 0.55, 0.28, 0)
        for sub in ("Marker", "Pointer", "Indicator"):
            obs = append_part("Knobs", "Billet-Knob", sub)
            if obs:
                o = obs[0]
                o.name = "Frame-KnobMarker"
                o.rotation_euler = (math.radians(90), 0, 0)
                # v3: marker PROUD of the knob front face (face at y=0.53),
                # at the top rim - v2 put it at y=0.30, inside the body.
                o.scale = (0.5, 0.3, 2.2)
                o.location = (w_units / 2 - 0.55, 0.55, 0.32)
                break
    if with_gauge:
        face_mat = _fresh_mat("Billet-DialFace", _rgb(DIALFACE), 0.6, 0.5)
        obs = append_part("Dials", "Billet-Dial", "Body")
        if obs:
            o = obs[0]
            o.name = "Gauge-Dial"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.location = (0, 0.2, 0)
            o.data.materials.clear()
            o.data.materials.append(face_mat)
        obs = append_part("Dials", "Billet-Dial", "GlowRing")
        if obs:
            o = obs[0]
            o.name = "Gauge-Ring"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.location = (0, 0.32, 0)
        for sub in ("Hub",):
            obs = append_part("Dials", "Billet-Dial", sub)
            if obs:
                o = obs[0]
                o.name = "Gauge-Hub"
                o.rotation_euler = (math.radians(90), 0, 0)
                o.location = (0, 0.34, 0)
        org = bpy.data.materials.get("Billet-OrangeGlow")
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.18, 0.34, 0.28))
        nd = bpy.context.active_object
        nd.name = "Gauge-Needle"
        nd.rotation_euler = (0, math.radians(-35), 0)
        nd.scale = (0.05, 0.02, 0.95)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        if org is not None:
            nd.data.materials.append(org)

def build_knob_closeup():
    """Real 3D knob face (library Knob Body + GlowRing), front-on."""
    clean()
    obs = append_part("Knobs", "Billet-Knob", "Body")
    if obs:
        o = obs[0]
        o.name = "KnobFace-Body"
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = (0, 0.25, 0)
    obs = append_part("Knobs", "Billet-Knob", "GlowRing")
    if obs:
        o = obs[0]
        o.name = "KnobFace-Ring"
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = (0, 0.25, 0)
    for sub in ("Marker", "Pointer", "Indicator"):
        obs = append_part("Knobs", "Billet-Knob", sub)
        if obs:
            o = obs[0]
            o.name = "KnobFace-Marker"
            o.rotation_euler = (math.radians(90), 0, 0)
            # v3: proud of the face (face at y=0.50), top rim pointer
            o.scale = (0.5, 0.3, 2.2)
            o.location = (0, 0.55, 0.32)
            break

def render_front(path, w_units, h_units, px_w, px_h):
    from mathutils import Vector
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = px_w, px_h
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    # v3: Standard view transform, not AgX - keeps the burnt orange vivid.
    try:
        scene.view_settings.view_transform = "Standard"
    except Exception:
        pass
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for ob in list(bpy.data.objects):
        if ob.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(ob, do_unlink=True)
    cam_data = bpy.data.cameras.new("FrameCam")
    cam_data.type = "ORTHO"
    # v3 FIX: Blender ortho_scale is the extent along the LONGER render side
    # (sensor fit AUTO). v2 used the landscape formula always, so portrait
    # frames (left/right 300x640) rendered only the middle 3.0 units of a
    # 6.4-tall frame, stretched - glow bars and bolts cropped out entirely,
    # and the centre frame clipped its bolts by 0.7%.
    if px_h > px_w:
        cam_data.ortho_scale = max(h_units, w_units * px_h / px_w)
    else:
        cam_data.ortho_scale = max(w_units, h_units * px_w / px_h)
    cam = bpy.data.objects.new("FrameCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    # v2 FIX: up="Y" (camera local Y = image up = world +Z). v1 used "Z"
    # and the image came out vertically flipped (top glow at the bottom).
    cam.location = (0, 6, 0)
    _dir = Vector((0, 0, 0)) - cam.location
    cam.rotation_euler = _dir.to_track_quat("-Z", "Y").to_euler()
    log("camera rotation_euler deg: %s" % ([round(math.degrees(a), 1) for a in cam.rotation_euler],))
    sun_data = bpy.data.lights.new("FrameSun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("FrameSun", sun_data)
    sun.location = (2.0, 3.0, 5.0)
    sun.rotation_euler = ((Vector((0, 0, 0)) - sun.location).to_track_quat("-Z", "Y").to_euler())
    scene.collection.objects.link(sun)
    # v2: TWO low off-axis area lights instead of one hot 150 disk in the
    # middle (that disk burned the white hotspot into the centre frame).
    for nm, eng, loc in (("FrameFillL", 60.0, (-2.5, 3.5, 4.0)),
                         ("FrameFillR", 40.0, (2.5, 3.5, -2.0))):
        a_data = bpy.data.lights.new(nm, "AREA")
        a_data.energy = eng
        a_data.shape = "DISK"
        a_data.size = 3.0
        a = bpy.data.objects.new(nm, a_data)
        a.location = loc
        a.rotation_euler = ((Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler())
        scene.collection.objects.link(a)
    _world = bpy.data.worlds.new("FrameWorld")
    _world.use_nodes = True
    _bg = _world.node_tree.nodes.get("Background")
    if _bg is not None:
        _bg.inputs[0].default_value = (0.10, 0.10, 0.11, 1.0)
        _bg.inputs[1].default_value = 1.0
    scene.world = _world
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log("RENDER OK: %s (%dx%d)" % (path, px_w, px_h))

def main():
    # 1. Back up the live scene BEFORE clean() touches anything.
    try:
        bpy.ops.wm.save_as_mainfile(filepath=BACKUP)
        log("live scene backed up to %s" % BACKUP)
    except Exception as exc:
        log("BACKUP FAILED: %s" % exc)
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(EDITOR_TEX, exist_ok=True)
    done = []
    try:
        frames = [
            ("header", 12.2, 0.96, 1220, 96, True, False, True),
            ("left", 3.0, 6.4, 300, 640, False, False, True),
            ("centre", 6.0, 6.4, 600, 640, False, False, True),
            ("right", 3.0, 6.4, 300, 640, False, False, True),
            ("footer", 12.2, 0.44, 1220, 44, False, False, True),
        ]
        for suffix, wu, hu, pxw, pxh, knob, gauge, glow in frames:
            build_frame(wu, hu, with_knob=knob, with_gauge=gauge, glow=glow)
            recolor()
            out = os.path.join(OUT, "skin1-%s.png" % suffix)
            render_front(out, wu, hu, pxw, pxh)
            done.append(out)
        build_frame(2.4, 2.4, with_knob=False, with_gauge=True, glow=False)
        recolor()
        out = os.path.join(OUT, "gauge-1.png")
        render_front(out, 2.4, 2.4, 256, 256)
        done.append(out)
        build_knob_closeup()
        recolor()
        out = os.path.join(OUT, "knob-1.png")
        render_front(out, 2.2, 2.2, 256, 256)
        done.append(out)
        for src in done:
            dst = os.path.join(EDITOR_TEX, os.path.basename(src))
            shutil.copyfile(src, dst)
            log("COPIED to Editor textures: %s (%d bytes)" % (dst, os.path.getsize(dst)))
    except Exception:
        log("BUILD FAILED:\n" + traceback.format_exc())
        raise
    finally:
        try:
            with open(os.path.join(OUT, "build-v2.log"), "w", encoding="utf-8") as fh:
                fh.write("\n".join(LOG) + "\n")
        except Exception:
            pass
        # 3. Restore the live tachometer scene, whatever happened above.
        try:
            if os.path.isfile(BACKUP):
                bpy.ops.wm.open_mainfile(filepath=BACKUP)
                log("live scene RESTORED from %s; objects now: %s"
                    % (BACKUP, [o.name for o in bpy.data.objects][:6]))
        except Exception as exc:
            log("RESTORE FAILED: %s - reopen %s by hand" % (exc, BACKUP))
    log("BILLET FRAMES V2 DONE: %d rendered" % len(done))

main()
print("BILLET FRAMES V2 DONE")
