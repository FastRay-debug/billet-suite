# Billet Parts - render the LIBRARY parts in all 4 skins (tower-local)
# Step two: Blender geometry first, ComfyUI render second.
# REUSE FIRST: this script NEVER builds a part. It loads the .blend files
# already in C:\Rap Tyght\AI\3D Library (the 5 parts built 2026-12-10 by
# Billet-Parts-Blender.py: Billet-Dial, Billet-Knob, Billet-Meter,
# Billet-Panel, Billet-Bolt) and renders them in each skin. A part with no
# .blend in the library is SKIPPED with a plain log line - run
# Billet-Parts-Blender.py first, do not rebuild here.
#
# Run headless on the tower:
#   blender -b --python Billet-Parts-Render-Skins.py -- <library-root> [gui-out-dir]
# Defaults: library C:\Rap Tyght\AI\3D Library, GUI textures written to
#   <library>\Renders\Skins\gui\  (the runner copies them into the Editor
#   install branding\skin-textures\ - same filenames the GUI already loads:
#   knob-1..4.png, skin1..4-panel.png - so no GUI code change is needed)
# Outputs per skin (1 Gunmetal Orange, 2 Carbon Gold, 3 Blueprint Cyan,
# 4 Bunker Dark - same palettes as BilletQuickEditor.ps1 $skins):
#   Renders\Skins\Skin<n>-<SkinName>\{part}-skin<n>.png  (transparent hero)
#   Renders\Skins\gui\knob-<n>.png      <- Knob, top view, transparent
#   Renders\Skins\gui\skin<n>-panel.png <- Panel, top view, opaque, tiles
#   Renders\Skins\gui\dial-<n>.png, meter-<n>.png, bolt-<n>.png (heroes)
# Blender 5.3 / 6.0-safe: 4-item RGBA only (see _rgba in the parts script).
# EEVEE render, transparent film for part shots, opaque for panel tiles.
import bpy, math, os, sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LIB = argv[0] if len(argv) > 0 else r"C:\Rap Tyght\AI\3D Library"
GUI_OUT = argv[1] if len(argv) > 1 else os.path.join(LIB, "Renders", "Skins", "gui")

def _rgb(hexcol):
    h = hexcol.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0,
            int(h[4:6], 16) / 255.0, 1.0)

# Same palettes as BilletQuickEditor.ps1 $skins (accent / accent2 / panel).
SKINS = [
    (1, "Gunmetal Orange", "#FF6B1A", "#FF8A3D", "#1C1C22"),
    (2, "Carbon Gold",     "#D4AF37", "#F0C75E", "#211D15"),
    (3, "Blueprint Cyan",  "#35E0E6", "#7CE8F0", "#173A5E"),
    (4, "Bunker Dark",     "#A78BFA", "#C4B5FD", "#1D1830"),
]

# (category, part name, view, ortho scale, size, gui file or None)
# view: "top" = camera above looking down (dial / knob / panel faces),
# "front" = meter bars face the camera, "hero" = 3/4 angle for the bolt.
PARTS = [
    ("Dials",   "Billet-Dial",  "top",   2.4, (256, 256),  None),
    ("Knobs",   "Billet-Knob",  "top",   1.4, (256, 256),  "knob-{n}.png"),
    ("Meters",  "Billet-Meter", "front", 3.6, (512, 256),  None),
    ("Panels",  "Billet-Panel", "top",   2.2, (512, 512),  "skin{n}-panel.png"),
    ("Effects", "Billet-Bolt",  "hero",  1.6, (256, 256),  None),
]

def recolor_skin(accent, accent2, panel):
    """Recolour the library part's materials to this skin. The parts were
    built in Look A gunmetal + orange; the material NAMES are stable."""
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
            bsdf.inputs["Base Color"].default_value = _rgb(accent)
            bsdf.inputs["Emission Color"].default_value = _rgb(accent)
            bsdf.inputs["Emission Strength"].default_value = 4.0
        elif m.name.startswith("Billet-Gold"):
            bsdf.inputs["Base Color"].default_value = _rgb(accent2)
            bsdf.inputs["Metallic"].default_value = 1.0
            bsdf.inputs["Roughness"].default_value = 0.25

def setup_scene(view, ortho_scale, size, opaque, bg=None):
    scene = bpy.context.scene
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = not opaque
    if opaque:
        # Panel tiles must read as one flat panel edge-to-edge: the plate
        # is 2.0 x 1.2 in a square frame, so paint the world the skin panel
        # colour and the bands above/below the plate blend in.
        world = bpy.data.worlds.new("BilletPanelWorld")
        world.use_nodes = True
        bg_node = world.node_tree.nodes.get("Background")
        if bg_node is not None:
            bg_node.inputs[0].default_value = _rgb(bg or "#1C1C22")
            bg_node.inputs[1].default_value = 1.0
        scene.world = world
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if not opaque else "RGB"
    # The part .blends contain no camera or lights (clean_scene removed
    # them) - build a fresh rig per render so nothing is inherited.
    for ob in list(bpy.data.objects):
        if ob.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(ob, do_unlink=True)
    cam_data = bpy.data.cameras.new("BilletRenderCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam = bpy.data.objects.new("BilletRenderCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    if view == "top":
        cam.location = (0, 0, 5)
        cam.rotation_euler = (0, 0, 0)
    elif view == "front":
        cam.location = (0, -5, 0.4)
        cam.rotation_euler = (math.radians(90), 0, 0)
    else:  # hero 3/4
        cam.location = (2.2, -2.2, 2.0)
        cam.rotation_euler = (math.radians(60), 0, math.radians(45))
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
    return scene

rendered = []
skipped = []
for num, skin_name, accent, accent2, panel in SKINS:
    skin_dir = os.path.join(LIB, "Renders", "Skins", "Skin%d-%s" % (num, skin_name.replace(" ", "")))
    os.makedirs(skin_dir, exist_ok=True)
    os.makedirs(GUI_OUT, exist_ok=True)
    for category, part, view, scale, size, gui_file in PARTS:
        blend = os.path.join(LIB, category, part + ".blend")
        if not os.path.isfile(blend):
            print("BILLET RENDER SKIP: %s/%s - no .blend in library, run Billet-Parts-Blender.py first" % (category, part))
            skipped.append("%s/%s skin %d" % (category, part, num))
            continue
        bpy.ops.wm.open_mainfile(filepath=blend)
        recolor_skin(accent, accent2, panel)
        opaque = (part == "Billet-Panel")  # panel tiles must be opaque to tile
        scene = setup_scene(view, scale, size, opaque, bg=panel)
        out = os.path.join(skin_dir, "%s-skin%d.png" % (part, num))
        scene.render.filepath = out
        bpy.ops.render.render(write_still=True)
        print("BILLET RENDER OK: Skin %d %s / %s -> %s" % (num, skin_name, part, out))
        rendered.append(out)
        if gui_file:
            gui_path = os.path.join(GUI_OUT, gui_file.format(n=num))
            scene.render.filepath = gui_path
            bpy.ops.render.render(write_still=True)
            print("BILLET RENDER GUI: %s -> %s" % (part, gui_path))
            rendered.append(gui_path)

log = os.path.join(LIB, "Renders", "Skins", "render-log.txt")
with open(log, "w") as f:
    f.write("Billet parts skin renders\n")
    for r in rendered:
        f.write("OK %s\n" % r)
    for s in skipped:
        f.write("SKIP %s\n" % s)
print("BILLET RENDERS DONE: %d rendered, %d skipped (see %s)" % (len(rendered), len(skipped), log))
if not any("knob-" in r for r in rendered) or not any("skin" in r and "panel" in r for r in rendered):
    print("BILLET RENDERS FAILED: GUI-critical knob/panel textures missing")
    sys.exit(1)
