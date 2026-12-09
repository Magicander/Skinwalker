import json
import struct
from pathlib import Path

files = [
    r"C:\Users\magic\Downloads\realistic_hd_maxwells_norway_spruce_110.glb",
    r"C:\Users\magic\Downloads\realistic_hd_norway_spruce_1743.glb",
    r"C:\Users\magic\Downloads\realistic_hd_norway_spruce_243.glb",
    r"C:\Users\magic\Downloads\realistic_hd_norway_spruce_2543.glb",
    r"C:\Users\magic\Downloads\realistic_hd_norway_spruce_3443.glb",
]


def read_glb_json(path: Path) -> dict:
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF"
    chunk_len, chunk_type = struct.unpack_from("<I4s", data, 12)
    json_bytes = data[20:20 + chunk_len]
    return json.loads(json_bytes)


for f in files:
    p = Path(f)
    g = read_glb_json(p)
    nodes = g.get("nodes", [])
    meshes = g.get("meshes", [])
    scenes = g.get("scenes", [])
    print("=" * 60)
    print(p.name, "bytes", p.stat().st_size)
    print("nodes", len(nodes), "meshes", len(meshes), "materials", len(g.get("materials", [])), "textures", len(g.get("textures", [])))
    print("scenes", scenes)
    for i, n in enumerate(nodes[:20]):
        keys = {k: n.get(k) for k in ("name", "mesh", "translation", "rotation", "scale", "children") if k in n}
        print(" node", i, keys)
    for i, m in enumerate(meshes[:12]):
        prims = m.get("primitives", [])
        print(" mesh", i, m.get("name"), "prims", len(prims), "mode", [p.get("mode") for p in prims])
    extras = g.get("extras") or g.get("asset", {}).get("extras")
    if extras:
        print(" extras", extras)
    print(" asset", g.get("asset"))
