extends RefCounted
## Lukko staattisille välimuisteille (materiaalit, primitiivit, hahmojen meshit, vaatteiden sovitus), joita sekä
## pääsäie että taustarakennuksen säie (taustarakennus.gd) käyttävät: GDScriptin Dictionary ei kestä samanaikaista
## kirjoitusta (V-188). Lukko on vain sanakirjan käsittelyn ajan, ei arvon laskennan: laskenta voi odottaa pääsäiettä
## (piirtopalvelin), ja jos pääsäie odottaisi silloin lukkoa, peli jäisi jumiin. Kaksi säiettä voi siis laskea saman
## arvon yhtä aikaa; viimeinen jää välimuistiin, ja molemmat arvot ovat samanlaisia.

static var _m := Mutex.new()


static func on(d: Dictionary, key: Variant) -> bool:
	_m.lock()
	var r := d.has(key)
	_m.unlock()
	return r


static func hae(d: Dictionary, key: Variant) -> Variant:
	_m.lock()
	var r: Variant = d.get(key)
	_m.unlock()
	return r


static func aseta(d: Dictionary, key: Variant, arvo: Variant) -> void:
	_m.lock()
	d[key] = arvo
	_m.unlock()


## Heikkojen viittausten välimuisti (avain -> WeakRef): elossa oleva arvo tai null.
static func hae_heikko(d: Dictionary, key: Variant) -> Variant:
	_m.lock()
	var wr: WeakRef = d.get(key)
	var r: Variant = wr.get_ref() if wr != null else null
	_m.unlock()
	return r


## Asettaa heikon viittauksen; siivoa = poistetaan samalla kuolleet viittaukset.
static func aseta_heikko(d: Dictionary, key: Variant, arvo: Object, siivoa := false) -> void:
	_m.lock()
	d[key] = weakref(arvo)
	if siivoa:
		for k: Variant in d.keys():
			if (d[k] as WeakRef).get_ref() == null:
				d.erase(k)
	_m.unlock()


## Tyhjentää välimuistin, jos siinä on yli raja alkiota (satunnaiset avaimet eivät kasvata sitä loputtomiin).
static func rajaa(d: Dictionary, raja: int) -> void:
	_m.lock()
	if d.size() > raja:
		d.clear()
	_m.unlock()
