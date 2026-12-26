shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
void vertex() { point = VERTEX; }
void fragment() {
	float face = 0.5 + 0.5 * sin(UV.x * 19.0 + 1.4);
	vec3 base = mix(vec3(0.028, 0.022, 0.22), vec3(0.27, 0.08, 0.64), face);
	vec3 cap = mix(vec3(0.09, 0.77, 1.0), vec3(0.69, 0.36, 1.0), face);
	float band = smoothstep(0.8, 1.0, length(point.xz) / max(0.1, 1.0 - UV.y * 0.29));
	vec3 ice = mix(base, cap, pow(UV.y, 2.4)) * (0.7 + 0.3 * face);
	ALBEDO = ice;
	EMISSION = ice * (0.56 + 0.45 * band) + cap * smoothstep(0.76, 1.0, UV.y) * 0.55;
	ROUGHNESS = 0.21;
	METALLIC = 0.12;
}
