extends Node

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


func get_section_workload_status(section: String, timestamp: int) -> Dictionary:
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
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_needed_hours"):
		return float(housekeeping.get_needed_hours(timestamp))
	return 0.0


func get_housekeeping_workload_details(timestamp: int) -> Dictionary:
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
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("process_day"):
		return housekeeping.process_day(timestamp)
	return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}


func get_dirty_room_numbers() -> Array:
	var housekeeping = get_department("Housekeeping")
	if housekeeping != null and housekeeping.has_method("get_dirty_room_numbers"):
		return housekeeping.get_dirty_room_numbers()
	return []


func get_meal_counts(timestamp: int) -> Dictionary:
	return get_section_meal_counts("Kuchyňa", timestamp)


func get_section_meal_counts(section: String, timestamp: int) -> Dictionary:
	var department = get_department(section)
	if department != null and department.has_method("get_meal_counts"):
		return department.get_meal_counts(timestamp)
	return {"breakfast": 0, "dinner": 0}


func get_reception_flow_counts(timestamp: int) -> Dictionary:
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("get_guest_flow_counts"):
		return reception.get_guest_flow_counts(timestamp)
	return {"arrivals": 0, "departures": 0, "arrival_guests": 0, "departure_guests": 0}


func has_receptionist_on_duty(timestamp: int) -> bool:
	var reception = get_department("Recepcia")
	if reception != null and reception.has_method("has_receptionist_on_duty"):
		return bool(reception.has_receptionist_on_duty(timestamp))
	return false


func apply_upgrade_effect(effect: Dictionary):
	var section = str(effect.get("section", ""))
	var department = get_department(section)
	if department != null and department.has_method("apply_upgrade_effect"):
		department.apply_upgrade_effect(effect)


func get_empty_workload_status() -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func format_hours(hours: float) -> String:
	var employee_manager = get_employee_manager()
	if employee_manager != null and employee_manager.has_method("format_hours"):
		return str(employee_manager.format_hours(hours))
	return "%.1fh" % hours
