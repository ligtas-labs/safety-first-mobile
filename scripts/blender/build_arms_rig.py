"""Wrap fitted 3D safety gloves (GlovesMesh) directly over the original ArmsMesh in
assets/hands/arms_rig.glb without replacing or thinning the original first-person hands.

Preserves the exact ArmsRig 52-bone armature, original ArmsMesh geometry/weights, and
both `relax` and `push.R` animations.
"""

import os
import sys
import bpy
import bmesh

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DEFAULT_ARMS_GLB = os.path.join(REPO, "assets", "hands", "arms_rig.glb")


def make_mat(name, color, roughness=0.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_gloves_over_original(in_glb: str, out_glb: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=in_glb)

    arm = bpy.data.objects["ArmsRig"]
    arms_obj = bpy.data.objects["ArmsMesh"]

    # Remove any previous GlovesMesh or unused Icosphere, keeping ArmsMesh intact.
    for extra_name in ("GlovesMesh", "Icosphere"):
        extra = bpy.data.objects.get(extra_name)
        if extra:
            mesh_data = extra.data
            bpy.data.objects.remove(extra, do_unlink=True)
            if mesh_data and mesh_data.users == 0:
                bpy.data.meshes.remove(mesh_data)

    gloves_mesh = arms_obj.data.copy()
    gloves_mesh.name = "GlovesMesh"
    gloves_obj = bpy.data.objects.new("GlovesMesh", gloves_mesh)
    bpy.context.collection.objects.link(gloves_obj)
    gloves_obj.parent = arm
    gloves_obj.matrix_local = arms_obj.matrix_local.copy()
    for vg in arms_obj.vertex_groups:
        gloves_obj.vertex_groups.new(name=vg.name)
    mod = gloves_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm

    gloves_mesh.materials.clear()
    gloves_mesh.materials.append(make_mat("GloveFabric", (0.18, 0.21, 0.25), roughness=0.88))
    gloves_mesh.materials.append(make_mat("GloveGrip", (0.86, 0.41, 0.07), roughness=0.62))

    vg_idx_to_name = {vg.index: vg.name for vg in arms_obj.vertex_groups}

    bm = bmesh.new()
    bm.from_mesh(gloves_mesh)
    dvert_lay = bm.verts.layers.deform.verify()

    for side in ("L", "R"):
        fa = arm.data.bones[f"forearm.{side}"]
        hd = arm.data.bones[f"hand.{side}"]
        fa_dir = (fa.tail_local - fa.head_local).normalized()
        plane_co = hd.head_local - fa_dir * 0.042
        side_verts = [v for v in bm.verts if (v.co.x > 0 if side == "L" else v.co.x < 0)]
        side_vset = set(side_verts)
        side_edges = [e for e in bm.edges if e.verts[0] in side_vset or e.verts[1] in side_vset]
        side_faces = [f for f in bm.faces if any(v in side_vset for v in f.verts)]
        bmesh.ops.bisect_plane(
            bm,
            geom=side_verts + side_edges + side_faces,
            dist=0.0005,
            plane_co=plane_co,
            plane_no=fa_dir,
            clear_inner=True,
            clear_outer=False,
        )

    bm.normal_update()

    side_info = {}
    for side in ("L", "R"):
        hd_h = arm.data.bones[f"hand.{side}"].head_local.copy()
        knuckle_mid = (
            arm.data.bones[f"f_middle.01.{side}"].head_local
            + arm.data.bones[f"f_ring.01.{side}"].head_local
        ) * 0.5
        hand_axis = (knuckle_mid - hd_h).normalized()
        idx_to_pnk = (
            arm.data.bones[f"f_pinky.01.{side}"].head_local
            - arm.data.bones[f"f_index.01.{side}"].head_local
        ).normalized()
        dorsal = idx_to_pnk.cross(hand_axis).normalized()
        if dorsal.z < 0:
            dorsal = -dorsal
        fa = arm.data.bones[f"forearm.{side}"]
        fa_dir = (fa.tail_local - fa.head_local).normalized()
        side_info[side] = (hd_h, hand_axis, dorsal, fa_dir)

    cuff_edges = [e for e in bm.edges if e.is_boundary]
    cuff_verts = {v for e in cuff_edges for v in e.verts}

    offsets = {}
    for v in bm.verts:
        side = "L" if v.co.x >= 0 else "R"
        hd_h, _, _, fa_dir = side_info[side]
        dvert = v[dvert_lay]
        finger_w = sum(
            w for idx, w in dvert.items()
            if vg_idx_to_name.get(idx, "").startswith(("f_", "thumb."))
        )
        proj = (v.co - hd_h).dot(fa_dir)
        thick = 0.0048 if (v in cuff_verts or proj < -0.025) else (0.0036 if finger_w > 0.35 else 0.0040)
        offsets[v] = v.normal.normalized() * thick

    for v, off in offsets.items():
        v.co += off

    if cuff_edges:
        res = bmesh.ops.extrude_edge_only(bm, edges=cuff_edges)
        new_verts = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
        new_faces = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
        for nv in new_verts:
            side = "L" if nv.co.x >= 0 else "R"
            hd_h, _, _, fa_dir = side_info[side]
            proj = (nv.co - hd_h).dot(fa_dir)
            radial = nv.co - (hd_h + fa_dir * proj)
            if radial.length > 1e-5:
                nv.co -= radial.normalized() * 0.0038
        for nf in new_faces:
            nf.material_index = 0
            nf.smooth = True

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()

    for f in bm.faces:
        fc = f.calc_center_median()
        side = "L" if fc.x >= 0 else "R"
        hd_h, hand_axis, dorsal, _ = side_info[side]
        finger_w = sum(
            sum(w for idx, w in v[dvert_lay].items() if vg_idx_to_name.get(idx, "").startswith(("f_", "thumb.")))
            for v in f.verts
        ) / max(1, len(f.verts))
        proj_hand = (fc - hd_h).dot(hand_axis)
        if finger_w > 0.25 or (proj_hand > 0.015 and f.normal.dot(dorsal) < -0.10):
            f.material_index = 1
        else:
            f.material_index = 0
        f.smooth = True

    bm.to_mesh(gloves_mesh)
    bm.free()

    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=False,
        export_apply=False,
        export_animations=True,
        export_skins=True,
        export_materials="EXPORT",
    )


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    src = argv[0] if len(argv) >= 1 else DEFAULT_ARMS_GLB
    dst = argv[1] if len(argv) >= 2 else DEFAULT_ARMS_GLB
    build_gloves_over_original(src, dst)
