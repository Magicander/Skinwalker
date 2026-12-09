# Scandinavian Forest Asset Library

Reusable Terrain3D 1.1.0 environment library for Godot 4.7 (Forward+). It does not generate a new terrain and does not modify `maps/forest.tscn`.

Visual target: photoreal Norwegian spruce forest (damp soil, moss, needles, granite, debris).

## Layout

| Folder | Contents |
|--------|----------|
| `Textures/` | Unpacked source maps (albedo, OpenGL normal, height, roughness, AO) |
| `PackedTerrainTextures/` | Terrain3D channel-packed PNG sets |
| `Trees/` | Fallen trunk now; Norway spruce slots waiting for licensed GLBs |
| `Vegetation/` | Ferns, bushes, moss clumps |
| `Rocks/` | Small / medium / large photogrammetry rocks |
| `Debris/` | Stumps, dry branches |
| `Terrain3D/` | `ForestTerrainTextures.tres`, biome presets, instancer-baked scenes |
| `Previews/` | Material thumbs + `ForestAssetShowcase.tscn` |
| `LicenseRecords/` | Machine-readable licenses |
| `_source/` | Original zips (ignored by Godot) |

## Engine / plugin

- Godot **4.7.2** Forward+, D3D12
- Terrain3D **1.1.0** GDExtension
- Packing follows https://terrain3d.readthedocs.io/en/stable/docs/texture_prep.html

## Packed texture specification

Every complete material is two 2048×2048 PNG files:

1. `*_AlbedoHeight.png` — RGB albedo (sRGB), A height
2. `*_NormalAORoughness.png` — RGB OpenGL normal with AO baked as `n * (sqrt(ao)*0.5+0.5)`, A roughness

Import: VRAM Compressed, High Quality (BPTC), mipmaps on, **Normal Map = Disabled** (the packer writes a color texture, not a Godot normalmap). Matching `.import` files are next to the PNGs.

All eight albedo textures share size and format. All eight normal textures share size and format.

Recommended `uv_scale` lives in `Terrain3D/biome_presets.json`. A 2K map is authored as a 1–4 m tile, not stretched across the whole terrain.

## How to use in Terrain3D

1. Select your `Terrain3D` node.
2. In the inspector, assign `Terrain3D/ForestTerrainTextures.tres` to **Assets**, or attach `Terrain3D/apply_forest_textures.gd`.
3. Paint textures with the Terrain3D texture tool.
4. For meshes, add baked scenes from `Terrain3D/InstancerMeshes/` to the Mesh asset dock. Those scenes have identity transforms and origin at the mesh base.
5. Do **not** auto-cover the whole map. Use the biome recipes in `biome_presets.json`.

Instancer limitation (official): MultiMesh uses the first mesh and ignores node transforms. Raw Poly Haven sets (fern/shrub/rock groups) are therefore baked into one-mesh scenes.

## Norway spruce

See `Trees/NorwaySpruce/README.md`. The five PlantCatalog Sketchfab models need a manual, licensed download. They were not fetched.

## Performance

- Terrain textures: 2K, not 4K.
- Prop textures: 1K glTF from Poly Haven.
- Baked instancer meshes are unique objects, not 17M-tri hero trees.
- Use mesh-asset `lod0_range` and `last_shadow_lod` when you add spruce LODs.
- Grass/fern density should stay sparse; Terrain3D does not cull individual instances.

## Tools

- `tools/download_library.py` — fetch CC0 sources
- `tools/pack_terrain3d.py` — official packing
- `tools/bake_instancer_meshes.gd` — Godot headless baker
