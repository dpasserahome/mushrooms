"""Creates simplified copies of the mushroom models without changing the originals.

Each simplified model is saved as `fungus_XX_low.gltf` (+ `.bin`) next to the
original `fungus_XX.glb`, and points directly at the existing extracted texture
files (`fungus_XX_0.jpg`, `_1.png`, `_2.png`) so no textures are duplicated.

Run from the repo root:
    /opt/homebrew/bin/blender --background --python game/tools/simplify_mushrooms.py -- --triangles=1000
"""

import json
import os
import struct
import sys

import bmesh
import bpy

MODELS_DIR = os.path.abspath("game/art/fungus")
MUSHROOMS = ["fungus_01", "fungus_02", "fungus_03"]
DEFAULT_TRIANGLES = 1000


def parse_target_triangles() -> int:
    if "--" in sys.argv:
        for arg in sys.argv[sys.argv.index("--") + 1 :]:
            if arg.startswith("--triangles="):
                return max(50, int(arg.split("=", 1)[1]))
    return DEFAULT_TRIANGLES


def read_glb_json(glb_path: str) -> dict:
    with open(glb_path, "rb") as f:
        magic, _version, _length = struct.unpack("<4sII", f.read(12))
        if magic != b"glTF":
            raise ValueError(f"Not a valid GLB file: {glb_path}")
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        if chunk_type != b"JSON":
            raise ValueError(f"Missing JSON chunk in {glb_path}")
        return json.loads(f.read(chunk_len).decode("utf-8"))


def build_shared_images(stem: str, orig_images: list[dict]) -> list[dict]:
    ext_by_mime = {
        "image/jpeg": ".jpg",
        "image/png": ".png",
        "image/webp": ".webp",
    }
    images = []
    for idx, img in enumerate(orig_images):
        ext = ext_by_mime.get(img.get("mimeType", ""), ".png")
        filename = f"{stem}_{idx}{ext}"
        full_path = os.path.join(MODELS_DIR, filename)
        if not os.path.exists(full_path):
            raise FileNotFoundError(f"Expected extracted texture not found: {full_path}")
        images.append({"uri": filename})
    return images


def simplify_one(stem: str, target_triangles: int) -> None:
    src_glb = os.path.join(MODELS_DIR, f"{stem}.glb")
    out_gltf = os.path.join(MODELS_DIR, f"{stem}_low.gltf")

    orig_json = read_glb_json(src_glb)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src_glb)

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    if not mesh_objs:
        raise RuntimeError(f"No mesh objects found in {src_glb}")

    total_before = 0
    total_after = 0
    for obj in mesh_objs:
        obj.data.calc_loop_triangles()
        orig_tris = len(obj.data.loop_triangles)
        total_before += orig_tris

        # glTF splits vertices along UV seams; weld coincident vertices first
        # (UVs stay intact on face corners) so Decimate does not tear seams open.
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.validate()

        ratio = min(1.0, target_triangles / max(1, orig_tris))
        mod = obj.modifiers.new(name="Decimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True

        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.modifier_apply(modifier=mod.name)

        # Clear stale split normals from the original mesh so smooth shading takes effect cleanly.
        if obj.data.has_custom_normals:
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.validate()
        obj.data.update()

        obj.data.calc_loop_triangles()
        total_after += len(obj.data.loop_triangles)

    bpy.ops.export_scene.gltf(
        filepath=out_gltf,
        export_format="GLTF_SEPARATE",
        export_image_format="NONE",
    )

    # Restore exact material, texture and sampler definitions from the original GLB,
    # pointing at the existing extracted texture files in game/art/fungus/.
    with open(out_gltf, "r", encoding="utf-8") as f:
        gltf = json.load(f)

    gltf["materials"] = orig_json["materials"]
    gltf["textures"] = orig_json["textures"]
    if "samplers" in orig_json:
        gltf["samplers"] = orig_json["samplers"]
    gltf["images"] = build_shared_images(stem, orig_json["images"])

    with open(out_gltf, "w", encoding="utf-8") as f:
        json.dump(gltf, f, indent=2)
        f.write("\n")

    bin_path = os.path.join(MODELS_DIR, f"{stem}_low.bin")
    size_kb = (os.path.getsize(out_gltf) + os.path.getsize(bin_path)) / 1024.0
    print(f"{stem}: {total_before} -> {total_after} triangles ({size_kb:.1f} KB)")


def main() -> None:
    target = parse_target_triangles()
    print(f"Simplifying mushrooms to ~{target} triangles each...")
    for stem in MUSHROOMS:
        simplify_one(stem, target)


if __name__ == "__main__":
    main()
