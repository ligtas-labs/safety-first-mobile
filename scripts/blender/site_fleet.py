"""Create the roadside fleet. Run Blender in background from the project root."""
from math import pi, sin, cos
from pathlib import Path

import bpy

OUT = Path.cwd() / "content/shared/construction/models"
materials = {}
paint = "efaa20"
rim = "604e3b"
rubber = "242628"
steel = "46505b"
glass = "23404c"
dust = "976438"
white = "eee7d3"
red = "bc3f27"


def finish(obj, tint):
    if tint not in materials:
        mat = bpy.data.materials.new(tint)
        mat.diffuse_color = tuple((int(tint[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
        mat.roughness = .33 if tint == glass else .81
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = mat.roughness
        materials[tint] = mat
    obj.data.materials.append(materials[tint])
    return obj


def box(pos, size, tint, slope=0, bevel=.024):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.y = slope
    if bevel:
        mod = obj.modifiers.new("Rolled edge", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(obj, tint)


def tube(pos, length, radius, tint, rotation=(pi/2, 0, 0), end=None):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=radius, radius2=end or radius,
        depth=length, location=pos, rotation=rotation)
    return finish(bpy.context.object, tint)


def wheels(axles, width, radius):
    for x in axles:
        for sign in [-1, 1]:
            y = sign * width
            tube((x, y, radius), .34, radius, rubber)
            tube((x, y + sign * .17, radius), .04, radius * .62, rim)
            tube((x, y + sign * .20, radius), .03, radius * .46, steel)
            tube((x, y + sign * .23, radius), .06, radius * .22, dust)
            for i in range(8):
                t = pi * i / 4
                tube((x + radius * .35 * cos(t), y + sign * .22,
                      radius + radius * .35 * sin(t)), .025, radius * .049, white)


def truck():
    wheels([-2.36, 1.12, 2.36], 1, .57)
    box((0, 0, .82), (7.1, 1.75, .45), steel)
    box((-2.38, 0, 1.5), (2.22, 2.29, 1.05), paint, bevel=.09)
    box((-2.28, 0, 2.43), (2.02, 2.19, 1.04), glass, bevel=.09)
    box((-2.29, 0, 2.98), (2.22, 2.34, .18), paint, bevel=.055)
    box((-3.54, 0, .78), (.28, 2.37, .32), rubber)
    for i in range(4):
        box((-3.52, 0, 1.2 + i * .16), (.08, 1.14, .09), steel)
    for sign in [-1, 1]:
        box((-3.36, sign * 1.03, 2.4), (.15, .17, 1.06), paint, .16)
        box((-1.54, sign * 1.07, 2.4), (.36, .12, 1.1), paint)
        box((-3.08, sign * 1.21, 2.29), (.13, .35, .08), steel)
        box((-3.1, sign * 1.37, 2.43), (.16, .17, .45), rubber)
        box((-3.52, sign * .87, 1.25), (.08, .43, .25), white)
        box((-1.85, sign * 1.15, 1.8), (.32, .05, .07), rubber)
        box((-.5, sign * .89, .8), (1.23, .43, .62), dust)
        box((1.83, sign, 1.23), (2.8, .5, .13), steel)
        box((3.56, sign * .8, .9), (.08, .25, .14), red)


def mixer():
    truck()
    box((1.15, 0, 1.43), (4.54, 1.7, .3), paint)
    tube((1.2, 0, 2.41), 1.86, 1.19, white, (0, pi/2-.19, 0))
    tube((-.23, 0, 2.135), 1.09, .46, paint, (0, pi/2-.19, 0), 1.19)
    tube((2.67, 0, 2.69), 1.17, 1.19, paint, (0, pi/2-.19, 0), .48)
    for x in [.6, 1.6]:
        tube((x, 0, 2.41 + .192 * (x - 1.2)), .19, 1.21, red, (0, pi/2-.19, 0))
    tube((3.37, 0, 2.44), .76, .21, steel, (0, 0, 0), .62)
    box((3.66, 0, 1.83), (1.29, .54, .16), dust, .55)
    for i in range(7):
        box((3.46, -.77, .69 + i * .3), (.07, .47, .065), steel)
    for y in (-.99, -.54):
        box((3.46, y, 1.6), (.065, .065, 2.3), steel)


def tipper():
    truck()
    box((1.2, 0, 1.46), (5, 2.47, .27), dust)
    for sign in [-1, 1]:
        box((1.2, sign * 1.14, 2.05), (4.95, .14, 1.28), paint)
        for i in range(6):
            box((-.98 + i * .84, sign * 1.24, 2.05), (.13, .12, 1.33), paint, .14)
        box((1.2, sign * 1.19, 2.74), (5.2, .23, .14), paint)
    for x in (-1.16, 3.61):
        box((x, 0, 2.05), (.13, 2.43, 1.38), paint)
    box((-1.54, 0, 3.23), (1.17, 2.5, .1), paint)
    box((-1.14, 0, 2.9), (.17, 2.44, .71), paint)


def pickup():
    wheels([-1.4, 1.45], .83, .37)
    box((0, 0, .71), (4.95, 1.91, .7), white, bevel=.12)
    box((-.37, 0, 1.32), (2.16, 1.77, .73), glass, bevel=.15)
    box((-.36, 0, 1.67), (1.99, 1.76, .12), white, bevel=.055)
    box((1.54, 0, 1.06), (1.47, 1.61, .05), steel)
    for sign in [-1, 1]:
        box((-.32, sign * .87, 1.32), (.12, .06, .69), steel)
        box((-1.38, sign * .81, 1.33), (.1, .12, .75), white, .32)
        box((-.05, sign * .96, .84), (4.59, .035, .135), paint)
        box((-2.47, sign * .65, .79), (.045, .39, .17), white)
        box((2.45, sign * .73, .77), (.06, .29, .21), red)
    box((-2.48, 0, .71), (.03, .97, .36), rubber)
    box((-.37, 0, 1.8), (.23, 1, .15), paint)


for name, build in [("ConcreteMixer", mixer), ("Tipper", tipper), ("SitePickup", pickup)]:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    build()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    bpy.context.object.name = name
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_format="GLB",
                              use_selection=True, export_animations=False)
