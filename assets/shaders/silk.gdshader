shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded, shadows_disabled;

uniform vec4 color : source_color = vec4(0.92, 0.90, 0.82, 0.42);
uniform sampler2D silk_tex : source_color, filter_linear, repeat_enable;
uniform float sheen = 0.55;

void fragment() {
	vec4 t = texture(silk_tex, UV);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(1.0 - ndv, 1.8);
	vec3 rgb = mix(color.rgb, t.rgb, 0.35);
	rgb += vec3(0.18, 0.16, 0.12) * fres * sheen;
	ALBEDO = rgb;
	ALPHA = clamp(color.a * (0.45 + t.a * 0.55) * (0.5 + 0.5 * fres), 0.04, 0.85);
}
