extends RefCounted
## Latausvaiheiden aikaleimat selaimessa: window.norpatLataus = [[vaihe, ms sivun avauksesta], ...]
## (performance.now()). Selaimen konsolista: console.table(norpatLataus). Muualla ei tee mitään.


static func merkitse(vaihe: String) -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("(window.norpatLataus = window.norpatLataus || []).push([%s, Math.round(performance.now())])"
		% JSON.stringify(vaihe))
