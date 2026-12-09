"""Download CC0 forest textures and photoreal props, then pack Terrain3D sets."""
from __future__ import annotations

import json
import sys
import zipfile
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image as PILImage

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT.parents[1]
SRC = ROOT / "_source"
TEXTURE_SRC = SRC / "textures"
MODEL_SRC = SRC / "models"

AMBIENTCG = [
    # id, folder under Textures/, label, tile_m
    ("Ground037", "ForestFloor", "Pine-needle forest floor", 2.0),
    ("Ground033", "Ground", "Dark organic soil", 2.0),
    ("Ground048", "Mud", "Damp packed earth / mud", 2.0),
    ("Moss001", "Moss", "Feather moss ground", 1.0),
    ("Grass001", "Grass", "Natural grass", 2.0),
    ("Rock023", "Rocks", "Wet granite / cliff rock", 4.0),
    ("Rock030", "Rocks", "Mossy stone", 2.0),
    ("Snow001", "Snow", "Forest snow patch", 2.0),
]

POLYHAVEN_MODELS = [
    ("fern_02", "Vegetation/Ferns", "Fern 02"),
    ("rock_moss_set_01", "Rocks/Medium", "Mossy rock set 01"),
    ("rock_moss_set_02", "Rocks/Large", "Mossy rock set 02"),
    ("rock_07", "Rocks/Small", "Rock 07"),
    ("rock_09", "Rocks/Small", "Rock 09"),
    ("tree_stump_01", "Debris/Logs", "Tree stump 01"),
    ("tree_stump_02", "Debris/Logs", "Tree stump 02"),
    ("dry_branches_medium_01", "Debris/Branches", "Dry branches medium"),
    ("dead_tree_trunk", "Trees/FallenTrees", "Dead tree trunk"),
    ("shrub_03", "Vegetation/Bushes", "Shrub 03"),
    ("shrub_02", "Vegetation/Bushes", "Shrub 02"),
    ("moss_01", "Vegetation/Moss", "Moss clump 01"),
]


def fetch(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 1024:
        print("skip", dest.name)
        return
    print("GET", url)
    req = Request(url, headers={"User-Agent": "SkinwalkerForestLibrary/1.0"})
    with urlopen(req, timeout=180) as resp:
        data = resp.read()
    dest.write_bytes(data)
    print(" wrote", dest, dest.stat().st_size)


def find_map(folder: Path, *needles: str) -> Path | None:
    files = list(folder.rglob("*"))
    for needle in needles:
        for f in files:
            if f.is_file() and needle.lower() in f.name.lower() and f.suffix.lower() in {".jpg", ".jpeg", ".png", ".tga"}:
                return f
    return None


def unpack_acg(zip_path: Path, dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(dest)


def main() -> int:
    sys.path.insert(0, str(Path(__file__).parent))
    from pack_terrain3d import pack_albedo_height, pack_normal_ao_rough, write_godot_import

    for folder in [
        ROOT / "Textures" / "Ground",
        ROOT / "Textures" / "Grass",
        ROOT / "Textures" / "Moss",
        ROOT / "Textures" / "Mud",
        ROOT / "Textures" / "Rocks",
        ROOT / "Textures" / "ForestFloor",
        ROOT / "Textures" / "Snow",
        ROOT / "PackedTerrainTextures" / "AlbedoHeight",
        ROOT / "PackedTerrainTextures" / "NormalAO_Roughness",
        ROOT / "Trees" / "NorwaySpruce",
        ROOT / "Trees" / "DeadTrees",
        ROOT / "Trees" / "FallenTrees",
        ROOT / "Vegetation" / "Grass",
        ROOT / "Vegetation" / "Ferns",
        ROOT / "Vegetation" / "Bushes",
        ROOT / "Vegetation" / "Moss",
        ROOT / "Vegetation" / "SmallPlants",
        ROOT / "Rocks" / "Small",
        ROOT / "Rocks" / "Medium",
        ROOT / "Rocks" / "Large",
        ROOT / "Debris" / "Branches",
        ROOT / "Debris" / "Logs",
        ROOT / "Debris" / "PineNeedles",
        ROOT / "Materials",
        ROOT / "Terrain3D",
        ROOT / "Documentation",
        ROOT / "Previews",
        ROOT / "LicenseRecords",
        TEXTURE_SRC,
        MODEL_SRC,
    ]:
        folder.mkdir(parents=True, exist_ok=True)

    licenses = []
    packed = []

    for asset_id, category, label, tile_m in AMBIENTCG:
        zip_name = f"{asset_id}_2K-JPG.zip"
        zip_path = TEXTURE_SRC / zip_name
        fetch(f"https://ambientcg.com/get?file={zip_name}", zip_path)
        extract = TEXTURE_SRC / asset_id
        if not extract.exists() or not any(extract.rglob("*")):
            unpack_acg(zip_path, extract)
        albedo = find_map(extract, "Color", "Diffuse", "Albedo")
        height = find_map(extract, "Displacement", "Height")
        normal = find_map(extract, "NormalGL", "Normal")
        rough = find_map(extract, "Roughness")
        ao = find_map(extract, "AmbientOcclusion", "AO")
        if albedo is None:
            print("MISSING albedo", asset_id)
            continue
        src_dir = ROOT / "Textures" / category / asset_id
        src_dir.mkdir(parents=True, exist_ok=True)
        for src, name in ((albedo, "albedo"), (height, "height"), (normal, "normal_gl"), (rough, "roughness"), (ao, "ao")):
            if src is None:
                continue
            dest = src_dir / f"{name}{src.suffix.lower()}"
            if not dest.exists():
                dest.write_bytes(src.read_bytes())
        alb_out = ROOT / "PackedTerrainTextures" / "AlbedoHeight" / f"{asset_id}_AlbedoHeight.png"
        nrm_out = ROOT / "PackedTerrainTextures" / "NormalAO_Roughness" / f"{asset_id}_NormalAORoughness.png"
        pack_albedo_height(albedo, height, alb_out, 2048)
        if normal is not None:
            pack_normal_ao_rough(normal, rough, ao, nrm_out, 2048, invert_green=False)
        write_godot_import(alb_out)
        if nrm_out.exists():
            write_godot_import(nrm_out)
        preview = ROOT / "Previews" / f"{asset_id}_preview.png"
        PILImage.open(albedo).convert("RGB").resize((512, 512)).save(preview)
        packed.append({
            "id": asset_id,
            "label": label,
            "category": category,
            "tile_meters": tile_m,
            "albedo_height": str(alb_out.relative_to(PROJECT)).replace("\\", "/"),
            "normal_ao_rough": str(nrm_out.relative_to(PROJECT)).replace("\\", "/") if nrm_out.exists() else None,
            "maps": {
                "albedo": albedo is not None,
                "height": height is not None,
                "normal_gl": normal is not None,
                "roughness": rough is not None,
                "ao": ao is not None,
            },
            "generated_maps": [],
            "source": f"https://ambientcg.com/view?id={asset_id}",
            "license": "CC0 1.0",
        })
        licenses.append({
            "asset": asset_id,
            "source": f"https://ambientcg.com/view?id={asset_id}",
            "license": "CC0 1.0 Universal",
            "attribution_required": False,
            "commercial_use": True,
        })

    for model_id, dest_rel, label in POLYHAVEN_MODELS:
        info_url = f"https://api.polyhaven.com/files/{model_id}"
        info_path = MODEL_SRC / f"{model_id}_files.json"
        fetch(info_url, info_path)
        info = json.loads(info_path.read_text(encoding="utf-8"))
        gltf = info.get("gltf", {})
        res = "1k" if "1k" in gltf else next(iter(gltf), None)
        if not res:
            print("no gltf", model_id)
            continue
        payload = gltf[res]
        dest_dir = ROOT / dest_rel / model_id
        dest_dir.mkdir(parents=True, exist_ok=True)
        for key, meta in payload.items():
            if not isinstance(meta, dict) or "url" not in meta:
                continue
            filename = Path(meta["url"]).name
            fetch(meta["url"], dest_dir / filename)
            for inc_name, inc in (meta.get("include") or {}).items():
                inc_path = dest_dir / inc_name
                fetch(inc["url"], inc_path)
        licenses.append({
            "asset": model_id,
            "source": f"https://polyhaven.com/a/{model_id}",
            "license": "CC0 1.0",
            "attribution_required": False,
            "commercial_use": True,
            "label": label,
        })

    (ROOT / "LicenseRecords" / "licenses.json").write_text(json.dumps(licenses, indent=2), encoding="utf-8")
    (ROOT / "Documentation" / "packed_materials.json").write_text(json.dumps(packed, indent=2), encoding="utf-8")
    print("done", len(packed), "materials", len(licenses), "license rows")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
