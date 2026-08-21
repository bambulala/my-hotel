extends Node

signal upgrades_reloaded
signal upgrade_purchased(upgrade_id, department)

const UPGRADE_FILES = {
	"Housekeeping": "res://data/vylepsenia/upg_housekeeping.json",
	"Recepcia": "res://data/vylepsenia/upg_recepcia.json",
	"Kuchyňa": "res://data/vylepsenia/upg_kuchyna.json",
	"Reštaurácia a bar": "res://data/vylepsenia/upg_restauracia_bar.json",
	"Wellness": "res://data/vylepsenia/upg_wellness.json",
	"Prevádzka a údržba": "res://data/vylepsenia/upg_prevadzka_udrzba.json",
	"Iné": "res://data/vylepsenia/upg_ine.json"
}

const COST_BASIC = "B"
const COST_ROOMS = "I"
const COST_EMPLOYEES = "Z"
const REQUIREMENT_BRIGADIER_BY_POSITION = {
	"Housekeeping|chyžná": "brigádnik housekeeping"
}

var upgrades_by_department = {}
var upgrades_by_id = {}
var purchased_upgrades = {}


func _ready():
	load_all_upgrades()


func load_all_upgrades():
	upgrades_by_department.clear()
	upgrades_by_id.clear()
	for department in UPGRADE_FILES.keys():
		var upgrades = load_upgrade_file(str(department), str(UPGRADE_FILES[department]))
		upgrades_by_department[str(department)] = upgrades
		for upgrade in upgrades:
			var upgrade_id = str(upgrade.get("id", ""))
			if upgrade_id == "":
				push_warning("vylepsenia debug: upgrade bez id v oddelení " + str(department))
				continue
			if upgrades_by_id.has(upgrade_id):
				push_warning("vylepsenia debug: duplicitné id upgradu: " + upgrade_id)
				continue
			upgrades_by_id[upgrade_id] = upgrade
	print("vylepsenia debug: načítané upgrady: ", upgrades_by_id.size())
	upgrades_reloaded.emit()


func load_upgrade_file(department: String, path: String) -> Array:
	if not FileAccess.file_exists(path):
		push_warning("vylepsenia debug: súbor vylepšení neexistuje: " + path)
		return []
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("vylepsenia debug: súbor vylepšení sa nedá otvoriť: " + path)
		return []
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Array):
		push_warning("vylepsenia debug: súbor musí obsahovať Array: " + path)
		return []
	var result = []
	for raw_upgrade in parsed:
		if not (raw_upgrade is Dictionary):
			continue
		var upgrade = raw_upgrade.duplicate(true)
		if not upgrade.has("department"):
			upgrade["department"] = department
		if not upgrade.has("effects") or not (upgrade["effects"] is Array):
			upgrade["effects"] = []
		if not upgrade.has("parents") or not (upgrade["parents"] is Array):
			upgrade["parents"] = []
		result.append(upgrade)
	return result


func get_all_upgrades(department := "") -> Array:
	if str(department) == "":
		var result = []
		for section in upgrades_by_department.keys():
			result.append_array(get_all_upgrades(str(section)))
		return result
	return upgrades_by_department.get(str(department), []).duplicate(true)


func get_available_upgrades(department: String) -> Array:
	var result = []
	for upgrade in upgrades_by_department.get(department, []):
		if is_upgrade_purchased(str(upgrade.get("id", ""))):
			continue
		if not are_upgrade_parents_purchased(upgrade):
			continue
		var option = build_upgrade_option(upgrade)
		result.append(option)
	return result


func build_upgrade_option(upgrade: Dictionary) -> Dictionary:
	var option = upgrade.duplicate(true)
	option["price"] = get_upgrade_cost(upgrade)
	option["type"] = "json_upgrade"
	var lock_reason = get_upgrade_lock_reason(upgrade)
	if lock_reason != "":
		option["disabled"] = true
		option["lock_reason"] = lock_reason
	return option


func buy_upgrade(upgrade_id: String, finance_manager = null) -> Dictionary:
	var upgrade = get_upgrade(upgrade_id)
	if upgrade.is_empty():
		return {"ok": false, "message": "Vylepšenie sa nenašlo."}
	if is_upgrade_purchased(upgrade_id):
		return {"ok": false, "message": "Vylepšenie už je zakúpené."}
	if not are_upgrade_parents_purchased(upgrade):
		return {"ok": false, "message": "Najprv treba zakúpiť predchádzajúce vylepšenie."}
	var lock_reason = get_upgrade_lock_reason(upgrade)
	if lock_reason != "":
		return {"ok": false, "message": lock_reason}
	var price = get_upgrade_cost(upgrade)
	if finance_manager == null:
		finance_manager = get_finance_manager()
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	if not bool(finance_manager.pay_investment(price, "Vylepšenie: " + str(upgrade.get("title", upgrade_id)))):
		return {"ok": false, "message": "Nedostatok peňazí."}
	purchased_upgrades[upgrade_id] = true
	apply_upgrade_effects(upgrade)
	upgrade_purchased.emit(upgrade_id, str(upgrade.get("department", "")))
	return {"ok": true, "message": "Vylepšenie zakúpené.", "upgrade": upgrade}


func get_upgrade(upgrade_id: String) -> Dictionary:
	return upgrades_by_id.get(upgrade_id, {}).duplicate(true)


func has_upgrade(upgrade_id: String) -> bool:
	return upgrades_by_id.has(upgrade_id)


func get_upgrade_department(upgrade_id: String) -> String:
	var upgrade = upgrades_by_id.get(upgrade_id, {})
	if upgrade is Dictionary:
		return str(upgrade.get("department", ""))
	return ""


func is_upgrade_purchased(upgrade_id: String) -> bool:
	return bool(purchased_upgrades.get(upgrade_id, false))


func are_upgrade_parents_purchased(upgrade: Dictionary) -> bool:
	for parent_id in upgrade.get("parents", []):
		if str(parent_id) != "" and not is_upgrade_purchased(str(parent_id)):
			return false
	return true


func get_upgrade_lock_reason(upgrade: Dictionary) -> String:
	var requirements = upgrade.get("requirements", {})
	if not (requirements is Dictionary):
		return ""
	if requirements.has("department_unlocked"):
		var section = str(requirements["department_unlocked"])
		var departments = get_departments_manager()
		if departments != null and departments.has_method("is_department_unlocked") and not bool(departments.is_department_unlocked(section)):
			return "Vyžaduje odomknuté oddelenie: " + section + "."
	if requirements.has("min_superior_rooms"):
		var required_superior = int(requirements["min_superior_rooms"])
		var rooms = get_rooms_manager()
		var current_superior = 0
		if rooms != null and rooms.has_method("count_unlocked_rooms_by_category"):
			current_superior = int(rooms.count_unlocked_rooms_by_category("superior"))
		if current_superior < required_superior:
			return "Vyžaduje min. %d superior izieb. Aktuálne máš %d." % [required_superior, current_superior]
	if requirements.has("min_deluxe_rooms"):
		var required_deluxe = int(requirements["min_deluxe_rooms"])
		var rooms_deluxe = get_rooms_manager()
		var current_deluxe = 0
		if rooms_deluxe != null and rooms_deluxe.has_method("count_unlocked_rooms_by_category"):
			current_deluxe = int(rooms_deluxe.count_unlocked_rooms_by_category("deluxe"))
		if current_deluxe < required_deluxe:
			return "Vyžaduje min. %d deluxe izieb. Aktuálne máš %d." % [required_deluxe, current_deluxe]
	if requirements.has("min_hotel_rating"):
		var required_rating = float(requirements["min_hotel_rating"])
		var ratings = get_ratings_manager()
		var current_rating = 1.0
		if ratings != null and ratings.has_method("get_average_hotel_rating"):
			current_rating = float(ratings.get_average_hotel_rating())
		if current_rating < required_rating:
			return "Vyžaduje hodnotenie hotela aspoň %.2f. Aktuálne máš %.2f." % [required_rating, current_rating]
	if requirements.has("reception_night_shift_unlocked") and bool(requirements["reception_night_shift_unlocked"]):
		var departments_night = get_departments_manager()
		if departments_night != null and departments_night.has_method("is_reception_night_shift_unlocked") and not bool(departments_night.is_reception_night_shift_unlocked()):
			return "Vyžaduje vylepšenie nonstop recepcia."
	if requirements.has("min_active_employees"):
		var employee_requirements = requirements["min_active_employees"]
		if employee_requirements is Dictionary:
			employee_requirements = [employee_requirements]
		if employee_requirements is Array:
			for employee_requirement in employee_requirements:
				if not (employee_requirement is Dictionary):
					continue
				var required_section = str(employee_requirement.get("section", ""))
				var required_position = str(employee_requirement.get("position", ""))
				var required_count = int(employee_requirement.get("count", 0))
				var include_brigadiers = bool(employee_requirement.get("include_brigadiers_for_position", false))
				var current_count = get_active_employee_count_for_requirement(required_section, required_position, include_brigadiers)
				if current_count < required_count:
					return "Vyžaduje min. %d aktívnych zamestnancov: %s (%s). Aktuálne máš %d." % [required_count, required_position, required_section, current_count]
	if requirements.has("manual_lock_reason"):
		return str(requirements["manual_lock_reason"])
	return ""


func get_upgrade_cost_breakdown(upgrade: Dictionary, year := -1) -> Dictionary:
	var cost = upgrade.get("cost", {})
	if not (cost is Dictionary):
		cost = {"category": COST_BASIC, "base": float(upgrade.get("price", 0.0))}
	var category = str(cost.get("category", COST_BASIC))
	var base = float(cost.get("base", 0.0))
	var per_room = float(cost.get("per_room", 0.0))
	var per_employee = float(cost.get("per_employee", 0.0))
	var room_count = get_unlocked_room_count() if category == COST_ROOMS else 0
	var employee_count = get_employee_count() if category == COST_EMPLOYEES else 0
	var raw_amount = base + per_room * float(room_count) + per_employee * float(employee_count)
	var multiplier = get_general_price_multiplier(year)
	return {
		"category": category,
		"base": base,
		"per_room": per_room,
		"per_employee": per_employee,
		"room_count": room_count,
		"employee_count": employee_count,
		"raw_amount": raw_amount,
		"multiplier": multiplier,
		"total": round_money(raw_amount * multiplier)
	}


func get_upgrade_cost(upgrade: Dictionary, year := -1) -> float:
	return float(get_upgrade_cost_breakdown(upgrade, year).get("total", 0.0))


func apply_upgrade_effects(upgrade: Dictionary):
	apply_upgrade_cost_side_effects(upgrade)
	var effects = upgrade.get("effects", [])
	if not (effects is Array):
		return
	var departments = get_departments_manager()
	for effect in effects:
		if effect is Dictionary and departments != null and departments.has_method("apply_upgrade_effect"):
			departments.apply_upgrade_effect(effect)


func apply_upgrade_cost_side_effects(upgrade: Dictionary):
	var cost = upgrade.get("cost", {})
	if not (cost is Dictionary):
		return
	var category = str(cost.get("category", COST_BASIC))
	if category == COST_ROOMS and float(cost.get("per_room", 0.0)) > 0.0:
		var rooms = get_rooms_manager()
		if rooms != null and rooms.has_method("apply_upgrade_effect"):
			rooms.apply_upgrade_effect({"type": "new_room_unlock_cost_delta", "value": float(cost.get("per_room", 0.0))})
	if category == COST_EMPLOYEES and float(cost.get("per_employee", 0.0)) > 0.0:
		var employees = get_employees_manager()
		if employees != null and employees.has_method("apply_upgrade_effect"):
			employees.apply_upgrade_effect({"type": "hire_cost_delta", "value": float(cost.get("per_employee", 0.0))})

func get_unlocked_room_count() -> int:
	var rooms = get_rooms_manager()
	if rooms == null or not rooms.has_method("get_all_rooms"):
		return 0
	var count = 0
	for room in rooms.get_all_rooms():
		if bool(room.get("unlocked", false)):
			count += 1
	return count


func get_employee_count() -> int:
	var employees = get_employees_manager()
	if employees == null:
		return 0
	if employees.has_method("get_all_employee_entries"):
		var active_count = 0
		var today = Datum.get_timestamp()
		for entry in employees.get_all_employee_entries():
			if not (entry is Dictionary):
				continue
			var employee = entry.get("employee", {})
			if not (employee is Dictionary):
				continue
			if employees.has_method("is_employee_dictionary_active_on_date"):
				if not bool(employees.is_employee_dictionary_active_on_date(employee, today)):
					continue
			active_count += 1
		return active_count
	if employees.has_method("get_all_employees"):
		var fallback_active_count = 0
		var fallback_today = Datum.get_timestamp()
		for employee in employees.get_all_employees():
			if employees.has_method("is_employee_dictionary_active_on_date") and employee is Dictionary:
				if not bool(employees.is_employee_dictionary_active_on_date(employee, fallback_today)):
					continue
			fallback_active_count += 1
		return fallback_active_count
	return 0


func get_active_employee_count_for_requirement(section: String, position: String, include_brigadiers_for_position := false) -> int:
	var employees = get_employees_manager()
	if employees == null or not employees.has_method("get_all_employee_entries"):
		return 0
	var count = 0
	var today = Datum.get_timestamp()
	for entry in employees.get_all_employee_entries():
		if not (entry is Dictionary):
			continue
		var entry_section = str(entry.get("section", ""))
		if section != "" and entry_section != section:
			continue
		var employee = entry.get("employee", {})
		if not (employee is Dictionary):
			continue
		if employees.has_method("is_employee_dictionary_active_on_date"):
			if not bool(employees.is_employee_dictionary_active_on_date(employee, today)):
				continue
		if not employee_matches_requirement_position(entry_section, employee, position, include_brigadiers_for_position):
			continue
		count += 1
	return count


func employee_matches_requirement_position(section: String, employee: Dictionary, position: String, include_brigadiers_for_position := false) -> bool:
	var employee_position = str(employee.get("position", ""))
	if position == "" or employee_position == position:
		return true
	if include_brigadiers_for_position:
		var brigadier_position = str(REQUIREMENT_BRIGADIER_BY_POSITION.get(section + "|" + position, ""))
		if brigadier_position != "" and employee_position == brigadier_position:
			return true
	return false


func get_general_price_multiplier(year := -1) -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier(year))
	return 1.0


func get_departments_manager():
	return get_node_or_null("/root/HotelManagement/Oddelenia")


func get_finance_manager():
	return get_node_or_null("/root/HotelManagement/Financie")


func get_rooms_manager():
	return get_node_or_null("/root/HotelManagement/Izby")


func get_employees_manager():
	return get_node_or_null("/root/HotelManagement/Zamestnanci")


func get_ratings_manager():
	return get_node_or_null("/root/HotelManagement/Hodnotenia")


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0
