shader_type spatial;
render_mode cull_disabled, depth_draw_always, blend_mix;
// Järven ja lampien pinta selaimeen (settings.gd kevyt): kuten lake.gdshader, mutta ilman ruutu- ja syvyyskopiota. Veden
// syvyys luetaan korkeusmallista, joten matalikolla pohja kuultaa läpi ja syvemmällä pinta on tumma. Taittumaa ei ole.
uniform vec3 deep : source_color = vec3(0.04, 0.12, 0.16);
uniform vec3 shallow : source_color = vec3(0.22, 0.36, 0.36);
uniform float clarity = 0.55;
uniform bool clip_land = false;
uniform sampler2D near_h : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D near_c : filter_nearest, repeat_disable;
uniform sampler2D far_c : filter_nearest, repeat_disable;
uniform float near_half = 1000.0;
uniform float near_step = 2.0;
uniform float far_half = 5120.0;
uniform float far_step = 16.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float waves(vec2 p) {
	return texture(noise_tex, p * 0.05 + vec2(TIME * 0.010, TIME * 0.006)).r
		+ texture(noise_tex, p * 0.19 - vec2(TIME * 0.012, -TIME * 0.016)).r * 0.6;
}

float h_at(ivec2 i) {
	return texelFetch(near_h, i, 0).r;
}

void fragment() {
	vec2 p = wpos.xz;
	float depth = clip_land ? 6.0 : 1.2;
	if (clip_land) {
		int k = 1;
		if (abs(p.x) < near_half && abs(p.y) < near_half) {
			vec2 f = (p + near_half) / near_step;
			ivec2 i = clamp(ivec2(f), ivec2(0), textureSize(near_c, 0) - 1);
			k = int(texelFetch(near_c, i, 0).r * 255.0 + 0.5);
			vec2 u = fract(f);
			depth = -mix(mix(h_at(i), h_at(i + ivec2(1, 0)), u.x), mix(h_at(i + ivec2(0, 1)), h_at(i + ivec2(1, 1)), u.x), u.y);
		} else if (abs(p.x) < far_half && abs(p.y) < far_half) {
			k = int(texelFetch(far_c, clamp(ivec2((p + far_half) / far_step), ivec2(0), textureSize(far_c, 0) - 1), 0).r * 255.0 + 0.5);
		}
		if (k != 1 && k != 11) {
			discard;
		}
	}
	float e = 0.25;
	float a = waves(p);
	vec3 nw = normalize(vec3((a - waves(p + vec2(e, 0.0))) * 3.0, 1.0, (a - waves(p + vec2(0.0, e))) * 3.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float cosv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
	float t = 1.0 - exp(-max(depth, 0.0) / max(cosv, 0.25) * clarity);
	float fres = pow(1.0 - cosv, 4.0);
	ALBEDO = vec3(0.0);
	EMISSION = mix(shallow, deep, t) * 0.4 * (1.0 - fres);
	ALPHA = clamp(max(t * 0.95, fres) + 0.12, 0.0, 1.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
