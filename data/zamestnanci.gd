extends Node

const SECONDS_PER_DAY = 86400
const HOLIDAYS_PATH = "res://data/holidays.json"

const SECTIONS = [
	"Recepcia",
	"Wellness",
	"Bar",
	"Reštaurácia a kuchyňa",
	"Housekeeping",
	"Prevádzka a údržba",
	"Iné"
]

const DEFAULT_EMPLOYEES = {
	"Housekeeping": [
		{"id": "maria_housekeeping", "position": "chyžná", "name": "Mária", "wage": 2.50, "satisfaction": 3}
	]
}

const DEFAULT_SHIFT_HOURS = 8.0
const HOUSEKEEPING_FIX_HOURS = 7.0
const HOUSEKEEPING_DEPARTURE_HOURS = 1.0
const HOUSEKEEPING_STAY_HOURS = 20.0 / 60.0

var employees_by_section = {}
var schedule = {}
var reservations = []
var holidays = []
var reception_auto_assign_enabled = false


func _ready():
	employees_by_section = DEFAULT_EMPLOYEES.duplicate(true)
	load_holidays()


func load_holidays():
	var file = FileAccess.open(HOLIDAYS_PATH, FileAccess.READ)
	if file == null:
		push_warning("zamestnanci debug: sviatky sa nepodarilo načítať")
		holidays = []
		return
	var parsed = JSON.parse_string(file.get_as_text())
	holidays = parsed if parsed is Array else []


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_sections() -> Array:
	return SECTIONS.duplicate()


func get_employees(section: String) -> Array:
	return employees_by_section.get(section, [])


func get_employee_satisfaction_display(employee: Dictionary) -> Dictionary:
	if not employee.has("satisfaction"):
		return {"text": "", "color": Color.WHITE, "tooltip": ""}
	var level = get_employee_satisfaction_level(employee)
	return {
		"text": get_employee_satisfaction_icon(level),
		"color": get_employee_satisfaction_color(level),
		"tooltip": "Spokojnosť: " + str(level) + "/5"
	}


func get_employee_satisfaction_level(employee: Dictionary) -> int:
	return clamp(int(round(float(employee.get("satisfaction", 0.0)))), 1, 5)


func get_employee_satisfaction_icon(level: int) -> String:
	match level:
		5:
			return "😄"
		4:
			return "🙂"
		3:
			return "😐"
		2:
			return "🙁"
		_:
			return "☹"


func get_employee_satisfaction_color(level: int) -> Color:
	match level:
		5:
			return Color(0.18, 0.82, 0.18)
		4:
			return Color(0.60, 0.90, 0.40)
		3:
			return Color(1.0, 0.88, 0.24)
		2:
			return Color(1.0, 0.58, 0.20)
		_:
			return Color(1.0, 0.28, 0.24)


func debug_set_all_employee_satisfaction(level: int):
	var normalized = clamp(level, 1, 5)
	for section in employees_by_section.keys():
		for employee in employees_by_section[section]:
			employee["satisfaction"] = normalized
	print("zamestnanci debug: spokojnosť všetkých zamestnancov nastavená na ", normalized)


func enable_reception_auto_assign():
	reception_auto_assign_enabled = true
	print("zamestnanci debug: automatické priraďovanie rezervácií odomknuté")


func can_auto_assign_reservations() -> bool:
	return reception_auto_assign_enabled


func auto_assign_reservations(reservation_source, rooms_manager, force = false) -> Dictionary:
	if not force and not can_auto_assign_reservations():
		return {"assigned": 0, "partial": 0, "failed": 0, "enabled": false}
	if reservation_source == null or rooms_manager == null:
		return {"assigned": 0, "partial": 0, "failed": 0, "enabled": true}
	var source_reservations = reservation_source.all_reservations if "all_reservations" in reservation_source else []
	var assigned_count = 0
	var partial_count = 0
	var failed_count = 0
	for reservation in source_reservations:
		if should_skip_auto_assignment(reservation, rooms_manager):
			continue
		reservation["assigned_rooms"] = []
		reservation["status"] = "new"
		var guard = 0
		while not rooms_manager.is_assignment_complete(reservation) and guard < 20:
			guard += 1
			var chosen_room = pick_auto_assignment_room(reservation, rooms_manager)
			if chosen_room <= 0:
				break
			var selected_rooms = rooms_manager.get_assigned_room_numbers(reservation)
			selected_rooms.append(chosen_room)
			if not rooms_manager.can_assign_rooms(reservation, selected_rooms):
				break
			reservation["assigned_rooms"] = selected_rooms.duplicate()
		if rooms_manager.is_assignment_complete(reservation):
			reservation["status"] = "assigned"
			rooms_manager.update_reservation_accommodation_price(reservation)
			assigned_count += 1
		elif rooms_manager.get_assigned_room_numbers(reservation).size() > 0:
			reservation["status"] = "partial"
			rooms_manager.update_reservation_accommodation_price(reservation)
			partial_count += 1
		else:
			failed_count += 1
	print("zamestnanci debug: auto assign assigned=", assigned_count, ", partial=", partial_count, ", failed=", failed_count)
	return {"assigned": assigned_count, "partial": partial_count, "failed": failed_count, "enabled": true}


func should_skip_auto_assignment(reservation: Dictionary, rooms_manager) -> bool:
	if str(reservation.get("status", "")) == "rejected_today":
		return true
	if rooms_manager.is_assignment_complete(reservation):
		return true
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	var today = Datum.get_timestamp()
	return departure <= today or arrival < today


func pick_auto_assignment_room(reservation: Dictionary, rooms_manager) -> int:
	var fallback_room = 0
	for option in rooms_manager.get_room_selector_options(reservation):
		if str(option.get("action", "")) != "toggle_room":
			continue
		if not bool(option.get("valid", false)):
			continue
		var room_number = int(option.get("room_number", 0))
		if str(option.get("state", "")) == "valid":
			return room_number
		if fallback_room <= 0:
			fallback_room = room_number
	return fallback_room


func get_schedule_days() -> Array:
	var today_dict = Datum.get_date_dict()
	var start = create_date(int(today_dict["year"]), int(today_dict["month"]), 1)
	var after_next_month_start = shift_months_timestamp(start, 2)
	var days = []
	var current = start
	while current < after_next_month_start:
		days.append(build_day_entry(current))
		current += SECONDS_PER_DAY
	return days


func toggle_shift(section: String, employee_id: String, timestamp: int, hours = DEFAULT_SHIFT_HOURS):
	var key = get_schedule_key(section, employee_id, timestamp)
	if float(schedule.get(key, 0.0)) > 0.0:
		schedule.erase(key)
	else:
		schedule[key] = float(hours)


func get_shift_hours(section: String, employee_id: String, timestamp: int) -> float:
	return float(schedule.get(get_schedule_key(section, employee_id, timestamp), 0.0))


func get_schedule_key(section: String, employee_id: String, timestamp: int) -> String:
	return section + "|" + employee_id + "|" + str(timestamp)


func get_current_month_work_fund_hours() -> float:
	var today_dict = Datum.get_date_dict()
	return get_month_work_fund_hours(int(today_dict["year"]), int(today_dict["month"]))


func get_month_work_fund_hours(year: int, month: int) -> float:
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		var d = Time.get_datetime_dict_from_unix_time(timestamp)
		var weekday = int(d["weekday"])
		if weekday >= 1 and weekday <= 5 and not is_holiday(timestamp):
			total += DEFAULT_SHIFT_HOURS
	return total


func get_employee_current_month_hours(section: String, employee_id: String) -> float:
	var today_dict = Datum.get_date_dict()
	var year = int(today_dict["year"])
	var month = int(today_dict["month"])
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		total += get_shift_hours(section, employee_id, timestamp)
	return total


func get_employee_fund_balance(section: String, employee_id: String) -> float:
	return get_employee_current_month_hours(section, employee_id) - get_current_month_work_fund_hours()


func get_section_workload_status(section: String, timestamp: int) -> Dictionary:
	if section != "Housekeeping":
		return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}
	var needed = get_housekeeping_needed_hours(timestamp)
	var scheduled = get_section_scheduled_hours_for_day(section, timestamp)
	var remaining = needed - scheduled
	return {
		"text": "ok" if remaining <= 0.0 else format_hours(remaining),
		"remaining": remaining,
		"covered": remaining <= 0.0,
		"needed": needed,
		"scheduled": scheduled
	}


func get_housekeeping_needed_hours(timestamp: int) -> float:
	return HOUSEKEEPING_FIX_HOURS + get_departing_room_count(timestamp) * HOUSEKEEPING_DEPARTURE_HOURS + get_stayover_room_count(timestamp) * HOUSEKEEPING_STAY_HOURS


func get_departing_room_count(timestamp: int) -> int:
	var total = 0
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("departure", 0)) == timestamp:
			total += get_assigned_room_numbers(reservation).size()
	return total


func get_stayover_room_count(timestamp: int) -> int:
	var total = 0
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival < timestamp and departure > timestamp:
			total += get_assigned_room_numbers(reservation).size()
	return total


func get_section_scheduled_hours_for_day(section: String, timestamp: int) -> float:
	var total = 0.0
	for employee in get_employees(section):
		total += get_shift_hours(section, str(employee.get("id", "")), timestamp)
	return total


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room))
	return result


func is_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == "rejected_today"


func build_day_entry(timestamp: int) -> Dictionary:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return {
		"timestamp": timestamp,
		"day": int(d["day"]),
		"month": int(d["month"]),
		"year": int(d["year"]),
		"weekday_num": int(d["weekday"]),
		"is_holiday": is_holiday(timestamp),
		"is_today": timestamp == Datum.get_timestamp()
	}


func is_holiday(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var md = "%02d-%02d" % [d["month"], d["day"]]
	return md in holidays or is_easter_day(timestamp)


func is_easter_day(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	if not Datum.has_method("generate_easter_dates"):
		return false
	var easter = Datum.generate_easter_dates(int(d["year"]))
	for key in easter.keys():
		if int(easter[key]) == timestamp:
			return true
	return false


func create_date(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func shift_months_timestamp(timestamp: int, month_delta: int) -> int:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(d["year"])
	var month = int(d["month"]) + month_delta
	while month < 1:
		month += 12
		year -= 1
	while month > 12:
		month -= 12
		year += 1
	var day = min(int(d["day"]), get_days_in_month(year, month))
	return create_date(year, month, day)


func get_days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			return 29 if is_leap_year(year) else 28
		_:
			return 30


func is_leap_year(year: int) -> bool:
	return year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)


func format_hours(value: float) -> String:
	var rounded = round(value * 10.0) / 10.0
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func apply_upgrade_effect(effect: Dictionary):
	match str(effect.get("type", "")):
		"unlock_auto_assignment":
			enable_reception_auto_assign()
		_:
			print("zamestnanci debug: efekt vylepšenia pripravený: ", effect)
