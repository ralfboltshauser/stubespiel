shader_type spatial;
// Brass lantern; the glass (dark in `opacity`) becomes clear with a warm glow from the flame.
render_mode depth_prepass_alpha, cull_disabled;
uniform sampler2D tex : source_color; uniform sampler2D tex_n : hint_normal; uniform sampler2D arm; uniform sampler2D opacity;
void fragment() {
	float solid = smoothstep(0.35, 0.8, texture(opacity, UV).r); vec3 a = texture(arm, UV).rgb;
	ALBEDO = texture(tex, UV).rgb * solid; NORMAL_MAP = texture(tex_n, UV).rgb;
	ROUGHNESS = mix(0.08, a.g, solid); METALLIC = a.b * 0.8 * solid; ALPHA = mix(0.30, 1.0, solid);
	EMISSION = vec3(1.0, 0.50, 0.18) * (1.0 - solid) * 1.4;
}
