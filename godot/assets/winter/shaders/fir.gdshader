shader_type spatial;
render_mode cull_disabled, diffuse_burley, alpha_to_coverage;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cut = 0.42;
uniform float sway = 1.0;
varying float var;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	var = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5);
	float t = TIME * 0.9 + o.x * 0.21 + o.z * 0.17;
	float g = COLOR.g * sway;
	VERTEX.y += sin(t * 1.7 + COLOR.b * 6.28) * 0.028 * g;
	VERTEX.xz += vec2(sin(t), cos(t * 0.83)) * (0.0016 * VERTEX.y + 0.02 * g);
}
void fragment() {
	vec4 c = texture(tex, UV);
	// keep coverage in the distance, where mipmapped alpha would thin the tree out
	vec2 s = vec2(textureSize(tex, 0)); vec2 dx = dFdx(UV * s), dy = dFdy(UV * s);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(c.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * s;
	float snow = smoothstep(0.38, 0.62, min(c.r, min(c.g, c.b)));
	vec3 needles = c.rgb * vec3(0.42, 0.62, 0.62) * mix(0.75, 1.15, var);
	vec3 under = vec3(0.028, 0.046, 0.040);
	vec3 top = mix(needles, c.rgb * vec3(0.92, 0.95, 1.0), snow);
	vec3 low = mix(needles * 0.6, under, snow);
	ALBEDO = (FRONT_FACING ? top : low) * mix(0.35, 1.0, COLOR.r);
	AO = COLOR.r; AO_LIGHT_AFFECT = 0.4;
	vec3 n = texture(tex_n, UV).xyz;
	NORMAL_MAP = n; NORMAL_MAP_DEPTH = 0.9;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.85; SPECULAR = 0.2;
	BACKLIGHT = vec3(0.05, 0.08, 0.07) * (1.0 - snow * 0.5);
}
