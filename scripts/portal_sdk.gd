extends RefCounted
## CrazyGames SDK v3 (0.8.40), portal build only: tells the portal when real
## gameplay starts and stops, so it can measure play. 0.8.46: the save also
## lives in their Data Module (cloud save for the player's own progress).
## No ads, no login prompts. Everywhere else (and if the SDK fails) it does nothing.
## The SDK script itself is added by the Web-Portal export preset's head_include.

var _on := false
var _playing := false

func init() -> void:
	if not (OS.has_feature("web") and OS.has_feature("portal")):
		return
	# 0.8.46: the SDK starts in the page head (export preset head_include), the
	# moment the page opens, and says "loading"; here Godot is up, so it says
	# "loaded". Older pages without that script still start it here.
	JavaScriptBridge.eval("""
		try {
			if (!window.__kaviCG) {
				window.__kaviCG = {ready: false, playing: false, loaded: false, cloud: null};
				if (window.CrazyGames && window.CrazyGames.SDK) {
					window.CrazyGames.SDK.init().then(function () {
						try { window.__kaviCG.cloud = window.CrazyGames.SDK.data.getItem("kavi_save"); } catch (e) { window.__kaviCG.cloud = null; }
						window.__kaviCG.ready = true;
						if (window.__kaviCG.playing) { try { window.CrazyGames.SDK.game.gameplayStart(); } catch (e) {} }
					}).catch(function () {});
				}
			}
			window.__kaviCG.loaded = true;
			if (window.__kaviCG.ready) { try { window.CrazyGames.SDK.game.loadingStop(); } catch (e) {} }
		} catch (e) {}
	""", true)
	_on = true

## Call every frame with whether the player is actively playing; only the
## changes are sent.
func set_playing(playing: bool) -> void:
	if not _on or playing == _playing:
		return
	_playing = playing
	JavaScriptBridge.eval("try { window.__kaviCG.playing = %s; if (window.__kaviCG.ready) window.CrazyGames.SDK.game.%s(); } catch (e) {}" % ["true" if playing else "false", "gameplayStart" if playing else "gameplayStop"], true)

var _cloud_checked := false

## Once the SDK is ready: the cloud save text ("" if there is none). null
## before that, after the first answer, and on every other build.
func poll_cloud() -> Variant:
	if not _on or _cloud_checked:
		return null
	var r = JavaScriptBridge.eval("(window.__kaviCG && window.__kaviCG.ready) ? (window.__kaviCG.cloud == null ? '' : String(window.__kaviCG.cloud)) : null", true)
	if r == null:
		return null
	_cloud_checked = true
	return str(r)

## Writes the save to the Data Module.
func push_save(txt: String) -> void:
	if not _on:
		return
	JavaScriptBridge.eval("try { if (window.__kaviCG.ready && window.CrazyGames.SDK.data) window.CrazyGames.SDK.data.setItem('kavi_save', %s); } catch (e) {}" % JSON.stringify(txt), true)
