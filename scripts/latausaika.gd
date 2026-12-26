extends RefCounted
## Latausvaiheiden aikaleimat. Selaimessa window.norpatLataus = [[vaihe, ms sivun avauksesta], ...]
## (performance.now()); konsolista: console.table(norpatLataus). Työpöydällä samat rivit tulostetaan valitsimella
## godot --path . -- --ajastus (aika käynnistyksestä ja edellisestä vaiheesta).

static var _edellinen := 0


static func merkitse(vaihe: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(window.norpatLataus = window.norpatLataus || []).push([%s, Math.round(performance.now())])"
			% JSON.stringify(vaihe))
	elif "--ajastus" in OS.get_cmdline_user_args():
		var nyt := Time.get_ticks_msec()
		print("AJASTUS %6d ms  +%5d ms  %s  (%d Mt)" % [nyt, nyt - _edellinen, vaihe, OS.get_static_memory_usage() / 1048576])
		_edellinen = nyt
