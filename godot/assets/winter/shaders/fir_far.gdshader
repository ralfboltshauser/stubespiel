shader_type spatial;
// Far-forest variant of fir.gdshader: no normal map, no sway, no alpha-to-coverage.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float cut = 0.42;
varying float var;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	var = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5);
}
void fragment() {
	vec4 c = texture(tex, UV);
	// keep coverage in the distance, where mipmapped alpha would thin the tree out
	vec2 s = vec2(textureSize(tex, 0)); vec2 dx = dFdx(UV * s), dy = dFdy(UV * s);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(c.a * (1.0 + lod * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	float snow = smoothstep(0.38, 0.62, min(c.r, min(c.g, c.b)));
	vec3 needles = c.rgb * vec3(0.42, 0.62, 0.62) * mix(0.75, 1.15, var);
	vec3 under = vec3(0.028, 0.046, 0.040);
	vec3 top = mix(needles, c.rgb * vec3(0.92, 0.95, 1.0), snow);
	vec3 low = mix(needles * 0.6, under, snow);
	ALBEDO = (FRONT_FACING ? top : low) * mix(0.35, 1.0, COLOR.r);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.05, 0.08, 0.07) * (1.0 - snow * 0.5);
}
