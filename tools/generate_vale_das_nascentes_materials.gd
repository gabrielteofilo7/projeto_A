extends SceneTree

const HTerrainTextureSet = preload("res://addons/zylann.hterrain/hterrain_texture_set.gd")
const TerrainDataScript = preload("res://addons/zylann.hterrain/hterrain_data.gd")
const BlockoutScript = preload("res://scripts/vale_das_nascentes_blockout.gd")

const TERRAIN_DATA_DIR := "res://resources/vale_das_nascentes"
const DATA_PATH := "res://resources/vale_das_nascentes/data.hterrain"
const TEXTURE_SET_PATH := "res://resources/vale_das_nascentes/ground_texture_set.tres"
const TEXTURE_DIR := "res://resources/vale_das_nascentes/textures"
const TEXTURE_ASSETS := [
	"forest_ground_05",
	"grass_ground",
	"aerial_grass_rock",
	"rocky_trail_02"
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var texture_set := _build_texture_set()
	var save_texture_error := ResourceSaver.save(texture_set, TEXTURE_SET_PATH)
	if save_texture_error != OK:
		push_error("Could not save Vale das Nascentes texture set: %s" % error_string(save_texture_error))
		quit(1)
		return

	var data := TerrainDataScript.new()
	data.load_data(TERRAIN_DATA_DIR)
	data.resource_path = DATA_PATH
	var splat_map = data.try_get_map(TerrainDataScript.CHANNEL_SPLAT)
	if splat_map == null:
		push_error("Vale das Nascentes splatmap does not exist.")
		quit(1)
		return
	var splat_image := Image.load_from_file(
		ProjectSettings.globalize_path(TERRAIN_DATA_DIR.path_join("splat.png"))
	)
	if splat_image == null:
		push_error("Could not load Vale das Nascentes splat.png.")
		quit(1)
		return
	splat_map.image = splat_image
	var splatmap: Image = data.get_image(TerrainDataScript.CHANNEL_SPLAT)
	var blockout: Node = BlockoutScript.new()
	var resolution: int = blockout.terrain_resolution
	var xy_scale: float = blockout.terrain_xy_scale
	var half_extent := float(resolution - 1) * xy_scale * 0.5
	var route_points: Dictionary = blockout.get_route_points()

	for pixel_z in range(resolution):
		var world_z := float(pixel_z) * xy_scale - half_extent
		for pixel_x in range(resolution):
			var world_x := float(pixel_x) * xy_scale - half_extent
			splatmap.set_pixel(
				pixel_x,
				pixel_z,
				_get_splat_weight(world_x, world_z, route_points)
			)

	var full_map_rect := Rect2i(0, 0, resolution, resolution)
	data.notify_region_change(
		full_map_rect,
		TerrainDataScript.CHANNEL_SPLAT,
		0,
		false,
		false
	)
	if not data.save_data(TERRAIN_DATA_DIR):
		push_error("Could not save Vale das Nascentes splatmap.")
		quit(1)
		return

	blockout.free()
	print(
		"VALE_MATERIALS_BAKE_PASS: texture_set=", TEXTURE_SET_PATH,
		" slots=4 splat_resolution=", splatmap.get_width(),
		" data=", data.resource_path
	)
	quit(0)


func _build_texture_set() -> HTerrainTextureSet:
	var texture_set := HTerrainTextureSet.new()
	texture_set.set_mode(HTerrainTextureSet.MODE_TEXTURES)
	for slot_index in 4:
		texture_set.insert_slot(-1)
		var textures := _make_ground_textures(slot_index)
		texture_set.set_texture(
			slot_index,
			HTerrainTextureSet.TYPE_ALBEDO_BUMP,
			textures[0]
		)
		texture_set.set_texture(
			slot_index,
			HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS,
			textures[1]
	)
	return texture_set


func _make_ground_textures(slot_index: int) -> Array:
	var asset_name: String = TEXTURE_ASSETS[slot_index]
	var diffuse := _load_texture_image(asset_name, "diff")
	var normal := _load_texture_image(asset_name, "nor_gl")
	var roughness := _load_texture_image(asset_name, "rough")
	var displacement := _load_texture_image(asset_name, "disp")
	var texture_size := 1024
	for image: Image in [diffuse, normal, roughness, displacement]:
		image.resize(texture_size, texture_size, Image.INTERPOLATE_BILINEAR)
		image.convert(Image.FORMAT_RGBA8)

	var albedo_bump := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	var normal_roughness := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
	for pixel_y in range(texture_size):
		for pixel_x in range(texture_size):
			var diffuse_pixel := diffuse.get_pixel(pixel_x, pixel_y)
			var displacement_pixel := displacement.get_pixel(pixel_x, pixel_y)
			albedo_bump.set_pixel(
				pixel_x,
				pixel_y,
				Color(diffuse_pixel.r, diffuse_pixel.g, diffuse_pixel.b, displacement_pixel.r)
			)

			var normal_pixel := normal.get_pixel(pixel_x, pixel_y)
			var roughness_pixel := roughness.get_pixel(pixel_x, pixel_y)
			normal_roughness.set_pixel(
				pixel_x,
				pixel_y,
				Color(normal_pixel.r, normal_pixel.g, normal_pixel.b, roughness_pixel.r)
			)

	var albedo_bump_texture := ImageTexture.create_from_image(albedo_bump)
	var normal_roughness_texture := ImageTexture.create_from_image(normal_roughness)
	return [albedo_bump_texture, normal_roughness_texture]


func _load_texture_image(asset_name: String, kind: String) -> Image:
	var extension := "png" if kind == "disp" else "jpg"
	var path := TEXTURE_DIR.path_join("%s-%s.%s" % [asset_name, kind, extension])
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		push_error("Could not load terrain texture: %s" % path)
		quit(1)
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	return image


func _get_splat_weight(world_x: float, world_z: float, route_points: Dictionary) -> Color:
	var route_distance := INF
	for route_name in route_points:
		var route: Array = route_points[route_name]
		var candidate := _nearest_route_point(world_x, world_z, route)
		route_distance = minf(route_distance, candidate.x)

	var trail_weight := 1.0 - smoothstep(0.45, 2.8, route_distance)
	var clearing_distance := Vector2(world_x + 2.0, world_z).length()
	var clearing_weight := 1.0 - smoothstep(7.5, 15.0, clearing_distance)
	var valley_weight := exp(-pow((world_z + 4.0) / 13.0, 2.0))
	var grass_weight := clampf(maxf(clearing_weight * 0.88, valley_weight * 0.42), 0.0, 1.0)

	var northern_ridge := exp(-pow((world_z + 22.0 + 0.12 * world_x) / 4.3, 2.0))
	northern_ridge *= exp(-pow(world_x / 27.0, 4.0))
	var cleft_axis := world_x + 20.0 - 0.10 * (world_z - 7.0)
	var cleft_weight := exp(-pow(cleft_axis / 2.7, 2.0))
	cleft_weight *= exp(-pow((world_z - 7.0) / 15.0, 4.0))
	var karst_distance := Vector2(world_x - 20.0, world_z - 10.0).length()
	var karst_weight := exp(-pow((karst_distance - 6.0) / 1.8, 2.0))
	var stone_weight := clampf(
		maxf(northern_ridge * 0.88, maxf(cleft_weight * 0.92, karst_weight * 0.86)),
		0.0,
		1.0
	)

	var available := 1.0 - trail_weight
	var grass_share := grass_weight * available * (1.0 - stone_weight * 0.65)
	var stone_share := stone_weight * available * (1.0 - grass_weight * 0.35)
	var soil_share := maxf(available - grass_share - stone_share, 0.0)
	var total := soil_share + grass_share + stone_share + trail_weight
	if total <= 0.0001:
		return Color(1.0, 0.0, 0.0, 0.0)
	return Color(
		soil_share / total,
		grass_share / total,
		stone_share / total,
		trail_weight / total
	)


func _nearest_route_point(world_x: float, world_z: float, route: Array) -> Vector2:
	var closest_distance := INF
	var closest_height := 0.0
	for index in range(route.size() - 1):
		var start: Vector3 = route[index]
		var finish: Vector3 = route[index + 1]
		var segment := Vector2(finish.x - start.x, finish.z - start.z)
		var denominator := segment.length_squared()
		var along := 0.0
		if denominator > 0.0001:
			along = clampf(
				Vector2(world_x - start.x, world_z - start.z).dot(segment) / denominator,
				0.0,
				1.0
			)
		var closest_x := lerpf(start.x, finish.x, along)
		var closest_z := lerpf(start.z, finish.z, along)
		var distance := Vector2(world_x - closest_x, world_z - closest_z).length()
		if distance < closest_distance:
			closest_distance = distance
			closest_height = lerpf(start.y, finish.y, along)
	return Vector2(closest_distance, closest_height)
