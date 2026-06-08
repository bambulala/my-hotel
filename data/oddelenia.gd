extends Node

signal department_upgrades_changed

const POSITION_UNLOCK_PREFIX = "position_unlock:"
const DEFAULT_UNLOCKED_SECTIONS = ["Housekeeping", "Prevádzka a údržba"]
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


func _ready():
	setup(get_node_or_null("/root/HotelManagement/Zamestnanci"))


func setup(employee_manager):
	zamestnanci = employee_manager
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


func is_department_unlocked(section: String) -> bool:
	return unlocked_sections.has(section)


func unlock_department(section: String):
	if SECTIONS.has(section) and not unlocked_sections.has(section):
		unlocked_sections.append(section)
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


func get_extras_manager():
	return get_node_or_null("extras")


func get_section_workload_status(section: String, timestamp: int) -> Dictionary:
	if not is_department_unlocked(section):
		return get_empty_workload_status()
	var department = get_department(section)
	if department != null and department.has_method("get_workload_status"):
		return department.get_workload_status(timestamp)
	return get_empty_workload_status()


func get_uncovered_workload_messages_for_date(timestamp: int) -> Array:
	var messages = []
	for section in SECTIONS:
		var status = get_section_workload_status(section, timestamp)
		if bool(status.get("covered", true)):
			continue
		var status_messages = status.get("messages", [])
		if status_messages is Array and not status_messages.is_empty():
			for status_message in status_messages:
				messages.append(str(status_message))
			continue
		var remaining = float(status.get("remaining", 0.0))
		messages.append(section + ": chýba " + format_hours(remaining))
	return messages


func get_housekeeping_needed_hours(timestamp: int) -> float:
	if not is_department_unlocked("Housekeeping"):
		return 0.0
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_needed_hours"):
		return float(housekeeping.get_needed_hours(timestamp))
	return 0.0


func get_housekeeping_workload_details(timestamp: int) -> Dictionary:
	if not is_department_unlocked("Housekeeping"):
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
	if not is_department_unlocked("Housekeeping"):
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
	if not are_meal_departments_unlocked():
		return {"breakfast": 0, "dinner": 0}
	return get_section_meal_counts("Kuchyňa", timestamp)


func get_section_meal_counts(section: String, timestamp: int) -> Dictionary:
	if not are_meal_departments_unlocked():
		return {"breakfast": 0, "dinner": 0}
	if not is_department_unlocked(section):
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
	var employee_manager = get_employee_manager()
	if employee_manager != null and employee_manager.has_method("get_position_unlock_options"):
		options.append_array(employee_manager.get_position_unlock_options(section))
	var department = get_department(section)
	if department != null and department.has_method("get_upgrade_options"):
		options.append_array(department.get_upgrade_options())
	return options


func buy_department_upgrade(section: String, upgrade_id: String, finance_manager) -> Dictionary:
	if not is_department_unlocked(section):
		return {"ok": false, "message": "Oddelenie je zamknuté."}
	if upgrade_id.begins_with(POSITION_UNLOCK_PREFIX):
		var employee_manager = get_employee_manager()
		if employee_manager == null or not employee_manager.has_method("unlock_position_with_payment"):
			return {"ok": false, "message": "Manažér zamestnancov nie je dostupný."}
		var position = upgrade_id.substr(POSITION_UNLOCK_PREFIX.length())
		var unlock_result = employee_manager.unlock_position_with_payment(section, position, finance_manager)
		if bool(unlock_result.get("ok", false)):
			department_upgrades_changed.emit()
		return unlock_result
	var department = get_department(section)
	if department == null or not department.has_method("buy_upgrade"):
		return {"ok": false, "message": "Pre toto oddelenie ešte nie sú vylepšenia pripravené."}
	var result = department.buy_upgrade(upgrade_id, finance_manager)
	if bool(result.get("ok", false)):
		department_upgrades_changed.emit()
	return result


func get_reservation_extras_total(reservation_id: int) -> float:
	if not is_department_unlocked("Reštaurácia a bar") and not is_department_unlocked("Wellness"):
		return 0.0
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_reservation_extras_total"):
		return float(extras.get_reservation_extras_total(reservation_id))
	return 0.0


func get_external_revenue_for_date(timestamp: int) -> float:
	if not is_department_unlocked("Reštaurácia a bar") and not is_department_unlocked("Wellness"):
		return 0.0
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_external_revenue_for_date"):
		return float(extras.get_external_revenue_for_date(timestamp))
	return 0.0


func process_daily_extras(timestamp: int) -> Dictionary:
	if not is_department_unlocked("Reštaurácia a bar"):
		return {}
	var extras = get_extras_manager()
	if extras != null and extras.has_method("process_daily_extras"):
		return extras.process_daily_extras(timestamp)
	return {}


func process_wellness_day(timestamp: int) -> Dictionary:
	if not is_department_unlocked("Wellness"):
		return {}
	var wellness = get_department("Wellness")
	if wellness != null and wellness.has_method("process_day"):
		return wellness.process_day(timestamp)
	return {}


func get_operations_daily_effect(timestamp: int) -> Dictionary:
	if not is_department_unlocked("Prevádzka a údržba"):
		return get_empty_operations_daily_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_daily_effect"):
		return operations.get_daily_effect(timestamp)
	return get_empty_operations_daily_effect()


func get_economy_effect(timestamp = -1) -> Dictionary:
	if not is_department_unlocked("Prevádzka a údržba"):
		return get_empty_economy_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_economy_effect"):
		return operations.get_economy_effect(timestamp)
	return get_empty_economy_effect()


func get_maintenance_effect(timestamp = -1) -> Dictionary:
	if not is_department_unlocked("Prevádzka a údržba"):
		return get_empty_maintenance_effect()
	var operations = get_department("Prevádzka a údržba")
	if operations != null and operations.has_method("get_maintenance_effect"):
		return operations.get_maintenance_effect(timestamp)
	return get_empty_maintenance_effect()


func process_maintenance_day(timestamp: int, rooms_manager) -> Dictionary:
	if not is_department_unlocked("Prevádzka a údržba"):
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
	if not is_department_unlocked("Reštaurácia a bar"):
		return get_empty_workload_status()
	var extras = get_extras_manager()
	if extras != null and extras.has_method("get_bar_workload_status"):
		return extras.get_bar_workload_status(timestamp)
	return get_empty_workload_status()


func get_reception_flow_counts(timestamp: int) -> Dictionary:
	if not is_department_unlocked("Recepcia"):
		return {"arrivals": 0, "departures": 0, "arrival_guests": 0, "departure_guests": 0}
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("get_guest_flow_counts"):
		return reception.get_guest_flow_counts(timestamp)
	return {"arrivals": 0, "departures": 0, "arrival_guests": 0, "departure_guests": 0}


func has_receptionist_on_duty(timestamp: int) -> bool:
	if not is_department_unlocked("Recepcia"):
		return false
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("has_receptionist_on_duty"):
		return bool(reception.has_receptionist_on_duty(timestamp))
	return false


func apply_upgrade_effect(effect: Dictionary):
	var target = str(effect.get("target", ""))
	if target == "extras" or target == "external":
		if not is_department_unlocked("Reštaurácia a bar") and not is_department_unlocked("Wellness"):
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


func get_empty_workload_status() -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func are_meal_departments_unlocked() -> bool:
	return is_department_unlocked("Kuchyňa") and is_department_unlocked("Reštaurácia a bar")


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
	if employee_manager != null and employee_manager.has_method("format_hours"):
		return str(employee_manager.format_hours(hours))
	return "%.1fh" % hours
