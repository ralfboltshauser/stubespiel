shader_type spatial;
// Eroded mountains: baked object-space normals, snow held by slope and hollows, rock faces,
// and the last pink light on the summits.
render_mode diffuse_burley;
uniform sampler2D nmap : filter_linear_mipmap_anisotropic;
uniform sampler2D cavity : filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 glow : source_color = vec3(1.0, 0.46, 0.30);
uniform vec3 glow_dir = vec3(0.62, 0.30, 0.72);
uniform float glow_energy = 0.55;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(texture(nmap, UV).xyz * 2.0 - 1.0);
	float cav = texture(cavity, UV).r;
	vec3 r = texture(rock, wp.xy * 0.011).rgb * 0.5 + texture(rock, wp.zy * 0.017).rgb * 0.5;
	float nz = texture(noise, wp.xz * 0.004).g - 0.5 + (texture(noise, wp.xz * 0.02).b - 0.5) * 0.7;
	float strata = texture(noise, vec2(wp.x * 0.0006, wp.y * 0.018)).g - 0.5;
	float snow = smoothstep(0.54, 0.72, n.y + nz * 0.22 + (cav - 0.5) * 0.45 + strata * 0.10);
	float line = smoothstep(60.0, 150.0, wp.y + nz * 70.0);
	vec3 forest = vec3(0.030, 0.045, 0.050) * (0.7 + texture(noise, wp.xz * 0.05).b);
	vec3 g = vec3(dot(r, vec3(0.33))) * vec3(0.24, 0.27, 0.34);
	vec3 col = mix(g, vec3(0.86, 0.91, 1.0), snow);
	col = mix(mix(forest, vec3(0.75, 0.82, 0.95), smoothstep(0.52, 0.75, texture(noise, wp.xz * 0.018).g + nz * 0.4) * 0.6), col, line);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col; ROUGHNESS = 0.9; SPECULAR = 0.15;
	float l = max(dot(n, normalize(glow_dir)), 0.0);
	EMISSION = col * glow * l * smoothstep(170.0, 480.0, wp.y) * glow_energy;
}
