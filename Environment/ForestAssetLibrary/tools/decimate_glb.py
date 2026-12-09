"""Write lighter GLBs: quadric-decimate each primitive, keep materials and images."""
from __future__ import annotations

import struct
from pathlib import Path

import numpy as np
from fast_simplification import simplify
from PIL import Image
from pygltflib import GLTF2

COMP_FLOAT = 5126
COMP_USHORT = 5123
COMP_UINT = 5125
TYPE_SCALAR = "SCALAR"
TYPE_VEC2 = "VEC2"
TYPE_VEC3 = "VEC3"


def _align(buf: bytearray, n: int = 4) -> None:
    while len(buf) % n:
        buf.append(0)


def _read_acc(gltf: GLTF2, blob: bytes, idx: int) -> np.ndarray:
    acc = gltf.accessors[idx]
    bv = gltf.bufferViews[acc.bufferView]
    start = bv.byteOffset + (acc.byteOffset or 0)
    n = acc.count
    comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc.type]
    if acc.componentType == COMP_FLOAT:
        dt = np.float32
    elif acc.componentType == COMP_USHORT:
        dt = np.uint16
    elif acc.componentType == COMP_UINT:
        dt = np.uint32
    else:
        raise RuntimeError(f"component {acc.componentType}")
    stride = bv.byteStride or (np.dtype(dt).itemsize * comps)
    if stride == np.dtype(dt).itemsize * comps:
        arr = np.frombuffer(blob, dtype=dt, count=n * comps, offset=start).reshape(n, comps).copy()
    else:
        rows = []
        for i in range(n):
            off = start + i * stride
            rows.append(np.frombuffer(blob, dtype=dt, count=comps, offset=off))
        arr = np.stack(rows)
    return arr


def _nearest(old: np.ndarray, new: np.ndarray) -> np.ndarray:
    bmin = old.min(axis=0)
    extent = np.maximum(old.max(axis=0) - bmin, 1e-8)
    cell = float(extent.max()) / 48.0
    buckets: dict[tuple[int, int, int], list[int]] = {}
    keys = np.floor((old - bmin) / cell).astype(np.int32)
    for i, key in enumerate(keys):
        buckets.setdefault((int(key[0]), int(key[1]), int(key[2])), []).append(i)
    out = np.empty(len(new), np.int32)
    nkeys = np.floor((new - bmin) / cell).astype(np.int32)
    for j, p in enumerate(new):
        base = nkeys[j]
        best_i = -1
        best_d = 1e30
        for dz in range(-2, 3):
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    cand = buckets.get((int(base[0] + dx), int(base[1] + dy), int(base[2] + dz)))
                    if not cand:
                        continue
                    pts = old[cand]
                    d = np.sum((pts - p) ** 2, axis=1)
                    k = int(np.argmin(d))
                    if d[k] < best_d:
                        best_d = float(d[k])
                        best_i = cand[k]
        if best_i < 0:
            best_i = int(np.argmin(np.sum((old - p) ** 2, axis=1)))
        out[j] = best_i
    return out


def _append(buf: bytearray, data: bytes) -> int:
    _align(buf)
    off = len(buf)
    buf.extend(data)
    return off


def decimate(src: Path, dest: Path, reduction: float, keep_above: int = 14000) -> None:
    gltf = GLTF2().load(str(src))
    blob = gltf.binary_blob()
    new_blob = bytearray(blob)
    made = 0
    for mesh in gltf.meshes:
        for prim in mesh.primitives:
            if prim.mode not in (4, None):
                continue
            pos = _read_acc(gltf, blob, prim.attributes.POSITION).astype(np.float64)
            tris = _read_acc(gltf, blob, prim.indices).reshape(-1, 3).astype(np.int32)
            if len(tris) < 80:
                continue
            name = (mesh.name or "").lower()
            local_reduction = reduction
            if "fol" in name or "leaf" in name:
                local_reduction = min(reduction, 0.45)
            elif "bark" in name and len(tris) > 20000:
                local_reduction = 0.992
            target = max(80, int(len(tris) * (1.0 - local_reduction)))
            if target >= len(tris) - 4:
                continue
            try:
                new_pos, new_tris = simplify(pos, tris, target_count=target, agg=4.0)
            except Exception as exc:
                print("  skip", mesh.name, exc)
                continue
            new_pos = np.asarray(new_pos, np.float32)
            new_tris = np.asarray(new_tris, np.int32)
            if len(new_tris) < 8:
                continue
            if len(new_tris) > keep_above:
                print(f"  keep original {mesh.name}: still {len(new_tris)} tris")
                continue
            mapping = _nearest(pos.astype(np.float32), new_pos)
            v0 = new_pos[new_tris[:, 0]]
            v1 = new_pos[new_tris[:, 1]]
            v2 = new_pos[new_tris[:, 2]]
            face_n = np.cross(v1 - v0, v2 - v0)
            normal = np.zeros_like(new_pos)
            for k in range(3):
                np.add.at(normal, new_tris[:, k], face_n)
            length = np.linalg.norm(normal, axis=1, keepdims=True)
            normal = (normal / np.maximum(length, 1e-8)).astype(np.float32)
            uv = None
            if prim.attributes.TEXCOORD_0 is not None:
                uv = _read_acc(gltf, blob, prim.attributes.TEXCOORD_0).astype(np.float32)[mapping]
            index_dt = np.uint16 if len(new_pos) <= 65535 else np.uint32
            views = {}

            def add_view(arr: np.ndarray) -> int:
                raw = np.ascontiguousarray(arr).tobytes()
                off = _append(new_blob, raw)
                bv_i = len(gltf.bufferViews)
                from pygltflib import BufferView
                gltf.bufferViews.append(BufferView(buffer=0, byteOffset=off, byteLength=len(raw)))
                return bv_i

            from pygltflib import Accessor
            pos_bv = add_view(new_pos)
            pos_acc = len(gltf.accessors)
            gltf.accessors.append(Accessor(
                bufferView=pos_bv, componentType=COMP_FLOAT, count=len(new_pos), type=TYPE_VEC3,
                min=new_pos.min(0).tolist(), max=new_pos.max(0).tolist(),
            ))
            prim.attributes.POSITION = pos_acc
            if prim.attributes.NORMAL is not None or True:
                n_bv = add_view(normal)
                prim.attributes.NORMAL = len(gltf.accessors)
                gltf.accessors.append(Accessor(bufferView=n_bv, componentType=COMP_FLOAT, count=len(normal), type=TYPE_VEC3))
            if uv is not None:
                u_bv = add_view(uv)
                prim.attributes.TEXCOORD_0 = len(gltf.accessors)
                gltf.accessors.append(Accessor(bufferView=u_bv, componentType=COMP_FLOAT, count=len(uv), type=TYPE_VEC2))
            i_bv = add_view(new_tris.astype(index_dt))
            prim.indices = len(gltf.accessors)
            gltf.accessors.append(Accessor(
                bufferView=i_bv,
                componentType=COMP_USHORT if index_dt == np.uint16 else COMP_UINT,
                count=int(new_tris.size),
                type=TYPE_SCALAR,
            ))
            made += 1
            print(f"  {mesh.name}: {len(tris)} -> {len(new_tris)} tris")
    gltf.buffers[0].byteLength = len(new_blob)
    gltf.set_binary_blob(bytes(new_blob))
    dest.parent.mkdir(parents=True, exist_ok=True)
    gltf.save_binary(str(dest))
    print("wrote", dest.name, dest.stat().st_size, "prims", made)


def shrink_pngs(root: Path, max_size: int) -> int:
    n = 0
    for path in root.rglob("*.png"):
        try:
            img = Image.open(path)
        except Exception:
            continue
        w, h = img.size
        if max(w, h) <= max_size:
            continue
        scale = max_size / float(max(w, h))
        img = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
        img.save(path, "PNG", optimize=True)
        n += 1
    return n


def main() -> None:
    base = Path(r"C:\Users\magic\OneDrive\Dokumenty\skinwalker\Environment\ForestAssetLibrary")
    jobs = [
        (base / "Trees/NorwaySpruce/source/spruce_7m_forest.glb", 0.72),
        (base / "Trees/NorwaySpruce/source/spruce_6m_juvenile.glb", 0.70),
        (base / "Trees/NorwaySpruce/source/spruce_14m_damaged.glb", 0.68),
        (base / "Trees/NorwaySpruce/source/spruce_27m_old.glb", 0.62),
        (base / "Trees/NorwaySpruce/source/spruce_maxwell_sapling.glb", 0.45),
        (base / "Vegetation/Bushes/photorealistic_bush.glb", 0.75),
    ]
    for src, red in jobs:
        dest = src.with_name(src.stem + "_lite.glb")
        print("==", src.name, "reduction", red)
        decimate(src, dest, red)


if __name__ == "__main__":
    main()
