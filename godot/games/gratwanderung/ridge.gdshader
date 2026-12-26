shader_type spatial;

// The strip passes the skater in place. Its sides and the luminous inlays
// narrow together, so ten independent lanes still cost just ten draws.
uniform float metres;
uniform sampler2D course : repeat_disable, filter_linear;
uniform float start;
uniform float density;
uniform float depth_scale;
uniform float goal;
uniform float bump_at = -100.0;
uniform float best = -100.0;
uniform vec3 ice_tint : source_color;
uniform vec3 team : source_color;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying float edge;
varying float pinch;
void vertex() {
	// The skater is at world Z = 0, with the course ahead at negative Z.
	// As distance increases, the markings slide back towards the camera.
	float s = metres - (MODEL_MATRIX * vec4(VERTEX, 1.0)).z / depth_scale;
	float u = ((s - start) * density + 0.5) / float(textureSize(course, 0).x);
	vec4 path = textureLod(course, vec2(u, 0.5), 0.0);
	// Two chevrons appear on the ice just before each pinch.
	float ahead = textureLod(course, vec2(u + 7.0 * density / float(textureSize(course, 0).x), 0.5), 0.0).w;
	pinch = smoothstep(0.25, 0.7, path.w - ahead);
	VERTEX.y += 0.16 * (1.0 - smoothstep(0.0, 1.3, abs(s - bump_at)));
	edge = VERTEX.x;
	VERTEX.x *= path.z;
	local = vec3(VERTEX.x, VERTEX.y, s);
	VERTEX.xy += path.xy;
}
void fragment() {
	float aa = clamp(fwidth(local.z), 0.015, 0.3);
	float stripe = 1.0 - smoothstep(0.035, 0.11 + aa, abs(mod(local.z + 2.5, 5.0) - 2.5));
	float record = 1.0 - smoothstep(0.12, 0.2 + aa, abs(local.z - best));
	float snow = 1.0 - smoothstep(0.35, 1.25, abs(local.z - bump_at));
	float grain = texture(noise_tex, local.xz * vec2(0.65, 0.13)).g;
	float frost = texture(noise_tex, local.xy * 0.8 + vec2(local.z * 0.06, 0.0)).r;
	vec3 ice = mix(vec3(0.025, 0.18, 0.37), ice_tint,
		smoothstep(-0.7, 0.53, local.y + 0.25 * (grain + frost - 1.0)));
	float trim = smoothstep(0.8, 0.94, abs(edge)) * smoothstep(0.23, 0.35, local.y);
	vec3 detail = mix(team, vec3(1.0, 0.82, 0.4), stripe);
	ALBEDO = mix(ice, detail, trim);
	EMISSION = ice * 0.08 + detail * trim * 0.48 + stripe * 0.24;
	float arrow = abs(mod(local.z + abs(local.x) * 1.55, 2.6) - 1.3);
	float warning = pinch * (1.0 - smoothstep(0.2, 0.3 + aa, arrow)) * (1.0 - smoothstep(0.62, 0.78, abs(edge)));
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.40, 0.035), warning);
	EMISSION += vec3(0.52, 0.15, 0.01) * warning;
	// The gold seam marks this skater's previous best. The only
	// chequered line is the finish at the far end of the run.
	vec3 gold = vec3(1.0, 0.57, 0.045);
	ALBEDO = mix(ALBEDO, vec3(0.92, 0.98, 1.0), snow);
	ALBEDO = mix(ALBEDO, gold, record);
	EMISSION += gold * record * 1.4;
	float checks = mod(floor(local.x * 4.0) + floor((local.z - goal) * 4.0), 2.0);
	float line = 1.0 - smoothstep(0.47, 0.5 + aa, abs(local.z - goal));
	ALBEDO = mix(ALBEDO, mix(vec3(0.012, 0.03, 0.07), vec3(1.0), checks), line);
	ROUGHNESS = mix(0.17 + grain * 0.28, 0.88, snow);
}
