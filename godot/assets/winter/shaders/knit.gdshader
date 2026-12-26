shader_type spatial;
// Chunky knitwear in the player's colour, drawn in object space.
uniform vec3 color : source_color = vec3(0.8, 0.2, 0.15);
uniform float stitch = 62.0;
uniform float stripes = 0.0;
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	float an = atan(lp.z, lp.x) * 0.24; bool flat_ = abs(ln.z) > 0.8 && lp.y < 1.12;
	vec2 uv = vec2(flat_ ? lp.x : an, lp.y) * stitch; uv.y *= 0.8;
	vec2 f = vec2(fract(uv.x) - 0.5, fract(uv.y + abs(fract(uv.x) - 0.5) * 0.9));
	float rib = 1.0 - abs(f.x) * 2.0; float v = sin(f.y * PI) * smoothstep(0.02, 0.35, 0.5 - abs(f.x)) ;
	float fade = smoothstep(0.9, 0.25, length(fwidth(uv)));
	float h = mix(0.6, v, fade);
	vec3 c = color; if (stripes > 0.5) c = mix(c, vec3(0.93, 0.91, 0.86), step(0.5, fract(lp.y * 9.0)));
	ALBEDO = c * (0.42 + 0.68 * h);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), ln) + vec3(1e-4));
	vec3 n = normalize(ln + (t * (-f.x) * 1.4 + vec3(0.0, (0.5 - f.y) * 0.8, 0.0)) * fade * 0.55);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95; SPECULAR = 0.15; RIM = 0.5; RIM_TINT = 0.7;
}
