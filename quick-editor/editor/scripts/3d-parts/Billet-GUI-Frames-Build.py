# Billet GUI Frames - build the ENTIRE Editor look OUT OF the 3D parts.
# Fast, hard correction 2026-12-10: do NOT paint flat panels with a texture.
# The v3 renders are riveted steel frames: a raised outer frame, bolts in
# every corner, an accent glow strip, real knobs and gauges - NOT a flat
# brushed-metal tile. Tiling a 512px panel texture across a panel threw all
# of that geometry away, which is why it still looked flat.
#
# This script ASSEMBLES real library parts into full GUI frames, in Blender,
# and renders each frame front-on at its exact GUI pixel size:
#   - base plate:  Billet-Panel (appended from the library .blend)
#   - raised outer frame: 4 more Billet-Panel plates, thin, as border bars
#   - corner bolts: Billet-Bolt heads, one in each corner
#   - accent glow strip: Billet-Meter bars (orange / skin accent) along the top
#   - header dial: Billet-Knob, real 3D, at the left of the header bar
#   - tachometer gauge: Billet-Dial + Billet-Knob marker as the needle
#     (racing gauge - the Hook Score gauge in the v3 renders)
# Nothing here is a flat colour or a painted texture. Every pixel of the
# frame images is a render of assembled 3D parts.
#
# Run on the tower (Blender 5.3, headless):
#   blender -b --python Billet-GUI-Frames-Build.py -- <library-root>
# Outputs (SKIN 1 ONLY, per Fast 2026-12-10):
#   Renders\Skins\gui-frames\skin1-header.png   (1220x96, transparent)
#   Renders\Skins\gui-frames\skin1-left.png     (300x640, transparent)
#   Renders\Skins\gui-frames\skin1-centre.png   (600x640, transparent)
#   Renders\Skins\gui-frames\skin1-right.png    (300x640, transparent)
#   Renders\Skins\gui-frames\skin1-footer.png   (1220x44, transparent)
#   Renders\Skins\gui-frames\gauge-1.png        (256x256, transparent)
# SCOPE 2026-12-10 (Fast): ONLY Skin 1 Gunmetal Orange. Do NOT build
# Skins 2-4 yet. One look, built out of the 3D parts, exactly like the
# v3 Skin 1 picture. The script below renders Skin 1 only.
#
# PORTABILITY: these renders are BAKED PNG assets. At runtime the Editor
# needs NO Blender, NO tower, NO tower-only paths - just the built app
# (PowerShell 5.1 + WPF, built into Windows 10/11) + the PNGs shipped in
# branding\skin-textures\. A regular Windows machine runs it. Blender is
# a BUILD-TIME tool only, on the tower, never at runtime.
import bpy, math, os, sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LIB = argv[0] if len(argv) > 0 else r"C:\Rap Tyght\AI\3D Library"
OUT = os.path.join(LIB, "Renders", "Skins", "gui-frames")

SKINS = [
    (1, "Gunmetal Orange", "#FF6B1A", "#FF8A3D", "#1C1C22"),
]
# SKINS 2-4 deliberately NOT built here (Fast, 2026-12-10: Skin 1 only).

def _rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0,
            int(h[4:6], 16) / 255.0, 1.0)

def recolor(accent, accent2, panel):
    for m in bpy.data.materials:
        bsdf = None
        if m.node_tree:
            bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        if m.name.startswith("Billet-Gunmetal"):
            bsdf.inputs["Base Color"].default_value = _rgb(panel)
            bsdf.inputs["Metallic"].default_value = 0.9
            bsdf.inputs["Roughness"].default_value = 0.4
        elif m.name.startswith("Billet-OrangeGlow"):
            # Emission ONLY: base colour black. A lit orange base under
            # the 800-energy area light reflects white and AgX washes the
            # strip/ring/needle to pale peach. Pure emission reads orange.
            # Strength 0.7, NOT 4.0: VM-verified (Blender 4.0.2 EEVEE) -
            # at 1.0+ AgX clips the strip/ring to (239,210,187) peach;
            # at 0.7 they read vivid #FF6B1A orange. The library parts
            # script keeps 4.0 for the parts themselves; this is frames
            # only. Tower 5.3 re-render: check the screenshot - if the
            # orange reads dim there, bump this to 1.0.
            bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
            bsdf.inputs["Emission Color"].default_value = _rgb(accent)
            bsdf.inputs["Emission Strength"].default_value = 0.7
        elif m.name.startswith("Billet-Gold"):
            bsdf.inputs["Base Color"].default_value = _rgb(accent2)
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
    """Append every object whose name contains obj_substr from a library
    .blend. Returns the appended objects. Skips plainly if the file is missing."""
    path = os.path.join(LIB, category, blend_name + ".blend")
    if not os.path.isfile(path):
        print("BILLET FRAMES SKIP: no %s" % path)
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

def plate_at(name, w, h, x, y, z, mat_gun=None):
    obs = append_part("Panels", "Billet-Panel", "Plate")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    # Panel plate is a cube scaled (2.0, 0.12, 1.2): X=width, Y=thickness, Z=height
    o.scale = (w / 2.0, 1.0, h / 1.2)
    o.location = (x, y, z)
    return o

def bolt_at(name, x, y, z, s=0.32):
    obs = append_part("Effects", "Billet-Bolt", "Head")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    # Bolt head is a hex cylinder, axis Z in its blend; rotate to face front (+Y)
    o.rotation_euler = (math.radians(90), 0, 0)
    o.scale = (s, s, s)
    o.location = (x, y, z)
    return o

def glow_bar(name, w, x, y, z):
    """Accent glow strip from a Meter bar (orange emissive part)."""
    obs = append_part("Meters", "Billet-Meter", "Bar3")
    if not obs:
        return None
    o = obs[0]
    o.name = name
    o.scale = (w / 0.18, 1.0, 0.35)
    o.location = (x, y, z)
    return o

def build_frame(w_units, h_units, with_knob=False, with_gauge=False):
    """Assemble one GUI frame from real parts, centred at origin, front face +Y.
    w_units/h_units are Blender units; the camera ortho scale is set from them."""
    clean()
    # Base plate (the panel itself)
    plate_at("Frame-Plate", w_units, h_units, 0, 0, 0)
    # Raised outer frame: 4 thin Panel plates as border bars, in front of the plate
    bar = 0.09
    plate_at("Frame-Top", w_units, bar, 0, 0.09, h_units / 2 - bar / 2)
    plate_at("Frame-Bottom", w_units, bar, 0, 0.09, -h_units / 2 + bar / 2)
    plate_at("Frame-Left", bar, h_units, -w_units / 2 + bar / 2, 0.09, 0)
    plate_at("Frame-Right", bar, h_units, w_units / 2 - bar / 2, 0.09, 0)
    # Corner bolts - one Billet-Bolt head in each corner, like the v3 renders
    mx, mz = w_units / 2 - 0.16, h_units / 2 - 0.16
    for i, (bx, bz) in enumerate([(-mx, mz), (mx, mz), (-mx, -mz), (mx, -mz)]):
        bolt_at("Frame-Bolt%d" % i, bx, 0.16, bz, s=0.30)
    # Accent glow strip along the top inner edge
    glow_bar("Frame-Glow", w_units * 0.7, 0, 0.14, h_units / 2 - 0.22)
    if with_knob:
        obs = append_part("Knobs", "Billet-Knob", "Body")
        if obs:
            o = obs[0]
            o.name = "Frame-Knob"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.scale = (0.9, 0.9, 0.9)
            o.location = (-w_units / 2 + 0.55, 0.25, 0)
        obs = append_part("Knobs", "Billet-Knob", "GlowRing")
        if obs:
            o = obs[0]
            o.name = "Frame-KnobRing"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.scale = (0.9, 0.9, 0.9)
            o.location = (-w_units / 2 + 0.55, 0.25, 0)
    if with_gauge:
        # Tachometer: Dial body + hub, needle = a THIN orange bar built
        # here (the Knob Marker cube read as a peach square blob, not a
        # needle). Dial ring moved in front of the body face so the orange
        # ring actually shows (body radius 1.0 occluded it at y=0.2).
        obs = append_part("Dials", "Billet-Dial", "Body")
        if obs:
            o = obs[0]
            o.name = "Gauge-Dial"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.location = (0, 0.2, 0)
        obs = append_part("Dials", "Billet-Dial", "GlowRing")
        if obs:
            o = obs[0]
            o.name = "Gauge-Ring"
            o.rotation_euler = (math.radians(90), 0, 0)
            o.location = (0, 0.32, 0)
        _org = bpy.data.materials.get("Billet-OrangeGlow")
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.2, 0.3, 0.29))
        _nd = bpy.context.active_object
        _nd.name = "Gauge-Needle"
        _nd.rotation_euler = (0, math.radians(-35), 0)
        _nd.scale = (0.07, 0.02, 0.85)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        if _org is not None:
            _nd.data.materials.append(_org)

def render_front(path, w_units, h_units, px_w, px_h):
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = px_w, px_h
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for ob in list(bpy.data.objects):
        if ob.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(ob, do_unlink=True)
    cam_data = bpy.data.cameras.new("FrameCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(w_units, h_units * px_w / px_h)
    cam = bpy.data.objects.new("FrameCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    # Camera: look-at with mathutils so the view is -Y (parts side) with
    # up = +Z and NO mirror. (Hand-rolled Euler combos mirrored the
    # image or flipped the view: (-90,0,180) looked away = black frame;
    # (-90,180,0) mirrored left/right, knob landed on the wrong side.)
    from mathutils import Vector
    cam.location = (0, 6, 0)
    _dir = Vector((0, 0, 0)) - cam.location
    cam.rotation_euler = _dir.to_track_quat("-Z", "Z").to_euler()
    sun_data = bpy.data.lights.new("FrameSun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("FrameSun", sun_data)
    # Sun is directional: aim it from the +Y side (parts side) toward the
    # origin, so it lights the +Y faces. The old (50,0,30) rotation lit
    # the -Y side (the working skins script's camera side) - on this
    # side it left the metal near-black and the orange washed to peach.
    from mathutils import Vector as _V
    sun.location = (2.0, 3.0, 5.0)
    sun.rotation_euler = ((_V((0, 0, 0)) - sun.location).to_track_quat("-Z", "Y").to_euler())
    scene.collection.objects.link(sun)
    area_data = bpy.data.lights.new("FrameFill", "AREA")
    # 150, not 800: at 800 the disk burned a big white hotspot into
    # the middle of the centre frame (metallic 0.9 specular); 300 still
    # left a bright blob. 150 keeps the metal readable without the blob.
    # Sun + world do the rest.
    area_data.energy = 150.0
    area_data.shape = "DISK"
    area = bpy.data.objects.new("FrameFill", area_data)
    area.location = (2.0, 3.0, 3.0)
    area.rotation_euler = ((_V((0, 0, 0)) - area.location).to_track_quat("-Z", "Y").to_euler())
    scene.collection.objects.link(area)
    # Dark-grey world so the metallic gunmetal has something to reflect:
    # with a black world, metal 0.9 reads near-black except for direct
    # light hits. Film-transparent keeps it out of the image itself.
    _world = bpy.data.worlds.new("FrameWorld")
    _world.use_nodes = True
    _bg = _world.node_tree.nodes.get("Background")
    if _bg is not None:
        _bg.inputs[0].default_value = (0.05, 0.05, 0.06, 1.0)
        _bg.inputs[1].default_value = 0.6
    scene.world = _world
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("BILLET FRAME OK: %s" % path)

# Frames: (file suffix, width units, height units, px_w, px_h, knob, gauge)
FRAMES = [
    ("header", 12.2, 0.96, 1220, 96, True, False),
    ("left",    3.0, 6.4,  300, 640, False, False),
    ("centre",  6.0, 6.4,  600, 640, False, False),
    ("right",   3.0, 6.4,  300, 640, False, False),
    ("footer", 12.2, 0.44, 1220, 44, False, False),
]

os.makedirs(OUT, exist_ok=True)
done, skipped = [], []
for num, skin_name, accent, accent2, panel in SKINS:
    for suffix, wu, hu, pxw, pxh, knob, gauge in FRAMES:
        build_frame(wu, hu, with_knob=knob, with_gauge=False)
        recolor(accent, accent2, panel)
        out = os.path.join(OUT, "skin%d-%s.png" % (num, suffix))
        render_front(out, wu, hu, pxw, pxh)
        done.append(out)
    # Tachometer gauge (racing gauge for the Hook Score)
    build_frame(2.4, 2.4, with_knob=False, with_gauge=True)
    recolor(accent, accent2, panel)
    out = os.path.join(OUT, "gauge-%d.png" % num)
    render_front(out, 2.4, 2.4, 256, 256)
    done.append(out)

print("BILLET FRAMES DONE: %d rendered, %d skipped" % (len(done), len(skipped)))
for d in done:
    print("OK %s" % d)
