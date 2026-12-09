shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness_mul = 1.0;
uniform float spec_scale = 0.52;
uniform vec3 iridescence : source_color = vec3(0.14, 0.24, 0.18);
uniform float iridescence_amount = 0.16;
uniform float hair_sparkle = 0.14;
uniform float subsurface_wrap = 0.28;
uniform float darken = 0.0;

void fragment() {
	vec4 alb = texture(albedo_tex, UV);
	float rg = texture(rough_tex, UV).r;
	vec3 nrm = texture(normal_tex, UV).rgb;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.72;
	vec3 color = alb.rgb * tint;
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.8);
	color += iridescence * fres * iridescence_amount;
	float spark = fract(sin(dot(UV * 164.0, vec2(12.9898, 78.233))) * 43758.5453);
	color += vec3(0.18, 0.12, 0.07) * step(0.93, spark) * hair_sparkle;
	color *= (1.0 - darken);
	ALBEDO = color;
	ROUGHNESS = clamp(rg * roughness_mul, 0.16, 0.9);
	METALLIC = 0.045;
	SPECULAR = spec_scale;
	EMISSION = color * (0.025 * subsurface_wrap + fres * 0.02);
}
