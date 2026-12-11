# Billet Parts - procedural 3D parts for Blender (tower-local)
# Look A: brushed gunmetal + burnt-orange glow. No external models needed -
# these are built from primitives so they run on any Blender, anywhere.
# Blender 5.3 / 6.0-safe: all colors are 4-item RGBA, and Material.use_nodes
# (deprecated, removed in Blender 6.0) is only touched when it exists.
# Run headless on the tower:
#   blender -b --python Billet-Parts-Blender.py -- <output-library-root>
# Output root defaults to C:\Rap Tyght\AI\3D Library
# Exports .blend + .fbx per part, categorized:
#   Dials / Knobs / Meters / Panels / Effects
import bpy, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
LIB = argv[0] if argv else r"C:\Rap Tyght\AI\3D Library"

GUNMETAL = (0.05, 0.05, 0.06, 1.0)
ORANGE   = (1.0, 0.32, 0.02, 1.0)
GOLD     = (0.85, 0.60, 0.20, 1.0)

def _rgba(color):
    # Blender color sockets take exactly 4 items (R, G, B, A).
    # Accept a 3-item RGB (alpha defaults to 1.0) or a 4-item RGBA, and
    # never build a 5-item tuple - (*color, 1.0) on an RGBA input was the
    # crash: "sequences of dimension 0 should contain 4 items, not 5".
    c = tuple(color)
    if len(c) == 3:
        return c + (1.0,)
    return c[:4]

def mat(name, color, metallic=0.9, rough=0.35, emission=None, e_strength=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    # Blender 5.x: materials always use nodes; use_nodes is deprecated and
    # gone in 6.0. Only touch it when the property exists and nodes are off.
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

def clean_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for coll in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights):
        for ob in list(coll):
            try: coll.remove(ob)
            except Exception: pass

def dial(name="Billet-Dial"):
    clean_scene()
    gun, org, gold = mat("Billet-Gunmetal", GUNMETAL), mat("Billet-OrangeGlow", ORANGE, 0.2, 0.4, ORANGE, 4.0), mat("Billet-Gold", GOLD)
    bpy.ops.mesh.primitive_cylinder_add(radius=1.0, depth=0.18, location=(0, 0, 0))
    body = bpy.context.active_object; body.name = name + "-Body"; body.data.materials.append(gun)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.92, minor_radius=0.06, location=(0, 0, 0.10))
    ring = bpy.context.active_object; ring.name = name + "-GlowRing"; ring.data.materials.append(org)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.55, depth=0.24, location=(0, 0, 0.02))
    hub = bpy.context.active_object; hub.name = name + "-Hub"; hub.data.materials.append(gold)
    return name

def knob(name="Billet-Knob"):
    clean_scene()
    gun, org = mat("Billet-Gunmetal", GUNMETAL), mat("Billet-OrangeGlow", ORANGE, 0.2, 0.4, ORANGE, 4.0)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=0.5, location=(0, 0, 0.25))
    body = bpy.context.active_object; body.name = name + "-Body"; body.data.materials.append(gun)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.46, minor_radius=0.05, location=(0, 0, 0.06))
    ring = bpy.context.active_object; ring.name = name + "-GlowRing"; ring.data.materials.append(org)
    bpy.ops.mesh.primitive_cube_add(size=0.12, location=(0, 0.35, 0.52))
    mark = bpy.context.active_object; mark.name = name + "-Marker"; mark.data.materials.append(org)
    return name

def meter(name="Billet-Meter"):
    clean_scene()
    gun, org = mat("Billet-Gunmetal", GUNMETAL), mat("Billet-OrangeGlow", ORANGE, 0.2, 0.4, ORANGE, 3.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    bpy.context.active_object.scale = (1.6, 0.15, 0.9)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    frame = bpy.context.active_object; frame.name = name + "-Frame"; frame.data.materials.append(gun)
    for i in range(5):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.6 + i * 0.3, 0, 0.1))
        bar = bpy.context.active_object
        bar.scale = (0.18, 0.05, 0.25 + i * 0.12)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bar.name = f"{name}-Bar{i+1}"; bar.data.materials.append(org)
    return name

def panel(name="Billet-Panel"):
    clean_scene()
    gun, org = mat("Billet-Gunmetal", GUNMETAL, 0.85, 0.45), mat("Billet-OrangeGlow", ORANGE, 0.2, 0.4, ORANGE, 2.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
    bpy.context.active_object.scale = (2.0, 0.12, 1.2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    p = bpy.context.active_object; p.name = name + "-Plate"; p.data.materials.append(gun)
    for x in (-0.9, 0.9):
        bpy.ops.mesh.primitive_cylinder_add(radius=0.08, depth=0.2, location=(x, 0, 0.55))
        s = bpy.context.active_object; s.name = name + "-Screw"; s.data.materials.append(org)
    return name

def bolt(name="Billet-Bolt"):
    clean_scene()
    gun = mat("Billet-Gunmetal", GUNMETAL)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.3, depth=0.25, location=(0, 0, 0))
    b = bpy.context.active_object; b.name = name + "-Head"; b.data.materials.append(gun)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.15, depth=0.6, location=(0, 0, -0.35))
    sh = bpy.context.active_object; sh.name = name + "-Shaft"; sh.data.materials.append(gun)
    return name

PARTS = [
    ("Dials",   "Billet-Dial",   dial),
    ("Knobs",   "Billet-Knob",   knob),
    ("Meters",  "Billet-Meter",  meter),
    ("Panels",  "Billet-Panel",  panel),
    ("Effects", "Billet-Bolt",   bolt),
]

for category, name, fn in PARTS:
    fn(name)
    outdir = os.path.join(LIB, category)
    os.makedirs(outdir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outdir, name + ".blend"))
    bpy.ops.export_scene.fbx(filepath=os.path.join(outdir, name + ".fbx"),
                             use_selection=False, apply_unit_scale=True)
    print(f"BILLET PART OK: {category}/{name} -> {outdir}")

print("BILLET PARTS DONE")
