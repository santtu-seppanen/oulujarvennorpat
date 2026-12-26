shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Aluskasvit (aluskasvit.gd): yksi levykasvi, jonka laji (0 heinä, 1 varpu, 2 kanerva, 3 saniainen) tulee instanssin custom
// datasta kuva-atlaksen ruutuna. Huojuu tuulessa ja kutistuu maahan näkyvyysrajalla, joten kasvit eivät ilmesty äkisti.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float raja = 40.0;
varying vec3 vari;
varying vec3 vn;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(o.xz, vec2(12.99, 78.23))) * 43758.5);
	float t = TIME * (0.9 + 0.5 * h) + o.x * 0.21 + o.z * 0.17;
	float y = clamp(VERTEX.y, 0.0, 1.0);
	VERTEX.x += (sin(t) + 0.4 * sin(t * 2.7)) * 0.05 * y * y;
	VERTEX.z += cos(t * 0.8) * 0.03 * y * y;
	VERTEX *= 1.0 - smoothstep(raja * 0.75, raja, distance(o.xz, CAMERA_POSITION_WORLD.xz));
	UV.x = (floor(INSTANCE_CUSTOM.x + 0.5) + UV.x) * 0.25;
	vari = UV2.x * mix(vec3(1.0), vec3(0.75 + 0.6 * h, 0.8 + 0.4 * h, 0.8 + 0.25 * fract(h * 7.3)), 0.5);
	vn = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.45) {
		discard;
	}
	ALBEDO = t.rgb * vari;
	NORMAL = normalize(vn);
	BACKLIGHT = ALBEDO * 0.5;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
