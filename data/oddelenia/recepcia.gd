extends Node

const SECTION_ID = "Recepcia"
const SECONDS_PER_DAY = 86400
const DEFAULT_RESERVATION_ADMIN_MINUTES = 10.0
const DEFAULT_CHECK_PERSON_MINUTES = 30.0
const REQUIRED_DAY_RECEPTIONIST_HOURS_PER_HALF = 6.0
const REQUIRED_NIGHT_RECEPTIONIST_HOURS = 12.0
const WORKLOAD_POSITIONS = ["vedúci recepcie", "denný recepčný", "denná recepčná", "brigádnik recepcia"]
const DAY_RECEPTIONIST_POSITIONS = ["denný recepčný", "denná recepčná"]
const NIGHT_RECEPTIONIST_POSITIONS = ["nočný recepčný", "nočná recepčná"]
const BRIGADIER_POSITIONS = ["brigádnik recepcia"]

var oddelenia = null
var zamestnanci = null
var reservations = []
var reservation_admin_minutes = DEFAULT_RESERVATION_ADMIN_MINUTES
var check_person_minutes = DEFAULT_CHECK_PERSON_MINUTES


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_guest_flow_counts(timestamp: int) -> Dictionary:
	var arrivals = 0
	var departures = 0
	var arrival_guests = 0
	var departure_guests = 0
	for reservation in reservations:
		if not should_count_reservation_flow(reservation):
			continue
		var stay = reservation.get("stay", {})
		var guest_count = int(stay.get("guest_count", 0))
		if int(stay.get("arrival", 0)) == timestamp:
			arrivals += 1
			arrival_guests += guest_count
		if int(stay.get("departure", 0)) == timestamp:
			departures += 1
			departure_guests += guest_count
	return {
		"arrivals": arrivals,
		"departures": departures,
		"arrival_guests": arrival_guests,
		"departure_guests": departure_guests
	}


func get_reception_flow_row(timestamp: int) -> Dictionary:
	var counts = get_guest_flow_counts(timestamp)
	return {
		"am": int(counts.get("departure_guests", 0)),
		"pm": int(counts.get("arrival_guests", 0))
	}


func is_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == "rejected_today"


func should_count_reservation_flow(reservation: Dictionary) -> bool:
	if is_rejected_reservation(reservation):
		return false
	var status = str(reservation.get("status", ""))
	if ["new", "partial", "rejected_today"].has(status):
		return false
	return not reservation.get("assigned_rooms", []).is_empty()


func get_workload_status(timestamp: int) -> Dictionary:
	var am = get_half_day_workload_status(timestamp, "am")
	var pm = get_half_day_workload_status(timestamp, "pm")
	var night = get_night_workload_status(timestamp)
	var messages = []
	if not bool(am.get("covered", true)):
		messages.append("Recepcia doobeda: " + str(am.get("message", "nepokryté")))
	if not bool(pm.get("covered", true)):
		messages.append("Recepcia poobede: " + str(pm.get("message", "nepokryté")))
	if not bool(night.get("covered", true)):
		messages.append("Recepcia noc: " + str(night.get("message", "nepokryté")))
	return {
		"text": "",
		"remaining": float(am.get("remaining", 0.0)) + float(pm.get("remaining", 0.0)) + float(night.get("remaining", 0.0)),
		"covered": bool(am.get("covered", true)) and bool(pm.get("covered", true)) and bool(night.get("covered", true)),
		"needed": float(am.get("needed", 0.0)) + float(pm.get("needed", 0.0)) + float(night.get("needed", 0.0)),
		"scheduled": float(am.get("scheduled", 0.0)) + float(pm.get("scheduled", 0.0)) + float(night.get("scheduled", 0.0)),
		"slots": {"am": am, "pm": pm},
		"night": night,
		"messages": messages
	}


func get_half_day_workload_status(timestamp: int, slot: String) -> Dictionary:
	var flow = get_reception_flow_row(timestamp)
	var guest_count = int(flow.get(slot, 0))
	var reservation_hours = get_daily_reservation_admin_hours()
	var guest_hours = float(guest_count) * (check_person_minutes / 60.0)
	var needed = reservation_hours + guest_hours
	var scheduled = get_scheduled_hours_for_positions(timestamp, slot, WORKLOAD_POSITIONS)
	var day_receptionist_hours = get_day_reception_coverage_hours(timestamp, slot)
	var workload_remaining = max(needed - scheduled, 0.0)
	var mandatory_remaining = max(REQUIRED_DAY_RECEPTIONIST_HOURS_PER_HALF - day_receptionist_hours, 0.0)
	var remaining = max(workload_remaining, mandatory_remaining)
	var covered = remaining <= 0.001
	var slot_name = "doobeda" if slot == "am" else "poobede"
	var workload_ok = workload_remaining <= 0.001
	var fully_ok = workload_ok and mandatory_remaining <= 0.001 and is_night_coverage_satisfied(timestamp)
	var color = Color(0.88, 1.0, 0.82) if fully_ok else Color(1.0, 0.78, 0.58)
	return {
		"text": str(guest_count),
		"flow_text": str(guest_count),
		"hours_text": "ok" if covered else format_hours(remaining),
		"remaining": remaining,
		"workload_remaining": workload_remaining,
		"mandatory_remaining": mandatory_remaining,
		"covered": covered,
		"needed": needed,
		"scheduled": scheduled,
		"color": color,
		"text_color": Color(0.0, 0.42, 0.08) if fully_ok else Color.BLACK,
		"tooltip": "",
		"message": "chýba " + format_hours(remaining) + " (" + slot_name + ")"
	}


func get_night_workload_status(timestamp: int) -> Dictionary:
	if not has_night_receptionist_employee(timestamp):
		return {
			"text": "",
			"remaining": 0.0,
			"covered": true,
			"needed": 0.0,
			"scheduled": 0.0,
			"message": ""
		}
	var scheduled = get_night_reception_coverage_hours(timestamp)
	var remaining = max(REQUIRED_NIGHT_RECEPTIONIST_HOURS - scheduled, 0.0)
	return {
		"text": "",
		"remaining": remaining,
		"covered": remaining <= 0.001,
		"needed": REQUIRED_NIGHT_RECEPTIONIST_HOURS,
		"scheduled": scheduled,
		"message": "chýba nočný recepčný " + format_hours(remaining)
	}


func get_scheduled_hours_for_positions(timestamp: int, slot: String, positions: Array) -> float:
	if zamestnanci == null:
		return 0.0
	var total = 0.0
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if not positions.has(str(employee.get("position", ""))):
			continue
		if zamestnanci.has_method("get_shift_hours_slot"):
			total += float(zamestnanci.get_shift_hours_slot(SECTION_ID, employee_id, timestamp, slot))
	return total


func get_day_reception_coverage_hours(timestamp: int, slot: String) -> float:
	var total = get_scheduled_hours_for_positions(timestamp, slot, DAY_RECEPTIONIST_POSITIONS)
	for employee in get_active_employees_for_positions(BRIGADIER_POSITIONS, timestamp):
		var employee_id = str(employee.get("id", ""))
		var hours = float(zamestnanci.get_shift_hours_slot(SECTION_ID, employee_id, timestamp, slot)) if zamestnanci != null and zamestnanci.has_method("get_shift_hours_slot") else 0.0
		if hours >= REQUIRED_DAY_RECEPTIONIST_HOURS_PER_HALF:
			total += hours
	return total


func get_night_reception_coverage_hours(timestamp: int) -> float:
	var total = get_scheduled_hours_for_positions(timestamp, "day", NIGHT_RECEPTIONIST_POSITIONS)
	for employee in get_active_employees_for_positions(BRIGADIER_POSITIONS, timestamp):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci != null and zamestnanci.has_method("get_shift_hours_slot"):
			total += float(zamestnanci.get_shift_hours_slot(SECTION_ID, employee_id, timestamp, "night"))
	return total


func get_active_employees_for_positions(positions: Array, timestamp: int) -> Array:
	var result = []
	if zamestnanci == null:
		return result
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if positions.has(str(employee.get("position", ""))):
			result.append(employee)
	return result


func has_night_receptionist_employee(timestamp: int) -> bool:
	if zamestnanci == null:
		return false
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if NIGHT_RECEPTIONIST_POSITIONS.has(str(employee.get("position", ""))):
			return true
	return false


func is_night_coverage_satisfied(timestamp: int) -> bool:
	if not has_night_receptionist_employee(timestamp):
		return true
	return bool(get_night_workload_status(timestamp).get("covered", true))


func has_receptionist_on_duty(timestamp: int) -> bool:
	return get_scheduled_hours_for_positions(timestamp, "am", WORKLOAD_POSITIONS) > 0.0 or get_scheduled_hours_for_positions(timestamp, "pm", WORKLOAD_POSITIONS) > 0.0


func get_daily_reservation_admin_hours() -> float:
	var generator = get_node_or_null("/root/HotelManagement/Rezervacie/Generovanie")
	var max_reservations = 15
	if generator != null and generator.has_method("get_daily_reservation_max_count"):
		max_reservations = int(generator.get_daily_reservation_max_count())
	return float(max_reservations) * (reservation_admin_minutes / 60.0)


func format_hours(value: float) -> String:
	if zamestnanci != null and zamestnanci.has_method("format_hours"):
		return str(zamestnanci.format_hours(value))
	var rounded = round(value * 10.0) / 10.0
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"reservation_admin_minutes_set":
			reservation_admin_minutes = max(value, 0.0)
		"reservation_admin_minutes_delta":
			reservation_admin_minutes = max(reservation_admin_minutes + value, 0.0)
		"reservation_admin_minutes_multiplier":
			reservation_admin_minutes = max(reservation_admin_minutes * value, 0.0)
		"check_person_minutes_set":
			check_person_minutes = max(value, 0.0)
		"check_person_minutes_delta":
			check_person_minutes = max(check_person_minutes + value, 0.0)
		"check_person_minutes_multiplier":
			check_person_minutes = max(check_person_minutes * value, 0.0)
		_:
			print("oddelenia recepcia debug: efekt vylepšenia pripravený: ", effect)
	return
