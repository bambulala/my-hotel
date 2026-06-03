extends Node

const SECONDS_PER_DAY = 86400
const HOLIDAYS_PATH = "res://data/holidays.json"

const SECTIONS = [
	"Housekeeping",
	"Recepcia",
	"Kuchyňa",
	"Reštaurácia a bar",
	"Wellness",
	"Prevádzka a údržba",
	"Iné"
]

const DEFAULT_EMPLOYEES = {
	"Housekeeping": [
		{"id": "helena_housekeeping", "position": "gazdiná", "name": "Helena", "wage": 3.00, "satisfaction": 3},
		{"id": "maria_housekeeping", "position": "chyžná", "name": "Mária", "wage": 2.50, "satisfaction": 3},
		{"id": "brigadnik_housekeeping", "position": "brigádnik", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3}
	],
	"Recepcia": [
		{"id": "jana_reception_lead", "position": "vedúci recepcie", "name": "Jana", "wage": 3.20, "satisfaction": 3},
		{"id": "pavol_day_reception", "position": "denný recepčný", "name": "Pavol", "wage": 2.50, "satisfaction": 3},
		{"id": "adam_night_reception", "position": "nočný recepčný", "name": "Adam", "wage": 2.70, "satisfaction": 3},
		{"id": "brigadnik_reception", "position": "brigádnik", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3}
	],
	"Kuchyňa": [
		{"id": "anna_head_chef", "position": "šéfkuchár", "name": "Anna", "wage": 3.50, "satisfaction": 3},
		{"id": "milan_cook", "position": "kuchár", "name": "Milan", "wage": 2.80, "satisfaction": 3},
		{"id": "eva_kitchen_helper", "position": "pomocná sila", "name": "Eva", "wage": 2.50, "satisfaction": 3},
		{"id": "brigadnik_kitchen_cook", "position": "brigádnik kuchyne", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3},
		{"id": "brigadnik_kitchen_helper", "position": "brigádnik pomocnej sily", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3}
	],
	"Reštaurácia a bar": [
		{"id": "lucia_head_waiter", "position": "vrchný čašník", "name": "Lucia", "wage": 3.00, "satisfaction": 3},
		{"id": "peter_restaurant_bar", "position": "čašník", "name": "Peter", "wage": 2.50, "satisfaction": 3},
		{"id": "brigadnik_restaurant_waiter", "position": "brigádnik", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3},
		{"id": "adam_bar", "position": "barman", "name": "Adam", "wage": 2.50, "satisfaction": 3}
	],
	"Wellness": [
		{"id": "zuzana_wellness_lead", "position": "vedúci wellnessu", "name": "Zuzana", "wage": 3.20, "satisfaction": 3},
		{"id": "tomas_wellness_reception", "position": "recepčný wellnessu", "name": "Tomáš", "wage": 2.70, "satisfaction": 3},
		{"id": "ivana_wellness_cleaner", "position": "upratovačka wellnessu", "name": "Ivana", "wage": 2.50, "satisfaction": 3},
		{"id": "viktor_lifeguard", "position": "plavčík", "name": "Viktor", "wage": 2.80, "satisfaction": 3},
		{"id": "monika_masseur", "position": "masér", "name": "Monika", "wage": 3.00, "satisfaction": 3},
		{"id": "brigadnik_wellness", "position": "brigádnik", "name": "Brigádnik", "wage": 2.50, "satisfaction": 3}
	],
	"Prevádzka a údržba": [
		{"id": "juraj_operations_director", "position": "riaditeľ", "name": "Juraj", "wage": 4.00, "satisfaction": 3},
		{"id": "mario_operator", "position": "prevádzkár", "name": "Mário", "wage": 2.80, "satisfaction": 3},
		{"id": "karol_maintenance", "position": "údržbár", "name": "Karol", "wage": 2.80, "satisfaction": 3},
		{"id": "petra_economist", "position": "ekonómka", "name": "Petra", "wage": 3.20, "satisfaction": 3}
	]
}

const DEFAULT_SHIFT_HOURS = 8.0
const HALF_DAY_SHIFT_HOURS = 6.0
const NIGHT_SHIFT_HOURS = 12.0
const HALF_DAY_SECTIONS = ["Recepcia", "Reštaurácia a bar"]
const HALF_DAY_SLOTS = ["am", "pm"]
const NIGHT_SHIFT_SLOT = "night"
const HALF_DAY_TOTAL_SLOTS = ["am", "pm", "day", "night"]
const BRIGADIER_POSITION = "brigádnik"
const VARIABLE_SHIFT_OPTIONS_BY_POSITION = {
	"kuchár": [8.0, 12.0],
	"pomocná sila": [8.0, 12.0],
	"riaditeľ": [8.0, 12.0]
}
const DEFAULT_SHIFT_HOURS_BY_POSITION = {
	"vrchný čašník": {
		"am": 4.0,
		"pm": 4.0
	},
	"barman": {
		"day": 12.0
	},
	"recepčný wellnessu": {
		"day": 12.0
	},
	"upratovačka wellnessu": {
		"day": 12.0
	},
	"plavčík": {
		"day": 12.0
	},
	"prevádzkár": {
		"day": 12.0
	},
	"údržbár": {
		"day": 12.0
	}
}
const BRIGADIER_SECTIONS = ["Housekeeping", "Recepcia", "Kuchyňa", "Reštaurácia a bar", "Wellness"]
const BRIGADIER_MIN_SHIFT_HOURS = 4.0
const BRIGADIER_MAX_SHIFT_HOURS = 12.0
const BRIGADIER_MONTHLY_HOUR_LIMIT = 100.0
const EMPLOYEE_SATISFACTION_MIN = 1.0
const EMPLOYEE_SATISFACTION_MAX = 5.0
const OVERWORK_SATISFACTION_PENALTY = 0.1
const OVERWORK_14_DAY_LIMIT = 96.0
const OVERWORK_4_DAY_LIMIT = 44.0
const OVERWORK_CONSECUTIVE_DAY_LIMIT = 8
const MISSED_TIME_OFF_SATISFACTION_PENALTY = 0.2
const EXPECTED_SALARY_BASE_YEAR = 2000
const EXPECTED_SALARY_YEARLY_GROWTH = 1.073
const CONTRIBUTION_BASE_YEAR = 2000
const CONTRIBUTION_YEARLY_GROWTH = 1.025
const EMPLOYEE_CONTRIBUTION_BASE = 15.0
const EMPLOYEE_CONTRIBUTION_SALARY_RATE = 0.50
const BRIGADIER_CONTRIBUTION_BASE = 5.0
const BRIGADIER_CONTRIBUTION_SALARY_RATE = 0.20
const EXPECTED_SALARY_BY_CATEGORY = {
	1: 140.0,
	2: 165.0,
	3: 180.0,
	4: 220.0,
	5: 250.0,
	6: 310.0
}
const EMPLOYEE_SALARY_CATEGORY_BY_POSITION = {
	"chyžná": 1,
	"upratovačka wellnessu": 1,
	"pomocná sila": 1,
	"brigádnik": 1,
	"brigádnik kuchyne": 1,
	"brigádnik pomocnej sily": 1,
	"plavčík": 2,
	"recepčný wellnessu": 2,
	"čašník": 2,
	"nočný recepčný": 2,
	"gazdiná": 3,
	"denný recepčný": 3,
	"vrchný čašník": 3,
	"údržbár": 3,
	"barman": 3,
	"masér": 3,
	"vedúci wellnessu": 4,
	"vedúci recepcie": 4,
	"prevádzkár": 4,
	"kuchár": 4,
	"ekonómka": 4,
	"šéfkuchár": 5,
	"riaditeľ": 6
}
const VACATION_DAYS_PER_YEAR = 25
const VACATION_DAY_HOURS = 8.0
const OVERTIME_SETTLEMENT_STREAK = 3
const HOUSEKEEPING_FIX_HOURS = 7.0
const HOUSEKEEPING_DEPARTURE_HOURS = 1.0
const HOUSEKEEPING_STAY_HOURS = 20.0 / 60.0

var employees_by_section = {}
var schedule = {}
var time_off_requests = {}
var generated_time_off_months = {}
var employee_balance_state = {}
var employee_overwork_state = {}
var employee_time_off_penalty_state = {}
var employee_year_state = {}
var monthly_salary_expenses = {}
var monthly_salary_details = {}
var monthly_salary_estimate_snapshots = {}
var monthly_salary_estimate_details = {}
var dirty_housekeeping_rooms = {}
var reservations = []
var holidays = []
var reception_auto_assign_enabled = false


func _ready():
	employees_by_section = DEFAULT_EMPLOYEES.duplicate(true)
	initialize_default_employees()
	load_holidays()


func initialize_default_employees(year = -1):
	var target_year = resolve_salary_year(year)
	for section in employees_by_section.keys():
		for employee in employees_by_section[section]:
			prepare_new_employee(employee, target_year, true)


func prepare_new_employee(employee: Dictionary, year = -1, override_wage = true) -> Dictionary:
	var target_year = resolve_salary_year(year)
	if override_wage or not employee.has("wage"):
		employee["wage"] = get_recommended_hourly_wage_for_employee(employee, target_year)
	if not employee.has("satisfaction"):
		employee["satisfaction"] = 3.0
	if not employee.has("hired_since"):
		employee["hired_since"] = get_current_date_text()
	return employee


func add_employee(section: String, employee: Dictionary, year = -1) -> Dictionary:
	if not employees_by_section.has(section):
		return {"ok": false, "message": "Stredisko nenájdené."}
	var prepared_employee = prepare_new_employee(employee.duplicate(true), year, true)
	employees_by_section[section].append(prepared_employee)
	return {"ok": true, "employee": prepared_employee}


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


func get_employee(section: String, employee_id: String) -> Dictionary:
	for employee in get_employees(section):
		if str(employee.get("id", "")) == employee_id:
			return employee
	return {}


func set_employee_wage(section: String, employee_id: String, wage: float) -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"ok": false, "message": "Zamestnanec nenájdený."}
	employee["wage"] = round_money(max(float(wage), 0.0))
	return {"ok": true, "message": ""}


func fire_employee(section: String, employee_id: String) -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"ok": false, "message": "Zamestnanec nenájdený."}
	employee["resigned"] = true
	clear_future_employee_shifts(section, employee_id)
	return {"ok": true, "message": ""}


func is_employee_resigned(section: String, employee_id: String) -> bool:
	var employee = get_employee(section, employee_id)
	return bool(employee.get("resigned", false)) if not employee.is_empty() else false


func clear_future_employee_shifts(section: String, employee_id: String):
	var today = Datum.get_timestamp()
	for key in schedule.keys().duplicate():
		var parts = str(key).split("|")
		if parts.size() < 4:
			continue
		if str(parts[0]) != section or str(parts[1]) != employee_id:
			continue
		if int(parts[2]) > today:
			schedule.erase(key)


func is_brigadier_employee(section: String, employee_id: String) -> bool:
	var employee = get_employee(section, employee_id)
	return is_brigadier(employee)


func is_brigadier(employee: Dictionary) -> bool:
	return str(employee.get("position", "")).begins_with(BRIGADIER_POSITION)


func get_all_employee_entries() -> Array:
	var result = []
	for section in SECTIONS:
		for employee in get_employees(section):
			result.append({"section": section, "employee": employee})
	return result


func get_employee_satisfaction_display(employee: Dictionary) -> Dictionary:
	if not employee.has("satisfaction"):
		return {"text": "", "color": Color.WHITE, "tooltip": ""}
	var level = get_employee_satisfaction_level(employee)
	var score = get_employee_satisfaction_score(employee)
	return {
		"text": get_employee_satisfaction_icon(level),
		"color": get_employee_satisfaction_color(level),
		"tooltip": "Spokojnosť: " + format_satisfaction(score) + "/5"
	}


func get_employee_satisfaction_score(employee: Dictionary) -> float:
	return clamp(float(employee.get("satisfaction", 3.0)), EMPLOYEE_SATISFACTION_MIN, EMPLOYEE_SATISFACTION_MAX)


func get_employee_satisfaction_level(employee: Dictionary) -> int:
	var score = get_employee_satisfaction_score(employee)
	if score < 1.5:
		return 1
	if score < 2.5:
		return 2
	if score < 3.5:
		return 3
	if score < 4.5:
		return 4
	return 5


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


func debug_set_all_employee_satisfaction(level):
	var normalized = clamp(float(level), EMPLOYEE_SATISFACTION_MIN, EMPLOYEE_SATISFACTION_MAX)
	for section in employees_by_section.keys():
		for employee in employees_by_section[section]:
			employee["satisfaction"] = normalized
	print("zamestnanci debug: spokojnosť všetkých zamestnancov nastavená na ", format_satisfaction(normalized))


func enable_reception_auto_assign():
	reception_auto_assign_enabled = true
	print("zamestnanci debug: automatické priraďovanie rezervácií odomknuté")


func can_auto_assign_reservations() -> bool:
	return reception_auto_assign_enabled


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
	if not can_change_shift(timestamp):
		return
	if is_employee_resigned(section, employee_id):
		return
	if is_brigadier_employee(section, employee_id):
		return
	var key = get_schedule_key(section, employee_id, timestamp)
	if float(schedule.get(key, 0.0)) > 0.0:
		schedule.erase(key)
	else:
		schedule[key] = float(hours)
	evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)


func toggle_shift_slot(section: String, employee_id: String, timestamp: int, slot: String):
	if not can_change_shift(timestamp):
		return
	if is_employee_resigned(section, employee_id):
		return
	if is_brigadier_employee(section, employee_id):
		return
	var normalized_slot = normalize_shift_slot(section, slot)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	if float(schedule.get(key, 0.0)) > 0.0:
		schedule.erase(key)
	else:
		schedule[key] = get_employee_default_shift_hours(section, employee_id, normalized_slot)
	evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)


func set_shift_hours(section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> Dictionary:
	if not can_change_shift(timestamp):
		return {"ok": false, "message": "Tento deň sa už nedá meniť."}
	if is_employee_resigned(section, employee_id):
		return {"ok": false, "message": "Zamestnanec už dal výpoveď."}
	if is_brigadier_employee(section, employee_id):
		return {"ok": false, "message": "Tento zamestnanec používa brigádnické zadávanie hodín."}
	var normalized_slot = normalize_shift_slot(section, slot)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	if hours <= 0.0:
		schedule.erase(key)
	else:
		schedule[key] = float(hours)
	evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)
	return {"ok": true, "message": ""}


func get_regular_shift_options(section: String, employee_id: String) -> Array:
	var employee = get_employee(section, employee_id)
	var position = str(employee.get("position", ""))
	var options = VARIABLE_SHIFT_OPTIONS_BY_POSITION.get(position, [])
	return options.duplicate() if options is Array else []


func set_brigadier_shift_hours(section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> Dictionary:
	if not can_change_shift(timestamp):
		return {"ok": false, "message": "Tento deň sa už nedá meniť."}
	if is_employee_resigned(section, employee_id):
		return {"ok": false, "message": "Zamestnanec už dal výpoveď."}
	if not is_brigadier_employee(section, employee_id):
		return {"ok": false, "message": "Tento zamestnanec nie je brigádnik."}
	var normalized_slot = normalize_shift_slot(section, slot)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	if hours <= 0.0:
		schedule.erase(key)
		evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)
		return {"ok": true, "message": ""}
	var normalized_hours = round(clamp(hours, BRIGADIER_MIN_SHIFT_HOURS, BRIGADIER_MAX_SHIFT_HOURS))
	var month_hours = get_employee_month_hours_excluding_key(section, employee_id, timestamp, key)
	if month_hours + normalized_hours > BRIGADIER_MONTHLY_HOUR_LIMIT:
		return {
			"ok": false,
			"message": "Brigádnik nemôže mať viac ako " + format_hours(BRIGADIER_MONTHLY_HOUR_LIMIT) + " hodín za mesiac."
		}
	schedule[key] = normalized_hours
	evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)
	return {"ok": true, "message": ""}


func get_brigadier_available_hours_for_shift(section: String, employee_id: String, timestamp: int, slot: String) -> float:
	if not is_brigadier_employee(section, employee_id):
		return 0.0
	var normalized_slot = normalize_shift_slot(section, slot)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	var month_hours = get_employee_month_hours_excluding_key(section, employee_id, timestamp, key)
	return max(BRIGADIER_MONTHLY_HOUR_LIMIT - month_hours, 0.0)


func evaluate_employee_overwork_satisfaction(section: String, employee_id: String, reference_timestamp: int):
	if is_employee_resigned(section, employee_id):
		return
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return
	var violations = get_employee_overwork_violations(section, employee_id, reference_timestamp)
	if violations.is_empty():
		return
	var state_key = get_employee_state_key(section, employee_id)
	var day_key = get_day_key(reference_timestamp)
	var penalized_days = employee_overwork_state.get(state_key, [])
	if penalized_days.has(day_key):
		return
	penalized_days.append(day_key)
	employee_overwork_state[state_key] = penalized_days
	employee["satisfaction"] = round_satisfaction(get_employee_satisfaction_score(employee) - OVERWORK_SATISFACTION_PENALTY)
	print("zamestnanci debug: prepracovanie ", str(employee.get("name", "")), " ", day_key, " -", "%.1f" % OVERWORK_SATISFACTION_PENALTY, " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func evaluate_all_employee_overwork_for_day(reference_timestamp: int):
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		evaluate_employee_overwork_satisfaction(section, str(employee.get("id", "")), reference_timestamp)


func evaluate_all_employee_daily_satisfaction_for_day(reference_timestamp: int):
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		var employee_id = str(employee.get("id", ""))
		evaluate_employee_overwork_satisfaction(section, employee_id, reference_timestamp)
		evaluate_employee_missed_time_off_satisfaction(section, employee_id, reference_timestamp)


func evaluate_employee_missed_time_off_satisfaction(section: String, employee_id: String, reference_timestamp: int):
	if is_employee_resigned(section, employee_id):
		return
	if not has_time_off_request(section, employee_id, reference_timestamp):
		return
	if get_shift_hours(section, employee_id, reference_timestamp) <= 0.0:
		return
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return
	var state_key = get_employee_state_key(section, employee_id)
	var day_key = get_day_key(reference_timestamp)
	var penalized_days = employee_time_off_penalty_state.get(state_key, [])
	if penalized_days.has(day_key):
		return
	penalized_days.append(day_key)
	employee_time_off_penalty_state[state_key] = penalized_days
	employee["satisfaction"] = round_satisfaction(get_employee_satisfaction_score(employee) - MISSED_TIME_OFF_SATISFACTION_PENALTY)
	print("zamestnanci debug: nesplnené voľno ", str(employee.get("name", "")), " ", day_key, " -", "%.1f" % MISSED_TIME_OFF_SATISFACTION_PENALTY, " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func get_employee_overwork_violations(section: String, employee_id: String, reference_timestamp: int) -> Array:
	var violations = []
	if get_employee_hours_in_last_days(section, employee_id, reference_timestamp, 14) > OVERWORK_14_DAY_LIMIT:
		violations.append("hours_14_days")
	if get_employee_hours_in_last_days(section, employee_id, reference_timestamp, 4) > OVERWORK_4_DAY_LIMIT:
		violations.append("hours_4_days")
	if get_employee_consecutive_work_days_around(section, employee_id, reference_timestamp) >= OVERWORK_CONSECUTIVE_DAY_LIMIT:
		violations.append("consecutive_days")
	return violations


func get_employee_hours_in_last_days(section: String, employee_id: String, reference_timestamp: int, day_count: int) -> float:
	var total = 0.0
	var start = reference_timestamp - (day_count - 1) * SECONDS_PER_DAY
	var current = start
	while current <= reference_timestamp:
		total += get_shift_hours(section, employee_id, current)
		current += SECONDS_PER_DAY
	return total


func get_employee_consecutive_work_days_around(section: String, employee_id: String, reference_timestamp: int) -> int:
	if get_shift_hours(section, employee_id, reference_timestamp) <= 0.0:
		return 0
	var total = 1
	var current = reference_timestamp - SECONDS_PER_DAY
	while get_shift_hours(section, employee_id, current) > 0.0:
		total += 1
		current -= SECONDS_PER_DAY
	current = reference_timestamp + SECONDS_PER_DAY
	while get_shift_hours(section, employee_id, current) > 0.0:
		total += 1
		current += SECONDS_PER_DAY
	return total


func can_change_shift(timestamp: int) -> bool:
	return Datum.get_timestamp() < timestamp


func get_shift_hours(section: String, employee_id: String, timestamp: int) -> float:
	if is_half_day_section(section):
		var total = 0.0
		for slot in HALF_DAY_TOTAL_SLOTS:
			total += get_shift_hours_slot(section, employee_id, timestamp, slot)
		return total
	return float(schedule.get(get_schedule_key(section, employee_id, timestamp), 0.0))


func get_shift_hours_slot(section: String, employee_id: String, timestamp: int, slot: String) -> float:
	return float(schedule.get(get_schedule_key(section, employee_id, timestamp, normalize_shift_slot(section, slot)), 0.0))


func get_shift_display_text(section: String, employee_id: String, timestamp: int, slot = "") -> String:
	var hours = get_shift_hours_slot(section, employee_id, timestamp, str(slot)) if is_half_day_section(section) else get_shift_hours(section, employee_id, timestamp)
	if hours > 0.0:
		return format_hours(hours)
	if has_time_off_request(section, employee_id, timestamp):
		return "X"
	return ""


func has_time_off_request(section: String, employee_id: String, timestamp: int) -> bool:
	return time_off_requests.has(get_time_off_key(section, employee_id, timestamp))


func get_time_off_request(section: String, employee_id: String, timestamp: int) -> Dictionary:
	return time_off_requests.get(get_time_off_key(section, employee_id, timestamp), {})


func get_time_off_key(section: String, employee_id: String, timestamp: int) -> String:
	return section + "|" + employee_id + "|" + str(timestamp)


func get_schedule_key(section: String, employee_id: String, timestamp: int, slot = "") -> String:
	var key_slot = normalize_shift_slot(section, str(slot))
	return section + "|" + employee_id + "|" + str(timestamp) + "|" + key_slot


func normalize_shift_slot(section: String, slot: String) -> String:
	if is_half_day_section(section):
		return slot if slot in HALF_DAY_TOTAL_SLOTS else "am"
	return "day"


func is_half_day_section(section: String) -> bool:
	return section in HALF_DAY_SECTIONS


func get_default_shift_hours(section: String, slot = "") -> float:
	if str(slot) == NIGHT_SHIFT_SLOT:
		return NIGHT_SHIFT_HOURS
	if is_half_day_section(section) and str(slot) != "day":
		return HALF_DAY_SHIFT_HOURS
	return DEFAULT_SHIFT_HOURS


func get_employee_default_shift_hours(section: String, employee_id: String, slot = "") -> float:
	var employee = get_employee(section, employee_id)
	var position = str(employee.get("position", ""))
	var position_settings = DEFAULT_SHIFT_HOURS_BY_POSITION.get(position, {})
	if position_settings is Dictionary and position_settings.has(str(slot)):
		return float(position_settings[str(slot)])
	return get_default_shift_hours(section, slot)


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


func get_employee_personal_month_fund_hours(section: String, employee_id: String, year: int, month: int) -> float:
	return max(get_month_work_fund_hours(year, month) + get_employee_carried_fund_adjustment_hours(section, employee_id), 0.0)


func get_employee_carried_fund_adjustment_hours(section: String, employee_id: String) -> float:
	if is_brigadier_employee(section, employee_id):
		return 0.0
	var state = employee_balance_state.get(get_employee_state_key(section, employee_id), {"direction": 0, "hours": 0.0})
	var direction = int(state.get("direction", 0))
	var hours = float(state.get("hours", 0.0))
	if direction > 0:
		return -hours
	if direction < 0:
		return hours
	return 0.0


func get_employee_current_month_hours(section: String, employee_id: String) -> float:
	var today_dict = Datum.get_date_dict()
	var year = int(today_dict["year"])
	var month = int(today_dict["month"])
	return get_employee_month_hours(section, employee_id, year, month)


func get_employee_month_hours(section: String, employee_id: String, year: int, month: int) -> float:
	return get_employee_month_scheduled_hours(section, employee_id, year, month) + get_employee_month_paid_vacation_hours(section, employee_id, year, month)


func get_employee_month_scheduled_hours(section: String, employee_id: String, year: int, month: int) -> float:
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		total += get_shift_hours(section, employee_id, timestamp)
	return total


func get_employee_month_paid_vacation_hours(section: String, employee_id: String, year: int, month: int) -> float:
	if is_brigadier_employee(section, employee_id):
		return 0.0
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		var request = get_time_off_request(section, employee_id, timestamp)
		if not request.is_empty() and bool(request.get("paid", false)) and get_shift_hours(section, employee_id, timestamp) <= 0.0:
			total += VACATION_DAY_HOURS
	return total


func get_employee_month_hours_excluding_key(section: String, employee_id: String, timestamp: int, excluded_key: String) -> float:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(date["year"])
	var month = int(date["month"])
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var day_timestamp = create_date(year, month, day)
		if is_half_day_section(section):
			for slot in HALF_DAY_TOTAL_SLOTS:
				var key = get_schedule_key(section, employee_id, day_timestamp, slot)
				if key != excluded_key:
					total += float(schedule.get(key, 0.0))
		else:
			var key = get_schedule_key(section, employee_id, day_timestamp)
			if key != excluded_key:
				total += float(schedule.get(key, 0.0))
	return total


func get_employee_fund_balance(section: String, employee_id: String) -> float:
	var today_dict = Datum.get_date_dict()
	var year = int(today_dict["year"])
	var month = int(today_dict["month"])
	return get_employee_current_month_hours(section, employee_id) - get_employee_personal_month_fund_hours(section, employee_id, year, month)


func get_employee_fund_text(section: String, employee_id: String) -> String:
	if is_brigadier_employee(section, employee_id):
		return format_hours(get_employee_current_month_hours(section, employee_id))
	return format_signed_hours(get_employee_fund_balance(section, employee_id))


func get_employee_tooltip(section: String, employee_id: String) -> String:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return ""
	var today_dict = Datum.get_date_dict()
	var year = int(today_dict["year"])
	var month = int(today_dict["month"])
	var previous_month_timestamp = shift_months_timestamp(Datum.get_timestamp(), -1)
	var previous_month = Time.get_datetime_dict_from_unix_time(previous_month_timestamp)
	var last_salary = get_employee_month_salary_total(section, employee_id, int(previous_month["year"]), int(previous_month["month"]))
	var current_summary = calculate_employee_month_salary(section, employee, year, month, false)
	var lines = PackedStringArray()
	lines.append("zamestnaný od: " + get_employee_hired_since(employee))
	lines.append(get_employee_satisfaction_tooltip_line(employee))
	lines.append("hodinová mzda: " + format_money(float(employee.get("wage", 0.0))))
	lines.append("očakávaná mesačná mzda: " + format_money(get_employee_expected_salary(employee, year)))
	if not is_brigadier(employee):
		lines.append(get_employee_personal_fund_tooltip_line(section, employee_id, year, month))
	lines.append("mzda minulý mesiac: " + format_money(last_salary))
	lines.append("predpokladaná mzda za aktuálny mesiac: " + format_money(float(current_summary.get("total", 0.0))))
	var balance_line = get_employee_balance_tooltip_line(section, employee_id)
	if balance_line != "":
		lines.append(balance_line)
	var settlement_warning = get_employee_settlement_warning(section, employee_id)
	if settlement_warning != "":
		lines.append(settlement_warning)
	return "\n".join(lines)


func get_employee_hired_since(employee: Dictionary) -> String:
	return str(employee.get("hired_since", "01.01.2000"))


func get_current_date_text() -> String:
	var date = Datum.get_date_dict()
	return "%02d.%02d.%04d" % [int(date["day"]), int(date["month"]), int(date["year"])]


func get_employee_satisfaction_tooltip_line(employee: Dictionary) -> String:
	if not employee.has("satisfaction"):
		return "spokojnosť: nezadaná"
	var level = get_employee_satisfaction_level(employee)
	return "spokojnosť: " + get_employee_satisfaction_icon(level) + " " + format_satisfaction(get_employee_satisfaction_score(employee)) + "/5"


func get_employee_month_salary_total(section: String, employee_id: String, year: int, month: int) -> float:
	var key = get_month_key(year, month)
	if monthly_salary_details.has(key):
		var details = monthly_salary_details.get(key, {})
		for employee_summary in details.get("employees", []):
			if str(employee_summary.get("section", "")) == section and str(employee_summary.get("employee_id", "")) == employee_id:
				return float(employee_summary.get("total", 0.0))
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return 0.0
	return float(calculate_employee_month_salary(section, employee, year, month, false).get("total", 0.0))


func get_employee_personal_fund_tooltip_line(section: String, employee_id: String, year: int, month: int) -> String:
	var base_fund = get_month_work_fund_hours(year, month)
	var adjustment = get_employee_carried_fund_adjustment_hours(section, employee_id)
	var personal_fund = get_employee_personal_month_fund_hours(section, employee_id, year, month)
	if is_equal_approx(adjustment, 0.0):
		return "osobný fond: " + format_hours(personal_fund) + " h"
	return "osobný fond: " + format_hours(personal_fund) + " h (fond " + format_hours(base_fund) + " h, prenos " + format_signed_hours(adjustment) + " h)"


func get_employee_balance_tooltip_line(section: String, employee_id: String) -> String:
	if is_brigadier_employee(section, employee_id):
		return ""
	var state = employee_balance_state.get(get_employee_state_key(section, employee_id), {"direction": 0, "streak": 0, "hours": 0.0})
	var direction = int(state.get("direction", 0))
	var hours = float(state.get("hours", 0.0))
	if direction > 0:
		return "prenáša nadčas: " + format_hours(hours) + " h"
	if direction < 0:
		return "prenáša chýbajúce hodiny: " + format_hours(hours) + " h"
	return "neprenáša hodiny z predošlého mesiaca"


func get_employee_settlement_warning(section: String, employee_id: String) -> String:
	var state = employee_balance_state.get(get_employee_state_key(section, employee_id), {"direction": 0, "streak": 0, "hours": 0.0})
	var direction = int(state.get("direction", 0))
	var streak = int(state.get("streak", 0))
	if direction > 0 and streak >= OVERTIME_SETTLEMENT_STREAK - 1:
		return "Ak bude mať nadčas aj ďalší mesiac, hodiny navyše budú na začiatku nasledujúceho mesiaca preplatené."
	if direction < 0 and streak >= OVERTIME_SETTLEMENT_STREAK - 1:
		return "Ak mu budú chýbať hodiny aj ďalší mesiac, chýbajúce hodiny budú na začiatku nasledujúceho mesiaca doplatené."
	return ""


func get_month_salary_expense(year: int, month: int) -> float:
	var key = get_month_key(year, month)
	if monthly_salary_expenses.has(key):
		return float(monthly_salary_expenses[key])
	return float(calculate_month_salary_summary(year, month, false).get("total", 0.0))


func get_month_salary_table_value(year: int, month: int) -> float:
	var key = get_month_key(year, month)
	if monthly_salary_expenses.has(key):
		return float(monthly_salary_expenses[key])
	return get_month_salary_estimate_snapshot(year, month)


func get_month_contribution_table_value(year: int, month: int) -> float:
	var summary = get_month_salary_summary_for_contributions(year, month)
	return calculate_month_contributions_from_salary_summary(summary, year)


func get_month_salary_estimate_snapshot(year: int, month: int) -> float:
	var key = get_month_key(year, month)
	if not monthly_salary_estimate_snapshots.has(key):
		snapshot_month_salary_estimate(year, month)
	return float(monthly_salary_estimate_snapshots.get(key, 0.0))


func snapshot_current_month_salary_estimate():
	var today = Datum.get_date_dict()
	snapshot_month_salary_estimate(int(today["year"]), int(today["month"]))


func snapshot_month_salary_estimate(year: int, month: int):
	var key = get_month_key(year, month)
	var summary = calculate_month_salary_summary(year, month, false)
	monthly_salary_estimate_snapshots[key] = round_money(float(summary.get("total", 0.0)))
	monthly_salary_estimate_details[key] = summary.duplicate(true)
	print("zamestnanci debug: snapshot predpokladanych miezd ", key, ": ", format_money(float(monthly_salary_estimate_snapshots[key])))


func get_month_salary_summary_for_contributions(year: int, month: int) -> Dictionary:
	var key = get_month_key(year, month)
	if monthly_salary_details.has(key):
		return monthly_salary_details[key]
	if not monthly_salary_estimate_details.has(key):
		snapshot_month_salary_estimate(year, month)
	return monthly_salary_estimate_details.get(key, {"year": year, "month": month, "total": 0.0, "employees": []})


func calculate_month_contributions_from_salary_summary(summary: Dictionary, year: int) -> float:
	var total = 0.0
	var year_multiplier = pow(CONTRIBUTION_YEARLY_GROWTH, max(year - CONTRIBUTION_BASE_YEAR, 0))
	for employee_summary in summary.get("employees", []):
		var section = str(employee_summary.get("section", ""))
		var employee_id = str(employee_summary.get("employee_id", ""))
		var employee = get_employee(section, employee_id)
		var salary = float(employee_summary.get("total", 0.0))
		if employee.is_empty():
			continue
		if is_employee_resigned(section, employee_id) and salary <= 0.0:
			continue
		if is_brigadier(employee):
			total += BRIGADIER_CONTRIBUTION_BASE * year_multiplier + salary * BRIGADIER_CONTRIBUTION_SALARY_RATE
		else:
			total += EMPLOYEE_CONTRIBUTION_BASE * year_multiplier + salary * EMPLOYEE_CONTRIBUTION_SALARY_RATE
	return round_money(total)


func close_previous_month(current_date: int) -> Dictionary:
	var previous_month_date = shift_months_timestamp(current_date, -1)
	var d = Time.get_datetime_dict_from_unix_time(previous_month_date)
	var closed = close_month(int(d["year"]), int(d["month"]))
	var next_month_date = shift_months_timestamp(current_date, 1)
	var next = Time.get_datetime_dict_from_unix_time(next_month_date)
	generate_time_off_requests_for_month(int(next["year"]), int(next["month"]))
	return closed


func close_month(year: int, month: int) -> Dictionary:
	var key = get_month_key(year, month)
	if monthly_salary_expenses.has(key):
		return monthly_salary_details.get(key, {"total": monthly_salary_expenses[key], "employees": []})
	var summary = calculate_month_salary_summary(year, month, true)
	apply_salary_satisfaction_changes(summary, year)
	monthly_salary_expenses[key] = float(summary.get("total", 0.0))
	monthly_salary_details[key] = summary.duplicate(true)
	print("zamestnanci debug: uzavrete mzdy ", key, ": ", format_money(float(summary.get("total", 0.0))))
	return summary


func calculate_month_salary_summary(year: int, month: int, mutate_balances: bool) -> Dictionary:
	var total = 0.0
	var details = []
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		var employee_summary = calculate_employee_month_salary(section, employee, year, month, mutate_balances)
		total += float(employee_summary.get("total", 0.0))
		details.append(employee_summary)
	return {"year": year, "month": month, "total": round_money(total), "employees": details}


func apply_salary_satisfaction_changes(summary: Dictionary, year: int):
	for employee_summary in summary.get("employees", []):
		var section = str(employee_summary.get("section", ""))
		var employee_id = str(employee_summary.get("employee_id", ""))
		var employee = get_employee(section, employee_id)
		if employee.is_empty():
			continue
		var salary = float(employee_summary.get("total", 0.0))
		var expected_salary = get_employee_expected_salary(employee, year)
		var delta = get_salary_satisfaction_delta(salary, expected_salary)
		employee_summary["expected_salary"] = round_money(expected_salary)
		employee_summary["satisfaction_delta"] = delta
		employee_summary["satisfaction_before"] = get_employee_satisfaction_score(employee)
		if is_equal_approx(delta, 0.0):
			employee_summary["satisfaction_after"] = get_employee_satisfaction_score(employee)
			continue
		employee["satisfaction"] = round_satisfaction(get_employee_satisfaction_score(employee) + delta)
		employee_summary["satisfaction_after"] = get_employee_satisfaction_score(employee)
		print("zamestnanci debug: spokojnosť ", str(employee.get("name", "")), " ", format_signed_satisfaction(delta), " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func get_employee_expected_salary(employee: Dictionary, year: int) -> float:
	var category = get_employee_salary_category(employee)
	var base_salary = float(EXPECTED_SALARY_BY_CATEGORY.get(category, EXPECTED_SALARY_BY_CATEGORY[1]))
	var year_offset = max(year - EXPECTED_SALARY_BASE_YEAR, 0)
	return round_money(base_salary * pow(EXPECTED_SALARY_YEARLY_GROWTH, year_offset))


func get_employee_recommended_hourly_wage(section: String, employee_id: String, year = -1) -> float:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return 0.0
	return get_recommended_hourly_wage_for_employee(employee, resolve_salary_year(year))


func get_recommended_hourly_wage_for_employee(employee: Dictionary, year: int) -> float:
	return round_money(get_employee_expected_salary(employee, year) / 167.0)


func resolve_salary_year(year = -1) -> int:
	var target_year = int(year)
	if target_year < 0:
		target_year = int(Datum.get_date_dict()["year"])
	return target_year


func get_employee_salary_category(employee: Dictionary) -> int:
	var position = str(employee.get("position", ""))
	return int(EMPLOYEE_SALARY_CATEGORY_BY_POSITION.get(position, 1))


func get_salary_satisfaction_delta(actual_salary: float, expected_salary: float) -> float:
	if expected_salary <= 0.0:
		return 0.0
	var ratio = actual_salary / expected_salary
	if ratio < 0.95:
		return -0.5
	if ratio <= 1.0:
		return 0.0
	if ratio <= 1.05:
		return 0.3
	return 0.5


func round_satisfaction(value: float) -> float:
	return clamp(round(value * 10.0) / 10.0, EMPLOYEE_SATISFACTION_MIN, EMPLOYEE_SATISFACTION_MAX)


func calculate_employee_month_salary(section: String, employee: Dictionary, year: int, month: int, mutate_balances: bool) -> Dictionary:
	var employee_id = str(employee.get("id", ""))
	var wage = float(employee.get("wage", 0.0))
	if is_brigadier(employee):
		var brigadier_pay = calculate_employee_scheduled_pay(section, employee_id, wage, year, month, -1.0)
		return {
			"section": section,
			"employee_id": employee_id,
			"name": str(employee.get("name", "")),
			"regular_pay": round_money(brigadier_pay),
			"settlement_pay": 0.0,
			"total": round_money(brigadier_pay),
			"balance": 0.0
		}
	var fund = get_employee_personal_month_fund_hours(section, employee_id, year, month)
	var scheduled_hours = get_employee_month_scheduled_hours(section, employee_id, year, month)
	var vacation_hours = get_employee_month_paid_vacation_hours(section, employee_id, year, month)
	var counted_hours = scheduled_hours + vacation_hours
	var balance = counted_hours - fund
	var paid_cap = fund if balance > 0.0 else -1.0
	var regular_pay = calculate_employee_scheduled_pay(section, employee_id, wage, year, month, paid_cap)
	var paid_hours_from_schedule = min(max(paid_cap, 0.0), scheduled_hours) if paid_cap >= 0.0 else scheduled_hours
	var remaining_paid_cap = max(paid_cap - paid_hours_from_schedule, 0.0) if paid_cap >= 0.0 else vacation_hours
	var paid_vacation_hours = min(vacation_hours, remaining_paid_cap) if paid_cap >= 0.0 else vacation_hours
	regular_pay += paid_vacation_hours * wage
	var settlement_pay = update_employee_balance_state(section, employee_id, balance, wage, mutate_balances)
	var total = round_money(regular_pay + settlement_pay)
	return {
		"section": section,
		"employee_id": employee_id,
		"name": str(employee.get("name", "")),
		"regular_pay": round_money(regular_pay),
		"settlement_pay": round_money(settlement_pay),
		"total": total,
		"balance": balance
	}


func calculate_employee_scheduled_pay(section: String, employee_id: String, wage: float, year: int, month: int, paid_hour_cap: float) -> float:
	var total = 0.0
	var paid_hours = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		var day_hours = get_shift_hours(section, employee_id, timestamp)
		if day_hours <= 0.0:
			continue
		if paid_hour_cap >= 0.0:
			var remaining_cap = paid_hour_cap - paid_hours
			if remaining_cap <= 0.0:
				break
			day_hours = min(day_hours, remaining_cap)
		total += day_hours * wage * get_day_wage_multiplier(timestamp)
		paid_hours += day_hours
	return total


func update_employee_balance_state(section: String, employee_id: String, balance: float, wage: float, mutate_balances: bool) -> float:
	if not mutate_balances:
		return 0.0
	var key = get_employee_state_key(section, employee_id)
	var state = employee_balance_state.get(key, {"direction": 0, "streak": 0, "hours": 0.0})
	var direction = 0
	if balance > 0.0:
		direction = 1
	elif balance < 0.0:
		direction = -1
	if direction == 0:
		employee_balance_state[key] = {"direction": 0, "streak": 0, "hours": 0.0}
		return 0.0
	if int(state.get("direction", 0)) == direction:
		state["streak"] = int(state.get("streak", 0)) + 1
		state["hours"] = float(state.get("hours", 0.0)) + abs(balance)
	else:
		state["direction"] = direction
		state["streak"] = 1
		state["hours"] = abs(balance)
	if int(state["streak"]) >= OVERTIME_SETTLEMENT_STREAK:
		var settlement = float(state["hours"]) * wage
		employee_balance_state[key] = {"direction": 0, "streak": 0, "hours": 0.0}
		return round_money(settlement)
	employee_balance_state[key] = state
	return 0.0


func get_day_wage_multiplier(timestamp: int) -> float:
	if is_holiday(timestamp):
		return 2.0
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	if int(d["weekday"]) == Time.WEEKDAY_SUNDAY:
		return 2.0
	if int(d["weekday"]) == Time.WEEKDAY_SATURDAY:
		return 1.5
	return 1.0


func get_employee_state_key(section: String, employee_id: String) -> String:
	return section + "|" + employee_id


func get_section_workload_status(section: String, timestamp: int) -> Dictionary:
	if section != "Housekeeping":
		return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}
	var details = get_housekeeping_workload_details(timestamp)
	var needed = float(details.get("total_needed", 0.0))
	var minimum_needed = float(details.get("minimum_needed", needed))
	var scheduled = get_section_scheduled_hours_for_day(section, timestamp)
	var remaining = needed - scheduled
	var minimum_remaining = minimum_needed - scheduled
	var deferrable_count = int(details.get("deferrable_count", 0))
	if remaining <= 0.0:
		return {
			"text": "ok",
			"remaining": remaining,
			"covered": true,
			"warning": false,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": 0,
			"tooltip": ""
		}
	if minimum_remaining <= 0.0 and deferrable_count > 0:
		var deferred_rooms = calculate_deferred_housekeeping_room_count(details, scheduled)
		return {
			"text": "ok !",
			"remaining": remaining,
			"covered": true,
			"warning": true,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": deferred_rooms,
			"tooltip": "ostáva " + str(deferred_rooms) + " neuprataných izieb do ďalšieho dňa",
			"color": Color(1.0, 0.58, 0.58)
		}
	return {
		"text": format_hours(remaining),
		"remaining": remaining,
		"covered": false,
		"warning": false,
		"needed": needed,
		"minimum_needed": minimum_needed,
		"scheduled": scheduled,
		"deferred_rooms": 0,
		"tooltip": ""
	}


func get_uncovered_workload_messages_for_date(timestamp: int) -> Array:
	var messages = []
	for section in SECTIONS:
		var status = get_section_workload_status(section, timestamp)
		if bool(status.get("covered", true)):
			continue
		var remaining = float(status.get("remaining", 0.0))
		messages.append(section + ": chýba " + format_hours(remaining))
	return messages


func get_meal_counts(timestamp: int) -> Dictionary:
	var breakfast_count = 0
	var dinner_count = 0
	for reservation in reservations:
		if not is_countable_meal_reservation(reservation):
			continue
		var guest_count = int(reservation.get("stay", {}).get("guest_count", 0))
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		var services = reservation.get("services", {})
		if bool(services.get("breakfast", {}).get("selected", false)) and timestamp > arrival and timestamp <= departure:
			breakfast_count += guest_count
		if bool(services.get("dinner", {}).get("selected", false)) and timestamp >= arrival and timestamp < departure:
			dinner_count += guest_count
	return {"breakfast": breakfast_count, "dinner": dinner_count}


func is_countable_meal_reservation(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	if status in ["new", "partial", "rejected_today"]:
		return false
	return get_assigned_room_numbers(reservation).size() > 0


func get_housekeeping_needed_hours(timestamp: int) -> float:
	return float(get_housekeeping_workload_details(timestamp).get("total_needed", 0.0))


func get_housekeeping_workload_details(timestamp: int) -> Dictionary:
	var stayover_count = get_stayover_room_count(timestamp)
	var departing_rooms = get_departing_room_numbers(timestamp)
	var arriving_rooms = get_arriving_room_numbers(timestamp)
	var carried_rooms = get_dirty_room_numbers()
	var room_work = merge_room_numbers(departing_rooms, carried_rooms)
	var deferrable_rooms = []
	var nondeferrable_rooms = []
	for room_number in room_work:
		if arriving_rooms.has(room_number):
			nondeferrable_rooms.append(room_number)
		else:
			deferrable_rooms.append(room_number)
	var base_hours = HOUSEKEEPING_FIX_HOURS + stayover_count * HOUSEKEEPING_STAY_HOURS
	var total_needed = base_hours + room_work.size() * HOUSEKEEPING_DEPARTURE_HOURS
	var minimum_needed = base_hours + nondeferrable_rooms.size() * HOUSEKEEPING_DEPARTURE_HOURS
	return {
		"base_hours": base_hours,
		"stayover_count": stayover_count,
		"departing_rooms": departing_rooms,
		"arriving_rooms": arriving_rooms,
		"carried_rooms": carried_rooms,
		"room_work": room_work,
		"deferrable_rooms": deferrable_rooms,
		"nondeferrable_rooms": nondeferrable_rooms,
		"deferrable_count": deferrable_rooms.size(),
		"nondeferrable_count": nondeferrable_rooms.size(),
		"total_needed": total_needed,
		"minimum_needed": minimum_needed
	}


func calculate_deferred_housekeeping_room_count(details: Dictionary, scheduled: float) -> int:
	var deferrable_rooms = details.get("deferrable_rooms", [])
	var deferrable_count = deferrable_rooms.size() if deferrable_rooms is Array else int(details.get("deferrable_count", 0))
	var base_hours = float(details.get("base_hours", 0.0))
	var nondeferrable_count = int(details.get("nondeferrable_count", 0))
	var hours_after_mandatory = max(0.0, scheduled - base_hours - nondeferrable_count * HOUSEKEEPING_DEPARTURE_HOURS)
	var cleaned_deferrable = int(floor(hours_after_mandatory / HOUSEKEEPING_DEPARTURE_HOURS)) if HOUSEKEEPING_DEPARTURE_HOURS > 0.0 else deferrable_count
	return clamp(deferrable_count - cleaned_deferrable, 0, deferrable_count)


func process_housekeeping_day(timestamp: int) -> Dictionary:
	var details = get_housekeeping_workload_details(timestamp)
	var scheduled = get_section_scheduled_hours_for_day("Housekeeping", timestamp)
	var status = get_section_workload_status("Housekeeping", timestamp)
	if not bool(status.get("covered", false)):
		return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}
	var deferrable_rooms = details.get("deferrable_rooms", [])
	var deferred_count = calculate_deferred_housekeeping_room_count(details, scheduled)
	var deferred_rooms = []
	for i in range(deferrable_rooms.size()):
		var room_number = int(deferrable_rooms[i])
		if i >= deferrable_rooms.size() - deferred_count:
			deferred_rooms.append(room_number)
	var next_dirty = {}
	for room_number in deferred_rooms:
		next_dirty[str(room_number)] = {
			"room": room_number,
			"hours": HOUSEKEEPING_DEPARTURE_HOURS,
			"since": timestamp
		}
	dirty_housekeeping_rooms = next_dirty
	var deferred_hours = deferred_count * HOUSEKEEPING_DEPARTURE_HOURS
	if deferred_count > 0:
		print("zamestnanci debug: neupratane izby prenesene: ", deferred_count, ", hodiny: ", deferred_hours)
	return {"deferred_rooms": deferred_count, "deferred_hours": deferred_hours, "rooms": deferred_rooms}


func get_departing_room_count(timestamp: int) -> int:
	return get_departing_room_numbers(timestamp).size()


func get_departing_room_numbers(timestamp: int) -> Array:
	var result = []
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("departure", 0)) == timestamp:
			result = merge_room_numbers(result, get_assigned_room_numbers(reservation))
	return result


func get_arriving_room_numbers(timestamp: int) -> Array:
	var result = []
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("arrival", 0)) == timestamp:
			result = merge_room_numbers(result, get_assigned_room_numbers(reservation))
	return result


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


func get_dirty_room_numbers() -> Array:
	var result = []
	for key in dirty_housekeeping_rooms.keys():
		result.append(int(dirty_housekeeping_rooms[key].get("room", int(key))))
	result.sort()
	return result


func merge_room_numbers(a: Array, b: Array) -> Array:
	var result = []
	for room in a:
		var room_number = int(room)
		if not result.has(room_number):
			result.append(room_number)
	for room in b:
		var room_number = int(room)
		if not result.has(room_number):
			result.append(room_number)
	result.sort()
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


func format_signed_hours(value: float) -> String:
	if is_equal_approx(value, 0.0):
		return "0"
	var prefix = "+" if value > 0.0 else ""
	return prefix + format_hours(value)


func generate_time_off_requests_for_month(year: int, month: int):
	var month_key = get_month_key(year, month)
	if generated_time_off_months.has(month_key):
		return
	generated_time_off_months[month_key] = true
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		var employee_id = str(employee.get("id", ""))
		var state = get_employee_year_state(section, employee_id, year)
		var remaining = VACATION_DAYS_PER_YEAR - int(state.get("used_days", 0))
		if remaining <= 0:
			continue
		var requested_days = []
		var long_missing = int(state.get("long_target", 1)) - int(state.get("long_used", 0))
		var months_left = 12 - month + 1
		var force_long_request = long_missing > 0 and months_left <= long_missing
		if int(state.get("long_used", 0)) < int(state.get("long_target", 1)) and remaining >= 7 and (force_long_request or randf() < 0.18):
			requested_days = pick_consecutive_days(year, month, 7)
			state["long_used"] = int(state.get("long_used", 0)) + 1
		elif randf() < 0.25:
			requested_days = pick_random_workdays(year, month, min(randi_range(1, 2), remaining))
		for timestamp in requested_days:
			if int(state.get("used_days", 0)) >= VACATION_DAYS_PER_YEAR:
				break
			time_off_requests[get_time_off_key(section, employee_id, int(timestamp))] = {
				"section": section,
				"employee_id": employee_id,
				"timestamp": int(timestamp),
				"paid": not is_brigadier(employee)
			}
			state["used_days"] = int(state.get("used_days", 0)) + 1
		employee_year_state[get_employee_year_key(section, employee_id, year)] = state
	print("zamestnanci debug: voľno vygenerované pre ", month_key)


func get_employee_year_state(section: String, employee_id: String, year: int) -> Dictionary:
	var key = get_employee_year_key(section, employee_id, year)
	if not employee_year_state.has(key):
		employee_year_state[key] = {
			"used_days": 0,
			"long_used": 0,
			"long_target": randi_range(1, 2)
		}
	return employee_year_state[key]


func get_employee_year_key(section: String, employee_id: String, year: int) -> String:
	return section + "|" + employee_id + "|" + str(year)


func pick_consecutive_days(year: int, month: int, count: int) -> Array:
	var days_in_month = get_days_in_month(year, month)
	var start_day = randi_range(1, max(days_in_month - count + 1, 1))
	var result = []
	for offset in range(count):
		result.append(create_date(year, month, start_day + offset))
	return result


func pick_random_workdays(year: int, month: int, count: int) -> Array:
	var candidates = []
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		if is_work_fund_day(timestamp):
			candidates.append(timestamp)
	candidates.shuffle()
	return candidates.slice(0, min(count, candidates.size()))


func is_work_fund_day(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var weekday = int(d["weekday"])
	return weekday >= 1 and weekday <= 5 and not is_holiday(timestamp)


func get_month_key(year: int, month: int) -> String:
	return str(year) + "-" + str(month)


func get_day_key(timestamp: int) -> String:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_money(value: float) -> String:
	return "%.2f €" % round_money(value)


func format_satisfaction(value: float) -> String:
	return "%.1f" % round_satisfaction(value)


func format_signed_satisfaction(value: float) -> String:
	var rounded = round(value * 10.0) / 10.0
	if is_equal_approx(rounded, 0.0):
		return "0.0"
	return ("+" if rounded > 0.0 else "") + ("%.1f" % rounded)


func apply_upgrade_effect(effect: Dictionary):
	match str(effect.get("type", "")):
		"unlock_auto_assignment":
			enable_reception_auto_assign()
		_:
			print("zamestnanci debug: efekt vylepšenia pripravený: ", effect)
