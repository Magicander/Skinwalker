extends Node
## Attach to a Terrain3D node (or call apply_to) to load the packed forest texture set.
## Does not paint instances and does not replace your height data.

const ASSETS_PATH := "res://Environment/ForestAssetLibrary/Terrain3D/ForestTerrainTextures.tres"


func apply_to(terrain: Terrain3D) -> void:
	var assets: Terrain3DAssets = load(ASSETS_PATH)
	if assets == null:
		push_error("Missing forest texture library: " + ASSETS_PATH)
		return
	terrain.assets = assets
	print("Applied ForestTerrainTextures to ", terrain)


func _ready() -> void:
	var terrain := get_parent() as Terrain3D
	if terrain:
		apply_to(terrain)
