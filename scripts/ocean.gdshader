shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 deep_color : source_color = vec4(0.008, 0.075, 0.13, 1.0);
uniform vec4 crest_color : source_color = vec4(0.12, 0.34, 0.42, 1.0);
uniform float wave_height = 0.72;
uniform float wave_speed = 0.8;
varying float wave_value;
void vertex() {
	float t = TIME * wave_speed;
	float x = VERTEX.x;
	float z = VERTEX.z;
	float a = sin(x * 0.055 + t) * 0.42;
	float b = cos(z * 0.071 - t * 1.23) * 0.28;
	float c = sin((x + z) * 0.035 + t * 0.7) * 0.22;
	VERTEX.y += (a + b + c) * wave_height;
	wave_value = a + b + c;
	NORMAL = normalize(vec3(-cos(x * 0.055 + t) * 0.023, 1.0, sin(z * 0.071 - t * 1.23) * 0.02));
}
void fragment() {
	float foam = smoothstep(0.42, 0.78, abs(wave_value));
	vec3 water = mix(deep_color.rgb, crest_color.rgb, foam * 0.55 + 0.08);
	ALBEDO = water;
	METALLIC = 0.22;
	ROUGHNESS = 0.18;
	SPECULAR = 0.85;
	EMISSION = water * 0.025;
}
