@tool
extends Node3D

## Original, data-driven terrain blockout. Run tools/generate_vale_das_nascentes.gd
## again after changing the baked terrain exports.

@export_group("Terrain Blockout")
@export_enum("65:65", "129:129", "257:257", "513:513") var terrain_resolution: int = 257
@export_range(0.125, 1.0, 0.125) var terrain_xy_scale: float = 0.25
@export_range(2.0, 4.0, 0.1) var route_half_width: float = 2.8
@export_range(4.0, 8.0, 0.1) var route_shoulder_width: float = 6.2
@export_range(5.0, 8.0, 0.1) var northern_ridge_height: float = 6.5
@export_range(5.0, 10.0, 0.1) var encounter_clearing_radius: float = 7.5
@export var show_blockout_routes: bool = true
@export_group("Ground Materials")
@export_range(8.0, 32.0, 1.0) var ground_texture_tiling: float = 20.0
@export var ground_triplanar: bool = true
@export_range(0.0, 1.0, 0.05) var ground_tile_reduction: float = 0.65
@export var ground_depth_blending: bool = true
@export_range(0.0, 1.0, 0.05) var ground_specular: float = 0.32
@export_group("Atmosphere")
@export var atmosphere_enabled: bool = true
@export var atmosphere_background_color: Color = Color(0.13, 0.19, 0.22)
@export_range(0.0, 0.04, 0.001) var atmosphere_fog_density: float = 0.006
@export_range(0.0, 1.0, 0.05) var atmosphere_fog_sky_affect: float = 0.65
@export_range(0.0, 1.0, 0.05) var atmosphere_fog_sun_scatter: float = 0.22
@export_range(0.0, 2.0, 0.05) var atmosphere_ambient_energy: float = 0.7
@export_range(0.5, 2.0, 0.05) var atmosphere_sun_energy: float = 1.15
@export var atmosphere_sun_color: Color = Color(1.0, 0.89, 0.72)
@export_group("Terrain Micro Details")
@export var rock_micro_detail_enabled: bool = true
@export_range(1, 6, 1) var rock_cluster_count: int = 3
@export_range(0.5, 1.5, 0.05) var rock_cluster_scale: float = 1.0
@export var grass_patch_enabled: bool = true
@export_range(1, 6, 1) var grass_patch_count: int = 3
@export_range(0.5, 1.5, 0.05) var grass_patch_scale: float = 1.0
@export_group("Water Feature")
@export var water_feature_enabled: bool = true
@export var water_feature_position: Vector3 = Vector3(-2.0, 0.0, 0.0)
@export var water_feature_size: Vector2 = Vector2(7.5, 5.5)
@export_range(-180.0, 180.0, 1.0) var water_feature_rotation: float = 0.0
@export var water_feature_color: Color = Color(0.08, 0.36, 0.48, 0.72)
@export_range(0.0, 1.0, 0.05) var water_feature_roughness: float = 0.18

const HEIGHT_CHANNEL := 0
const TERRAIN_NODE := NodePath("Terrain")
const ROUTE_NAMES := ["main", "west_cleft", "southeast_karst"]
const ROCK_CLUSTER_POSITIONS := [
	Vector3(14.0, 0.0, -14.0),
	Vector3(-16.0, 0.0, 16.0),
	Vector3(17.0, 0.0, 4.0)
]
const GRASS_PATCH_POSITIONS := [
	Vector3(-5.0, 0.0, 10.0),
	Vector3(6.0, 0.0, -8.0),
	Vector3(-12.0, 0.0, 18.0)
]

const MAIN_ROUTE := [
	Vector3(2.0, 0.3, 28.0),
	Vector3(1.0, 0.4, 20.0),
	Vector3(-2.0, 0.4, 13.0),
	Vector3(-4.0, 0.45, 7.0),
	Vector3(-2.0, 0.45, 0.0),
	Vector3(0.0, 0.6, -8.0),
	Vector3(3.0, 1.0, -15.0),
	Vector3(6.0, 2.1, -23.0),
	Vector3(7.0, 3.8, -28.0)
]
const WEST_CLEFT_ROUTE := [
	Vector3(-2.0, 0.45, 0.0),
	Vector3(-8.0, 0.4, 1.0),
	Vector3(-13.0, 0.3, 4.0),
	Vector3(-18.0, 0.1, 7.0),
	Vector3(-21.0, -0.2, 7.0)
]
const SOUTHEAST_KARST_ROUTE := [
	Vector3(-2.0, 0.45, 0.0),
	Vector3(6.0, 0.3, 2.0),
	Vector3(11.0, -0.1, 4.0),
	Vector3(16.0, -0.6, 7.0),
	Vector3(20.0, -1.2, 10.0)
]


func _ready() -> void:
	_configure_ground_material()
	_configure_atmosphere()
	_build_micro_details()
	_build_grass_patches()
	_build_water_feature()
	_build_blockout_visuals()


func _configure_ground_material() -> void:
	var terrain := get_node_or_null(TERRAIN_NODE)
	if terrain == null or not terrain.has_method("set_shader_param"):
		return
	var texture_scale := Vector4(
		ground_texture_tiling,
		ground_texture_tiling,
		ground_texture_tiling,
		ground_texture_tiling
	)
	var tile_reduction := Vector4(
		ground_tile_reduction,
		ground_tile_reduction,
		ground_tile_reduction,
		ground_tile_reduction
	)
	terrain.call("set_shader_param", "u_ground_uv_scale_per_texture", texture_scale)
	terrain.call("set_shader_param", "u_triplanar", ground_triplanar)
	terrain.call("set_shader_param", "u_tile_reduction", tile_reduction)
	terrain.call("set_shader_param", "u_depth_blending", ground_depth_blending)
	terrain.call("set_shader_param", "u_specular", ground_specular)


func _configure_atmosphere() -> void:
	if not atmosphere_enabled:
		return

	var world_environment := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_environment != null and world_environment.environment != null:
		var environment := world_environment.environment.duplicate() as Environment
		world_environment.environment = environment
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = atmosphere_background_color
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.64, 0.69, 0.67)
		environment.ambient_light_energy = atmosphere_ambient_energy
		environment.fog_enabled = true
		environment.fog_light_color = Color(0.55, 0.62, 0.61)
		environment.fog_light_energy = 0.82
		environment.fog_density = atmosphere_fog_density
		environment.fog_sky_affect = atmosphere_fog_sky_affect
		environment.fog_sun_scatter = atmosphere_fog_sun_scatter
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var key_light := get_node_or_null("KeyLight") as DirectionalLight3D
	if key_light != null:
		key_light.light_color = atmosphere_sun_color
		key_light.light_energy = atmosphere_sun_energy
		key_light.shadow_enabled = true
		key_light.directional_shadow_max_distance = 95.0


func _build_micro_details() -> void:
	if not rock_micro_detail_enabled:
		return
	var existing := get_node_or_null("TerrainMicroDetails")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	var details := Node3D.new()
	details.name = "TerrainMicroDetails"
	add_child(details)
	var rock_material := _create_rock_material()
	var cluster_limit := mini(rock_cluster_count, ROCK_CLUSTER_POSITIONS.size())
	for cluster_index in range(cluster_limit):
		var cluster_position: Vector3 = ROCK_CLUSTER_POSITIONS[cluster_index]
		var cluster := Node3D.new()
		cluster.name = "RockCluster%d" % (cluster_index + 1)
		cluster.position = Vector3(
			cluster_position.x,
			_terrain_height_at(cluster_position.x, cluster_position.z),
			cluster_position.z
		)
		details.add_child(cluster)

		for rock_index in range(5):
			var angle := TAU * float(rock_index) / 5.0
			var radius := 0.65 + float(rock_index % 2) * 0.22
			var rock := MeshInstance3D.new()
			rock.name = "Rock%d" % (rock_index + 1)
			var mesh := SphereMesh.new()
			mesh.radius = (0.30 + float(rock_index % 3) * 0.07) * rock_cluster_scale
			mesh.height = mesh.radius * 1.35
			mesh.radial_segments = 12
			mesh.rings = 6
			rock.mesh = mesh
			rock.material_override = rock_material
			rock.position = Vector3(
				cos(angle) * radius * rock_cluster_scale,
				mesh.radius * 0.45,
				sin(angle) * radius * rock_cluster_scale
			)
			rock.rotation = Vector3(
				float(rock_index) * 0.17,
				angle * 0.7,
				float(rock_index % 2) * 0.09
			)
			rock.scale = Vector3(
				1.0 + float(rock_index % 2) * 0.18,
				0.72 + float(rock_index % 3) * 0.12,
				0.86
			)
			cluster.add_child(rock)


func _create_rock_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(
		"res://resources/vale_das_nascentes/textures/aerial_grass_rock-diff.jpg"
	)
	material.normal_texture = load(
		"res://resources/vale_das_nascentes/textures/aerial_grass_rock-nor_gl.jpg"
	)
	material.roughness_texture = load(
		"res://resources/vale_das_nascentes/textures/aerial_grass_rock-rough.jpg"
	)
	material.roughness = 0.86
	material.uv1_scale = Vector3(2.5, 2.5, 2.5)
	return material


func _build_grass_patches() -> void:
	if not grass_patch_enabled:
		return
	var existing := get_node_or_null("GrassPatches")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	var patches := Node3D.new()
	patches.name = "GrassPatches"
	add_child(patches)
	var grass_material := _create_grass_material()
	var patch_limit := mini(grass_patch_count, GRASS_PATCH_POSITIONS.size())
	for patch_index in range(patch_limit):
		var patch_position: Vector3 = GRASS_PATCH_POSITIONS[patch_index]
		var patch := MeshInstance3D.new()
		patch.name = "GrassPatch%d" % (patch_index + 1)
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(5.2, 5.2) * grass_patch_scale
		mesh.subdivide_width = 2
		mesh.subdivide_depth = 2
		patch.mesh = mesh
		patch.material_override = grass_material
		patch.position = Vector3(
			patch_position.x,
			_terrain_height_at(patch_position.x, patch_position.z) + 0.05,
			patch_position.z
		)
		patch.rotation.y = deg_to_rad(float(patch_index) * 31.0)
		patch.scale = Vector3(
			1.0 + float(patch_index % 2) * 0.14,
			1.0,
			0.82 + float(patch_index % 3) * 0.10
		)
		patches.add_child(patch)


func _create_grass_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(
		"res://resources/vale_das_nascentes/textures/grass_ground-diff.jpg"
	)
	material.normal_texture = load(
		"res://resources/vale_das_nascentes/textures/grass_ground-nor_gl.jpg"
	)
	material.roughness_texture = load(
		"res://resources/vale_das_nascentes/textures/grass_ground-rough.jpg"
	)
	material.roughness = 0.88
	material.uv1_scale = Vector3(2.0, 2.0, 2.0)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _build_water_feature() -> void:
	if not water_feature_enabled:
		return
	var existing := get_node_or_null("WaterFeature")
	if existing != null:
		remove_child(existing)
		existing.queue_free()

	var feature := Node3D.new()
	feature.name = "WaterFeature"
	feature.position = Vector3(
		water_feature_position.x,
		_terrain_height_at(water_feature_position.x, water_feature_position.z) + 0.11,
		water_feature_position.z
	)
	feature.rotation.y = deg_to_rad(water_feature_rotation)
	add_child(feature)

	var surface := MeshInstance3D.new()
	surface.name = "WaterSurface"
	var mesh := PlaneMesh.new()
	mesh.size = water_feature_size
	mesh.subdivide_width = 6
	mesh.subdivide_depth = 6
	surface.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = water_feature_color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = water_feature_roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.material_override = material
	feature.add_child(surface)


func get_route_points() -> Dictionary:
	return {
		"main": MAIN_ROUTE.duplicate(),
		"west_cleft": WEST_CLEFT_ROUTE.duplicate(),
		"southeast_karst": SOUTHEAST_KARST_ROUTE.duplicate()
	}


func get_height_at_world(world_x: float, world_z: float) -> float:
	return _terrain_height_at(world_x, world_z)


func calculate_height(world_x: float, world_z: float) -> float:
	var height := 0.16 * sin(world_x * 0.19 + world_z * 0.07)
	height += 0.12 * cos(world_z * 0.23 - world_x * 0.11)

	# A curved northern spine with an offset shoulder makes a new, asymmetric silhouette.
	var ridge_distance := (world_z + 22.0 + 0.12 * world_x) / 4.3
	var ridge_span := exp(-pow(world_x / 27.0, 4.0))
	height += northern_ridge_height * exp(-ridge_distance * ridge_distance) * ridge_span
	height += 2.0 * _gaussian(world_x, world_z, -15.0, -22.0, 8.0, 7.0)

	# The western branch reaches a raised, narrow cleft rather than a second ridge pass.
	var cleft_axis := world_x + 20.0 - 0.10 * (world_z - 7.0)
	height += 3.0 * exp(-pow(cleft_axis / 2.7, 2.0)) \
		* exp(-pow((world_z - 7.0) / 15.0, 4.0))
	height -= 1.5 * _gaussian(world_x, world_z, -20.0, 7.0, 2.2, 2.8)

	# The southeastern spur drops into a broad karst bowl with a broken raised rim.
	var karst_distance := Vector2(world_x - 20.0, world_z - 10.0).length()
	height += 1.5 * exp(-pow((karst_distance - 6.0) / 1.8, 2.0))
	height -= 1.6 * exp(-pow(karst_distance / 4.5, 2.0))

	var clearing_distance := Vector2(world_x + 2.0, world_z).length()
	var clearing_blend := 1.0 - smoothstep(
		encounter_clearing_radius, encounter_clearing_radius + 5.5, clearing_distance
	)
	height = lerpf(height, 0.45, clearing_blend)

	var nearest_route_distance := INF
	var route_height := 0.0
	for route: Array in [MAIN_ROUTE, WEST_CLEFT_ROUTE, SOUTHEAST_KARST_ROUTE]:
		var candidate := _nearest_route_point(world_x, world_z, route)
		if candidate.x < nearest_route_distance:
			nearest_route_distance = candidate.x
			route_height = candidate.y
	var route_blend := 1.0 - smoothstep(
		route_half_width, route_shoulder_width, nearest_route_distance
	)
	return lerpf(height, route_height, route_blend)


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


func _gaussian(x: float, z: float, center_x: float, center_z: float, spread_x: float, spread_z: float) -> float:
	return exp(
		-pow((x - center_x) / spread_x, 2.0)
		-pow((z - center_z) / spread_z, 2.0)
	)


func _build_blockout_visuals() -> void:
	if not show_blockout_routes or not is_inside_tree():
		return
	var terrain := get_node_or_null(TERRAIN_NODE)
	if terrain == null or not terrain.has_method("get_data") or not terrain.call("has_data"):
		return

	var existing := get_node_or_null("BlockoutVisuals")
	if existing != null:
		remove_child(existing)
		existing.queue_free()
	var visuals := Node3D.new()
	visuals.name = "BlockoutVisuals"
	add_child(visuals)

	var route_specs := [
		["Route_Main", MAIN_ROUTE, Color(0.77, 0.66, 0.43), 2.3],
		["Route_WestCleft", WEST_CLEFT_ROUTE, Color(0.63, 0.39, 0.28), 1.8],
		["Route_SoutheastKarst", SOUTHEAST_KARST_ROUTE, Color(0.35, 0.61, 0.63), 1.8]
	]
	for spec: Array in route_specs:
		var ribbon := MeshInstance3D.new()
		ribbon.name = spec[0]
		ribbon.mesh = _make_route_ribbon(spec[1], spec[2], float(spec[3]))
		visuals.add_child(ribbon)

	_add_central_motif(visuals)
	_add_landmark(visuals, "Landmark_Limiar_do_Junco", "Limiar do Junco", 2.0, 28.0, Color(0.72, 0.65, 0.35))
	_add_landmark(visuals, "Landmark_Patio_do_Veio", "Pátio do Veio", -2.0, 0.0, Color(0.82, 0.73, 0.46))
	_add_landmark(visuals, "Landmark_Espinha_da_Andorinha", "Espinha da Andorinha", 7.0, -28.0, Color(0.71, 0.76, 0.70))
	_add_cleft_gate(visuals)
	_add_karst_mouth(visuals)


func _make_route_ribbon(route: Array, color: Color, width: float) -> ArrayMesh:
	var samples: Array[Vector3] = []
	for index in range(route.size() - 1):
		var start: Vector3 = route[index]
		var finish: Vector3 = route[index + 1]
		var length := Vector2(finish.x - start.x, finish.z - start.z).length()
		var steps := maxi(1, ceili(length))
		for step in range(steps):
			var point := start.lerp(finish, float(step) / float(steps))
			point.y = _terrain_height_at(point.x, point.z) + 0.09
			samples.append(point)
	var last: Vector3 = route.back()
	last.y = _terrain_height_at(last.x, last.z) + 0.09
	samples.append(last)

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	for index in range(samples.size() - 1):
		var first := samples[index]
		var second := samples[index + 1]
		var direction := Vector2(second.x - first.x, second.z - first.z).normalized()
		var side := Vector2(-direction.y, direction.x) * width * 0.5
		var left_first := first + Vector3(side.x, 0.0, side.y)
		var right_first := first - Vector3(side.x, 0.0, side.y)
		var left_second := second + Vector3(side.x, 0.0, side.y)
		var right_second := second - Vector3(side.x, 0.0, side.y)
		tool.add_vertex(left_first)
		tool.add_vertex(left_second)
		tool.add_vertex(right_first)
		tool.add_vertex(left_second)
		tool.add_vertex(right_second)
		tool.add_vertex(right_first)
	tool.generate_normals()
	return tool.commit()


func _add_central_motif(parent: Node3D) -> void:
	var motif := MeshInstance3D.new()
	motif.name = "CentralMotif"
	motif.position = Vector3(-2.0, _terrain_height_at(-2.0, 0.0) + 0.12, 0.0)
	motif.mesh = _make_central_motif_mesh()
	motif.material_override = _motif_material()
	parent.add_child(motif)


func _make_central_motif_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_LINES)
	var ring_radii := [2.2, 4.1, 6.2]
	for radius: float in ring_radii:
		for segment in range(64):
			var start_angle := TAU * float(segment) / 64.0
			var finish_angle := TAU * float(segment + 1) / 64.0
			tool.add_vertex(Vector3(cos(start_angle) * radius, 0.0, sin(start_angle) * radius))
			tool.add_vertex(Vector3(cos(finish_angle) * radius, 0.0, sin(finish_angle) * radius))
	for spoke in range(8):
		var angle := TAU * float(spoke) / 8.0
		tool.add_vertex(Vector3(cos(angle) * 1.1, 0.0, sin(angle) * 1.1))
		tool.add_vertex(Vector3(cos(angle) * 6.2, 0.0, sin(angle) * 6.2))
	return tool.commit()


func _motif_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.86, 0.60, 0.18)
	material.emission_enabled = true
	material.emission = Color(0.55, 0.31, 0.07)
	material.emission_energy_multiplier = 0.45
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _terrain_height_at(world_x: float, world_z: float) -> float:
	var terrain := get_node(TERRAIN_NODE)
	var data = terrain.call("get_data")
	var image: Image = data.call("get_image", HEIGHT_CHANNEL)
	var terrain_position: Vector3 = terrain.position
	var terrain_scale: Vector3 = terrain.scale
	var pixel_x := clampi(roundi((world_x - terrain_position.x) / terrain_scale.x), 0, image.get_width() - 1)
	var pixel_z := clampi(roundi((world_z - terrain_position.z) / terrain_scale.z), 0, image.get_height() - 1)
	return image.get_pixel(pixel_x, pixel_z).r * terrain_scale.y + terrain_position.y


func _add_landmark(parent: Node3D, node_name: String, label_text: String, world_x: float, world_z: float, color: Color) -> void:
	var landmark := Node3D.new()
	landmark.name = node_name
	landmark.position = Vector3(world_x, _terrain_height_at(world_x, world_z), world_z)
	parent.add_child(landmark)

	var marker := MeshInstance3D.new()
	marker.name = "Marker"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.22
	cylinder.bottom_radius = 0.42
	cylinder.height = 1.25
	marker.mesh = cylinder
	marker.position.y = 0.65
	marker.material_override = _flat_material(color)
	landmark.add_child(marker)
	marker.owner = self
	_add_label(landmark, label_text, 2.0)


func _add_cleft_gate(parent: Node3D) -> void:
	var x := -21.0
	var z := 7.0
	var base_y := _terrain_height_at(x, z)
	var landmark := Node3D.new()
	landmark.name = "Landmark_Fenda_de_Brumalta"
	landmark.position = Vector3(x, base_y, z)
	parent.add_child(landmark)
	_add_box(landmark, "Cleft_Shadow", Vector3(0.20, 2.05, 1.75), Vector3(0.05, 1.02, 0.0), Color(0.07, 0.09, 0.10))
	_add_box(landmark, "Cleft_Wall_Left", Vector3(0.75, 2.85, 0.70), Vector3(0.0, 1.42, -1.24), Color(0.30, 0.32, 0.31))
	_add_box(landmark, "Cleft_Wall_Right", Vector3(0.75, 2.85, 0.70), Vector3(0.0, 1.42, 1.24), Color(0.30, 0.32, 0.31))
	_add_box(landmark, "Cleft_Lintel", Vector3(0.90, 0.65, 3.15), Vector3(0.0, 2.85, 0.0), Color(0.39, 0.35, 0.31))
	_add_label(landmark, "Fenda de Brumalta", 4.1)


func _add_karst_mouth(parent: Node3D) -> void:
	var x := 20.0
	var z := 10.0
	var base_y := _terrain_height_at(x, z)
	var landmark := Node3D.new()
	landmark.name = "Landmark_Olho_de_Pedra_Oca"
	landmark.position = Vector3(x, base_y, z)
	parent.add_child(landmark)
	_add_box(landmark, "Karst_Shadow", Vector3(1.9, 1.65, 0.18), Vector3(0.0, 0.82, -0.02), Color(0.06, 0.10, 0.12))
	_add_box(landmark, "Karst_Rim_Left", Vector3(0.62, 2.05, 0.68), Vector3(-1.22, 1.02, 0.0), Color(0.67, 0.63, 0.49))
	_add_box(landmark, "Karst_Rim_Right", Vector3(0.62, 2.05, 0.68), Vector3(1.22, 1.02, 0.0), Color(0.67, 0.63, 0.49))
	_add_box(landmark, "Karst_Rim_Cap", Vector3(3.05, 0.60, 0.80), Vector3(0.0, 2.02, 0.0), Color(0.74, 0.68, 0.52))
	_add_label(landmark, "Olho de Pedra Oca", 3.2)


func _add_box(parent: Node3D, node_name: String, size: Vector3, offset: Vector3, color: Color) -> void:
	var block := MeshInstance3D.new()
	block.name = node_name
	var box := BoxMesh.new()
	box.size = size
	block.mesh = box
	block.position = offset
	block.material_override = _flat_material(color)
	parent.add_child(block)


func _add_label(parent: Node3D, text_value: String, height: float) -> void:
	var label := Label3D.new()
	label.name = "Nameplate"
	label.text = text_value
	label.position.y = height
	label.pixel_size = 0.018
	label.font_size = 32
	label.outline_size = 7
	label.outline_modulate = Color(0.06, 0.08, 0.08, 0.95)
	label.modulate = Color(0.95, 0.92, 0.80)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
