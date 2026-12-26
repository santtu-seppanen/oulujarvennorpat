shader_type spatial;
render_mode cull_disabled;
// Keskimatkan levypuu (trees.gd _levypuu): puun kuva alfaleikkauksella, läpikuultava, UV2.x tummentaa alaosat (ei verteksiväri: se on selaimen
// MultiMeshissä nolla).
// Leikkausraja seuraa mipmap-tasoa: ilman sitä kaukaiset puut harvenisivat olemattomiin.
#include "res://shaders/tree.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 savy = vec3(1.0);
varying vec3 vn;

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float tn;
	place_tree(v, n, INSTANCE_ID, INSTANCE_CUSTOM.xy, tn);
	tint = tn;
	wpos = v;
	VERTEX = v;
	NORMAL = n;
	vn = MODELVIEW_NORMAL_MATRIX * n;
}

void fragment() {
	if (puu_aukko > 3.5 && -VERTEX.z < puu_aukko) {
		discard;  // loppukohtaus: ei puita kameran ja hahmojen välissä
	}
	vec4 t = texture(tex, UV);
	vec2 koko = vec2(textureSize(tex, 0));
	vec2 dx = dFdx(UV * koko);
	vec2 dy = dFdy(UV * koko);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	if (t.a * (1.0 + lod * 0.28) < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * UV2.x * savy * (1.0 + tint * 0.4);
	NORMAL = normalize(vn);  // sama valo levyn molemmilla puolilla
	BACKLIGHT = ALBEDO * 0.5;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
