"""Pack PBR maps into Terrain3D texture sets (official channel layout).

AlbedoHeight: RGB albedo, A height
NormalAORoughness: RGB OpenGL normal with AO baked as
    unpacked_normal * (sqrt(ao) * 0.5 + 0.5), A roughness
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image


def _load_rgb(path: Path, size: int) -> Image.Image:
    img = Image.open(path).convert("RGB")
    if img.size != (size, size):
        img = img.resize((size, size), Image.Resampling.LANCZOS)
    return img


def _load_luma(path: Path | None, size: int, invert: bool = False, default: int = 128) -> Image.Image:
    if path is None or not path.exists():
        return Image.new("L", (size, size), default)
    img = Image.open(path)
    if img.mode not in ("L", "I"):
        img = img.convert("L")
    else:
        img = img.convert("L")
    if img.size != (size, size):
        img = img.resize((size, size), Image.Resampling.LANCZOS)
    if invert:
        img = Image.eval(img, lambda p: 255 - p)
    return img


def pack_albedo_height(albedo: Path, height: Path | None, dest: Path, size: int = 2048, invert_height: bool = False) -> None:
    rgb = _load_rgb(albedo, size)
    h = _load_luma(height, size, invert=invert_height, default=128)
    out = rgb.convert("RGBA")
    out.putalpha(h)
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.save(dest, "PNG", optimize=True)


def pack_normal_ao_rough(
    normal: Path,
    roughness: Path | None,
    ao: Path | None,
    dest: Path,
    size: int = 2048,
    invert_green: bool = False,
    invert_roughness: bool = False,
) -> None:
    nimg = _load_rgb(normal, size)
    rimg = _load_luma(roughness, size, invert=invert_roughness, default=180)
    aimg = _load_luma(ao, size, default=255)
    n = np.asarray(nimg, dtype=np.float32) / 255.0
    if invert_green:
        n[:, :, 1] = 1.0 - n[:, :, 1]
    v = n * 2.0 - 1.0
    length = np.sqrt(np.sum(v * v, axis=2, keepdims=True))
    length = np.maximum(length, 1e-8)
    v = v / length
    ao_v = np.asarray(aimg, dtype=np.float32) / 255.0
    scale = np.sqrt(np.clip(ao_v, 0.0, 1.0)) * 0.5 + 0.5
    v = v * scale[..., None]
    packed = np.clip(v * 0.5 + 0.5, 0.0, 1.0)
    rgba = np.dstack((
        (packed[:, :, 0] * 255.0 + 0.5).astype(np.uint8),
        (packed[:, :, 1] * 255.0 + 0.5).astype(np.uint8),
        (packed[:, :, 2] * 255.0 + 0.5).astype(np.uint8),
        np.asarray(rimg, dtype=np.uint8),
    ))
    dest.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(dest, "PNG", optimize=True)


def write_godot_import(png_path: Path, high_quality: bool = True) -> None:
    rel = png_path.as_posix()
    if "ForestAssetLibrary" in rel:
        rel = "res://Environment/ForestAssetLibrary/" + rel.split("ForestAssetLibrary/")[-1]
    else:
        rel = "res://" + png_path.name
    text = f'''[remap]

importer="texture"
type="CompressedTexture2D"
metadata={{
"imported_formats": ["s3tc_bptc"],
"vram_texture": true
}}

[deps]

source_file="{rel}"

[params]

compress/mode=2
compress/high_quality={"true" if high_quality else "false"}
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
'''
    png_path.with_suffix(".png.import").write_text(text, encoding="utf-8")
