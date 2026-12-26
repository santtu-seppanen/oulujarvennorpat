shader_type spatial;
// Silmämunat omalla iiriksen värillä (look "silmat": Color; character.gd). MPFB:n silmätekstuurissa iiris on ruskea:
// ruskea alue (punainen selvästi sinistä voimakkaampi, ei valkuaisen vaaleutta) värjätään uudelleen niin, että iiriksen
// säteittäinen kuvio (tekstuurin kirkkaus) säilyy. Mustuainen ja valkuainen jäävät ennalleen.
uniform sampler2D tex : source_color, filter_linear_mipmap;
// Katse (katse.gd): silmän kierron sini, x = hahmon vasemmalle, y = ylös. Tekstuurissa silmät on kuvattu suoraan edestä:
// hahmon vasen oikeassa yläkulmassa (UV.x > UV.y), oikea vasemmassa alakulmassa peilattuna. 0,24 = silmän säde UV:nä
// (säde 14,5 mm, 16,5 UV-yksikköä metriä kohti, mitattu verkosta).
uniform vec2 katse = vec2(0.0);
uniform vec4 iiris : source_color = vec4(0.25, 0.45, 0.7, 1.0);

void fragment() {
	vec2 siirto = 0.24 * vec2(UV.x > UV.y ? -katse.x : katse.x, katse.y);
	vec3 t = texture(tex, UV + siirto).rgb;
	// Iiris on tekstuurissa hyvin tumma punaruskea (lineaarisena r n. 0,06, b lähes 0): tunnistus värisuhteesta.
	float ruskea = smoothstep(1.6, 3.0, t.r / (t.b + 0.004)) * smoothstep(0.004, 0.02, t.r);
	// Yläraja 1: Vulkanilla kerroin on 0,5–0,86, mutta OpenGL:llä se nousi 1,6:een ja silmät hehkuivat.
	vec3 uusi = iiris.rgb * clamp(0.3 + 7.0 * t.r, 0.0, 1.0);
	ALBEDO = mix(t, uusi, ruskea);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
}
