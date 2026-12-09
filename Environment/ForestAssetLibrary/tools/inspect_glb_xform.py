import json, struct
from pathlib import Path

p = Path(r"C:\Users\magic\Downloads\realistic_hd_norway_spruce_243.glb")
data = p.read_bytes()
chunk_len = struct.unpack_from("<I", data, 12)[0]
g = json.loads(data[20:20+chunk_len])
for i, n in enumerate(g["nodes"]):
    print(i, n.get("name"), "t", n.get("translation"), "r", n.get("rotation"), "s", n.get("scale"), "mesh", n.get("mesh"))
