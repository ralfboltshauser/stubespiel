shader_type spatial;
// Lake ice. A clear surface with scratches over two parallax layers (veins, then deep cracks and
// bubbles) above dark water; house rings frozen in below the surface; wind-blown snow on top.
// Ambient comes from uniforms because reflections use the planar pass from lake.gd.
render_mode ambient_light_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D refl : filter_linear, repeat_disable;
uniform sampler2D layers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surf : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore : filter_linear;
uniform sampler2D wear : filter_linear, repeat_disable;   // r: polished tracks in the rink
uniform vec4 rink = vec4(0.0, 11.6, 2.5, 15.4);            // centre xz, half size
uniform float rink_on = 1.0;
uniform vec4 clearing = vec4(0.0, 0.0, 0.0, 0.0);          // xz, radius: swept area without lines
uniform vec4 holes[10];                                     // xz, radius, on
uniform vec3 ambient : source_color = vec3(0.21, 0.33, 0.50);
uniform float ambient_energy = 0.6;
uniform vec4 fish[20];                                      // xz, heading, visibility (0 = none)
uniform vec4 fish_form[20];                                 // length, tail phase, depth, kind: 0 fish, 1 gold, 2 sheep, 3 seal
uniform float under_glow = 0.0;                            // light in the water below the holes
uniform vec4 marker = vec4(0.0);                           // xz, radius, strength: predicted stop
uniform vec3 marker_color : source_color = vec3(1.0);
uniform vec3 ring_a : source_color = vec3(0.10, 0.36, 0.72);
uniform vec3 ring_b : source_color = vec3(0.80, 0.13, 0.10);
uniform vec3 ring_c : source_color = vec3(1.0, 0.74, 0.20);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float aa(float d) { float w = fwidth(d); return smoothstep(w, -w, d); }
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	for (int i = 0; i < 10; i++) { if (holes[i].w > 0.5) {
		vec2 hd = wp.xz - holes[i].xy; float an = atan(hd.y, hd.x);
		if (length(hd) < holes[i].z * (1.0 + 0.025 * sin(an * 5.0 + float(i)) + 0.015 * sin(an * 11.0))) discard;
	} }
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);   // surface to eye
	float dist = length(VERTEX);
	vec2 par = -V.xz / max(V.y, 0.08) / 1.31;
	vec2 p = wp.xz;
	float inr = box(p - rink.xy, rink.zw, 0.05);
	float rk = rink_on * smoothstep(0.10, -0.10, inr);
	vec2 cd = p - clearing.xy;
	float n_lo = texture(noise, p * 0.017).r, n_mid = texture(noise, p * 0.09).g, n_hi = texture(noise, p * 0.5).b;
	float sw = (clearing.z > 0.0) ? smoothstep(1.6, -1.6, length(cd) - clearing.z + (n_mid - 0.5) * 5.0) : 0.0;
	float open = max(rk, sw);

	// --- wind-blown snow on the lake -------------------------------------------------------
	float sh = texture(shore, p / 480.0 + 0.5).r;
	float drift = texture(noise, p * vec2(0.030, 0.012) + 0.3).g;
	float grain = texture(snow_n, p * 0.21).x - 0.5;
	float cover = (n_lo - 0.5) * 1.5 + (drift - 0.5) * 1.25 + (n_mid - 0.5) * 0.40 + grain * 0.35;
	cover = cover + 0.10 + smoothstep(0.35, 0.92, sh) * 1.4;
	cover = mix(cover, -0.62 + grain * 0.3 + (n_mid - 0.5) * 0.5, open);
	// crumbs of snow along the kerbs
	cover += rk * smoothstep(-0.55, 0.0, inr) * (0.42 + (n_mid - 0.5) * 1.5 + grain * 0.6);
	float s_snow = smoothstep(0.0, 0.26, cover);
	float frost = smoothstep(-0.55, 0.30, cover);

	// --- depth layers ----------------------------------------------------------------------
	vec3 s0 = texture(surf, p * 0.42).xyz;
	vec3 s1 = texture(surf, p * 0.11 + 0.37).xyz;
	float l1 = texture(layers, (p + par * 0.05) * 0.19).r;
	vec3 lb = texture(layers, (p + par * 0.05) * 0.55 + 0.21).rgb;
	float l2 = texture(layers, (p + par * 0.28) * 0.12 + 0.6).g;
	float b2 = texture(layers, (p + par * 0.16) * 0.40).b;
	float deep = texture(noise, (p + par * 0.9) * 0.05).r;
	vec3 abyss = mix(vec3(0.004, 0.020, 0.038), vec3(0.012, 0.062, 0.085), deep);
	vec3 col = abyss;
	col = mix(col, vec3(0.10, 0.27, 0.34), l2 * l2 * 0.75);
	col = mix(col, vec3(0.42, 0.60, 0.68), b2 * 0.55);
	col = mix(col, vec3(0.46, 0.63, 0.70), l1 * l1 * 0.50);
	col = mix(col, vec3(0.55, 0.70, 0.76), lb.b * 0.35 + lb.r * lb.r * 0.10);

	// --- life under the ice ------------------------------------------------------------------
	vec3 lit = vec3(0.0);
	if (under_glow > 0.0) {
		float g = 0.0;
		for (int i = 0; i < 10; i++) if (holes[i].w > 0.5) { vec2 h = p + par * 0.5 - holes[i].xy; g += exp(-dot(h, h) * 0.42); }
		g = min(g, 1.0) * under_glow;
		col += vec3(0.04, 0.34, 0.40) * g * (0.8 + 0.5 * deep);
		lit = vec3(0.012, 0.125, 0.150) * g * (0.7 + 0.6 * deep);          // lanterns lowered into the water
		for (int i = 0; i < 20; i++) if (fish[i].w > 0.01) {
			vec2 f = p + par * fish_form[i].z - fish[i].xy; float cs = cos(fish[i].z), sn_ = sin(fish[i].z);
			vec2 b = vec2(f.x * cs + f.y * sn_, -f.x * sn_ + f.y * cs) / fish_form[i].x;       // nose towards +x, unit length
			float kind = fish_form[i].w;
			if (kind > 2.5) b.y *= 0.62;                                                  // the seal is a stout one
			if (abs(b.x) < 0.75 && abs(b.y) < 0.5) {
				b.y += sin(b.x * 5.0 + fish_form[i].y) * 0.055 * smoothstep(0.45, -0.5, b.x);
				float t = clamp(0.5 - b.x, 0.0, 1.0);
				float w = 0.115 * pow(sin(3.14159 * pow(clamp(t / 0.86, 0.0, 1.0), 0.62)), 0.8) * step(t, 0.86);
				float body_ = smoothstep(0.035, -0.015, abs(b.y) - w) * step(abs(b.x), 0.5);
				float tl = smoothstep(0.04, -0.01, abs(b.y) - (t - 0.74) * 0.62) * smoothstep(0.76, 0.80, t) * smoothstep(1.0, 0.93, t);
				float fn = smoothstep(0.03, -0.01, abs(b.y + 0.0) - 0.20 + abs(b.x - 0.12) * 1.6) * 0.6;
				float shape = max(max(body_, tl), fn);
				if (kind > 1.5 && kind < 2.5) {                                            // woolly, with a head and four legs
					float wa = atan(b.y, b.x);
					shape = smoothstep(0.03, -0.02, length(b * vec2(1.0, 1.35)) - 0.31 - 0.025 * sin(wa * 9.0));
					shape = max(shape, smoothstep(0.03, -0.02, length(b - vec2(0.36, 0.0)) - 0.12));
					vec2 leg = vec2(abs(b.x + 0.02) - 0.16, abs(b.y) - 0.27 - 0.03 * sin(fish_form[i].y));
					shape = max(shape, smoothstep(0.02, -0.02, max(abs(leg.x) - 0.035, abs(leg.y) - 0.09)));
				}
				float m = clamp(shape, 0.0, 1.0) * fish[i].w;
				col = mix(col, vec3(0.002, 0.012, 0.022), m * 0.96); lit *= 1.0 - 0.95 * m;
				col += vec3(0.10, 0.28, 0.30) * m * smoothstep(0.02, 0.0, abs(b.y) - 0.012) * body_ * 0.6;    // light along the back
				if (kind > 0.5 && kind < 1.5) { col = mix(col, vec3(0.95, 0.55, 0.10), m); lit += vec3(0.85, 0.42, 0.05) * m; }
			}
		}
	}

	// --- the prepared sheet: milky, flooded ice with rings frozen in 2 cm down --------------
	vec2 q = p + par * 0.030;
	float body = rk * (0.34 + 0.22 * n_mid);
	vec3 milk = vec3(0.33, 0.60, 0.74);
	col = mix(col, milk, body);
	if (rink_on > 0.5) {
		float r = length(q); float ag = 0.90 + 0.10 * texture(noise, q * 0.8).b; float line = 0.0;
		float worn = 0.80 + 0.35 * (texture(noise, q * 0.35).g - 0.5) - 0.25 * l1;
		vec3 paint = col; float pa = 0.0;
		float o = aa(r - 1.80); paint = mix(paint, ring_a, o); pa = max(pa, o);
		o = aa(r - 1.20); paint = mix(paint, vec3(0.70, 0.77, 0.80), o);
		o = aa(r - 0.60); paint = mix(paint, ring_b, o);
		o = aa(r - 0.20); paint = mix(paint, ring_c, o);
		// thin white joints between the rings
		float j = max(max(aa(abs(r - 1.80) - 0.012), aa(abs(r - 1.20) - 0.012)), max(aa(abs(r - 0.60) - 0.010), aa(abs(r - 0.20) - 0.010)));
		paint = mix(paint, vec3(0.85, 0.90, 0.92), j); pa = max(pa, j);
		// centre line, tee line, hog line, throwing line
		line = max(aa(abs(q.x) - 0.012) * step(q.y, 24.6), aa(abs(q.y) - 0.012) * step(1.8, abs(q.x)));
		line = max(line, max(aa(abs(q.y - 6.4) - 0.045), aa(abs(q.y - 21.6) - 0.045)));
		vec3 lc = (abs(q.y - 6.4) < 0.1 || abs(q.y - 21.6) < 0.1) ? ring_b * 0.9 : vec3(0.04, 0.09, 0.16);
		paint = mix(paint, lc, line * (1.0 - pa)); pa = max(pa, line);
		col = mix(col, paint * ag, pa * clamp(worn, 0.0, 1.0) * rk);
		// a milky film of ice above the paint
		col = mix(col, vec3(0.62, 0.74, 0.80), rk * (0.07 + 0.22 * l1 * l1 + 0.30 * lb.b));
	}
	float scr = max(s0.z, s1.z * 0.8) * smoothstep(40.0, 8.0, dist);
	col = mix(col, vec3(0.75, 0.84, 0.90), scr * 0.30);
	float wr = (rink_on > 0.5) ? texture(wear, (p - rink.xy) / (rink.zw * 2.0) + 0.5).r * rk : 0.0;
	col = mix(col, vec3(0.62, 0.72, 0.80), frost * 0.42 * (1.0 - 0.8 * wr));

	// --- surface ---------------------------------------------------------------------------
	vec2 nm = (s0.xy * 2.0 - 1.0) * 0.55 + (s1.xy * 2.0 - 1.0) * 0.5;
	nm += (vec2(n_hi, texture(noise, p * 0.5 + 0.5).b) - 0.5) * 0.05 * (1.0 + 2.0 * rk) * smoothstep(12.0, 2.0, dist);          // pebble
	nm += (vec2(n_mid, texture(noise, p * 0.09 + 0.5).g) - 0.5) * 0.035;                            // swell
	nm *= mix(1.0, 0.35, wr) * smoothstep(120.0, 10.0, dist);
	vec2 sn = texture(snow_n, p * 0.33).xy * 2.0 - 1.0;
	float e = 0.12; vec2 cg = vec2(texture(noise, (p + vec2(e, 0.0)) * 0.09).g, texture(noise, (p + vec2(0.0, e)) * 0.09).g) - n_mid;
	vec3 N = normalize(vec3(mix(nm, sn * 0.75 - cg * 0.7, s_snow).x, 1.0, mix(vec2(nm.x, -nm.y), vec2(sn.x, -sn.y) * 0.75 - cg * 0.7, s_snow).y));
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	vec3 snowc = vec3(0.84, 0.89, 0.97) ;
	vec3 a = mix(col, snowc, s_snow);
	ALBEDO = a;
	ROUGHNESS = mix(mix(0.13, 0.42, frost), 0.8, s_snow) * mix(1.0, 0.7, wr);
	SPECULAR = 0.5;

	// --- planar reflection -----------------------------------------------------------------
	float cosv = clamp(dot(N, V), 0.0, 1.0);
	float F = 0.045 + 0.955 * pow(1.0 - cosv, 5.0);
	F *= (1.0 - s_snow) * mix(1.0, 0.45, frost * (1.0 - wr));
	vec2 suv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(N.x, N.z) * vec2(0.10, 0.22) * (0.25 + 0.75 * clamp(4.0 / dist, 0.0, 1.0));
	float blur = mix(0.0030, 0.013, frost) * mix(1.0, 0.6, wr);
	vec3 rf = vec3(0.0); float ws = 0.0;
	for (int i = 0; i < 13; i++) {
		float t = (float(i) + 0.5) / 13.0; float an = float(i) * 2.39996;
		vec2 o = vec2(cos(an), sin(an)) * sqrt(t); float w = exp(-t * 1.6);
		vec3 c = texture(refl, clamp(suv + o * blur * vec2(0.55, 2.3), vec2(0.002), vec2(0.998))).rgb;
		c = min(c, vec3(9.0)); rf += c * w; ws += w;
	}
	rf /= ws;
	vec3 amb = ambient * ambient_energy;
	EMISSION = a * amb * (1.0 - F) + rf * F + lit * (1.0 - F) * (1.0 - s_snow);

	// --- guidance: a soft light where the stone will come to rest -----------------------------
	if (marker.w > 0.0) {
		float md = length(p - marker.xy); float k = 1.0 + 0.05 * sin(TIME * 5.0);
		float ringm = exp(-pow((md - marker.z * k) / 0.022, 2.0)) + 0.35 * exp(-pow((md - marker.z * k) / 0.09, 2.0)) + 0.10 * smoothstep(marker.z, 0.0, md);
		EMISSION += marker_color * ringm * marker.w;
	}
	// spindrift skating over the surface
	float dr = texture(noise, p * vec2(0.05, 0.16) + vec2(TIME * 0.055, TIME * 0.012)).g * texture(noise, p * vec2(0.13, 0.42) + vec2(TIME * 0.12, 0.0)).b;
	EMISSION += amb * smoothstep(0.30, 0.50, dr) * 0.20 * (1.0 - s_snow) * smoothstep(3.0, 16.0, dist) * (1.0 - 0.6 * rk);
}
