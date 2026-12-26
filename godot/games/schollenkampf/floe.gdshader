shader_type spatial;
// Scratches and fissures stay put as the ice melts. Only the rim moves.
uniform sampler2D layers : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float warning = 0.0;
varying vec2 world;
varying vec2 local;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	local = VERTEX.xz;
}
void fragment() {
	vec3 veins = texture(layers, world * 0.15).rgb;
	vec3 scr = texture(surface_map, world * 0.35).rgb;
	float r = length(local);
	float a = atan(local.x,local.y + 0.0001);
	vec3 ice = mix(vec3(0.057,0.25,0.35), vec3(0.23,0.56,0.68), veins.g);
	ice += vec3(0.29,0.33,0.33) * (veins.r * veins.r + veins.b * 0.34 + scr.z * 0.34);
	float frost = smoothstep(0.86,1.0,r + veins.b * 0.1);
	float border = smoothstep(0.009,0.002,abs(r - 0.918)) * step(-0.5,cos(32.0*a));
	// Six branches of a snowflake drawn under the glass.
	float sector = mod(a + 0.523599, 1.047198) - 0.523599;
	vec2 q = r * vec2(cos(sector), abs(sin(sector)));
	float flake = min(q.y, abs(q.y - q.x + 0.105) + max(0.0,q.y - 0.06));
	float mark = smoothstep(0.010,0.003,flake) * smoothstep(0.22,0.205,r);
	vec3 c = mix(ice, vec3(0.79,0.91,0.98), max(frost,mark * 0.63));
	vec3 trim = mix(vec3(0.66,0.98,1.0),vec3(1.0,0.19,0.025),warning);
	ALBEDO = mix(c,trim,border);
	EMISSION = c * 0.14 + border * trim * (0.35 + warning);
	ROUGHNESS = mix(0.28,0.78,frost);
	NORMAL_MAP = vec3(mix(vec2(0.5),scr.xy,0.35),1.0);
}
