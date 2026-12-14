"""Build overhauled eyewear assets (clear safety glasses, clear goggles, tinted glasses),
VisitorGloves, VisitorBase, Worker (with clipboard & Survey animation), Walker, and WalkerAlt
for Safety First Mobile (Godot 4.7 GL Compatibility, Android ARM64).

All exports preserve exact Godot material names, animation names, facing (-Y in Blender -> +Z in Godot),
standing height (~1.75-1.80m), and Visitor PPE alignment bounds.
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler

OUT_DIR = r"C:\Users\mjcon\.gemini\antigravity-cli\brain\a8aba476-fed5-4dad-aa96-35ab49b9d9a5\scratch\previews"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def hash2(u, v):
    n = math.sin(u * 127.1 + v * 311.7) * 43758.5453
    return n - math.floor(n)


def make_tex(name, size, fn):
    img = bpy.data.images.new(name, width=size, height=size, alpha=False)
    px = [0.0] * (size * size * 4)
    for y in range(size):
        v = y / float(size - 1)
        for x in range(size):
            u = x / float(size - 1)
            r, g, b = fn(u, v)
            i = (y * size + x) * 4
            px[i] = min(1.0, max(0.0, r))
            px[i + 1] = min(1.0, max(0.0, g))
            px[i + 2] = min(1.0, max(0.0, b))
            px[i + 3] = 1.0
    img.pixels.foreach_set(px)
    img.pack()
    return img


def make_mat(name, color, roughness=0.65, metallic=0.0, alpha=1.0, tex=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if tex is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = tex
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def ortho_frame(direction, up_hint=Vector((0.0, 1.0, 0.0))):
    d = direction.normalized()
    if abs(d.dot(up_hint)) > 0.92:
        up_hint = Vector((1.0, 0.0, 0.0))
    r = d.cross(up_hint).normalized()
    u = r.cross(d).normalized()
    return r, u, d


def add_loft(bm, rings, segs, mat_idx, wlist, uv_layer, cap0=False, cap1=False):
    """rings: list of (center, right, up, rx, ry, v_coord, weights_dict)"""
    created = []
    for c, r, u, rx, ry, vc, w in rings:
        rv = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            p = c + r * (math.cos(a) * rx) + u * (math.sin(a) * ry)
            v = bm.verts.new(p)
            wlist.append((v, w))
            rv.append((v, i / float(segs), vc))
        created.append(rv)

    for k in range(len(created) - 1):
        r0, r1 = created[k], created[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = bm.faces.new((r0[i][0], r0[j][0], r1[j][0], r1[i][0]))
                f.material_index = mat_idx
                f.smooth = True
                for lp, (uu, vv) in zip(f.loops, [(r0[i][1], r0[i][2]), (r0[j][1], r0[j][2]), (r1[j][1], r1[j][2]), (r1[i][1], r1[i][2])]):
                    lp[uv_layer].uv = (uu, vv)
            except ValueError:
                pass

    if cap0 and created:
        first = created[0]
        cp = sum((v.co for v, _, _ in first), Vector()) / len(first)
        cv = bm.verts.new(cp)
        wlist.append((cv, rings[0][6]))
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = bm.faces.new((cv, first[j][0], first[i][0]))
                f.material_index = mat_idx
                f.smooth = True
            except ValueError:
                pass
    if cap1 and created:
        last = created[-1]
        cp = sum((v.co for v, _, _ in last), Vector()) / len(last)
        cv = bm.verts.new(cp)
        wlist.append((cv, rings[-1][6]))
        for i in range(segs):
            j = (i + 1) % segs
            try:
                f = bm.faces.new((cv, last[i][0], last[j][0]))
                f.material_index = mat_idx
                f.smooth = True
            except ValueError:
                pass


def add_ellipsoid(bm, center, radii, mat_idx, wlist, weights, uv_layer, segs=12, rings=8):
    """Add a smooth ellipsoid weighted to weights."""
    rx, ry, rz = radii
    grid = []
    for r_i in range(1, rings):
        phi = math.pi * r_i / rings
        sp, cp = math.sin(phi), math.cos(phi)
        row = []
        for s_i in range(segs):
            th = 2.0 * math.pi * s_i / segs
            p = center + Vector((math.cos(th) * sp * rx, math.sin(th) * sp * ry, cp * rz))
            v = bm.verts.new(p)
            wlist.append((v, weights))
            row.append((v, s_i / float(segs), r_i / float(rings)))
        grid.append(row)
    top = bm.verts.new(center + Vector((0, 0, rz)))
    bot = bm.verts.new(center + Vector((0, 0, -rz)))
    wlist.append((top, weights))
    wlist.append((bot, weights))

    for s_i in range(segs):
        j = (s_i + 1) % segs
        try:
            f = bm.faces.new((top, grid[0][s_i][0], grid[0][j][0]))
            f.material_index = mat_idx
            f.smooth = True
        except ValueError:
            pass
        try:
            f = bm.faces.new((bot, grid[-1][j][0], grid[-1][s_i][0]))
            f.material_index = mat_idx
            f.smooth = True
        except ValueError:
            pass
    for r_i in range(len(grid) - 1):
        for s_i in range(segs):
            j = (s_i + 1) % segs
            try:
                f = bm.faces.new((grid[r_i][s_i][0], grid[r_i + 1][s_i][0], grid[r_i + 1][j][0], grid[r_i][j][0]))
                f.material_index = mat_idx
                f.smooth = True
            except ValueError:
                pass


def add_box(bm, center, size, mat_idx, wlist, weights, rot_euler=(0, 0, 0)):
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    rot = Euler(rot_euler, "XYZ").to_matrix()
    corners = [
        Vector((-hx, -hy, -hz)), Vector((hx, -hy, -hz)), Vector((hx, hy, -hz)), Vector((-hx, hy, -hz)),
        Vector((-hx, -hy, hz)), Vector((hx, -hy, hz)), Vector((hx, hy, hz)), Vector((-hx, hy, hz)),
    ]
    vs = []
    for c in corners:
        v = bm.verts.new(center + rot @ c)
        wlist.append((v, weights))
        vs.append(v)
    quads = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]
    for q in quads:
        try:
            f = bm.faces.new(tuple(vs[i] for i in q))
            f.material_index = mat_idx
            f.smooth = False
        except ValueError:
            pass


# ============================================================================
# 1. EYEWEAR BUILDER (Clear Safety Glasses, Clear Goggles, Tinted Glasses)
# ============================================================================

def build_safety_glasses_geometry(bm, uv_layer, wlist, weights, frame_mat, grip_mat, lens_mat, z_eye=1.618, y_front=-0.106, goggles=False):
    """Build realistic wraparound safety glasses or splash goggles at eye level."""
    # Curved wraparound polycarbonate lens shield
    cols = 14
    rows = 4
    lens_h = 0.044 if goggles else 0.036
    lens_grid = []
    for r in range(rows):
        tv = (r / float(rows - 1)) - 0.5  # -0.5..0.5
        row = []
        for c in range(cols):
            tu = (c / float(cols - 1)) * 2.0 - 1.0  # -1..1
            ang = tu * (1.02 if goggles else 0.92)
            rad_x = 0.082 if goggles else 0.080
            rad_y = 0.056 if goggles else 0.052
            x = math.sin(ang) * rad_x
            y = (y_front + rad_y) - math.cos(ang) * rad_y
            # Subtle nose cutout at bottom center
            cutout = 0.010 * max(0.0, 1.0 - abs(tu) * 3.8) if (r == 0 and not goggles) else 0.0
            z = z_eye + tv * lens_h + cutout
            v = bm.verts.new(Vector((x, y, z)))
            wlist.append((v, weights))
            row.append(v)
        lens_grid.append(row)

    for r in range(rows - 1):
        for c in range(cols - 1):
            try:
                f = bm.faces.new((lens_grid[r][c], lens_grid[r][c + 1], lens_grid[r + 1][c + 1], lens_grid[r + 1][c]))
                f.material_index = lens_mat
                f.smooth = True
            except ValueError:
                pass

    # Top brow frame bar
    brow_rings = []
    for c in range(cols):
        tu = (c / float(cols - 1)) * 2.0 - 1.0
        ang = tu * (1.05 if goggles else 0.95)
        rad_x = 0.084 if goggles else 0.081
        rad_y = 0.057 if goggles else 0.053
        pos = Vector((math.sin(ang) * rad_x, (y_front + rad_y) - math.cos(ang) * rad_y - 0.002, z_eye + lens_h * 0.52))
        tang = Vector((math.cos(ang), math.sin(ang), 0.0)).normalized()
        rr, uu, _ = ortho_frame(tang, Vector((0, 0, 1)))
        brow_rings.append((pos, rr, uu, 0.0045 if goggles else 0.0034, 0.0055 if goggles else 0.0038, c / float(cols - 1), weights))
    add_loft(bm, brow_rings, 8, frame_mat, wlist, uv_layer, cap0=True, cap1=True)

    # Bottom rim (full for goggles, nose-bridge pads for glasses)
    if goggles:
        bot_rings = []
        for c in range(cols):
            tu = (c / float(cols - 1)) * 2.0 - 1.0
            ang = tu * 1.05
            pos = Vector((math.sin(ang) * 0.084, (y_front + 0.057) - math.cos(ang) * 0.057 - 0.002, z_eye - lens_h * 0.52))
            tang = Vector((math.cos(ang), math.sin(ang), 0.0)).normalized()
            rr, uu, _ = ortho_frame(tang, Vector((0, 0, 1)))
            bot_rings.append((pos, rr, uu, 0.0045, 0.0055, c / float(cols - 1), weights))
        add_loft(bm, bot_rings, 8, frame_mat, wlist, uv_layer, cap0=True, cap1=True)
        # Elastic head strap around back of head
        strap_rings = []
        strap_pts = 16
        for i in range(strap_pts):
            t = i / float(strap_pts - 1)
            ang = -1.05 + t * (2.0 * math.pi - 2.1) + math.pi * 0.0
            # Go from right temple (+X) around back (+Y) to left temple (-X)
            a = -0.35 + t * (math.pi + 0.70)
            p = Vector((math.cos(a) * 0.088, -0.02 + math.sin(a) * 0.105, z_eye + 0.002))
            tang = Vector((-math.sin(a), math.cos(a), 0.0)).normalized()
            rr, uu, _ = ortho_frame(tang, Vector((0, 0, 1)))
            strap_rings.append((p, rr, uu, 0.0025, 0.011, t, weights))
        add_loft(bm, strap_rings, 6, grip_mat, wlist, uv_layer, cap0=True, cap1=True)
    else:
        # Nose bridge & soft nose pads
        for sgn in (-1.0, 1.0):
            add_ellipsoid(bm, Vector((sgn * 0.011, y_front + 0.007, z_eye - 0.006)), (0.004, 0.005, 0.008), grip_mat, wlist, weights, uv_layer, 6, 4)
            # Temple arms with rubberized ear tips
            t_pts = [
                (Vector((sgn * 0.072, y_front + 0.024, z_eye + 0.012)), 0.0028, 0.0055, frame_mat),
                (Vector((sgn * 0.076, y_front + 0.062, z_eye + 0.010)), 0.0024, 0.0044, frame_mat),
                (Vector((sgn * 0.076, y_front + 0.098, z_eye + 0.004)), 0.0024, 0.0038, grip_mat),
                (Vector((sgn * 0.074, y_front + 0.114, z_eye - 0.012)), 0.0026, 0.0034, grip_mat),
            ]
            # First segment (frame)
            r1 = []
            for k in range(3):
                p, rx, ry, _ = t_pts[k]
                r1.append((p, Vector((1, 0, 0)), Vector((0, 0, 1)), rx, ry, k * 0.5, weights))
            add_loft(bm, r1, 6, frame_mat, wlist, uv_layer, cap0=True, cap1=True)
            # Ear tip (rubber grip)
            r2 = []
            for k in (2, 3):
                p, rx, ry, _ = t_pts[k]
                r2.append((p, Vector((1, 0, 0)), Vector((0, 0, 1)), rx, ry, k * 0.5, weights))
            add_loft(bm, r2, 6, grip_mat, wlist, uv_layer, cap0=True, cap1=True)


def export_eyewear_variants():
    variants = [
        ("VisitorGlasses.glb", "VisitorGlasses", (0.88, 0.96, 1.0), 0.24, 0.06, False),
        ("SafetyGlassesClear.glb", "SafetyGlassesClear", (0.88, 0.96, 1.0), 0.24, 0.06, False),
        ("SafetyGogglesClear.glb", "SafetyGogglesClear", (0.90, 0.97, 1.0), 0.26, 0.07, True),
        ("SafetyGlassesTinted.glb", "SafetyGlassesTinted", (0.20, 0.24, 0.28), 0.58, 0.08, False),
    ]
    for fname, obj_name, lens_col, lens_alpha, lens_rough, is_goggles in variants:
        clear_scene()
        m_frame = make_mat("Frame", (0.11, 0.14, 0.18), roughness=0.42, metallic=0.05)
        m_grip = make_mat("TempleGrip", (0.04, 0.36, 0.38), roughness=0.72)
        m_lens = make_mat("ClearLens", lens_col, roughness=lens_rough, metallic=0.06, alpha=lens_alpha)

        mesh = bpy.data.meshes.new(obj_name)
        for m in (m_frame, m_grip, m_lens):
            mesh.materials.append(m)
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        wlist = []
        build_safety_glasses_geometry(bm, uv, wlist, {}, 0, 1, 2, z_eye=1.618, y_front=-0.106, goggles=is_goggles)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()

        obj = bpy.data.objects.new(obj_name, mesh)
        bpy.context.collection.objects.link(obj)
        out_path = os.path.join(OUT_DIR, fname)
        bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_materials="EXPORT")
        print(f"Exported {fname}: verts={len(mesh.vertices)} polys={len(mesh.polygons)}")


# ============================================================================
# 2. VISITOR GLOVES (standalone PPE preview mesh matching VisitorBase hands)
# ============================================================================

def export_visitor_gloves():
    clear_scene()
    m_knit = make_mat("GloveFabric", (0.20, 0.22, 0.25), roughness=0.86)
    m_grip = make_mat("GloveGrip", (0.86, 0.43, 0.08), roughness=0.70)
    mesh = bpy.data.meshes.new("VisitorGloves")
    mesh.materials.append(m_knit)
    mesh.materials.append(m_grip)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    wlist = []

    for sgn in (-1.0, 1.0):
        # Match VisitorBase hand cleanly with +4mm clearance so zero clipping
        wx = sgn * 0.305
        wy = -0.072
        # Cuff & palm
        rings = [
            (Vector((wx * 0.98, wy + 0.014, 0.905)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.038, 0.034, 0.0, {}),
            (Vector((wx * 1.00, wy + 0.002, 0.875)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.038, 0.030, 0.25, {}),
            (Vector((wx * 1.005, wy - 0.011, 0.830)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.044, 0.028, 0.65, {}),
            (Vector((wx * 1.01, wy - 0.023, 0.785)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.043, 0.025, 1.0, {}),
        ]
        add_loft(bm, rings, 10, 0, wlist, uv, cap0=True, cap1=True)
        # Four curved fingers + thumb in safety-orange nitrile grip
        for fi, (fy, fz_len, fr) in enumerate([
            (-0.021, 0.070, 0.0112),
            (-0.007, 0.074, 0.0115),
            (0.007,  0.070, 0.0110),
            (0.020,  0.060, 0.0098),
        ]):
            base = Vector((wx * 1.01, wy - 0.023 + fy, 0.785))
            mid = base + Vector((-sgn * 0.004, -0.008, -fz_len * 0.5))
            tip = base + Vector((-sgn * 0.008, -0.014, -fz_len))
            f_rings = [
                (base, Vector((1, 0, 0)), Vector((0, 1, 0)), fr, fr * 0.96, 0.0, {}),
                (mid,  Vector((1, 0, 0)), Vector((0, 1, 0)), fr * 0.92, fr * 0.88, 0.55, {}),
                (tip,  Vector((1, 0, 0)), Vector((0, 1, 0)), fr * 0.74, fr * 0.70, 1.0, {}),
            ]
            add_loft(bm, f_rings, 8, 1, wlist, uv, cap0=True, cap1=True)
        # Thumb
        t0 = Vector((wx * 0.99, wy - 0.036, 0.842))
        t1 = Vector((wx * 0.98, wy - 0.056, 0.808))
        t2 = Vector((wx * 0.97, wy - 0.072, 0.782))
        add_loft(bm, [
            (t0, Vector((1, 0, 0)), Vector((0, 1, 0)), 0.014, 0.013, 0.0, {}),
            (t1, Vector((1, 0, 0)), Vector((0, 1, 0)), 0.012, 0.011, 0.5, {}),
            (t2, Vector((1, 0, 0)), Vector((0, 1, 0)), 0.009, 0.0085, 1.0, {}),
        ], 8, 1, wlist, uv, cap0=True, cap1=True)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("VisitorGloves", mesh)
    bpy.context.collection.objects.link(obj)
    out_path = os.path.join(OUT_DIR, "VisitorGloves.glb")
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_materials="EXPORT")
    print(f"Exported VisitorGloves.glb: verts={len(mesh.vertices)} polys={len(mesh.polygons)}")


# ============================================================================
# 3. ANATOMICAL HUMAN & CONSTRUCTION WORKER GENERATOR
# ============================================================================

def build_character_materials(skin_hex, shirt_col, vest_col, helmet_col, pants_col, hair_col, boots_col):
    def skin_tex_fn(u, v):
        g = (hash2(int(u * 48), int(v * 48)) - 0.5) * 0.025
        return (skin_hex[0] + g, skin_hex[1] + g * 0.8, skin_hex[2] + g * 0.6)

    def cloth_tex_fn(u, v):
        weave = 0.022 * math.sin(u * 140.0) * math.sin(v * 140.0)
        fold = 0.025 * math.sin(v * 20.0 + u * 5.0)
        return (shirt_col[0] + weave + fold, shirt_col[1] + weave + fold, shirt_col[2] + weave + fold)

    def denim_tex_fn(u, v):
        twill = 0.03 * math.sin((u + v) * 160.0)
        dust = 0.04 * max(0.0, 0.35 - v)  # subtle construction dust near cuffs
        return (
            pants_col[0] + twill + dust,
            pants_col[1] + twill + dust * 0.9,
            pants_col[2] + twill + dust * 0.7,
        )

    skin_img = make_tex("CharSkinTex", 64, skin_tex_fn)
    cloth_img = make_tex("CharClothTex", 64, cloth_tex_fn)
    denim_img = make_tex("CharDenimTex", 64, denim_tex_fn)

    # IMPORTANT: Keep exact material names Helmet, Shirt, Vest, Skin for worker.gd!
    mats = [
        make_mat("Skin", skin_hex, roughness=0.58, tex=skin_img),               # 0
        make_mat("Shirt", shirt_col, roughness=0.84, tex=cloth_img),            # 1
        make_mat("Vest", vest_col, roughness=0.72),                             # 2
        make_mat("Helmet", helmet_col, roughness=0.28, metallic=0.05),          # 3
        make_mat("Pants", pants_col, roughness=0.88, tex=denim_img),            # 4
        make_mat("Boots", boots_col, roughness=0.76),                           # 5
        make_mat("Hair", hair_col, roughness=0.78),                             # 6
        make_mat("EyeWhite", (0.92, 0.92, 0.90), roughness=0.22),               # 7
        make_mat("EyeIris", (0.10, 0.07, 0.05), roughness=0.15),                # 8
        make_mat("Reflective", (0.86, 0.90, 0.88), roughness=0.24, metallic=0.45),  # 9
        make_mat("ClearLens", (0.88, 0.96, 1.0), roughness=0.06, metallic=0.06, alpha=0.24),  # 10
        make_mat("Frame", (0.11, 0.14, 0.18), roughness=0.40),                  # 11
        make_mat("GloveGrip", (0.84, 0.42, 0.08), roughness=0.72),              # 12
        make_mat("Clipboard", (0.42, 0.28, 0.16), roughness=0.68),              # 13
        make_mat("Paper", (0.94, 0.94, 0.91), roughness=0.85),                  # 14
        make_mat("Belt", (0.14, 0.11, 0.09), roughness=0.55),                   # 15
    ]
    return mats


def add_anatomical_head(bm, uv, wlist, w_head, hair_style=0, wear_helmet=True, wear_glasses=True):
    """Sculpted anatomical head, jaw, nose, ears, eyes, eyebrows, hair, optional helmet & clear glasses."""
    # Neck
    add_loft(bm, [
        (Vector((0, 0.005, 1.435)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.058, 0.056, 0.0, {"Chest": 0.45, "Head": 0.55} if w_head else {}),
        (Vector((0, 0.002, 1.485)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.053, 0.052, 0.5, w_head),
        (Vector((0, 0.000, 1.525)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.055, 0.054, 1.0, w_head),
    ], 12, 0, wlist, uv, cap0=True, cap1=True)

    # Sculpted Head Profile (chin -> jaw -> cheeks -> brow -> cranium -> crown)
    head_rings = [
        (Vector((0, -0.052, 1.505)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.032, 0.030, 0.00, w_head),  # Chin
        (Vector((0, -0.025, 1.535)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.060, 0.068, 0.18, w_head),  # Jawline
        (Vector((0, -0.015, 1.572)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.070, 0.084, 0.38, w_head),  # Mouth / mid-jaw
        (Vector((0, -0.012, 1.608)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.074, 0.090, 0.56, w_head),  # Cheekbones / eyes
        (Vector((0, -0.006, 1.646)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.076, 0.095, 0.74, w_head),  # Forehead / brow
        (Vector((0,  0.004, 1.688)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.072, 0.092, 0.88, w_head),  # Upper cranium
        (Vector((0,  0.008, 1.720)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.050, 0.064, 0.96, w_head),  # Crown
        (Vector((0,  0.008, 1.734)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.022, 0.028, 1.00, w_head),  # Top
    ]
    add_loft(bm, head_rings, 16, 0, wlist, uv, cap0=True, cap1=True)

    # Nose bridge & tip
    add_loft(bm, [
        (Vector((0, -0.094, 1.622)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.009, 0.010, 0.0, w_head),
        (Vector((0, -0.108, 1.596)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.013, 0.014, 0.6, w_head),
        (Vector((0, -0.100, 1.584)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.015, 0.011, 1.0, w_head),
    ], 8, 0, wlist, uv, cap0=True, cap1=True)

    # Subtle lips / mouth contour
    add_ellipsoid(bm, Vector((0, -0.092, 1.555)), (0.021, 0.007, 0.006), 0, wlist, w_head, uv, 8, 4)

    # Ears
    for sgn in (-1.0, 1.0):
        add_ellipsoid(bm, Vector((sgn * 0.076, 0.002, 1.608)), (0.011, 0.016, 0.027), 0, wlist, w_head, uv, 8, 5)
        # Eyes (sclera + iris) & eyebrows
        ex = sgn * 0.029
        add_ellipsoid(bm, Vector((ex, -0.088, 1.618)), (0.012, 0.009, 0.008), 7, wlist, w_head, uv, 8, 4)
        add_ellipsoid(bm, Vector((ex, -0.095, 1.618)), (0.0065, 0.005, 0.0065), 8, wlist, w_head, uv, 8, 4)
        add_box(bm, Vector((ex, -0.093, 1.635)), (0.026, 0.007, 0.0055), 6, wlist, w_head, rot_euler=(0, sgn * 0.08, sgn * -0.15))

    # Hair silhouette (cleanly proud of cranium so zero forehead z-fighting)
    hair_back_z = 1.555 if hair_style == 1 else 1.575
    hair_top_z = 1.750 if hair_style == 0 else (1.756 if hair_style == 1 else 1.746)
    hair_rings = [
        (Vector((0, 0.034, hair_back_z)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.072, 0.076, 0.0, w_head),
        (Vector((0, 0.022, 1.628)),       Vector((1, 0, 0)), Vector((0, 1, 0)), 0.082, 0.092, 0.35, w_head),
        (Vector((0, 0.010, 1.678)),       Vector((1, 0, 0)), Vector((0, 1, 0)), 0.084, 0.104, 0.65, w_head),
        (Vector((0, 0.010, 1.722)),       Vector((1, 0, 0)), Vector((0, 1, 0)), 0.068, 0.086, 0.88, w_head),
        (Vector((0, 0.010, hair_top_z)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.030, 0.040, 1.00, w_head),
    ]
    add_loft(bm, hair_rings, 14, 6, wlist, uv, cap0=True, cap1=True)

    # Clear safety glasses (not sunglasses!)
    if wear_glasses:
        build_safety_glasses_geometry(bm, uv, wlist, w_head, 11, 11, 10, z_eye=1.618, y_front=-0.106, goggles=False)

    # Properly fitted safety hard hat (Helmet material index 3)
    if wear_helmet:
        hat_rings = [
            (Vector((0, -0.008, 1.672)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.104, 0.122, 0.00, w_head),
            (Vector((0, -0.002, 1.682)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.118, 0.136, 0.15, w_head),  # Side brim
            (Vector((0,  0.000, 1.694)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.102, 0.120, 0.32, w_head),
            (Vector((0,  0.002, 1.740)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.095, 0.112, 0.65, w_head),
            (Vector((0,  0.004, 1.780)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.068, 0.082, 0.88, w_head),
            (Vector((0,  0.005, 1.800)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.028, 0.036, 1.00, w_head),
        ]
        add_loft(bm, hat_rings, 16, 3, wlist, uv, cap0=True, cap1=True)
        # Front visor bill
        add_ellipsoid(bm, Vector((0, -0.132, 1.678)), (0.084, 0.048, 0.010), 3, wlist, w_head, uv, 10, 4)
        # Center crown reinforcement rib
        add_box(bm, Vector((0, 0.002, 1.792)), (0.026, 0.145, 0.018), 3, wlist, w_head)


def add_anatomical_body(bm, uv, wlist, rig_mode, build_scale=1.0, wear_vest=True, wear_boots=True, wear_gloves=False, hold_clipboard=False):
    """Build torso, vest, arms, hands, legs, and boots with clean joint weighting."""
    def w(d):
        return d if rig_mode else {}

    sx = build_scale

    # --- TORSO (Pelvis -> Waist -> Chest -> Shoulders) ---
    torso_rings = [
        (Vector((0, 0.00, 0.90)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.165 * sx, 0.112 * sx, 0.00, w({"Pelvis": 1.0})),
        (Vector((0, 0.00, 1.00)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.158 * sx, 0.106 * sx, 0.18, w({"Pelvis": 0.45, "Spine": 0.55})),
        (Vector((0, -0.005, 1.14)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.168 * sx, 0.116 * sx, 0.44, w({"Spine": 0.65, "Chest": 0.35})),
        (Vector((0, -0.008, 1.30)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.194 * sx, 0.124 * sx, 0.74, w({"Chest": 1.0})),
        (Vector((0, 0.00, 1.41)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.205 * sx, 0.108 * sx, 0.92, w({"Chest": 1.0})),
        (Vector((0, 0.00, 1.45)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.115 * sx, 0.075 * sx, 1.00, w({"Chest": 0.85, "Head": 0.15})),
    ]
    add_loft(bm, torso_rings, 16, 1, wlist, uv, cap0=True, cap1=True)

    # Seamless trousers pelvis/hip bridge from waist to upper thighs
    add_loft(bm, [
        (Vector((0, 0.00, 0.82)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.172 * sx, 0.114 * sx, 0.0, w({"Pelvis": 1.0})),
        (Vector((0, 0.00, 0.90)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.176 * sx, 0.118 * sx, 0.5, w({"Pelvis": 1.0})),
        (Vector((0, 0.00, 0.96)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.168 * sx, 0.115 * sx, 1.0, w({"Pelvis": 0.75, "Spine": 0.25})),
    ], 16, 4, wlist, uv, cap0=True, cap1=True)

    # Belt at waist
    add_loft(bm, [
        (Vector((0, 0.0, 0.955)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.174 * sx, 0.120 * sx, 0.0, w({"Pelvis": 0.7, "Spine": 0.3})),
        (Vector((0, 0.0, 0.992)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.174 * sx, 0.120 * sx, 1.0, w({"Pelvis": 0.5, "Spine": 0.5})),
    ], 16, 15, wlist, uv, cap0=True, cap1=True)

    # Hi-vis safety vest with crisp horizontal & vertical silver reflective stripes
    if wear_vest:
        vest_rings = [
            (Vector((0, 0.00, 0.99)),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.172 * sx, 0.120 * sx, 0.00, w({"Pelvis": 0.4, "Spine": 0.6})),
            (Vector((0, -0.005, 1.14)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.180 * sx, 0.126 * sx, 0.35, w({"Spine": 0.6, "Chest": 0.4})),
            (Vector((0, -0.008, 1.30)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.204 * sx, 0.132 * sx, 0.72, w({"Chest": 1.0})),
            (Vector((0, 0.00, 1.425)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.185 * sx, 0.114 * sx, 1.00, w({"Chest": 1.0})),
        ]
        add_loft(bm, vest_rings, 16, 2, wlist, uv, cap0=True, cap1=True)
        # Two reflective bands around torso (proud of vest contour so zero z-fighting)
        for bz, rx_b, ry_b, bw in [
            (1.06, 0.186 * sx, 0.132 * sx, w({"Spine": 0.85, "Pelvis": 0.15})),
            (1.19, 0.196 * sx, 0.136 * sx, w({"Spine": 0.45, "Chest": 0.55})),
        ]:
            add_loft(bm, [
                (Vector((0, -0.005, bz - 0.022)), Vector((1, 0, 0)), Vector((0, 1, 0)), rx_b, ry_b, 0.0, bw),
                (Vector((0, -0.005, bz + 0.022)), Vector((1, 0, 0)), Vector((0, 1, 0)), rx_b, ry_b, 1.0, bw),
            ], 16, 9, wlist, uv, cap0=False, cap1=False)
        # Vertical shoulder reflective straps
        for sgn in (-1.0, 1.0):
            add_box(bm, Vector((sgn * 0.105 * sx, -0.132 * sx, 1.31)), (0.036, 0.012, 0.20), 9, wlist, w({"Chest": 1.0}))
            add_box(bm, Vector((sgn * 0.105 * sx,  0.128 * sx, 1.31)), (0.036, 0.012, 0.20), 9, wlist, w({"Chest": 1.0}))

    # --- ARMS & ANATOMICAL HANDS ---
    for sgn, s_tag in [(-1.0, "R"), (1.0, "L")]:
        b_ua = f"UpperArm.{s_tag}"
        b_fa = f"Forearm.{s_tag}"
        b_hd = f"Hand.{s_tag}"

        # Natural relaxed pose (or left arm raised holding clipboard for Worker)
        if hold_clipboard and s_tag == "L":
            sh = Vector((0.215 * sx, 0.00, 1.36))
            el = Vector((0.265 * sx, -0.04, 1.08))
            wr = Vector((0.165 * sx, -0.24, 1.15))
            hd_end = Vector((0.125 * sx, -0.32, 1.18))
        else:
            sh = Vector((sgn * 0.215 * sx, 0.00, 1.36))
            el = Vector((sgn * 0.275 * sx, -0.015, 1.08))
            wr = Vector((sgn * 0.305 * sx, -0.072, 0.875))
            hd_end = Vector((sgn * 0.308 * sx, -0.095, 0.785))

        # Deltoid cap
        add_ellipsoid(bm, sh, (0.062 * sx, 0.060 * sx, 0.068 * sx), 1, wlist, w({"Chest": 0.45, b_ua: 0.55}), uv, 10, 6)

        # Upper arm sleeve
        ua_dir = (el - sh).normalized()
        ur, uu, _ = ortho_frame(ua_dir, Vector((0, 1, 0)))
        add_loft(bm, [
            (sh,               ur, uu, 0.056 * sx, 0.054 * sx, 0.0, w({"Chest": 0.3, b_ua: 0.7})),
            (sh.lerp(el, 0.5), ur, uu, 0.049 * sx, 0.048 * sx, 0.5, w({b_ua: 1.0})),
            (el,               ur, uu, 0.044 * sx, 0.043 * sx, 1.0, w({b_ua: 0.55, b_fa: 0.45})),
        ], 10, 1, wlist, uv, cap0=True, cap1=True)

        # Forearm (short-sleeve skin on lower forearm)
        fa_dir = (wr - el).normalized()
        fr, fu, _ = ortho_frame(fa_dir, Vector((0, 1, 0)))
        add_loft(bm, [
            (el,               fr, fu, 0.043 * sx, 0.042 * sx, 0.0, w({b_ua: 0.35, b_fa: 0.65})),
            (el.lerp(wr, 0.4), fr, fu, 0.039 * sx, 0.038 * sx, 0.4, w({b_fa: 1.0})),
            (wr,               fr, fu, 0.031 * sx, 0.028 * sx, 1.0, w({b_fa: 0.65, b_hd: 0.35})),
        ], 10, 0, wlist, uv, cap0=True, cap1=True)

        # Hand (sculpted palm + fingers + thumb; GloveGrip if wear_gloves else Skin)
        hand_mat = 12 if wear_gloves else 0
        h_dir = (hd_end - wr).normalized()
        hr, hu, _ = ortho_frame(h_dir, Vector((0, 1, 0)))
        add_loft(bm, [
            (wr,                   hr, hu, 0.032, 0.024, 0.0, w({b_fa: 0.25, b_hd: 0.75})),
            (wr.lerp(hd_end, 0.5), hr, hu, 0.038, 0.021, 0.5, w({b_hd: 1.0})),
            (hd_end,               hr, hu, 0.036, 0.018, 1.0, w({b_hd: 1.0})),
        ], 10, hand_mat, wlist, uv, cap0=True, cap1=True)
        # Distinct sculpted fingers & thumb
        for offset_i in (-0.021, -0.007, 0.007, 0.020):
            f0 = hd_end + hr * offset_i
            f1 = f0 + h_dir * 0.062 - hu * 0.012
            add_loft(bm, [
                (f0, hr, hu, 0.0085, 0.0080, 0.0, w({b_hd: 1.0})),
                (f1, hr, hu, 0.0062, 0.0058, 1.0, w({b_hd: 1.0})),
            ], 6, hand_mat, wlist, uv, cap0=True, cap1=True)
        # Thumb
        th0 = wr.lerp(hd_end, 0.35) - hu * 0.018
        th1 = th0 + h_dir * 0.048 - hu * 0.022
        add_loft(bm, [
            (th0, hr, hu, 0.011, 0.010, 0.0, w({b_hd: 1.0})),
            (th1, hr, hu, 0.008, 0.0075, 1.0, w({b_hd: 1.0})),
        ], 6, hand_mat, wlist, uv, cap0=True, cap1=True)

        # Inspection clipboard held cleanly in left hand (paper facing inspector)
        if hold_clipboard and s_tag == "L":
            cb_pos = hd_end + Vector((-0.03, -0.01, 0.06))
            add_box(bm, cb_pos, (0.21, 0.014, 0.28), 13, wlist, w({b_hd: 1.0}), rot_euler=(0.65, 0.12, 0.20))
            add_box(bm, cb_pos + Vector((0.0, 0.008, 0.006)), (0.18, 0.004, 0.24), 14, wlist, w({b_hd: 1.0}), rot_euler=(0.65, 0.12, 0.20))

    # --- LEGS & STEEL-TOE BOOTS ---
    for sgn, s_tag in [(-1.0, "R"), (1.0, "L")]:
        b_th = f"Thigh.{s_tag}"
        b_sh = f"Shin.{s_tag}"
        b_ft = f"Foot.{s_tag}"

        hip = Vector((sgn * 0.105 * sx, 0.00, 0.91))
        knee = Vector((sgn * 0.118 * sx, -0.012, 0.49))
        ankle = Vector((sgn * 0.125 * sx, 0.005, 0.12))

        # Thigh + Shin (work pants)
        add_loft(bm, [
            (hip,                  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.090 * sx, 0.092 * sx, 0.00, w({"Pelvis": 0.45, b_th: 0.55})),
            (hip.lerp(knee, 0.5),  Vector((1, 0, 0)), Vector((0, 1, 0)), 0.078 * sx, 0.080 * sx, 0.28, w({b_th: 1.0})),
            (knee,                 Vector((1, 0, 0)), Vector((0, 1, 0)), 0.068 * sx, 0.070 * sx, 0.52, w({b_th: 0.5, b_sh: 0.5})),
            (knee.lerp(ankle, 0.5), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.062 * sx, 0.064 * sx, 0.78, w({b_sh: 1.0})),
            (ankle,                Vector((1, 0, 0)), Vector((0, 1, 0)), 0.054 * sx, 0.056 * sx, 1.00, w({b_sh: 0.85, b_ft: 0.15})),
        ], 12, 4, wlist, uv, cap0=True, cap1=True)

        # Boots / shoes (standing solidly on Z=0.005)
        boot_w = w({b_ft: 1.0})
        if wear_boots:
            # Boot shaft
            add_loft(bm, [
                (Vector((sgn * 0.125 * sx, 0.005, 0.185)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.056, 0.060, 0.0, w({b_sh: 0.4, b_ft: 0.6})),
                (Vector((sgn * 0.125 * sx, 0.002, 0.085)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.054, 0.062, 0.6, boot_w),
                (Vector((sgn * 0.125 * sx, -0.005, 0.010)), Vector((1, 0, 0)), Vector((0, 1, 0)), 0.055, 0.068, 1.0, boot_w),
            ], 10, 5, wlist, uv, cap0=True, cap1=True)
            # Rounded steel-toe vamp & sole
            add_ellipsoid(bm, Vector((sgn * 0.125 * sx, -0.095, 0.048)), (0.054, 0.095, 0.044), 5, wlist, boot_w, uv, 10, 6)
            add_box(bm, Vector((sgn * 0.125 * sx, -0.052, 0.015)), (0.106, 0.245, 0.022), 15, wlist, boot_w)
        else:
            # Low sneakers/shoes for VisitorBase (so VisitorBoots fits cleanly over them)
            add_ellipsoid(bm, Vector((sgn * 0.125 * sx, -0.075, 0.042)), (0.046, 0.085, 0.036), 5, wlist, boot_w, uv, 10, 5)
            add_box(bm, Vector((sgn * 0.125 * sx, -0.042, 0.012)), (0.090, 0.210, 0.018), 15, wlist, boot_w)


def create_human_armature(name, hold_clipboard=False):
    arm_data = bpy.data.armatures.new(name)
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(bname, head, tail, parent=None):
        bn = eb.new(bname)
        bn.head = Vector(head)
        bn.tail = Vector(tail)
        if parent is not None:
            bn.parent = eb[parent]
        return bn

    add_bone("Base",   (0, 0, 0.0),  (0, 0, 0.90))
    add_bone("Pelvis", (0, 0, 0.90), (0, 0, 1.04), "Base")
    add_bone("Spine",  (0, 0, 1.04), (0, 0, 1.24), "Pelvis")
    add_bone("Chest",  (0, 0, 1.24), (0, 0, 1.46), "Spine")
    add_bone("Head",   (0, 0, 1.46), (0, 0, 1.78), "Chest")

    for sgn, s_tag in [(-1.0, "R"), (1.0, "L")]:
        if hold_clipboard and s_tag == "L":
            add_bone("UpperArm.L", (0.215, 0.00, 1.36), (0.265, -0.04, 1.08), "Chest")
            add_bone("Forearm.L",  (0.265, -0.04, 1.08), (0.165, -0.24, 1.15), "UpperArm.L")
            add_bone("Hand.L",     (0.165, -0.24, 1.15), (0.125, -0.32, 1.18), "Forearm.L")
        else:
            add_bone(f"UpperArm.{s_tag}", (sgn * 0.215, 0.00, 1.36), (sgn * 0.275, -0.015, 1.08), "Chest")
            add_bone(f"Forearm.{s_tag}",  (sgn * 0.275, -0.015, 1.08), (sgn * 0.305, -0.072, 0.875), f"UpperArm.{s_tag}")
            add_bone(f"Hand.{s_tag}",     (sgn * 0.305, -0.072, 0.875), (sgn * 0.308, -0.095, 0.785), f"Forearm.{s_tag}")

        add_bone(f"Thigh.{s_tag}", (sgn * 0.105, 0.00, 0.91),  (sgn * 0.118, -0.012, 0.49), "Pelvis")
        add_bone(f"Shin.{s_tag}",  (sgn * 0.118, -0.012, 0.49), (sgn * 0.125, 0.005, 0.12), f"Thigh.{s_tag}")
        add_bone(f"Foot.{s_tag}",  (sgn * 0.125, 0.005, 0.12),  (sgn * 0.125, -0.10, 0.02), f"Shin.{s_tag}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def animate_survey(arm_obj):
    """Natural clipboard inspection & site-survey loop ('Survey', 96 frames @ 24fps = 4s)."""
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    action = bpy.data.actions.new("Survey")
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action
    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"

    # Keyframes: look down at clipboard -> glance up & left -> scan right -> back to clipboard
    frames = [
        (0,  (0.00, 0.00, 0.00), (0.24, 0.00, 0.06),  (0.05, 0.0, 0.0),  (0.00, 0.0, 0.0)),
        (24, (0.02, 0.00, 0.05), (-0.12, 0.00, 0.34), (-0.04, 0.0, 0.0), (0.04, 0.0, 0.0)),
        (48, (0.01, 0.00, -0.04), (-0.10, 0.00, -0.32), (0.02, 0.0, 0.0), (-0.03, 0.0, 0.0)),
        (72, (0.02, 0.00, 0.02), (0.22, 0.00, 0.08),  (0.06, 0.0, 0.0),  (0.02, 0.0, 0.0)),
        (96, (0.00, 0.00, 0.00), (0.24, 0.00, 0.06),  (0.05, 0.0, 0.0),  (0.00, 0.0, 0.0)),
    ]
    for f, spine_r, head_r, l_arm_r, r_arm_r in frames:
        pb["Spine"].rotation_euler = spine_r
        pb["Spine"].keyframe_insert("rotation_euler", frame=f)
        pb["Head"].rotation_euler = head_r
        pb["Head"].keyframe_insert("rotation_euler", frame=f)
        pb["Forearm.L"].rotation_euler = l_arm_r
        pb["Forearm.L"].keyframe_insert("rotation_euler", frame=f)
        pb["UpperArm.R"].rotation_euler = r_arm_r
        pb["UpperArm.R"].keyframe_insert("rotation_euler", frame=f)
    bpy.ops.object.mode_set(mode="OBJECT")


def animate_walk(arm_obj):
    """Smooth full-body walk cycle ('Walk', 32 frames @ 24fps = 1.33s loop)."""
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    action = bpy.data.actions.new("Walk")
    arm_obj.animation_data_create()
    arm_obj.animation_data.action = action
    pb = arm_obj.pose.bones
    for b in pb:
        b.rotation_mode = "XYZ"

    steps = 16
    total_frames = 32
    for k in range(steps + 1):
        f = int(round(k * total_frames / steps))
        ph = 2.0 * math.pi * (k / float(steps))
        s = math.sin(ph)
        c = math.cos(ph)

        # Pelvis bob & subtle yaw counter-twist
        pb["Pelvis"].location = Vector((0.0, 0.0, abs(c) * 0.024 - 0.012))
        pb["Pelvis"].rotation_euler = (0.0, 0.0, s * 0.08)
        pb["Pelvis"].keyframe_insert("location", frame=f)
        pb["Pelvis"].keyframe_insert("rotation_euler", frame=f)

        # Chest counter-rotates against hips
        pb["Chest"].rotation_euler = (0.03, 0.0, -s * 0.10)
        pb["Chest"].keyframe_insert("rotation_euler", frame=f)

        # Head stabilizes
        pb["Head"].rotation_euler = (-0.02, 0.0, s * 0.04)
        pb["Head"].keyframe_insert("rotation_euler", frame=f)

        # Legs: stride + knee bend on swing phase
        for side, sign in [("L", 1.0), ("R", -1.0)]:
            leg_ph = ph if side == "L" else (ph + math.pi)
            swing = math.sin(leg_ph)
            knee_bend = max(0.0, -math.cos(leg_ph)) * 0.62 + 0.06
            pb[f"Thigh.{side}"].rotation_euler = (swing * 0.42, 0.0, 0.0)
            pb[f"Thigh.{side}"].keyframe_insert("rotation_euler", frame=f)
            pb[f"Shin.{side}"].rotation_euler = (-knee_bend, 0.0, 0.0)
            pb[f"Shin.{side}"].keyframe_insert("rotation_euler", frame=f)
            pb[f"Foot.{side}"].rotation_euler = (knee_bend * 0.35 - swing * 0.14, 0.0, 0.0)
            pb[f"Foot.{side}"].keyframe_insert("rotation_euler", frame=f)

            # Arms swing opposite to same-side leg
            arm_swing = -swing
            pb[f"UpperArm.{side}"].rotation_euler = (arm_swing * 0.32, 0.0, 0.0)
            pb[f"UpperArm.{side}"].keyframe_insert("rotation_euler", frame=f)
            pb[f"Forearm.{side}"].rotation_euler = (max(0.08, arm_swing * 0.25 + 0.16), 0.0, 0.0)
            pb[f"Forearm.{side}"].keyframe_insert("rotation_euler", frame=f)

    bpy.ops.object.mode_set(mode="OBJECT")


def build_and_export_character(filename, mesh_name, rigged, anim_kind, palette, build_scale=1.0, hair_style=0, wear_ppe=True, hold_clipboard=False):
    clear_scene()
    mats = build_character_materials(**palette)
    arm_obj = create_human_armature("Foreman", hold_clipboard=hold_clipboard) if rigged else None

    mesh = bpy.data.meshes.new(mesh_name)
    for m in mats:
        mesh.materials.append(m)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    wlist = []

    w_head = {"Head": 1.0} if rigged else {}
    add_anatomical_head(bm, uv, wlist, w_head, hair_style=hair_style, wear_helmet=wear_ppe, wear_glasses=wear_ppe)
    add_anatomical_body(
        bm, uv, wlist,
        rig_mode=rigged,
        build_scale=build_scale,
        wear_vest=wear_ppe,
        wear_boots=wear_ppe,
        wear_gloves=(wear_ppe and not hold_clipboard),
        hold_clipboard=hold_clipboard,
    )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.ensure_lookup_table()
    vweights = {v.index: wd for v, wd in wlist}
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(mesh_name, mesh)
    bpy.context.collection.objects.link(obj)

    if rigged and arm_obj is not None:
        obj.parent = arm_obj
        mod = obj.modifiers.new("Armature", "ARMATURE")
        mod.object = arm_obj
        vgroups = {}
        for v_idx, wd in vweights.items():
            for bname, val in wd.items():
                if val <= 0.0:
                    continue
                vg = vgroups.get(bname)
                if vg is None:
                    vg = obj.vertex_groups.new(name=bname)
                    vgroups[bname] = vg
                vg.add([v_idx], val, "REPLACE")
        if anim_kind == "Survey":
            animate_survey(arm_obj)
        elif anim_kind == "Walk":
            animate_walk(arm_obj)

    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_animations=rigged,
        export_skins=rigged,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"Exported {filename}: verts={len(mesh.vertices)} polys={len(mesh.polygons)} actions={[a.name for a in bpy.data.actions]}")


def main():
    export_eyewear_variants()
    export_visitor_gloves()

    # VisitorBase (no PPE worn; aligns with VisitorHelmet/Vest/Boots/Glasses/Gloves/Harness/Mask/Earplugs)
    build_and_export_character(
        "VisitorBase.glb",
        "VisitorBase",
        rigged=False,
        anim_kind=None,
        palette=dict(
            skin_hex=(0.75, 0.50, 0.35),
            shirt_col=(0.24, 0.36, 0.48),
            vest_col=(0.82, 0.16, 0.04),
            helmet_col=(0.95, 0.62, 0.08),
            pants_col=(0.15, 0.20, 0.27),
            hair_col=(0.06, 0.045, 0.035),
            boots_col=(0.18, 0.15, 0.13),
        ),
        build_scale=1.0,
        hair_style=0,
        wear_ppe=False,
        hold_clipboard=False,
    )

    # Worker.glb (Engineer / SafetyOfficer / Surveyor — keeps Helmet, Shirt, Vest, Skin names + Survey action)
    build_and_export_character(
        "Worker.glb",
        "Crew",
        rigged=True,
        anim_kind="Survey",
        palette=dict(
            skin_hex=(0.75, 0.50, 0.35),
            shirt_col=(0.56, 0.72, 0.85),
            vest_col=(0.88, 0.38, 0.06),
            helmet_col=(0.98, 0.62, 0.08),
            pants_col=(0.16, 0.22, 0.30),
            hair_col=(0.05, 0.04, 0.03),
            boots_col=(0.22, 0.14, 0.09),
        ),
        build_scale=1.0,
        hair_style=0,
        wear_ppe=True,
        hold_clipboard=True,
    )

    # Walker.glb (patrolling site worker 1)
    build_and_export_character(
        "Walker.glb",
        "Crew",
        rigged=True,
        anim_kind="Walk",
        palette=dict(
            skin_hex=(0.66, 0.40, 0.26),
            shirt_col=(0.22, 0.34, 0.46),
            vest_col=(0.85, 0.20, 0.05),
            helmet_col=(0.05, 0.38, 0.76),
            pants_col=(0.14, 0.20, 0.28),
            hair_col=(0.05, 0.04, 0.035),
            boots_col=(0.20, 0.13, 0.08),
        ),
        build_scale=0.98,
        hair_style=1,
        wear_ppe=True,
        hold_clipboard=False,
    )

    # WalkerAlt.glb (patrolling site worker 2 — broader build, distinct uniform & skin tone)
    build_and_export_character(
        "WalkerAlt.glb",
        "Crew",
        rigged=True,
        anim_kind="Walk",
        palette=dict(
            skin_hex=(0.54, 0.31, 0.20),
            shirt_col=(0.30, 0.42, 0.36),
            vest_col=(0.74, 0.86, 0.16),
            helmet_col=(0.96, 0.72, 0.10),
            pants_col=(0.24, 0.22, 0.19),
            hair_col=(0.07, 0.05, 0.04),
            boots_col=(0.16, 0.12, 0.09),
        ),
        build_scale=1.04,
        hair_style=2,
        wear_ppe=True,
        hold_clipboard=False,
    )


    # Relief.glb (replacement shift worker — distinct build, darker skin tone, Surveying clipboard)
    build_and_export_character(
        "Relief.glb",
        "Crew",
        rigged=True,
        anim_kind="Survey",
        palette=dict(
            skin_hex=(0.60, 0.36, 0.24),
            shirt_col=(0.32, 0.44, 0.40),
            vest_col=(0.76, 0.86, 0.18),
            helmet_col=(0.95, 0.52, 0.10),
            pants_col=(0.20, 0.23, 0.27),
            hair_col=(0.06, 0.05, 0.04),
            boots_col=(0.18, 0.12, 0.08),
        ),
        build_scale=1.03,
        hair_style=2,
        wear_ppe=True,
        hold_clipboard=True,
    )


if __name__ == "__main__":
    main()
