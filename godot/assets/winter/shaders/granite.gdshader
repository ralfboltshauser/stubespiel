shader_type spatial;
// Polished grey granite: three sizes of mineral grain, faint flecks of mica, clear coat.
uniform vec3 base : source_color = vec3(0.33, 0.35, 0.37);
uniform float polish = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
vec3 h3(vec3 p) { p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6))); return fract(sin(p) * 43758.5453); }
vec2 cell(vec3 p) {
	vec3 b = floor(p), f = fract(p); float m = 9.0; float id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z)); vec3 h = h3(b + g); float d = length(g + h - f);
		if (d < m) { m = d; id = h.x; } }
	return vec2(m, id);
}
void fragment() {
	float px = length(fwidth(lp));
	vec2 a = cell(lp * 170.0), b = cell(lp * 380.0 + 5.0);
	float fa = smoothstep(0.009, 0.002, px), fb = smoothstep(0.004, 0.0009, px);
	vec3 c = base;
	c = mix(c, mix(vec3(0.52, 0.53, 0.54), vec3(0.16, 0.17, 0.20), step(0.55, a.y)), fa * step(0.30, abs(a.y - 0.5)) * 0.60);
	c = mix(c, mix(vec3(0.75, 0.74, 0.72), vec3(0.07, 0.08, 0.10), step(0.5, b.y)), fb * step(0.30, abs(b.y - 0.5)) * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.75, 0.32, polish); SPECULAR = 0.5;
	CLEARCOAT = polish * 0.9; CLEARCOAT_ROUGHNESS = 0.06;
}
