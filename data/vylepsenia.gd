extends Node

signal upgrade_purchased(upgrade_id, effects)
signal upgrades_changed

const UPGRADES_PATH = "res://data/vylepsenia.json"
const DEFAULT_UPGRADES = {
	"upgrades": []
}

var upgrades = []
var purchased_upgrade_ids = []


func _ready():
	load_upgrades()


func load_upgrades():
	var file = FileAccess.open(UPGRADES_PATH, FileAccess.READ)
	if file == null:
		upgrades = DEFAULT_UPGRADES.get("upgrades", []).duplicate(true)
		push_warning("vylepsenia debug: subor vylepseni sa nepodarilo nacitat, pouzivam prazdny fallback")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary and parsed.get("upgrades", []) is Array:
		upgrades = parsed.get("upgrades", []).duplicate(true)
		print("vylepsenia debug: nacitane vylepsenia: ", upgrades.size())
	else:
		upgrades = DEFAULT_UPGRADES.get("upgrades", []).duplicate(true)
		push_warning("vylepsenia debug: neplatny JSON, pouzivam prazdny fallback")


func get_all_upgrades() -> Array:
	return upgrades


func get_upgrade_groups() -> Array:
	var groups = []
	for upgrade in upgrades:
		var group = str(upgrade.get("group", ""))
		if group != "" and not groups.has(group):
			groups.append(group)
	return groups


func get_sections_for_group(group: String) -> Array:
	var sections = []
	for upgrade in upgrades:
		if str(upgrade.get("group", "")) != group:
			continue
		var section = str(upgrade.get("section", "Iné"))
		if not sections.has(section):
			sections.append(section)
	return sections


func get_upgrades(group: String = "", section: String = "") -> Array:
	var result = []
	for upgrade in upgrades:
		if group != "" and str(upgrade.get("group", "")) != group:
			continue
		if section != "" and str(upgrade.get("section", "")) != section:
			continue
		result.append(upgrade)
	return result


func get_upgrade(upgrade_id: String) -> Dictionary:
	for upgrade in upgrades:
		if str(upgrade.get("id", "")) == upgrade_id:
			return upgrade
	return {}


func has_upgrade(upgrade_id: String) -> bool:
	return purchased_upgrade_ids.has(upgrade_id)


func is_upgrade_purchased(upgrade: Dictionary) -> bool:
	return has_upgrade(str(upgrade.get("id", "")))


func is_upgrade_unlocked(upgrade: Dictionary) -> bool:
	for required_id in upgrade.get("requires", []):
		if not has_upgrade(str(required_id)):
			return false
	return true


func can_purchase_upgrade(upgrade_id: String, available_money: float) -> Dictionary:
	var upgrade = get_upgrade(upgrade_id)
	if upgrade.is_empty():
		return {"ok": false, "reason": "Vylepšenie sa nenašlo."}
	if is_upgrade_purchased(upgrade) and not bool(upgrade.get("repeatable", false)):
		return {"ok": false, "reason": "Vylepšenie je už kúpené."}
	if not is_upgrade_unlocked(upgrade):
		return {"ok": false, "reason": "Najprv treba kúpiť predchádzajúce vylepšenia."}
	var price = float(upgrade.get("price", 0.0))
	if available_money < price:
		return {"ok": false, "reason": "Nedostatok peňazí."}
	return {"ok": true, "reason": ""}


func purchase_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	var upgrade = get_upgrade(upgrade_id)
	var available_money = 0.0
	if finance_manager != null and "current_balance" in finance_manager:
		available_money = float(finance_manager.current_balance)
	var check = can_purchase_upgrade(upgrade_id, available_money)
	if not bool(check.get("ok", false)):
		return check
	var price = float(upgrade.get("price", 0.0))
	if finance_manager != null and finance_manager.has_method("pay_investment"):
		if not finance_manager.pay_investment(price):
			return {"ok": false, "reason": "Platba sa nepodarila."}
	if not bool(upgrade.get("repeatable", false)):
		purchased_upgrade_ids.append(upgrade_id)
	var effects = upgrade.get("effects", []).duplicate(true)
	upgrade_purchased.emit(upgrade_id, effects)
	upgrades_changed.emit()
	print("vylepsenia debug: kupene vylepsenie ", upgrade_id, ", efekty: ", effects.size())
	return {"ok": true, "reason": "", "upgrade": upgrade, "effects": effects}


func debug_unlock_all_upgrades() -> int:
	var unlocked_count = 0
	for upgrade in upgrades:
		var upgrade_id = str(upgrade.get("id", ""))
		if upgrade_id == "":
			continue
		if purchased_upgrade_ids.has(upgrade_id) and not bool(upgrade.get("repeatable", false)):
			continue
		if not bool(upgrade.get("repeatable", false)):
			purchased_upgrade_ids.append(upgrade_id)
		var effects = upgrade.get("effects", []).duplicate(true)
		upgrade_purchased.emit(upgrade_id, effects)
		unlocked_count += 1
	upgrades_changed.emit()
	print("vylepsenia debug: debug odomknute vsetky vylepsenia, pocet: ", unlocked_count)
	return unlocked_count


func get_effects_for_target(target: String) -> Array:
	var result = []
	for upgrade_id in purchased_upgrade_ids:
		var upgrade = get_upgrade(upgrade_id)
		for effect in upgrade.get("effects", []):
			if str(effect.get("target", "")) == target:
				result.append(effect)
	return result


func get_upgrade_title(upgrade: Dictionary) -> String:
	return str(upgrade.get("name", upgrade.get("id", "")))


func get_upgrade_price(upgrade: Dictionary) -> float:
	return float(upgrade.get("price", 0.0))
