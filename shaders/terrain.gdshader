shader_type spatial;
// Maasto: tasaruudukon pisteet nostetaan korkeusmallin korkeuteen (terrain.gd: lähiruudukko 2 m, kauko 16 m).
// Korkeus luetaan texelFetchillä ja kolmioidaan kuten HeightMapShape3D, joten näkyvä pinta = törmäyspinta.
// Pinnat maastotietokannan luokista (FOREST, WATER, ...), rosoiset reunat kohinalla, rinteissä kalliota,
// järven pohja tummuu syvemmälle.

#include "res://shaders/varit.gdshaderinc"
uniform sampler2D near_h : filter_nearest, repeat_disable;
uniform sampler2D far_h : filter_nearest, repeat_disable;
uniform sampler2D near_c : filter_nearest, repeat_disable;
uniform sampler2D far_c : filter_nearest, repeat_disable;
uniform float near_half = 1000.0;
uniform float near_step = 2.0;
uniform float far_half = 5120.0;
uniform float far_step = 16.0;
uniform float open_depth = -9.0;
// Kaukoverkko painetaan lähiverkon alle sen alueella (sauma piiloon). Siellä kaukoverkon pisteet ovat 16 m
// välein lähiverkon korkeuksilla, joten koverassa maastossa (rinteen juurella) suora väli nousisi paikoin yli
// metrin tarkan pinnan yläpuolelle: lähellä kameraa, missä tarkka verkko varmasti näkyy (near_view, world.gd
// NEAR_VIEW), kaukoverkko painetaan reilusti alemmas.
uniform float sink = 0.0;
uniform float near_view = 0.0;
// Metsänpohja (kranaatinheitin-pelin maasto): neulaskarike ja sammal, alfassa pinnan korkeus; normaalit RG karike, BA sammal.
uniform bool kevyt = false;  // selain: yksi näyte pintaa kohden, ei kohokuviota
uniform sampler2D karike : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sammal : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normaalit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

uniform vec3 col_a[12] : source_color;
uniform vec3 col_b[12] : source_color;
uniform float scale[12];

varying vec3 wpos;
varying float depth;

float grid_h(sampler2D tex, float half, float step, vec2 p) {
	int n = textureSize(tex, 0).x;
	vec2 f = clamp((p + half) / step, vec2(0.0), vec2(float(n - 1)));
	ivec2 i = min(ivec2(f), ivec2(n - 2));
	vec2 uv = f - vec2(i);
	float h00 = texelFetch(tex, i, 0).r;
	float h10 = texelFetch(tex, i + ivec2(1, 0), 0).r;
	float h01 = texelFetch(tex, i + ivec2(0, 1), 0).r;
	float h11 = texelFetch(tex, i + ivec2(1, 1), 0).r;
	if (uv.x + uv.y <= 1.0) {
		return h00 + (h10 - h00) * uv.x + (h01 - h00) * uv.y;
	}
	return h11 + (h01 - h11) * (1.0 - uv.x) + (h10 - h11) * (1.0 - uv.y);
}

float height(vec2 p) {
	if (abs(p.x) <= near_half && abs(p.y) <= near_half) {
		return grid_h(near_h, near_half, near_step, p);
	}
	if (abs(p.x) <= far_half && abs(p.y) <= far_half) {
		return grid_h(far_h, far_half, far_step, p);
	}
	return open_depth;
}

int surface(vec2 p) {
	if (abs(p.x) < near_half && abs(p.y) < near_half) {
		int n = textureSize(near_c, 0).x;
		ivec2 i = clamp(ivec2((p + near_half) / near_step), ivec2(0), ivec2(n - 1));
		return int(texelFetch(near_c, i, 0).r * 255.0 + 0.5);
	}
	if (abs(p.x) < far_half && abs(p.y) < far_half) {
		int n = textureSize(far_c, 0).x;
		ivec2 i = clamp(ivec2((p + far_half) / far_step), ivec2(0), ivec2(n - 1));
		return int(texelFetch(far_c, i, 0).r * 255.0 + 0.5);
	}
	return 1;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float y = height(wp.xz);
	if (sink > 0.0 && abs(wp.x) < near_half + far_step && abs(wp.z) < near_half + far_step) {
		float cd = distance(CAMERA_POSITION_WORLD.xz, wp.xz);
		y -= sink + 4.0 * (1.0 - smoothstep(near_view - 170.0, near_view - 100.0, cd));
	}
	VERTEX.y = y - MODEL_MATRIX[3].y;
	// Normaali korkeuseroista (ruudun kokoinen askel).
	float e = (abs(wp.x) <= near_half && abs(wp.z) <= near_half) ? near_step : far_step;
	float dx = height(wp.xz + vec2(e, 0.0)) - height(wp.xz - vec2(e, 0.0));
	float dz = height(wp.xz + vec2(0.0, e)) - height(wp.xz - vec2(0.0, e));
	NORMAL = normalize(vec3(-dx, 2.0 * e, -dz));
	wpos = vec3(wp.x, y, wp.z);
	depth = -y;
}

vec3 surf_col(int k, vec2 p, out float fine) {
	float s = scale[k];
	float n = texture(noise_tex, p * s * 0.15).r;
	float m = texture(noise_tex, p * s).r;
	fine = texture(noise_tex, p * s * 6.0).r;
	float t = clamp(n * 0.6 + m * 0.4 + (fine - 0.5) * 0.3, 0.0, 1.0);
	return mix(col_a[k], col_b[k], smoothstep(0.2, 0.8, t));
}

void fragment() {
	vec2 p = wpos.xz;
	// Rosoinen reuna: luokka luetaan kohinalla siirretystä kohdasta.
	vec2 jit = (vec2(texture(noise_tex, p * 0.09).r, texture(noise_tex, p * 0.09 + 0.37).r) - 0.5) * 3.0;
	int k = surface(p + jit);
	float fine;
	vec3 col = surf_col(k, p, fine);
	float cd = length(VERTEX);
	float far_k = smoothstep(8.0, 55.0, cd);
	vec2 bump = vec2(0.0);
	float ao = 1.0;
	bool plants = k == 0 || k == 4 || k == 5 || k == 6 || k == 7 || k == 9;
	if (plants) {
		// Kaukana toisto peitetään harvemmalla, kierretyllä näytteellä.
		vec2 uv = p * 0.42;
		vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.0714;
		vec4 ka = texture(karike, uv);
		vec4 sa = texture(sammal, uv);
		if (!kevyt) {
			ka = mix(ka, texture(karike, uv2), 0.3 + 0.4 * far_k);
			sa = mix(sa, texture(sammal, uv2), 0.3 + 0.4 * far_k);
		}
		ka.rgb = LIN(ka.rgb);
		sa.rgb = LIN(sa.rgb);
		col = LIN(col);
		float m = 1.0;  // sammalen (tai nurmen) osuus
		if (k == 0) {
			// Raja kulkee pintojen korkeuden mukaan, joten se on läheltä terävä eikä väriliukuma.
			float big = texture(noise_tex, p * 0.035).r * 0.65 + texture(noise_tex, p * 0.16 + 0.3).r * 0.35;
			m = smoothstep(0.34, 0.66, big + (sa.a - ka.a) * 0.4);
			vec3 litter = mix(vec3(0.075, 0.056, 0.036), col, 0.22) * ka.rgb / vec3(0.056, 0.033, 0.018);
			vec3 moss = mix(vec3(0.062, 0.078, 0.028), col, 0.4) * sa.rgb / vec3(0.046, 0.066, 0.014);
			col = mix(min(litter, vec3(0.42)), min(moss, vec3(0.4)), m);
		} else {
			// Nurmi, suo, pelto ja pientareet: oma sävy, sammalen rakenne.
			col *= mix(vec3(1.0), clamp(sa.rgb / vec3(0.046, 0.066, 0.014), vec3(0.35), vec3(1.9)), 0.6);
		}
		col = ULOS(col);
		if (!kevyt) {
		vec4 nm = texture(normaalit, uv);
		bump = (mix(nm.rg, nm.ba, m) * 2.0 - 1.0) * 0.8 * (1.0 - smoothstep(12.0, 55.0, cd));
		}
		ao = mix(0.6 + 0.4 * smoothstep(0.1, 0.55, mix(ka.a, sa.a, m)), 1.0, far_k);
	}
	if (k == 0) {
		// Kuiva mäntykangas (Kainuu): vaaleita jäkäläläikkiä sammaleen ja varvikon seassa, reunat rakeisina.
		float lp = texture(noise_tex, p * 0.3 + vec2(0.21, 0.57)).r * 0.6 + texture(noise_tex, p * 1.4).r * 0.4;
		float lich = smoothstep(0.5, 0.66, lp + (fine - 0.5) * 0.3);
		vec3 lichen = vec3(0.33, 0.33, 0.22) * (0.8 + fine * 0.4);
		col = mix(col, lichen, lich * 0.28);
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = 1.0 - wn.y;
	if (k != 1 && k != 11) {
		// Jyrkät rinteet: hiekkaa ja kiveä.
		float f2;
		vec3 rock = surf_col(3, p, f2);
		col = mix(col, rock, smoothstep(0.35, 0.6, slope));
	}
	// Märkä rantaviiva ja pohja: tummempi ja vihertävä syvemmällä.
	float wet = smoothstep(0.3, -0.05, wpos.y);
	col = mix(col, col * vec3(0.7, 0.72, 0.7), wet);
	float d = clamp(depth / 6.0, 0.0, 1.0);
	col = mix(col, vec3(0.12, 0.18, 0.16), d * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.4, wet);
	SPECULAR = 0.25;
	if (plants) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, -bump.y, 0.0)).xyz);
		AO = ao;
		AO_LIGHT_AFFECT = 0.35;
	} else {
		NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (texture(noise_tex, p * 2.3).r - 0.5) * 0.35, 1.0));
	}
}
