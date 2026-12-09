# Quality control

## Packed textures

- Size: 2048×2048, power of two, RGBA PNG
- AlbedoHeight alpha is occupied (height)
- Normal maps sourced as AmbientCG `NormalGL` (OpenGL +Y). Green channel was not inverted.
- Roughness maps used as roughness, not smoothness (not inverted)
- AO packed into normals with the official Terrain3D scale `sqrt(ao)*0.5+0.5`
- Snow001 shipped without an AO map; AO was treated as 1.0 (no occlusion bake). That is documented, not invented geometry.

## Models

- glTF + 1K JPEG PBR from Poly Haven
- Multi-mesh sets must be baked (`tools/bake_instancer_meshes.gd`) before Terrain3D instancing
- Single-mesh assets (rocks 07/09, stumps, fallen trunk) are already instancer-legal once origin is baked to the base

## Known gaps

- Norway spruce GLBs: not downloaded
- Standing dead spruce: not found as a legal CC0 download at sane polycount
- Photoreal grass clump mesh: Poly Haven `grass_medium_01` is 1.6M tris — skipped
- Dedicated pine-cone / needle pile meshes: not downloaded
- Blender is not installed, so artist LOD0–3 for spruce cannot be authored here
- `moss_01` 4K `.bin` from the 1K glTF include list is tiny; Godot import must be checked after scan
