"""Rebuild assets/hands/arms_rig.glb with anatomical first-person hands, fingernails,
work-shirt sleeves, and a separate skinned 3D safety-glove mesh (GlovesMesh).

Preserves the exact existing ArmsRig 52-bone armature and both `relax` and `push.R`
animations so Godot 4.7 gameplay code works without breaking node paths.
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

REPO = r"C:\Github\safety-first-mobile"
ARMS_GLB = os.path.join(REPO, "assets", "hands", "arms_rig.glb")
PREVIEW_DIR = r"C:\Users\mjcon\.gemini\antigravity-cli\brain\a8aba476-fed5-4dad-aa96-35ab49b9d9a5\scratch\previews"
OUT_GLB = os.path.join(PREVIEW_DIR, "arms_rig.glb")
os.makedirs(PREVIEW_DIR, exist_ok=True)


def make_procedural_texture(name, size, fn):
    img = bpy.data.images.new(name, width=size, height=size, alpha=False)
    pixels = [0.0] * (size * size * 4)
    for y in range(size):
        v = y / float(size - 1)
        for x in range(size):
            u = x / float(size - 1)
            r, g, b = fn(u, v)
            idx = (y * size + x) * 4
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = 1.0
    img.pixels.foreach_set(pixels)
    img.pack()
    return img


def make_pbr_material(name, base_color, roughness=0.6, metallic=0.0, tex_img=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if tex_img is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = tex_img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def hash2(u, v):
    n = math.sin(u * 127.1 + v * 311.7) * 43758.5453
    return n - math.floor(n)


def build_materials():
    # Neutral warm-white textured skin base so Godot albedo_color skin-tone tint works cleanly.
    def skin_fn(u, v):
        grain = (hash2(int(u * 64), int(v * 64)) - 0.5) * 0.03
        warmth = 0.02 * math.sin(v * math.pi * 3.0)
        # Warm natural medium skin base (still cleanly tintable in Godot)
        r = min(1.0, max(0.0, 0.78 + warmth + grain))
        g = min(1.0, max(0.0, 0.54 + warmth * 0.5 + grain))
        b = min(1.0, max(0.0, 0.39 + grain))
        return (r, g, b)

    def sleeve_fn(u, v):
        weave = 0.035 * (math.sin(u * 180.0) * math.sin(v * 180.0))
        fold = 0.04 * math.sin(v * 18.0 + u * 4.0)
        base = (0.145, 0.215, 0.305)  # Navy safety work-shirt fabric
        return (
            min(1.0, max(0.0, base[0] + weave + fold)),
            min(1.0, max(0.0, base[1] + weave + fold)),
            min(1.0, max(0.0, base[2] + weave + fold)),
        )

    def grip_fn(u, v):
        # Micro-textured nitrile grip pattern
        dots = 0.055 if ((int(u * 48) + int(v * 48)) % 2 == 0) else -0.025
        return (
            min(1.0, max(0.0, 0.84 + dots)),
            min(1.0, max(0.0, 0.41 + dots * 0.6)),
            min(1.0, max(0.0, 0.07 + dots * 0.2)),
        )

    def knit_fn(u, v):
        rib = 0.04 * math.sin(u * 120.0) + 0.02 * math.sin(v * 90.0)
        return (
            min(1.0, max(0.0, 0.20 + rib)),
            min(1.0, max(0.0, 0.22 + rib)),
            min(1.0, max(0.0, 0.25 + rib)),
        )

    skin_img = make_procedural_texture("ArmsSkinTex", 128, skin_fn)
    sleeve_img = make_procedural_texture("ArmsSleeveTex", 128, sleeve_fn)
    grip_img = make_procedural_texture("GloveGripTex", 128, grip_fn)
    knit_img = make_procedural_texture("GloveKnitTex", 128, knit_fn)

    # Skin material named "Skin" so player.gd applies SettingsManager.skin_tone_color()
    mat_skin = make_pbr_material("Skin", (0.75, 0.50, 0.35), roughness=0.58, tex_img=skin_img)
    mat_nails = make_pbr_material("Nails", (0.84, 0.69, 0.62), roughness=0.30)
    mat_sleeve = make_pbr_material("Sleeve", (0.15, 0.22, 0.31), roughness=0.86, tex_img=sleeve_img)
    mat_glove_knit = make_pbr_material("GloveFabric", (0.20, 0.22, 0.25), roughness=0.88, tex_img=knit_img)
    mat_glove_grip = make_pbr_material("GloveGrip", (0.85, 0.42, 0.08), roughness=0.72, tex_img=grip_img)
    return {
        "Skin": mat_skin,
        "Nails": mat_nails,
        "Sleeve": mat_sleeve,
        "GloveFabric": mat_glove_knit,
        "GloveGrip": mat_glove_grip,
    }


def ortho_frame(direction, up_hint=Vector((0.0, 0.0, 1.0))):
    d = direction.normalized()
    if abs(d.dot(up_hint)) > 0.92:
        up_hint = Vector((0.0, 1.0, 0.0))
    right = d.cross(up_hint).normalized()
    up = right.cross(d).normalized()
    return right, up, d


def add_loft_tube(bm, rings, segs, mat_index, weight_list, uv_layer, cap_start=False, cap_end=False):
    """Create a smooth lofted tube from a list of (center, right, up, rx, ry, v_coord, weights_dict)."""
    created_rings = []
    for center, right, up, rx, ry, v_coord, weights in rings:
        ring_verts = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            ca = math.cos(ang)
            sa = math.sin(ang)
            # Subtle anatomical flattening on palm/dorsal axis
            pos = center + right * (ca * rx) + up * (sa * ry)
            vert = bm.verts.new(pos)
            weight_list.append((vert, weights))
            ring_verts.append((vert, i / float(segs), v_coord))
        created_rings.append(ring_verts)

    for r_idx in range(len(created_rings) - 1):
        r0 = created_rings[r_idx]
        r1 = created_rings[r_idx + 1]
        for i in range(segs):
            j = (i + 1) % segs
            v00, u00, v0 = r0[i]
            v01, u01, _ = r0[j]
            v11, u11, v1 = r1[j]
            v10, u10, _ = r1[i]
            try:
                f = bm.faces.new((v00, v01, v11, v10))
                f.material_index = mat_index
                f.smooth = True
                for loop, (uu, vv) in zip(f.loops, [(u00, v0), (u01, v0), (u11, v1), (u10, v1)]):
                    loop[uv_layer].uv = (uu, vv)
            except ValueError:
                pass

    if cap_start and created_rings:
        first = created_rings[0]
        c_pos = sum((v.co for v, _, _ in first), Vector()) / len(first)
        cv = bm.verts.new(c_pos)
        weight_list.append((cv, rings[0][6]))
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = bm.faces.new((cv, first[j][0], first[i][0]))
                f.material_index = mat_index
                f.smooth = True
            except ValueError:
                pass

    if cap_end and created_rings:
        last = created_rings[-1]
        c_pos = sum((v.co for v, _, _ in last), Vector()) / len(last)
        # Rounded fingertip dome
        end_dir = (rings[-1][0] - rings[-2][0]).normalized() if len(rings) >= 2 else Vector((1, 0, 0))
        tip_offset = min(rings[-1][3], rings[-1][4]) * 0.7
        cv = bm.verts.new(c_pos + end_dir * tip_offset)
        weight_list.append((cv, rings[-1][6]))
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = bm.faces.new((cv, last[i][0], last[j][0]))
                f.material_index = mat_index
                f.smooth = True
            except ValueError:
                pass


def add_fingernail(bm, tip_center, axis_dir, dorsal_dir, width, length, mat_index, weight_list, bone_name):
    """Add a curved fingernail plate on the dorsal side of the distal phalanx."""
    d = axis_dir.normalized()
    n = dorsal_dir.normalized()
    side = d.cross(n).normalized()
    n = side.cross(d).normalized()
    grid = []
    cols = 4
    rows = 3
    for r in range(rows):
        tv = r / float(rows - 1)  # 0 = nail base, 1 = nail tip
        row_v = []
        w_scale = 0.85 if r == 0 else (1.0 if r == 1 else 0.82)
        for c in range(cols):
            tu = (c / float(cols - 1)) * 2.0 - 1.0  # -1..1
            arch = (1.0 - tu * tu) * (width * 0.22)
            p = (
                tip_center
                + d * ((tv - 0.55) * length)
                + side * (tu * width * 0.5 * w_scale)
                + n * (width * 0.42 + arch)
            )
            v = bm.verts.new(p)
            weight_list.append((v, {bone_name: 1.0}))
            row_v.append(v)
        grid.append(row_v)
    for r in range(rows - 1):
        for c in range(cols - 1):
            try:
                f = bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
                f.material_index = mat_index
                f.smooth = True
            except ValueError:
                pass


def build_arm_side(bm, arm, side, uv_layer, weight_list, is_glove=False):
    """Build one anatomical arm+hand (or glove) aligned to ArmsRig bones."""
    b = arm.data.bones
    sgn = 1.0 if side == "L" else -1.0

    ua = b[f"upper_arm.{side}"]
    fa = b[f"forearm.{side}"]
    hd = b[f"hand.{side}"]
    p1 = b[f"palm.01.{side}"]
    p2 = b[f"palm.02.{side}"]
    p3 = b[f"palm.03.{side}"]
    p4 = b[f"palm.04.{side}"]

    ua_h, ua_t = ua.head_local.copy(), ua.tail_local.copy()
    fa_h, fa_t = fa.head_local.copy(), fa.tail_local.copy()
    hd_h = hd.head_local.copy()

    # Dorsal (back of hand) direction: +Z slightly tilted toward +Y
    knuckle_mid = (b[f"f_middle.01.{side}"].head_local + b[f"f_ring.01.{side}"].head_local) * 0.5
    hand_axis = (knuckle_mid - hd_h).normalized()
    index_to_pinky = (b[f"f_pinky.01.{side}"].head_local - b[f"f_index.01.{side}"].head_local).normalized()
    # For left hand (+X outward), hand_axis ~ (+X, -Z), index_to_pinky ~ (+Y)
    # Cross product gives consistent dorsal (+Z/+Y) normal
    dorsal = index_to_pinky.cross(hand_axis).normalized()
    if dorsal.z < 0:
        dorsal = -dorsal

    pad = 0.0028 if is_glove else 0.0

    # --- 1. UPPER ARM & FOREARM SLEEVE (bare arms only; glove starts at wrist cuff) ---
    if not is_glove:
        sleeve_rings = []
        # Upper arm (4 rings)
        ua_dir = (ua_t - ua_h).normalized()
        r_u, u_u, _ = ortho_frame(ua_dir, dorsal)
        for i, (t, rx, ry, w_ua, w_fa) in enumerate([
            (0.05, 0.058, 0.056, 1.0, 0.0),
            (0.45, 0.052, 0.050, 1.0, 0.0),
            (0.85, 0.047, 0.045, 0.85, 0.15),
            (1.00, 0.045, 0.043, 0.50, 0.50),
        ]):
            c = ua_h.lerp(ua_t, t)
            sleeve_rings.append((c, r_u, u_u, rx, ry, t * 0.45, {f"upper_arm.{side}": w_ua, f"forearm.{side}": w_fa}))
        # Forearm sleeve down to wrist cuff (at 82% of forearm)
        fa_dir = (fa_t - fa_h).normalized()
        r_f, u_f, _ = ortho_frame(fa_dir, dorsal)
        for t, rx, ry, w_ua, w_fa in [
            (0.18, 0.046, 0.043, 0.15, 0.85),
            (0.50, 0.041, 0.037, 0.0, 1.0),
            (0.78, 0.036, 0.032, 0.0, 1.0),
            (0.84, 0.038, 0.034, 0.0, 1.0),  # rolled cuff edge
            (0.85, 0.031, 0.026, 0.0, 1.0),  # inner cuff tuck
        ]:
            c = fa_h.lerp(fa_t, t)
            sleeve_rings.append((c, r_f, u_f, rx, ry, 0.45 + t * 0.55, {f"upper_arm.{side}": w_ua, f"forearm.{side}": w_fa}))
        # Material index 2 = Sleeve
        add_loft_tube(bm, sleeve_rings, 14, 2, weight_list, uv_layer, cap_start=True, cap_end=False)

    # --- 2. WRIST & PALM ---
    fa_dir = (fa_t - fa_h).normalized()
    wrist_start = fa_h.lerp(fa_t, 0.78 if is_glove else 0.80)
    wrist_joint = hd_h

    # Compute knuckle center & palm width directly from finger MCP bones
    idx_mcp = b[f"f_index.01.{side}"].head_local.copy()
    mid_mcp = b[f"f_middle.01.{side}"].head_local.copy()
    rng_mcp = b[f"f_ring.01.{side}"].head_local.copy()
    pnk_mcp = b[f"f_pinky.01.{side}"].head_local.copy()
    palm_end = (idx_mcp + mid_mcp + rng_mcp + pnk_mcp) * 0.25
    palm_span = (pnk_mcp - idx_mcp).length * 0.5 + 0.013 + pad

    p_right = index_to_pinky  # across palm width
    p_up = dorsal             # dorsal-palmar thickness

    palm_rings = []
    if is_glove:
        # Ribbed knit cuff at wrist
        palm_rings.append((fa_h.lerp(fa_t, 0.72), p_right, p_up, 0.036, 0.029, 0.0, {f"forearm.{side}": 0.9, f"hand.{side}": 0.1}))
        palm_rings.append((fa_h.lerp(fa_t, 0.82), p_right, p_up, 0.034, 0.027, 0.15, {f"forearm.{side}": 0.75, f"hand.{side}": 0.25}))
    else:
        palm_rings.append((wrist_start, p_right, p_up, 0.031, 0.024, 0.0, {f"forearm.{side}": 0.85, f"hand.{side}": 0.15}))

    # Wrist to knuckle bridge (anatomical widening + thenar/hypothenar fullness)
    palm_rings.extend([
        (wrist_joint, p_right, p_up, 0.032 + pad, 0.023 + pad, 0.28, {f"forearm.{side}": 0.35, f"hand.{side}": 0.65}),
        (wrist_joint.lerp(palm_end, 0.30) - p_up * 0.002, p_right, p_up, 0.039 + pad, 0.022 + pad, 0.50, {f"hand.{side}": 0.75, f"palm.02.{side}": 0.25}),
        (wrist_joint.lerp(palm_end, 0.68) - p_up * 0.001, p_right, p_up, palm_span * 0.96, 0.0185 + pad, 0.75, {f"hand.{side}": 0.35, f"palm.02.{side}": 0.35, f"palm.03.{side}": 0.30}),
        (palm_end + hand_axis * 0.005, p_right, p_up, palm_span * 0.92, 0.0155 + pad, 1.0, {f"palm.01.{side}": 0.25, f"palm.02.{side}": 0.25, f"palm.03.{side}": 0.25, f"palm.04.{side}": 0.25}),
    ])
    palm_mat = 0  # Skin for ArmsMesh, GloveFabric for GlovesMesh
    add_loft_tube(bm, palm_rings, 14, palm_mat, weight_list, uv_layer, cap_start=is_glove, cap_end=True)

    # For GlovesMesh, color palmar faces (pointing away from dorsal) with GloveGrip (1) cleanly (zero z-fighting)
    if is_glove:
        for f in bm.faces:
            if f.material_index == 0 and f.normal.dot(p_up) < -0.15:
                # Only palmar side of hand (not ribbed wrist cuff)
                fc = f.calc_center_median()
                if (fc - wrist_joint).dot(hand_axis) > 0.012:
                    f.material_index = 1

    # --- 3. FIVE ARTICULATED FINGERS + THUMB ---
    finger_specs = [
        ("f_index",  f"palm.01.{side}", 0.0095, 0.0082, 0.0070, 0.0056),
        ("f_middle", f"palm.02.{side}", 0.0100, 0.0086, 0.0073, 0.0059),
        ("f_ring",   f"palm.03.{side}", 0.0094, 0.0080, 0.0068, 0.0055),
        ("f_pinky",  f"palm.04.{side}", 0.0082, 0.0070, 0.0059, 0.0048),
    ]

    for fname, palm_bone, r0, r1, r2, r3 in finger_specs:
        b1 = b[f"{fname}.01.{side}"]
        b2 = b[f"{fname}.02.{side}"]
        b3 = b[f"{fname}.03.{side}"]
        p_0 = b1.head_local.copy()
        p_1 = b1.tail_local.copy()
        p_2 = b2.tail_local.copy()
        p_3 = b3.tail_local.copy()
        fdir = (p_3 - p_0).normalized()
        fr, fu, _ = ortho_frame(fdir, dorsal)
        # Slightly embed base into palm for seamless webbing
        p_base = p_0 - fdir * 0.010

        f_rings = [
            (p_base,              fr, fu, (r0 + pad) * 1.12, (r0 + pad) * 1.05, 0.00, {palm_bone: 0.75, b1.name: 0.25}),
            (p_0,                 fr, fu, (r0 + pad) * 1.05, (r0 + pad) * 0.98, 0.14, {palm_bone: 0.25, b1.name: 0.75}),
            (p_0.lerp(p_1, 0.50), fr, fu, (r1 + pad) * 0.98, (r1 + pad) * 0.92, 0.34, {b1.name: 1.0}),
            (p_1,                 fr, fu, (r1 + pad) * 1.02, (r1 + pad) * 0.95, 0.52, {b1.name: 0.5, b2.name: 0.5}),  # PIP knuckle
            (p_1.lerp(p_2, 0.55), fr, fu, (r2 + pad) * 0.96, (r2 + pad) * 0.88, 0.70, {b2.name: 1.0}),
            (p_2,                 fr, fu, (r2 + pad) * 0.98, (r2 + pad) * 0.90, 0.82, {b2.name: 0.5, b3.name: 0.5}),  # DIP knuckle
            (p_2.lerp(p_3, 0.65), fr, fu, (r3 + pad) * 1.02, (r3 + pad) * 0.90, 0.94, {b3.name: 1.0}),
            (p_3,                 fr, fu, (r3 + pad) * 0.78, (r3 + pad) * 0.68, 1.00, {b3.name: 1.0}),
        ]
        # On gloves, fingertips/fingers use GloveGrip (1) for dipped nitrile look
        f_mat = 1 if is_glove else 0
        add_loft_tube(bm, f_rings, 10, f_mat, weight_list, uv_layer, cap_start=False, cap_end=True)

        if not is_glove:
            nail_center = p_2.lerp(p_3, 0.62)
            add_fingernail(bm, nail_center, (p_3 - p_2), dorsal, r3 * 1.65, (p_3 - p_2).length * 0.72, 1, weight_list, b3.name)

    # --- 4. THUMB (with thenar webbing into palm) ---
    t1 = b[f"thumb.01.{side}"]
    t2 = b[f"thumb.02.{side}"]
    t3 = b[f"thumb.03.{side}"]
    th_0 = t1.head_local.copy()
    th_1 = t1.tail_local.copy()
    th_2 = t2.tail_local.copy()
    th_3 = t3.tail_local.copy()
    tdir = (th_3 - th_0).normalized()
    tr, tu, _ = ortho_frame(tdir, dorsal)
    # Thumb nail faces outward/dorsal-radial
    thumb_dorsal = (dorsal - index_to_pinky * 0.6).normalized()
    th_base = wrist_joint.lerp(palm_end, 0.22) - p_up * 0.002

    t_rings = [
        (th_base,               tr, tu, 0.022 + pad, 0.019 + pad, 0.00, {f"hand.{side}": 0.80, t1.name: 0.20}),
        (th_0,                  tr, tu, 0.0165 + pad, 0.015 + pad, 0.18, {f"hand.{side}": 0.30, t1.name: 0.70}),
        (th_0.lerp(th_1, 0.55), tr, tu, 0.0135 + pad, 0.0122 + pad, 0.38, {t1.name: 1.0}),
        (th_1,                  tr, tu, 0.0122 + pad, 0.0110 + pad, 0.54, {t1.name: 0.5, t2.name: 0.5}),
        (th_1.lerp(th_2, 0.55), tr, tu, 0.0110 + pad, 0.0098 + pad, 0.72, {t2.name: 1.0}),
        (th_2,                  tr, tu, 0.0106 + pad, 0.0094 + pad, 0.84, {t2.name: 0.5, t3.name: 0.5}),
        (th_2.lerp(th_3, 0.65), tr, tu, 0.0096 + pad, 0.0082 + pad, 0.95, {t3.name: 1.0}),
        (th_3,                  tr, tu, 0.0074 + pad, 0.0064 + pad, 1.00, {t3.name: 1.0}),
    ]
    t_mat = 1 if is_glove else 0
    add_loft_tube(bm, t_rings, 10, t_mat, weight_list, uv_layer, cap_start=True, cap_end=True)

    if not is_glove:
        add_fingernail(bm, th_2.lerp(th_3, 0.60), (th_3 - th_2), thumb_dorsal, 0.0125, (th_3 - th_2).length * 0.62, 1, weight_list, t3.name)


def create_skinned_mesh(name, arm, materials_list, is_glove):
    mesh_data = bpy.data.meshes.new(name)
    for m in materials_list:
        mesh_data.materials.append(m)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    weight_list = []

    build_arm_side(bm, arm, "L", uv_layer, weight_list, is_glove=is_glove)
    build_arm_side(bm, arm, "R", uv_layer, weight_list, is_glove=is_glove)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.ensure_lookup_table()
    # Record vertex index -> weight map before freeing bmesh
    vert_weights = {}
    for v, wdict in weight_list:
        vert_weights[v.index] = wdict

    bm.to_mesh(mesh_data)
    bm.free()

    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.parent = arm
    mod = obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm

    # Assign vertex groups cleanly
    vgroups = {}
    for v_idx, wdict in vert_weights.items():
        for bname, w in wdict.items():
            if w <= 0.0:
                continue
            vg = vgroups.get(bname)
            if vg is None:
                vg = obj.vertex_groups.new(name=bname)
                vgroups[bname] = vg
            vg.add([v_idx], w, "REPLACE")

    return obj


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ARMS_GLB)

    arm = bpy.data.objects["ArmsRig"]
    # Remove old ArmsMesh and stray Icosphere
    for old_name in ["ArmsMesh", "Icosphere"]:
        old = bpy.data.objects.get(old_name)
        if old:
            old_mesh = old.data
            bpy.data.objects.remove(old, do_unlink=True)
            if old_mesh and old_mesh.users == 0:
                bpy.data.meshes.remove(old_mesh)

    mats = build_materials()

    arms_obj = create_skinned_mesh("ArmsMesh", arm, [mats["Skin"], mats["Nails"], mats["Sleeve"]], is_glove=False)
    gloves_obj = create_skinned_mesh("GlovesMesh", arm, [mats["GloveFabric"], mats["GloveGrip"]], is_glove=True)

    print(f"ArmsMesh: verts={len(arms_obj.data.vertices)} polys={len(arms_obj.data.polygons)}")
    print(f"GlovesMesh: verts={len(gloves_obj.data.vertices)} polys={len(gloves_obj.data.polygons)}")
    print(f"Actions preserved: {[a.name for a in bpy.data.actions]}")

    # Export back to assets/hands/arms_rig.glb preserving all animations & rig
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_skins=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print("Exported:", OUT_GLB)


if __name__ == "__main__":
    main()
