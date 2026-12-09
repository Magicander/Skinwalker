# Norway spruce (Picea abies)

These five Sketchfab models are the intended photoreal spruce collection. They were **not downloaded automatically**.

Sketchfab requires a logged-in account. I will not bypass authentication, payment, or license walls.

## Models to inspect and download yourself

| # | URL | Height | Tris | Stage | Real-time note |
|---|-----|--------|------|-------|----------------|
| 1 | https://sketchfab.com/3d-models/realistic-hd-norway-spruce-3443-822d5ae72b204e28935813b458be3d92 | 13.7 m | 146.3k | Mature, damaged, winter | High for instancing; use included LODs |
| 2 | https://sketchfab.com/3d-models/realistic-hd-norway-spruce-2543-45c8ac84a2b646128b421fa0356627de | 27.2 m | 185.3k | Old, thriving, winter | Hero / background only unless LODs are used |
| 3 | https://sketchfab.com/3d-models/realistic-hd-maxwells-norway-spruce-110-e42886f921914a29b1e3f1d8f07e4d98 | 0.4 m | 12.2k | Infant Maxwell dwarf | Usable sapling / garden shrub, not a forest tree |
| 4 | https://sketchfab.com/3d-models/realistic-hd-norway-spruce-243-522f917e745a4cfc89ba12e2d7c88d76 | 5.9 m | 76.9k | Juvenile, winter | Best candidate for gameplay instancing |
| 5 | https://sketchfab.com/3d-models/realistic-hd-norway-spruce-1743-652321a0e80c4bb3a36dbe6c9542e3cb | 6.8 m | 67.1k | Juvenile forest, winter | Best candidate for gameplay instancing |

Publisher: **PlantCatalog** (e-on / Bentley). Pages say LODs are included, textures/materials are included, and the meshes are 40% of catalog resolution. They are marked **“Better used for Hi Poly workflows.”**

## License (you must confirm on Sketchfab before use)

Public pages did not expose a CC0/CC-BY badge. PlantCatalog Sketchfab drops are usually **Sketchfab Standard**, which is **not** a game-redistribution license:

- Personal viewport / portfolio use is typically allowed after a free download.
- Shipping the mesh inside a commercial game usually is **not** allowed unless the page shows CC Attribution / CC0, or you have a PlantCatalog / Bentley license.
- Attribution may be required even on CC variants.
- Do not assume commercial game usage is permitted.

## What I need you to do

1. Open each URL while logged into Sketchfab.
2. Read the **License** field on the download dialog.
3. Download GLB only if the license matches your game (commercial vs personal).
4. Drop files here:

```
Trees/NorwaySpruce/spruce_13m_damaged/
Trees/NorwaySpruce/spruce_27m_old/
Trees/NorwaySpruce/spruce_maxwell_sapling/
Trees/NorwaySpruce/spruce_6m_juvenile/
Trees/NorwaySpruce/spruce_7m_forest/
```

5. In Blender (not installed on this machine):
   - Origin at the **base** of the trunk, mesh at world origin.
   - Apply rotation and scale. Leave node transforms at identity.
   - Keep material slots; join only if you need a single MultiMesh object.
   - Name LODs `*LOD0` … `*LOD3`.
   - Export GLB. Disable Godot auto-LOD generation if artist LODs exist.

Poly Haven `pine_tree_01` / `fir_tree_01` are CC0 and photoreal, but they are **17M / 7.8M triangles** and are not instancer-safe without a heavy LOD bake. They were not imported.

Until the Sketchfab (or another licensed) spruce files are in this folder, Terrain3D mesh slots for Norway spruce stay empty on purpose.
