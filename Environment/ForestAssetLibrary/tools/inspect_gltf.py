import json
from pathlib import Path

root = Path(r"C:\Users\magic\OneDrive\Dokumenty\skinwalker\Environment\ForestAssetLibrary")
for gltf in root.rglob("*.gltf"):
    data = json.loads(gltf.read_text(encoding="utf-8"))
    nodes = data.get("nodes", [])
    meshes = data.get("meshes", [])
    prims = sum(len(m.get("primitives", [])) for m in meshes)
    print(gltf.relative_to(root), "nodes", len(nodes), "meshes", len(meshes), "prims", prims)
    for i, n in enumerate(nodes[:8]):
        print(" ", i, {k: n.get(k) for k in ("name", "mesh", "translation", "rotation", "scale", "children") if k in n})
    print()
