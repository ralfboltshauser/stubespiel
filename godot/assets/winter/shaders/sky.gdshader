shader_type sky;
uniform sampler2D pano : source_color, filter_linear, repeat_enable;
uniform float turn = 0.0;
uniform float energy = 1.0;
void sky() {
	vec3 d = EYEDIR;
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5 + turn, acos(clamp(d.y, -1.0, 1.0)) / PI);
	uv.y = min(uv.y, 0.497);
	vec3 c = textureLod(pano, uv, 0.0).rgb;
	float up = clamp(d.y, 0.0, 1.0);
	float l = dot(c, vec3(0.25, 0.6, 0.15));
	c = mix(vec3(l), c, 1.25);
	// grade a clear sunset into the blue hour: ember at the ridge, then rose, then deep blue
	float az = max(dot(normalize(d.xz + vec2(1e-5)), normalize(vec2(0.45, -1.0))), 0.0);
	vec3 low = mix(vec3(0.20, 0.26, 0.42), vec3(1.0, 0.50, 0.26), pow(az, 3.0));
	vec3 g = mix(low, mix(vec3(0.22, 0.28, 0.46), vec3(0.78, 0.50, 0.38), az * az), smoothstep(0.05, 0.26, up));
	g = mix(g, vec3(0.10, 0.20, 0.42), smoothstep(0.18, 0.55, up));
	g = mix(g, vec3(0.030, 0.070, 0.20), smoothstep(0.45, 1.0, up));
	c = g * (0.45 + 0.9 * c / (c + 0.8));
	if (!AT_CUBEMAP_PASS) {
		vec3 q = d * 210.0; vec3 id = floor(q); vec3 f = fract(q) - 0.5;
		float h = fract(sin(dot(id, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		float s = step(0.9965, h) * smoothstep(0.42, 0.0, length(f)) * smoothstep(0.24, 0.62, up);
		c += vec3(0.85, 0.92, 1.0) * s * (0.25 + 0.75 * fract(h * 917.0)) * (0.75 + 0.25 * sin(TIME * 2.0 + h * 900.0)) * 0.55;
	}
	COLOR = c * energy;
}
