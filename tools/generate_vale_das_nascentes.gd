extends SceneTree

const BlockoutScript = preload("res://scripts/vale_das_nascentes_blockout.gd")
const TerrainDataScript = preload("res://addons/zylann.hterrain/hterrain_data.gd")
const TERRAIN_DATA_DIR := "res://resources/vale_das_nascentes"
const HEIGHT_CHANNEL := 0


func _initialize() -> void:
	var blockout: Node = BlockoutScript.new()
	var resolution: int = blockout.terrain_resolution
	var xy_scale: float = blockout.terrain_xy_scale
	var half_extent := float(resolution - 1) * xy_scale * 0.5
	var data = TerrainDataScript.new()
	data.resize(resolution)
	var heightmap: Image = data.get_image(HEIGHT_CHANNEL)

	for pixel_z in range(resolution):
		var world_z := float(pixel_z) * xy_scale - half_extent
		for pixel_x in range(resolution):
			var world_x := float(pixel_x) * xy_scale - half_extent
			var height: float = blockout.calculate_height(world_x, world_z)
			heightmap.set_pixel(pixel_x, pixel_z, Color(height, 0.0, 0.0, 1.0))

	var full_map_rect := Rect2i(0, 0, resolution, resolution)
	for map_channel in range(data.CHANNEL_COUNT):
		for map_index in range(data.get_map_count(map_channel)):
			var terrain_map = data.try_get_map(map_channel, map_index)
			if terrain_map != null and terrain_map.image != null:
				data.notify_region_change(
					full_map_rect,
					map_channel,
					map_index,
					false,
					map_channel == HEIGHT_CHANNEL
				)
	data.resource_path = TERRAIN_DATA_DIR.path_join("data.hterrain")

	var absolute_data_dir := ProjectSettings.globalize_path(TERRAIN_DATA_DIR)
	var make_dir_error := DirAccess.make_dir_recursive_absolute(absolute_data_dir)
	if make_dir_error != OK:
		push_error("Could not create terrain data directory: %s" % error_string(make_dir_error))
		quit(1)
		return
	if not data.save_data(TERRAIN_DATA_DIR):
		push_error("HTerrain failed to save its editable heightmap data.")
		quit(1)
		return

	print(
		"VALE_TERRAIN_BAKE_PASS: resolution=", resolution,
		" scale=", xy_scale,
		" world_size=", snappedf(float(resolution - 1) * xy_scale, 0.01),
		" height_range=", snappedf(data.get_aabb().size.y, 0.01),
		" data=", data.resource_path
	)
	blockout.free()
	quit(0)
