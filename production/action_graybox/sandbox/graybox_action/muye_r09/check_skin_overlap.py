"""Blender -b -t 2 -P check_skin_overlap.py -- <replay directories with --skin-audit>."""
import csv
import json
from pathlib import Path
import struct
import sys

from mathutils.bvhtree import BVHTree
import numpy as np


with Path(__file__).with_name("muye_r09.glb").open("rb") as f:
    f.seek(12)
    size, tag = struct.unpack("<II", f.read(8))
    gltf = json.loads(f.read(size))
    f.read(8)
    buf = f.read()


def array(idx):
    a = gltf["accessors"][idx]
    view = gltf["bufferViews"][a["bufferView"]]
    assert "byteStride" not in view
    kind = {5126: "<f4", 5121: "u1", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(buf[start:start + view["byteLength"]], kind).reshape(a["count"], -1)


prim = gltf["meshes"][0]["primitives"][0]
attrs = prim["attributes"]
vertices = array(attrs["POSITION"])
faces = array(prim["indices"]).reshape(-1, 3)
joints = array(attrs["JOINTS_0"])
weights = array(attrs["WEIGHTS_0"])
names = [gltf["nodes"][j]["name"] for j in gltf["skins"][0]["joints"]]
primary = joints[np.arange(len(vertices)), weights.argmax(axis=1)]
hand = ("hand.", "thumb_", "index_", "middle_", "ring_", "pinky_")
clothing = ("pelvis", "spine_", "chest", "thigh.", "cloak_", "tie_", "shin.")


def region(prefixes, suffix=""):
    match = np.array([n.startswith(prefixes) and n.endswith(suffix) for n in names])
    return faces[match[primary[faces]].all(axis=1)]


groups = [region(hand, side) for side in (".L", ".R")] + [region(clothing)]
indices, inverse = np.unique(np.concatenate(groups).ravel(), return_inverse=True)
lf, rf, body = np.split(inverse.reshape(-1, 3), [len(groups[0]), len(groups[0])+len(groups[1])])
pos = np.column_stack((vertices[indices], np.ones(len(indices), np.float32)))
weighted = weights[indices, :, None] * pos[:, None, :]
bones = joints[indices]
body_idx = np.unique(body)


def tree(points, tris):
    ids, remap = np.unique(tris.ravel(), return_inverse=True)
    return BVHTree.FromPolygons(points[ids].tolist(), remap.reshape(-1, 3).tolist(), all_triangles=True)


def count(points, tris):
    # Reject distant garment triangles before building the two exact triangle trees.
    palm = points[tris]
    low, high = palm.min(axis=(0, 1)), palm.max(axis=(0, 1))
    xyz = points[body_idx]
    outside = np.zeros(len(points), dtype=np.uint8)
    outside[body_idx] = ((xyz < low) @ np.array([1, 2, 4], np.uint8)
                         + (xyz > high) @ np.array([8, 16, 32], np.uint8))
    near = body[np.bitwise_and.reduce(outside[body], axis=1) == 0]
    if not len(near):
        return 0
    return len(tree(points, tris).overlap(tree(points, near)))


for folder in map(Path, sys.argv[sys.argv.index("--")+1:]):
    with (folder / "skin.bin").open("rb") as f:
        order = f.readline().decode().strip().split(",")
        poses = np.frombuffer(f.read(), "<f4").reshape(-1, len(order), 4, 3)
    lookup = [order.index(name) for name in names]
    with (folder / "gait.csv").open() as f:
        steps = list(csv.DictReader(f))
    assert len(poses) == len(steps)
    hits = []
    with (folder / "overlap.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["tick", "state", "left_pairs", "right_pairs"])
        for data, step in zip(poses, steps):
            points = np.einsum("ijk,ijkl->il", weighted, data[lookup][bones])
            pairs = [count(points, x) for x in (lf, rf)]
            writer.writerow([step["tick"], step["state"], *pairs])
            if sum(pairs):
                hits.append((int(step["tick"]), *pairs))
    print(folder.name, len(hits), "/", len(steps), "overlap frames", hits[:3],
          "worst", max(hits, key=lambda h: sum(h[1:]), default=None), flush=True)
