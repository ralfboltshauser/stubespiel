shader_type spatial;
// Dark water in the ice hole, with rings running out from the float.
render_mode specular_schlick_ggx;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float stir = 0.0;      // 0 calm, 1 boiling
uniform float ring_t = 9.0;    // seconds since the last splash
varying vec3 lp; varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(lp.xz); vec2 d = lp.xz / max(r, 0.001);
	float front = ring_t * 0.55;      // one wave packet travelling outwards
	float w = sin((r - front) * 46.0) * exp(-pow((r - front) * 9.0, 2.0)) * exp(-ring_t * 1.2) + sin(r * 24.0 - TIME * 2.2) * 0.02;
	vec2 n = d * w * 0.55 + (texture(noise, wp.xz * 0.9 + TIME * 0.05).gb - 0.5) * (0.25 + 1.5 * stir);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
	ALBEDO = vec3(0.004, 0.030, 0.040); ROUGHNESS = 0.05; SPECULAR = 0.8;
	EMISSION = vec3(0.010, 0.085, 0.095) * (0.8 + w);
}
