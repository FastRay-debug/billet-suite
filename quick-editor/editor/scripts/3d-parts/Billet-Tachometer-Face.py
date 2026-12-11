# Billet Tachometer - a REAL tachometer gauge face, built as a NEW 3D part
# Why this exists: the Billet-Dial part is a blank disc (gunmetal body +
# orange ring + gold hub) with no tick marks, no numbers, no scale. Used
# as an overlay gauge face it looks like a flat grey circle -- that is
# what Fast saw and called ugly, and he was right. It is not a tachometer
# face. Per Fast's rule (2026-12-10): if a part does not exist, MAKE a new
# part. So this builds Billet-Tachometer: a gauge face assembled out of
# real 3D geometry -- bezel, glow ring, 3D tick marks, 3D numbers, redline
# -- rendered top-down in Look A Gunmetal Orange. No painted texture.
#
# Run headless on the tower:
#   blender -b --python Billet-Tachometer-Face.py -- <library-root>
# Defaults: library C:\Rap Tyght\AI\3D Library
# Outputs:
#   Dials\Billet-Tachometer.blend + .fbx   (the new library part)
#   Renders\Skins\gui\Billet-Tachometer-skin1.png   (512x512, transparent)
#   Renders\Skins\Skin1-GunmetalOrange\Billet-Tachometer-skin1.png
#   %LOCALAPPDATA%\Billet Audio Works\Billet Pro\overlay\textures\
#       Billet-Tachometer-skin1.png   (straight where the overlay loads it)
# Blender 5.3-safe: 4-item RGBA only. EEVEE render, transparent film.
import bpy, math, os, sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LIB = argv[0] if argv else r"C:\Rap Tyght\AI\3D Library"
LOCAL = os.environ.get("LOCALAPPDATA", "")

GUNMETAL = (0.05, 0.05, 0.06, 1.0)
FACE_DARK = (0.10, 0.10, 0.12, 1.0)
ORANGE = (1.0, 0.32, 0.02, 1.0)
GOLD = (0.85, 0.60, 0.20, 1.0)
TICK_LIGHT = (0.88, 0.88, 0.92, 1.0)
RED = (1.0, 0.15, 0.10, 1.0)


def _rgba(color):
    c = tuple(color)
    if len(c) == 3:
        return c + (1.0,)
    return c[:4]


def mat(name, color, metallic=0.9, rough=0.35, emission=None, e_strength=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        if not m.use_nodes:
            m.use_nodes = True
    except Exception:
        pass
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        out = m.node_tree.nodes.get("Material Output")
        if out is not None:
            m.node_tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Base Color"].default_value = _rgba(color)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = _rgba(emission)
        bsdf.inputs["Emission Strength"].default_value = e_strength
    return m


def angle_for(value):
    """0-100% -> tachometer angle in degrees, -120 (left) .. +120 (right).
    0 degrees is straight up (12 o'clock), clockwise positive -- same
    mapping as the overlay needle, so needle and ticks always agree."""
    return -120.0 + (max(0.0, min(100.0, float(value))) / 100.0) * 240.0


def pos_for(value, radius):
    """(x, y) on the face for a value at a given radius from centre."""
    a = math.radians(angle_for(value))
    return (radius * math.sin(a), radius * math.cos(a))


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    gun = mat("Billet-Gunmetal", GUNMETAL)
    face = mat("Billet-FaceDark", FACE_DARK, 0.6, 0.5)
    org = mat("Billet-OrangeGlow", ORANGE, 0.2, 0.4, ORANGE, 4.0)
    gold = mat("Billet-Gold", GOLD)
    tick = mat("Billet-TickLight", TICK_LIGHT, 0.4, 0.4)
    red = mat("Billet-Redline", RED, 0.2, 0.4, RED, 2.0)

    # Bezel: chunky gunmetal torus around the outside.
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.10,
                                     location=(0, 0, 0.10))
    bez = bpy.context.active_object
    bez.name = "Billet-Tachometer-Bezel"
    bez.data.materials.append(gun)
    # Face: dark disc the ticks and numbers sit on.
    bpy.ops.mesh.primitive_cylinder_add(radius=1.0, depth=0.12,
                                        location=(0, 0, 0))
    disc = bpy.context.active_object
    disc.name = "Billet-Tachometer-Face"
    disc.data.materials.append(face)
    # Glow ring: orange torus just inside the bezel.
    bpy.ops.mesh.primitive_torus_add(major_radius=0.90, minor_radius=0.04,
                                     location=(0, 0, 0.08))
    ring = bpy.context.active_object
    ring.name = "Billet-Tachometer-GlowRing"
    ring.data.materials.append(org)
    # Tick marks: real 3D boxes, one every 4%, major every 20%, red >= 85.
    for v in range(0, 101, 4):
        major = (v % 20 == 0)
        x, y = pos_for(v, 0.80)
        w = 0.04 if major else 0.025
        ln = 0.15 if major else 0.09
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 0.075))
        t = bpy.context.active_object
        t.scale = (w, ln, 0.03)
        t.rotation_euler = (0, 0, -math.radians(angle_for(v)))
        bpy.ops.object.transform_apply(location=False, rotation=False,
                                       scale=True)
        t.name = "Billet-Tachometer-Tick%d" % v
        t.data.materials.append(red if v >= 85 else
                                (org if major else tick))
    # Redline: red blocks along the glow ring from 85 to 100.
    for v in range(86, 101, 2):
        x, y = pos_for(v, 0.90)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 0.10))
        r = bpy.context.active_object
        r.scale = (0.05, 0.06, 0.03)
        r.rotation_euler = (0, 0, -math.radians(angle_for(v)))
        bpy.ops.object.transform_apply(location=False, rotation=False,
                                       scale=True)
        r.name = "Billet-Tachometer-Redline%d" % v
        r.data.materials.append(red)
    # Numbers: real 3D text, upright and readable, 0..100 every 20.
    for v in (0, 20, 40, 60, 80, 100):
        x, y = pos_for(v, 0.58)
        bpy.ops.object.text_add(location=(x, y, 0.075))
        txt = bpy.context.active_object
        txt.data.body = str(v)
        txt.data.align_x = "CENTER"
        txt.data.align_y = "CENTER"
        txt.data.size = 0.13 if v == 100 else 0.16
        txt.data.extrude = 0.02
        txt.name = "Billet-Tachometer-Num%d" % v
        txt.data.materials.append(red if v == 100 else tick)
    # Brand, small, under the hub.
    bpy.ops.object.text_add(location=(0, -0.38, 0.075))
    brand = bpy.context.active_object
    brand.data.body = "BILLET"
    brand.data.align_x = "CENTER"
    brand.data.align_y = "CENTER"
    brand.data.size = 0.11
    brand.data.extrude = 0.02
    brand.name = "Billet-Tachometer-Brand"
    brand.data.materials.append(org)
    # Centre hub: gunmetal cylinder + gold hex bolt on top.
    bpy.ops.mesh.primitive_cylinder_add(radius=0.17, depth=0.10,
                                        location=(0, 0, 0.08))
    hub = bpy.context.active_object
    hub.name = "Billet-Tachometer-Hub"
    hub.data.materials.append(gun)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.07, depth=0.14,
                                        location=(0, 0, 0.10))
    bolt = bpy.context.active_object
    bolt.name = "Billet-Tachometer-Bolt"
    bolt.data.materials.append(gold)
    return "Billet-Tachometer"


def render(out_path):
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 512, 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for ob in list(bpy.data.objects):
        if ob.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(ob, do_unlink=True)
    cam_data = bpy.data.cameras.new("BilletTachoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.6
    cam = bpy.data.objects.new("BilletTachoCam", cam_data)
    cam.location = (0, 0, 5)
    cam.rotation_euler = (0, 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun_data = bpy.data.lights.new("BilletSun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("BilletSun", sun_data)
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)
    area_data = bpy.data.lights.new("BilletFill", "AREA")
    area_data.energy = 800.0
    area_data.shape = "DISK"
    area = bpy.data.objects.new("BilletFill", area_data)
    area.location = (2.0, -2.0, 3.0)
    area.rotation_euler = (math.radians(60), 0, math.radians(45))
    scene.collection.objects.link(area)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print("BILLET TACHO RENDER OK: %s" % out_path)


name = build()
dial_dir = os.path.join(LIB, "Dials")
os.makedirs(dial_dir, exist_ok=True)
bpy.ops.wm.save_as_mainfile(
    filepath=os.path.join(dial_dir, name + ".blend"))
bpy.ops.export_scene.fbx(
    filepath=os.path.join(dial_dir, name + ".fbx"),
    use_selection=False, apply_unit_scale=True)
print("BILLET TACHO PART OK: Dials/%s (.blend + .fbx)" % name)

gui_out = os.path.join(LIB, "Renders", "Skins", "gui",
                       "Billet-Tachometer-skin1.png")
render(gui_out)
hero_out = os.path.join(LIB, "Renders", "Skins", "Skin1-GunmetalOrange",
                        "Billet-Tachometer-skin1.png")
render(hero_out)
if LOCAL:
    ov_out = os.path.join(LOCAL, "Billet Audio Works", "Billet Pro",
                          "overlay", "textures",
                          "Billet-Tachometer-skin1.png")
    render(ov_out)
print("BILLET TACHO DONE")
