shader_type spatial;
// Wet fish skin in object space: back, flank and belly tones, scales, spots or bars; also drives the wriggle.
render_mode cull_disabled;
uniform vec3 back : source_color = vec3(0.16, 0.22, 0.12);
uniform vec3 flank : source_color = vec3(0.62, 0.58, 0.40);
uniform vec3 belly : source_color = vec3(0.90, 0.88, 0.80);
uniform vec3 accent : source_color = vec3(0.70, 0.20, 0.12);
uniform float bars = 0.0;
uniform float spots = 1.0;
uniform float metal = 0.15;
uniform float half_h = 0.11;
uniform bool fin = false;
uniform float wriggle = 0.0;
varying vec3 lp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
void vertex() {
	lp = VERTEX;
	VERTEX.z += sin(VERTEX.x * 5.0 + TIME * 17.0) * 0.075 * wriggle * smoothstep(0.45, -0.5, VERTEX.x);
}
void fragment() {
	float v = lp.y / half_h;
	if (fin) {
		float ray = 0.5 + 0.5 * sin(atan(lp.y, lp.x + 0.30) * 90.0);
		ALBEDO = mix(accent, flank, 0.35) * (0.45 + 0.55 * ray); ROUGHNESS = 0.3; BACKLIGHT = accent * 0.5; CLEARCOAT = 0.6;
	} else {
		vec3 c = mix(flank, back, smoothstep(0.05, 0.65, v)); c = mix(c, belly, smoothstep(-0.15, -0.6, v));
		vec2 q = vec2(lp.x * 62.0, lp.y * 62.0); q.x += 0.5 * mod(floor(q.y), 2.0); vec2 f = fract(q) - vec2(0.2, 0.5);
		float sc = smoothstep(0.62, 0.40, length(f)); float body_ = smoothstep(0.30, 0.24, lp.x);
		c *= mix(1.0, 0.72 + 0.40 * sc, body_);
		c = mix(c, back * 0.55, bars * smoothstep(0.35, 0.75, sin(lp.x * 34.0 + sin(lp.y * 20.0) * 0.6)) * smoothstep(-0.55, 0.1, v) * body_);
		vec2 g = lp.xy * 21.0; vec2 id = floor(g); vec2 o = vec2(h2(id), h2(id + 7.0)) * 0.5 + 0.25; float sp = smoothstep(0.17, 0.11, length(fract(g) - o)) * step(0.35, h2(id + 3.0)) * smoothstep(-0.5, 0.0, v);
		c = mix(c, h2(id + 11.0) > 0.6 ? accent : back * 0.35, sp * spots);
		float gill = smoothstep(0.012, 0.0, abs(length((lp.xy - vec2(0.36, 0.0)) * vec2(1.0, 0.75)) - 0.085)) * step(lp.x, 0.33); c *= 1.0 - 0.6 * gill;
		c *= 1.0 - 0.7 * smoothstep(0.006, 0.0, abs(lp.y + 0.006 + (0.5 - lp.x) * 0.10)) * step(0.435, lp.x);    // mouth
		ALBEDO = c; METALLIC = metal; ROUGHNESS = mix(0.34, 0.24, sc); SPECULAR = 0.7; CLEARCOAT = 0.8; CLEARCOAT_ROUGHNESS = 0.08; RIM = 0.3;
	}
}
