extends RefCounted
## Rewarded-ad service. STUB ONLY: no ad SDK is integrated.
## Studio plan §9: voluntary rewarded ads only (max 3/day), never during
## gameplay or story. 0.8.44.2 (owner direction, ADR-0004 proposed): one more
## opt-in slot on the Endless results screen ("double my Stamps"); "Run
## again" stays the default so quick restarts never meet an ad. Before wiring a real SDK: Families
## Policy, COPPA/GDPR age handling, certified SDK list and a legal review.
## A real provider must implement the same three methods.

const DAILY_CAP := 3
const PROVIDER := "stub"
## 0.8.46 (owner): no ad buttons are shown until a real, family-safe ad
## provider exists and has passed the checks above. The system stays so it can
## be switched on later; with ENABLED false, can_show() is always false, so
## the title and results screens show no ad offer and nothing can start one.
const ENABLED := false

var save

func _today() -> String:
	var d := Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

func remaining_today() -> int:
	if save.data.ads_date != _today():
		save.data.ads_date = _today()
		save.data.ads_today = 0
	return maxi(DAILY_CAP - int(save.data.ads_today), 0)

func can_show() -> bool:
	return ENABLED and remaining_today() > 0

## Calls `on_reward` after the (placeholder) ad completes.
func show_rewarded(host: Node, on_reward: Callable) -> void:
	if not can_show():
		return
	save.data.ads_today = int(save.data.ads_today) + 1
	save.save()
	host.get_tree().create_timer(2.0, true, false, true).timeout.connect(on_reward)
