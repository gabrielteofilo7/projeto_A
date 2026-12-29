shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;
varying vec3 world_normal;

uniform sampler2D detail_normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float detail_normal_scale = 30.0;
uniform float detail_normal_strength = 0.12;
uniform float roughness_min = 0.82;
uniform float roughness_max = 0.96;
uniform vec3 grass_shadow_color = vec3(0.105, 0.255, 0.065);
uniform vec3 grass_sunlit_color = vec3(0.235, 0.425, 0.105);
uniform vec3 grass_bloom_color = vec3(0.34, 0.49, 0.15);
uniform vec3 dirt_shadow_color = vec3(0.32, 0.205, 0.11);
uniform vec3 dirt_sunlit_color = vec3(0.49, 0.345, 0.19);
uniform float path_half_width = 1.8;
uniform float path_edge_width = 0.75;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 fraction = fract(position);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	float lower = mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), fraction.x);
	float upper = mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), fraction.x);
	return mix(lower, upper, fraction.y);
}

float triplanar_value_noise(vec3 position, vec3 weights) {
	float along_x = value_noise(position.zy);
	float along_y = value_noise(position.xz);
	float along_z = value_noise(position.xy);
	return dot(vec3(along_x, along_y, along_z), weights);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 ground_position = world_position.xz;
	vec3 triplanar_weights = pow(abs(normalize(world_normal)), vec3(4.0));
	triplanar_weights /= max(triplanar_weights.x + triplanar_weights.y + triplanar_weights.z, 0.0001);
	float broad_noise = triplanar_value_noise(world_position * 0.18, triplanar_weights);
	float patch_noise = value_noise(ground_position * 0.38 + vec2(9.2, -4.7));
	float fine_noise = value_noise(ground_position * 1.8);
	vec3 grass = mix(grass_shadow_color, grass_sunlit_color, smoothstep(0.08, 0.92, broad_noise));
	float sunlit_patch_mask = smoothstep(0.52, 0.79, patch_noise) * 0.6;
	grass = mix(grass, grass_bloom_color, sunlit_patch_mask);
	grass *= mix(0.96, 1.035, fine_noise);

	float path_line = abs(ground_position.x - ground_position.y);
	float path_mask = 1.0 - smoothstep(path_half_width, path_half_width + path_edge_width, path_line);
	vec3 dirt = mix(dirt_shadow_color, dirt_sunlit_color, fine_noise);
	ALBEDO = mix(grass, dirt, path_mask);
	ROUGHNESS = mix(roughness_min, roughness_max, fine_noise);

	vec3 base_normal = normalize(world_normal);
	vec3 reference_axis = abs(base_normal.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 tangent = normalize(reference_axis - base_normal * dot(reference_axis, base_normal));
	vec3 bitangent = normalize(cross(tangent, base_normal));
	vec3 detail_normal = texture(detail_normal_map, UV * detail_normal_scale).xyz * 2.0 - 1.0;
	detail_normal.xy *= detail_normal_strength;
	detail_normal = normalize(detail_normal);
	vec3 mapped_world_normal = normalize(
		tangent * detail_normal.x + bitangent * detail_normal.y + base_normal * detail_normal.z
	);
	NORMAL = normalize((VIEW_MATRIX * vec4(mapped_world_normal, 0.0)).xyz);
}
