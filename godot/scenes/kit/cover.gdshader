shader_type canvas_item;
// A game in the menu: its picture on the left runs out into its own colour,
// where the title stands.
uniform vec2 res = vec2(360.0, 132.0);
uniform float radius = 28.0;
uniform vec4 tint : source_color = vec4(0.1, 0.1, 0.3, 1.0);
uniform float off = 0.0; // 1 = cannot be played now

void fragment() {
	// the picture fills the height of the card and keeps its middle
	float px = 1.0 / TEXTURE_PIXEL_SIZE.x;
	float py = 1.0 / TEXTURE_PIXEL_SIZE.y;
	float wide = res.y * 0.95; // points across that the picture covers
	vec2 uv = vec2(UV.x * res.x / wide + 0.12, (UV.y - 0.5) * res.y / wide * px / py + 0.47);
	vec3 c = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float over = smoothstep(0.66, 0.92, uv.x);
	vec3 flat_ = tint.rgb * (1.12 - 0.22 * UV.y);
	c = mix(c, flat_, over);
	c += 0.07 * smoothstep(0.5, 0.0, UV.y) * (1.0 - UV.x);
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, mix(c, vec3(g) * vec3(0.8, 0.95, 1.25), 0.45) * 0.52, off);
	vec2 q = abs(UV * res - res * 0.5) - res * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	// a fine light edge
	c += 0.22 * smoothstep(-3.5, -1.0, d) * (1.0 - UV.y) * (1.0 - off);
	COLOR = vec4(c, (1.0 - smoothstep(-0.7, 0.7, d)) * COLOR.a);
}
