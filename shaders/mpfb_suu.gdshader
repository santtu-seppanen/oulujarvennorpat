shader_type spatial;
// Hampaat, ikenet ja kieli (ilmeet.gd _suun_verkko): MakeHumanin tekstuuri kerrottuna sävyllä. Suuhun ei tule varjoa,
// joten valo himmennetään syvyyden mukaan: pisteen etäisyys etuhampaiden etupinnasta taaksepäin (verkon avaruuden z,
// kasvojen etupuoli = +z). Syvyys lasketaan muotoavaimen jälkeisestä paikasta, joten leuan mukana taakse kääntyvät
// alahampaat tummenevat, kun suu aukeaa. Ilman tätä takahampaat ja kielen tyvi loistavat tummasta suusta.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);  // kerroin, saa ylittää 1:n (MakeHumanin hammastekstuuri on harmaa)
uniform float rough = 0.4;
uniform float etu_z = 0.0;  // etuhampaiden etupinnan z verkon avaruudessa (m)
uniform float syvyys_alku = 0.003;  // tähän asti täysi valo (m)
uniform float syvyys_loppu = 0.024;  // tästä taaksepäin valon_pohja
uniform float valon_pohja = 0.1;
varying float valo;

void vertex() {
	valo = mix(valon_pohja, 1.0, 1.0 - smoothstep(syvyys_alku, syvyys_loppu, etu_z - VERTEX.z));
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * tint * valo;
	ROUGHNESS = rough;
	SPECULAR = 0.3 * valo;
}
