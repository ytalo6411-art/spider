shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(0.12, 0.1, 0.08);
uniform float roughness = 0.42;
uniform float metallic = 0.08;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

void fragment() {
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = albedo + albedo * fres * 0.2;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.5;
	EMISSION = emission_color * emission_energy;
}
