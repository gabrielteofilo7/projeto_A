extends SceneTree


func _init() -> void:
	var required_assets := [
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-forest-ranger-ea5698b1.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-goblin-scavenger-35af904a.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-wolf-571ed42b.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-giant-sewer-rat-6c583512.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-paved-street-tile-2595f83b.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-smithy-d8883eff.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-market-stall-5d9f093b.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-broadleaf-tree-0328372c.glb",
		"res://assets/models_converted/fantasy-mmo-city-and-townsfolk-city-guard-52abf67b.glb"
	]

	var missing := 0
	for asset_path in required_assets:
		if not ResourceLoader.exists(asset_path):
			missing += 1

	if missing == 0:
		print("ASSETS_SMOKE_PASS: licensed_models=%d missing=0" % required_assets.size())
		quit(0)
	else:
		print("ASSETS_SMOKE_FAIL: missing=", missing)
		quit(1)
