shader_type spatial;
// Snow for terrain, banks, roofs and snowmen: world triplanar detail, sparkle and
// a soft blue scatter in the shade.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float scale = 0.28;
uniform float bump = 1.0;
uniform float sparkle = 1.0;
uniform bool local_space = false;
uniform vec3 tint : source_color = vec3(0.90, 0.94, 1.0);
uniform vec3 scatter : source_color = vec3(0.20, 0.36, 0.72);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = local_space ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
// one projected sample set: albedo luminance in x, detail normal in yz
vec3 tap(vec2 uv, vec2 dx, vec2 dy, float fine) {
	float l = dot(textureGrad(tex_a, uv, dx, dy).rgb, vec3(0.33));
	vec2 n = textureGrad(tex_n, uv, dx, dy).xy * 2.0 - 1.0;
	if (fine > 0.01) n += (textureGrad(tex_n, uv * 5.3, dx * 5.3, dy * 5.3).xy * 2.0 - 1.0) * fine;
	return vec3(l, n);
}
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void fragment() {
	vec3 n0 = normalize(wn);
	vec3 w = pow(abs(n0), vec3(4.0)); w /= (w.x + w.y + w.z);
	float dist = length(VERTEX);
	vec3 p = wp * scale;
	w = max(w - 0.04, 0.0); w /= (w.x + w.y + w.z);        // most snow needs a single projection
	vec3 px = dFdx(p), py = dFdy(p);
	float fine = 0.55 * smoothstep(26.0, 4.0, dist);
	vec3 tx = vec3(0.0), ty = vec3(0.0), tz = vec3(0.0);
	if (w.x > 0.0) tx = tap(p.zy, px.zy, py.zy, fine);
	if (w.y > 0.0) ty = tap(p.xz, px.xz, py.xz, fine);
	if (w.z > 0.0) tz = tap(p.xy, px.xy, py.xy, fine);
	vec3 d = vec3(0.0, tx.z, tx.y) * w.x + vec3(ty.y, 0.0, -ty.z) * w.y + vec3(tz.y, tz.z, 0.0) * w.z;
	vec3 n = normalize(n0 + d * bump * 0.8);
	vec3 vn = local_space ? normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * n, 0.0)).xyz) : normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = vn;
	float broad = texture(noise, wp.xz * 0.013).r;
	float lum = tx.x * w.x + ty.x * w.y + tz.x * w.z;
	ALBEDO = tint * mix(0.80, 1.0, clamp(lum * 1.35, 0.0, 1.0)) * mix(0.90, 1.0, broad);
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
	// cheap subsurface: thin blue bleed facing away from the eye
	float rim = pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 2.5);
	BACKLIGHT = scatter * 0.35;
	EMISSION = scatter * 0.016 * rim;
	// sparkle: sparse crystals that flash as the camera moves
	if (sparkle > 0.0 && dist < 18.0) {
		vec3 cell = floor(wp * 95.0);
		float h = hash(cell);
		vec3 r = normalize(vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 11.3)) * 2.0 - 1.0 + vn * 1.2);
		float g = step(0.985, h) * pow(clamp(dot(r, VIEW), 0.0, 1.0), 22.0);
		EMISSION += vec3(0.8, 0.9, 1.0) * g * 1.6 * sparkle * smoothstep(18.0, 5.0, dist);
	}
}
