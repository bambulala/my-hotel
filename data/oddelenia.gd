extends Node

signal department_upgrades_changed

const POSITION_UNLOCK_PREFIX = "position_unlock:"
const DEPARTMENT_UNLOCK_PREFIX = "department_unlock:"
const DEPARTMENT_UNLOCK_BASE_COSTS = {
	"Recepcia": 1500.0,
	"Housekeeping": 100.0,
	"Kuchyňa": 20000.0,
	"Reštaurácia a bar": 5000.0,
	"Prevádzka a údržba": 1000.0
}
const DEPARTMENT_UNLOCK_EFFECTS = {
	"Housekeeping": [
		{"target": "rooms", "type": "price_bonus_percent", "value": 0.05}
	],
	"Recepcia": [
		{"target": "reservations", "type": "daily_reservation_bonus_percent_delta", "value": 0.10}
	]
}
const DEPARTMENT_DEFAULT_POSITION_UNLOCKS = {
	"Housekeeping": ["chyžná"],
	"Recepcia": ["denný recepčný", "nočný recepčný"],
	"Kuchyňa": ["kuchár", "pomocná sila"],
	"Reštaurácia a bar": ["čašník"],
	"Prevádzka a údržba": ["riaditeľ"]
}
const DEFAULT_UNLOCKED_SECTIONS = ["Iné"]
const DEFAULT_ACTIVE_SECTIONS = ["Iné"]
const COMING_SOON_DEPARTMENTS = ["Wellness"]
const SECTIONS = [
	"Housekeeping",
	"Recepcia",
	"Kuchyňa",
	"Reštaurácia a bar",
	"Wellness",
	"Prevádzka a údržba",
	"Iné"
]
const DEPARTMENT_DEFINITIONS = {
	"Housekeeping": {"shift_mode": "day"},
	"Recepcia": {"shift_mode": "half"},
	"Kuchyňa": {"shift_mode": "day"},
	"Reštaurácia a bar": {"shift_mode": "half"},
	"Wellness": {"shift_mode": "day"},
	"Prevádzka a údržba": {"shift_mode": "day"},
	"Iné": {"shift_mode": "day"}
}

var zamestnanci = null
var reservations = []
var unlocked_sections = DEFAULT_UNLOCKED_SECTIONS.duplicate()
var department_activation_timestamps = {}
var emergency_substitutions = {}
var daily_reservation_bonus_percent = 0.0


func _ready():
	setup(get_node_or_null("/root/HotelManagement/Zamestnanci"))


func setup(employee_manager):
	zamestnanci = employee_manager
	for section in unlocked_sections:
		if DEFAULT_ACTIVE_SECTIONS.has(str(section)):
			department_activation_timestamps[str(section)] = 0
		unlock_default_positions_for_department(str(section))
	for child in get_children():
		if child.has_method("setup"):
			child.setup(self, zamestnanci)


func set_reservations(source_reservations: Array):
	reservations = source_reservations
	for child in get_children():
		if child.has_method("set_reservations"):
			child.set_reservations(reservations)


func get_reservations() -> Array:
	return reservations


func get_employee_manager():
	if zamestnanci == null:
		zamestnanci = get_node_or_null("/root/HotelManagement/Zamestnanci")
	return zamestnanci


func get_sections() -> Array:
	return SECTIONS.duplicate()


func get_unlocked_sections() -> Array:
	var result = []
	for section in SECTIONS:
		if is_department_unlocked(str(section)):
			result.append(section)
	return result


func is_department_unlocked(section: String) -> bool:
	return unlocked_sections.has(section)


func is_department_active(section: String) -> bool:
	return is_department_active_on_date(section, Datum.get_timestamp())


func is_department_active_on_date(section: String, timestamp: int) -> bool:
	if not is_department_unlocked(section):
		return false
	if DEFAULT_ACTIVE_SECTIONS.has(section):
		return true
	var activation_timestamp = get_department_activation_timestamp(section)
	return activation_timestamp > 0 and timestamp >= activation_timestamp


func get_department_activation_timestamp(section: String) -> int:
	if not is_department_unlocked(section):
		return -1
	if DEFAULT_ACTIVE_SECTIONS.has(section):
		return 0
	if int(department_activation_timestamps.get(section, -1)) > 0:
		return int(department_activation_timestamps[section])
	var employee_manager = get_employee_manager()
	if employee_manager == null or not employee_manager.has_method("get_employees"):
		return -1
	var earliest_start = 0
	for employee in employee_manager.get_employees(section):
		if not (employee is Dictionary):
			continue
		if bool(employee.get("hiring_pending", false)):
			continue
		var start = int(employee.get("hired_since_timestamp", 0))
		if start <= 0:
			continue
		if earliest_start == 0 or start < earliest_start:
			earliest_start = start
	if earliest_start <= 0:
		return -1
	var activation_timestamp = earliest_start + 86400
	department_activation_timestamps[section] = activation_timestamp
	return activation_timestamp


func unlock_department(section: String):
	if SECTIONS.has(section) and not unlocked_sections.has(section):
		unlocked_sections.append(section)
		if DEFAULT_ACTIVE_SECTIONS.has(section):
			department_activation_timestamps[section] = 0
		else:
			department_activation_timestamps[section] = -1
		unlock_default_positions_for_department(section)
		department_upgrades_changed.emit()


func lock_department(section: String):
	if DEFAULT_UNLOCKED_SECTIONS.has(section):
		return
	if unlocked_sections.has(section):
		unlocked_sections.erase(section)
		department_upgrades_changed.emit()


func get_department_definition(section: String) -> Dictionary:
	return DEPARTMENT_DEFINITIONS.get(section, {"shift_mode": "day"}).duplicate(true)


func get_department_shift_mode(section: String) -> String:
	return str(get_department_definition(section).get("shift_mode", "day"))


func is_half_day_section(section: String) -> bool:
	return get_department_shift_mode(section) == "half"


func get_department(section: String):
	for child in get_children():
		if child.has_method("get_section_id") and str(child.get_section_id()) == section:
			return child
	return null


func is_reception_night_shift_unlocked() -> bool:
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("is_night_shift_unlocked"):
		return bool(reception.is_night_shift_unlocked())
	return false


func get_extras_manager():
	return get_node_or_null("extras")


func get_section_workload_status(section: String, timestamp: int) -> Dictionary:
	if not is_department_active_on_date(section, timestamp):
		return get_empty_workload_status()
	var department = get_department(section)
	if department != null and department.has_method("get_workload_status"):
		return department.get_workload_status(timestamp)
	return get_empty_workload_status()


func get_uncovered_workload_messages_for_date(timestamp: int) -> Array:
	var details = get_uncovered_workload_details_for_date(timestamp)
	if float(details.get("remaining_after_substitution", 0.0)) <= 0.001:
		return []
	return details.get("messages", [])


func get_uncovered_workload_details_for_date(timestamp: int) -> Dictionary:
	var messages = []
	var missing_hours = 0.0
	for section in SECTIONS:
		var status = get_section_workload_status(section, timestamp)
		var section_remaining = max(float(status.get("remaining", 0.0)) - get_support_hours_for_section(section, timestamp), 0.0)
		if bool(status.get("covered", true)) or section_remaining <= 0.001:
			continue
		missing_hours += section_remaining
		var status_messages = status.get("messages", [])
		if status_messages is Array and not status_messages.is_empty():
			for status_message in status_messages:
				messages.append(str(status_message))
			continue
		messages.append(section + ": chýba " + format_hours(section_remaining))
	var substitution_hours = get_emergency_substitution_hours(timestamp)
	return {
		"messages": messages,
		"missing_hours": missing_hours,
		"substitution_hours": substitution_hours,
		"remaining_after_substitution": missing_hours
	}

func get_emergency_substitution_offer(timestamp: int) -> Dictionary:
	var details = get_uncovered_workload_details_for_date(timestamp)
	var missing_hours = float(details.get("missing_hours", 0.0))
	var candidates = get_emergency_substitution_candidates(timestamp)
	var available_hours = 0.0
	for candidate in candidates:
		available_hours += float(candidate.get("hours", 0.0))
	return {
		"missing_hours": missing_hours,
		"available_hours": available_hours,
		"candidates": candidates,
		"has_candidates": not candidates.is_empty(),
		"can_use": missing_hours > 0.001 and available_hours >= missing_hours
	}


func apply_emergency_substitution(timestamp: int) -> Dictionary:
	var offer = get_emergency_substitution_offer(timestamp)
	if not bool(offer.get("can_use", false)):
		return {"ok": false, "message": "Núdzový záskok nie je dostupný.", "offer": offer}
	var missing = float(offer.get("missing_hours", 0.0))
	var used = []
	var used_hours = 0.0
	for candidate in offer.get("candidates", []):
		if used_hours >= missing:
			break
		var hours = float(candidate.get("hours", 0.0))
		used.append(candidate)
		used_hours += hours
	var allocation = build_support_allocation(timestamp, used_hours)
	emergency_substitutions[get_day_key(timestamp)] = {
		"timestamp": timestamp,
		"hours": used_hours,
		"needed": missing,
		"employees": used,
		"sections": allocation
	}
	print("oddelenia debug: núdzový záskok ", format_hours(used_hours), " h na deň ", get_day_key(timestamp))
	return {"ok": true, "hours": used_hours, "needed": missing, "employees": used, "sections": allocation}

func apply_external_help(timestamp: int, hours: float, cost: float) -> Dictionary:
	var help_hours = max(float(hours), 0.0)
	if help_hours <= 0.001:
		return {"ok": false, "message": "Externá výpomoc nemá žiadne hodiny na pokrytie."}
	var allocation = build_support_allocation(timestamp, help_hours)
	emergency_substitutions[get_day_key(timestamp)] = {
		"timestamp": timestamp,
		"hours": help_hours,
		"needed": help_hours,
		"external": true,
		"cost": float(cost),
		"employees": [],
		"sections": allocation
	}
	print("oddelenia debug: externá výpomoc ", format_hours(help_hours), " h na deň ", get_day_key(timestamp), ", cena ", str(cost))
	return {"ok": true, "hours": help_hours, "cost": float(cost), "sections": allocation}

func get_emergency_substitution_candidates(timestamp: int) -> Array:
	if not is_department_active_on_date("Prevádzka a údržba", timestamp):
		return []
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_emergency_substitution_candidates"):
		return operations.get_emergency_substitution_candidates(timestamp)
	return []


func get_emergency_substitution_hours(timestamp: int) -> float:
	var data = emergency_substitutions.get(get_day_key(timestamp), {})
	return float(data.get("hours", 0.0)) if data is Dictionary else 0.0



func get_support_hours_for_section(section: String, timestamp: int) -> float:
	var data = emergency_substitutions.get(get_day_key(timestamp), {})
	if not (data is Dictionary):
		return 0.0
	var sections = data.get("sections", {})
	if not (sections is Dictionary):
		return 0.0
	return float(sections.get(section, 0.0))


func build_support_allocation(timestamp: int, available_hours: float) -> Dictionary:
	var allocation = {}
	var remaining_hours = max(float(available_hours), 0.0)
	if remaining_hours <= 0.001:
		return allocation
	for section in SECTIONS:
		var status = get_section_workload_status(section, timestamp)
		var missing = max(float(status.get("remaining", 0.0)) - get_support_hours_for_section(section, timestamp), 0.0)
		if bool(status.get("covered", true)) or missing <= 0.001:
			continue
		var used = min(missing, remaining_hours)
		allocation[section] = used
		remaining_hours -= used
		if remaining_hours <= 0.001:
			break
	return allocation

func is_emergency_substitute_employee(timestamp: int, employee_id: String) -> bool:
	var data = emergency_substitutions.get(get_day_key(timestamp), {})
	if not (data is Dictionary):
		return false
	for employee in data.get("employees", []):
		if str(employee.get("employee_id", employee.get("id", ""))) == employee_id:
			return true
	return false


func get_housekeeping_needed_hours(timestamp: int) -> float:
	if not is_department_active_on_date("Housekeeping", timestamp):
		return 0.0
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_needed_hours"):
		return float(housekeeping.get_needed_hours(timestamp))
	return 0.0


func get_housekeeping_workload_details(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Housekeeping", timestamp):
		return {}
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_workload_details"):
		return housekeeping.get_workload_details(timestamp)
	return {}


func calculate_deferred_housekeeping_room_count(details: Dictionary, scheduled: float) -> int:
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("calculate_deferred_room_count"):
		return int(housekeeping.calculate_deferred_room_count(details, scheduled))
	return 0


func process_housekeeping_day(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Housekeeping", timestamp):
		return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("process_day"):
		return housekeeping.process_day(timestamp)
	return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}


func get_dirty_room_numbers() -> Array:
	if not is_department_unlocked("Housekeeping"):
		return []
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_dirty_room_numbers"):
		return housekeeping.get_dirty_room_numbers()
	return []


func get_meal_counts(timestamp: int) -> Dictionary:
	if not are_meal_departments_active_on_date(timestamp):
		return {"breakfast": 0, "dinner": 0}
	return get_section_meal_counts("Kuchyňa", timestamp)


func get_section_meal_counts(section: String, timestamp: int) -> Dictionary:
	if not are_meal_departments_active_on_date(timestamp):
		return {"breakfast": 0, "dinner": 0}
	if not is_department_active_on_date(section, timestamp):
		return {"breakfast": 0, "dinner": 0}
	var department = get_department(section)
	if department != null and department.has_method("get_meal_counts"):
		return department.get_meal_counts(timestamp)
	return {"breakfast": 0, "dinner": 0}


func get_meal_upgrade_level(meal_id: String) -> int:
	if not is_department_unlocked("Kuchyňa"):
		return 0
	var kitchen = get_department("Kuchyňa")
	if kitchen != null and kitchen.has_method("get_meal_upgrade_level"):
		return int(kitchen.get_meal_upgrade_level(meal_id))
	return 0


func get_department_upgrade_options(section: String) -> Array:
	if not is_department_unlocked(section):
		return []
	var options = []
	var upgrade_manager = get_upgrade_manager()
	if upgrade_manager != null and upgrade_manager.has_method("get_available_upgrades"):
		options.append_array(upgrade_manager.get_available_upgrades(section))
	var department = get_department(section)
	if section != "Housekeeping" and department != null and department.has_method("get_upgrade_options"):
		options.append_array(department.get_upgrade_options())
	if can_show_position_unlock_options(section):
		var employee_manager = get_employee_manager()
		if employee_manager != null and employee_manager.has_method("get_position_unlock_options"):
			options.append_array(employee_manager.get_position_unlock_options(section))
	return options

func get_department_unlock_options(source_section = "Iné") -> Array:
	var options = []
	var sections = get_department_unlock_candidates(str(source_section))
	for section in sections:
		if unlocked_sections.has(section):
			continue
		var coming_soon = COMING_SOON_DEPARTMENTS.has(section)
		var price = get_department_unlock_cost(section)
		options.append({
			"id": DEPARTMENT_UNLOCK_PREFIX + section,
			"title": "Odomknúť oddelenie: " + section,
			"price": 0.0 if coming_soon else price,
			"price_label": "už čoskoro" if coming_soon else "",
			"maxed": false,
			"disabled": coming_soon,
			"type": "department_unlock",
			"description": get_department_unlock_description(section)
		})
	return options


func get_department_unlock_candidates(source_section: String) -> Array:
	if source_section == "Iné":
		if not is_department_unlocked("Housekeeping"):
			return []
		var result = []
		for section in SECTIONS:
			if section == "Housekeeping" or section == "Iné":
				continue
			result.append(section)
		return result
	return []

func buy_department_upgrade(section: String, upgrade_id: String, finance_manager) -> Dictionary:
	if not is_department_unlocked(section):
		return {"ok": false, "message": "Oddelenie je zamknuté."}
	if upgrade_id.begins_with(DEPARTMENT_UNLOCK_PREFIX):
		var target_section = upgrade_id.substr(DEPARTMENT_UNLOCK_PREFIX.length())
		if not get_department_unlock_candidates(section).has(target_section):
			return {"ok": false, "message": "Toto oddelenie sa tu nedá odomknúť."}
		return buy_department_unlock(target_section, finance_manager)
	if upgrade_id.begins_with(POSITION_UNLOCK_PREFIX):
		if not can_show_position_unlock_options(section):
			return {"ok": false, "message": "Najprv treba zakúpiť predchádzajúce vylepšenie oddelenia."}
		var employee_manager = get_employee_manager()
		if employee_manager == null or not employee_manager.has_method("unlock_position_with_payment"):
			return {"ok": false, "message": "Manažér zamestnancov nie je dostupný."}
		var position = upgrade_id.substr(POSITION_UNLOCK_PREFIX.length())
		var unlock_result = employee_manager.unlock_position_with_payment(section, position, finance_manager)
		if bool(unlock_result.get("ok", false)):
			department_upgrades_changed.emit()
			add_game_log("Zakúpené vylepšenie: " + get_position_unlock_log_title(position) + " (" + section + ").")
		return unlock_result
	var upgrade_manager = get_upgrade_manager()
	if upgrade_manager != null and upgrade_manager.has_method("has_upgrade") and bool(upgrade_manager.has_upgrade(upgrade_id)):
		if upgrade_manager.has_method("get_upgrade_department") and str(upgrade_manager.get_upgrade_department(upgrade_id)) != section:
			return {"ok": false, "message": "Toto vylepšenie nepatrí do aktuálneho oddelenia."}
		var json_result = upgrade_manager.buy_upgrade(upgrade_id, finance_manager)
		if bool(json_result.get("ok", false)):
			department_upgrades_changed.emit()
			add_game_log("Zakúpené vylepšenie: " + get_json_upgrade_log_title(upgrade_id) + ".")
		return json_result
	var department = get_department(section)
	if department == null or not department.has_method("buy_upgrade"):
		return {"ok": false, "message": "Pre toto oddelenie ešte nie sú vylepšenia pripravené."}
	var result = department.buy_upgrade(upgrade_id, finance_manager)
	if bool(result.get("ok", false)):
		department_upgrades_changed.emit()
		add_game_log("Zakúpené vylepšenie: " + get_department_upgrade_log_title(section, upgrade_id) + ".")
	return result


func buy_department_unlock(section: String, finance_manager) -> Dictionary:
	if not SECTIONS.has(section):
		return {"ok": false, "message": "Neznáme oddelenie."}
	if is_department_unlocked(section):
		return {"ok": false, "message": "Oddelenie už je odomknuté."}
	if COMING_SOON_DEPARTMENTS.has(section):
		return {"ok": false, "message": "Oddelenie bude dostupné v rozšírení."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	var price = get_department_unlock_cost(section)
	if not bool(finance_manager.pay_investment(price, "Odomknutie oddelenia: " + section)):
		return {"ok": false, "message": "Nemáš dosť peňazí."}
	unlock_department(section)
	apply_department_unlock_effects(section)
	add_game_log("Odomknuté oddelenie: " + section + ".")
	return {"ok": true, "message": "Oddelenie odomknuté: " + section}


func apply_department_unlock_effects(section: String):
	var effects = DEPARTMENT_UNLOCK_EFFECTS.get(section, [])
	if not (effects is Array):
		return
	for effect in effects:
		if effect is Dictionary:
			apply_upgrade_effect(effect)


func has_housekeeping_tutorial_upgrades_purchased() -> bool:
	if not is_department_unlocked("Housekeeping"):
		return false
	var upgrade_manager = get_upgrade_manager()
	if upgrade_manager != null and upgrade_manager.has_method("is_upgrade_purchased") and bool(upgrade_manager.is_upgrade_purchased("1.1")):
		return true
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("has_required_tutorial_upgrade"):
		return bool(housekeeping.has_required_tutorial_upgrade())
	return false

func can_show_position_unlock_options(section: String) -> bool:
	if section == "Housekeeping" and not has_housekeeping_tutorial_upgrades_purchased():
		return false
	return true


func get_tutorial_blocking_messages() -> Array:
	var messages = []
	if not is_department_unlocked("Housekeeping"):
		messages.append("Tutorial: najprv odomkni Housekeeping vo vylepšeniach oddelenia Iné.")
	elif not has_housekeeping_tutorial_upgrades_purchased():
		messages.append("Tutorial: v Housekeepingu zakúp vylepšenie Denné upratovanie izieb.")
	return messages


func get_department_unlock_cost(section: String, year: int = -1) -> float:
	var target_year = year
	if target_year < 0:
		target_year = int(Datum.get_date_dict().get("year", 2000))
	var base_cost = float(DEPARTMENT_UNLOCK_BASE_COSTS.get(section, 1000.0))
	return round_money(base_cost * get_general_price_multiplier(target_year))


func get_general_price_multiplier(year: int = -1) -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier(year))
	return 1.0


func unlock_default_positions_for_department(section: String):
	var employee_manager = get_employee_manager()
	if employee_manager == null or not employee_manager.has_method("unlock_position"):
		return
	for position in DEPARTMENT_DEFAULT_POSITION_UNLOCKS.get(section, []):
		employee_manager.unlock_position(section, str(position))


func get_department_unlock_description(section: String) -> String:
	match section:
		"Housekeeping":
			return "Odomkne oddelenie Housekeeping, pozície chyžná + brigádnik a zvýši cenu ubytovania o 5 %."
		"Recepcia":
			return "Odomkne oddelenie Recepcia a pozície denný recepčný, nočný recepčný + brigádnik."
		"Kuchyňa":
			return "Odomkne oddelenie Kuchyňa a pozície kuchár + brigádnik."
		"Reštaurácia a bar":
			return "Odomkne reštauráciu a pozície čašník + brigádnik. Bar sa odomyká samostatným vylepšením."
		"Prevádzka a údržba":
			return "Odomkne oddelenie Prevádzka a údržba a pozíciu riaditeľ."
	return "Odomkne oddelenie " + section + "."


func get_department_upgrade_log_title(section: String, upgrade_id: String) -> String:
	var department = get_department(section)
	if department != null and department.has_method("get_upgrade_options"):
		for option in department.get_upgrade_options():
			if option is Dictionary and str(option.get("id", "")) == upgrade_id:
				return str(option.get("title", upgrade_id))
	return upgrade_id


func get_position_unlock_log_title(position: String) -> String:
	var employee_manager = get_employee_manager()
	if employee_manager != null and employee_manager.has_method("get_position_unlock_title"):
		return str(employee_manager.get_position_unlock_title(position))
	return "Odomknutie pozície " + position


func get_upgrade_manager():
	return get_node_or_null("/root/HotelManagement/Vylepsenia")


func get_json_upgrade_log_title(upgrade_id: String) -> String:
	var upgrade_manager = get_upgrade_manager()
	if upgrade_manager != null and upgrade_manager.has_method("get_upgrade"):
		var upgrade = upgrade_manager.get_upgrade(upgrade_id)
		if upgrade is Dictionary and not upgrade.is_empty():
			return str(upgrade.get("title", upgrade_id))
	return upgrade_id

func add_game_log(text: String):
	var log = get_node_or_null("/root/HotelManagement/Dennik")
	if log != null and log.has_method("add_entry"):
		log.add_entry(text)


func get_reservation_extras_total(reservation_id: int) -> float:
	if not has_any_extras_department_active():
		return 0.0
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_reservation_extras_total"):
		return float(extras.get_reservation_extras_total(reservation_id))
	return 0.0


func get_external_revenue_for_date(timestamp: int) -> float:
	if not has_any_extras_department_active_on_date(timestamp):
		return 0.0
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_external_revenue_for_date"):
		return float(extras.get_external_revenue_for_date(timestamp))
	return 0.0


func process_daily_extras(timestamp: int) -> Dictionary:
	if not has_any_extras_department_active_on_date(timestamp):
		return {}
	var extras = get_extras_manager()
	if extras != null and extras.has_method("process_daily_extras"):
		return extras.process_daily_extras(timestamp)
	return {}


func has_any_extras_department_unlocked() -> bool:
	return is_department_unlocked("Housekeeping") or is_department_unlocked("Recepcia") or is_department_unlocked("Reštaurácia a bar") or is_department_unlocked("Wellness")


func has_any_extras_department_active() -> bool:
	return has_any_extras_department_active_on_date(Datum.get_timestamp())


func has_any_extras_department_active_on_date(timestamp: int) -> bool:
	return is_department_active_on_date("Housekeeping", timestamp) or is_department_active_on_date("Recepcia", timestamp) or is_department_active_on_date("Reštaurácia a bar", timestamp) or is_department_active_on_date("Wellness", timestamp)


func process_wellness_day(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Wellness", timestamp):
		return {}
	var wellness = get_department("Wellness")
	if wellness != null and wellness.has_method("process_day"):
		return wellness.process_day(timestamp)
	return {}


func get_operations_daily_effect(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Prevádzka a údržba", timestamp):
		return get_empty_operations_daily_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_daily_effect"):
		return operations.get_daily_effect(timestamp)
	return get_empty_operations_daily_effect()


func get_economy_effect(timestamp = -1) -> Dictionary:
	var date = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	if not is_department_active_on_date("Prevádzka a údržba", date):
		return get_empty_economy_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_economy_effect"):
		return operations.get_economy_effect(timestamp)
	return get_empty_economy_effect()


func get_maintenance_effect(timestamp = -1) -> Dictionary:
	var date = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	if not is_department_active_on_date("Prevádzka a údržba", date):
		return get_empty_maintenance_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_maintenance_effect"):
		return operations.get_maintenance_effect(timestamp)
	return get_empty_maintenance_effect()


func process_maintenance_day(timestamp: int, rooms_manager) -> Dictionary:
	if not is_department_active_on_date("Prevádzka a údržba", timestamp):
		return {"maintenance_hours": 0.0, "repair_capacity": 0.0, "repair_used": 0.0, "rooms": []}
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("process_maintenance_day"):
		return operations.process_maintenance_day(timestamp, rooms_manager)
	return {"maintenance_hours": 0.0, "repair_capacity": 0.0, "repair_used": 0.0, "rooms": []}


func can_grant_employee_bonuses() -> bool:
	return bool(get_economy_effect().get("employee_bonus_enabled", false))


func get_operations_profit_multiplier(timestamp: int) -> float:
	return float(get_operations_daily_effect(timestamp).get("profit_multiplier", 1.0))


func get_operations_review_rating_bonus(timestamp: int) -> float:
	return float(get_operations_daily_effect(timestamp).get("review_rating_bonus", 0.0))


func get_employee_resignation_chance_multiplier(timestamp: int) -> float:
	return float(get_operations_daily_effect(timestamp).get("resignation_chance_multiplier", 1.0))


func has_satisfied_operations_manager_on_duty(timestamp: int) -> bool:
	return bool(get_operations_daily_effect(timestamp).get("prevent_resignations", false))


func get_bar_workload_status(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Reštaurácia a bar", timestamp):
		return get_empty_workload_status()
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_bar_workload_status"):
		return extras.get_bar_workload_status(timestamp)
	return get_empty_workload_status()


func get_reception_flow_counts(timestamp: int) -> Dictionary:
	if not is_department_active_on_date("Recepcia", timestamp):
		return {"arrivals": 0, "departures": 0, "arrival_guests": 0, "departure_guests": 0}
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("get_guest_flow_counts"):
		return reception.get_guest_flow_counts(timestamp)
	return {"arrivals": 0, "departures": 0, "arrival_guests": 0, "departure_guests": 0}


func get_daily_reservation_bonus_percent() -> float:
	return max(daily_reservation_bonus_percent, 0.0)


func has_receptionist_on_duty(timestamp: int) -> bool:
	if not is_department_unlocked("Recepcia"):
		return false
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("has_receptionist_on_duty"):
		return bool(reception.has_receptionist_on_duty(timestamp))
	return false


func apply_upgrade_effect(effect: Dictionary):
	var target = str(effect.get("target", ""))
	var effect_type = str(effect.get("type", ""))
	if target == "departments" or target == "oddelenia" or effect_type == "unlock_department":
		var section_to_unlock = str(effect.get("section", ""))
		if section_to_unlock != "":
			unlock_department(section_to_unlock)
		return
	if target == "employees" or target == "zamestnanci":
		var employees = get_employee_manager()
		if employees != null and employees.has_method("apply_upgrade_effect"):
			employees.apply_upgrade_effect(effect)
		return
	if target == "reservations" or target == "rezervacie":
		apply_reservation_generation_effect(effect)
		return
	if target == "rooms" or target == "izby":
		var rooms = get_node_or_null("/root/HotelManagement/Izby")
		if rooms != null and rooms.has_method("apply_upgrade_effect"):
			rooms.apply_upgrade_effect(effect)
		return
	if target == "finance" or target == "financie":
		var finance = get_node_or_null("/root/HotelManagement/Financie")
		if finance != null and finance.has_method("apply_upgrade_effect"):
			finance.apply_upgrade_effect(effect)
		return
	if target == "ratings" or target == "hodnotenia":
		var ratings = get_node_or_null("/root/HotelManagement/Hodnotenia")
		if ratings != null and ratings.has_method("apply_upgrade_effect"):
			ratings.apply_upgrade_effect(effect)
		return
	if target == "extras" or target == "external":
		var section = str(effect.get("section", ""))
		if section != "" and not is_department_unlocked(section):
			return
		if not has_any_extras_department_unlocked():
			return
		var extras = get_extras_manager()
		if extras != null and extras.has_method("apply_upgrade_effect"):
			extras.apply_upgrade_effect(effect)
		return
	var section = str(effect.get("section", ""))
	if section != "" and not is_department_unlocked(section):
		return
	var department = get_department(section)
	if department != null and department.has_method("apply_upgrade_effect"):
		department.apply_upgrade_effect(effect)


func apply_reservation_generation_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"daily_reservation_bonus_percent_set":
			daily_reservation_bonus_percent = max(value, 0.0)
		"daily_reservation_bonus_percent_delta":
			daily_reservation_bonus_percent = max(daily_reservation_bonus_percent + value, 0.0)
		"daily_reservation_bonus_percent_multiplier":
			daily_reservation_bonus_percent = max(daily_reservation_bonus_percent * value, 0.0)
		_:
			print("oddelenia debug: efekt rezervacii pripraveny: ", effect)


func get_empty_workload_status() -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func are_meal_departments_unlocked() -> bool:
	return is_department_unlocked("Kuchyňa") and is_department_unlocked("Reštaurácia a bar")


func are_meal_departments_active() -> bool:
	return are_meal_departments_active_on_date(Datum.get_timestamp())


func are_meal_departments_active_on_date(timestamp: int) -> bool:
	return is_department_active_on_date("Kuchyňa", timestamp) and is_department_active_on_date("Reštaurácia a bar", timestamp)


func get_empty_operations_daily_effect() -> Dictionary:
	return {
		"operations_managers": 0,
		"satisfied_operations_managers": 0,
		"profit_multiplier": 1.0,
		"review_rating_bonus": 0.0,
		"resignation_chance_multiplier": 1.0,
		"prevent_resignations": false
	}


func get_empty_economy_effect() -> Dictionary:
	return {
		"has_economist": false,
		"tax_multiplier": 1.0,
		"contribution_multiplier": 1.0,
		"loan_interest_multiplier": 1.0,
		"employee_bonus_enabled": false
	}


func get_empty_maintenance_effect() -> Dictionary:
	return {
		"has_maintenance": false,
		"energy_multiplier": 1.0,
		"repair_points_per_hour": 3.0,
		"maintenance_hours": 0.0,
		"repair_capacity": 0.0
	}


func format_hours(hours: float) -> String:
	var employee_manager = get_employee_manager()
	if employee_manager != null and employee_manager.has_method("format_workload_hours"):
		return str(employee_manager.format_workload_hours(hours))
	if employee_manager != null and employee_manager.has_method("format_hours"):
		return str(employee_manager.format_hours(hours))
	var rounded = round(hours * 10.0) / 10.0
	if hours > 0.0 and rounded <= 0.0:
		rounded = 0.1
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func get_day_key(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]
