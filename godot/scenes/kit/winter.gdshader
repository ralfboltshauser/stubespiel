shader_type canvas_item;
// Alpine winter evening: night sky, two ridges, a snowy slope with lit chalets, falling snow.

uniform vec4 tint = vec4(0.08, 0.13, 0.23, 1.0);
uniform vec2 res = vec2(1920.0, 1080.0);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float tri(float x) { return abs(fract(x) - 0.5) * 2.0; }

float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(vec2(i, 3.7)), hash(vec2(i + 1.0, 3.7)), f * f * (3.0 - 2.0 * f));
}

float ridge(float x, float s) {
	return 0.55 * tri(x * 0.9 + s) + 0.28 * tri(x * 2.1 + s * 1.7) + 0.10 * tri(x * 5.3 + s * 2.3) + 0.05 * vnoise(x * 22.0 + s * 9.0);
}

float slope(float x) { return 0.865 + 0.022 * sin(x * 2.3 + 0.6) + 0.012 * sin(x * 5.1); }

// One chalet at c (base centre), half width w. Returns rgba to blend.
vec4 chalet(vec2 p, vec2 c, float w, float seed) {
	vec2 q = (p - c) / w;               // y up is negative
	vec4 o = vec4(0.0);
	float roof = -1.0 + abs(q.x) * 0.55; // roof line
	if (abs(q.x) < 0.95 && q.y < 0.15 && q.y > roof) o = vec4(0.17, 0.11, 0.12, 1.0);
	if (abs(q.x) < 1.25 && q.y > roof - 0.24 && q.y < roof + 0.02) o = vec4(0.72, 0.79, 0.90, 1.0);
	vec2 g = vec2(abs(q.x) - 0.42, q.y + 0.28);
	float flick = 0.92 + 0.08 * sin(TIME * (1.3 + seed) + seed * 9.0);
	if (abs(g.x) < 0.19 && abs(g.y) < 0.17) {
		o = vec4(1.0, 0.76, 0.40, 1.0) * flick;
		if (abs(g.x) < 0.025 || abs(g.y) < 0.02) o = vec4(0.45, 0.25, 0.15, 1.0);
		o.a = 1.0;
	}
	return o;
}

void fragment() {
	vec2 p = vec2(UV.x * res.x / res.y, UV.y);
	vec3 base = tint.rgb;
	vec3 col = mix(base * 0.62, mix(base, vec3(0.34, 0.45, 0.66), 0.42), smoothstep(0.0, 0.85, p.y));

	// stars
	vec2 sg = p * 34.0;
	vec2 sc = floor(sg);
	float sr = hash(sc);
	if (sr > 0.86) {
		vec2 sp = vec2(hash(sc + 1.3), hash(sc + 7.1)) * 0.7 + 0.15;
		float tw = 0.55 + 0.45 * sin(TIME * (0.6 + sr) + sr * 80.0);
		col += vec3(0.95, 0.92, 0.82) * smoothstep(0.07, 0.0, length(fract(sg) - sp)) * tw * smoothstep(0.6, 0.1, p.y);
	}

	// far ridge with snow on top
	float h1 = 0.74 - 0.27 * ridge(p.x * 0.62, 0.23);
	if (p.y > h1) {
		vec3 rock = mix(base, vec3(0.24, 0.33, 0.50), 0.55);
		vec3 snow = mix(base, vec3(0.55, 0.65, 0.82), 0.55);
		float line = h1 + 0.035 + 0.05 * vnoise(p.x * 26.0) + 0.02 * vnoise(p.x * 90.0);
		col = mix(rock, snow, smoothstep(0.008, -0.008, p.y - line));
		col = mix(col, mix(base, vec3(0.42, 0.50, 0.68), 0.5), smoothstep(h1, 0.92, p.y) * 0.6);
	}
	// near ridge, wooded
	float h2 = 0.84 - 0.13 * ridge(p.x * 0.95 + 4.0, 0.71) - 0.012 * tri(p.x * 46.0) - 0.008 * tri(p.x * 77.0);
	if (p.y > h2) col = mix(base * 0.72, vec3(0.16, 0.25, 0.36), 0.45);

	// warm light rising from the village
	col += vec3(1.0, 0.58, 0.28) * 0.20 * exp(-pow((p.y - 0.86) / 0.10, 2.0));

	float h3 = slope(p.x);
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float x = 0.12 + fi * 0.315 + 0.06 * sin(fi * 2.7);
		float w = 0.021 + 0.006 * sin(fi * 4.1);
		vec2 c = vec2(x, slope(x) - 0.002);
		vec4 ch = chalet(p, c, w, fi * 0.37);
		col = mix(col, ch.rgb, ch.a);
		vec2 gd = (p - c + vec2(0.0, w * 0.3)) / (w * 3.6);
		col += vec3(1.0, 0.60, 0.26) * 0.22 * exp(-dot(gd, gd) * 2.0);
	}
	if (p.y > h3) {
		vec3 near = mix(base, vec3(0.46, 0.56, 0.76), 0.60);
		col = mix(near, mix(base, vec3(0.24, 0.32, 0.50), 0.6), smoothstep(h3, 1.02, p.y));
		col += vec3(1.0, 0.62, 0.30) * 0.10 * smoothstep(h3 + 0.05, h3, p.y);
	}

	// falling snow, three depths
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float s = 19.0 - fi * 5.5;
		vec2 q = p * s;
		q.y -= TIME * (0.42 + fi * 0.14);
		q.x += sin(TIME * 0.25 + q.y * 0.35 + fi * 2.0) * 0.5;
		vec2 cell = floor(q);
		float r = hash(cell + fi * 31.0);
		if (r > 0.58) {
			vec2 off = vec2(hash(cell + 3.1), hash(cell + 8.9)) * 0.6 + 0.2;
			col += vec3(0.9, 0.94, 1.0) * smoothstep(0.075 + 0.05 * r, 0.0, length(fract(q) - off)) * (0.24 + fi * 0.10);
		}
	}
	// soft vignette keeps the eye in the middle
	vec2 v = UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.38;
	COLOR = vec4(col, 1.0);
}
