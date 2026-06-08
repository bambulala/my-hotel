extends Node

const SECONDS_PER_DAY = 86400
const HOLIDAYS_PATH = "res://data/holidays.json"
const FIRST_NAMES_PATH = "res://data/zoznam_mien.json"

const DEFAULT_EMPLOYEES = {
	"Housekeeping": [],
	"Recepcia": [],
	"Kuchyňa": [],
	"Reštaurácia a bar": [],
	"Wellness": [],
	"Prevádzka a údržba": [
		{"id": "start_director", "position": "riaditeľ", "satisfaction": 3}
	],
	"Iné": []
}

const HIREABLE_POSITIONS_BY_SECTION = {
	"Housekeeping": ["gazdiná", "chyžná", "brigádnik housekeeping"],
	"Recepcia": ["vedúci recepcie", "denný recepčný", "nočný recepčný", "brigádnik recepcia"],
	"Kuchyňa": ["šéfkuchár", "kuchár", "brigádnik kuchyne", "pomocná sila", "brigádnik pomocnej sily"],
	"Reštaurácia a bar": ["vrchný čašník", "čašník", "brigádnik čašník", "barman"],
	"Wellness": ["vedúci wellnessu", "pracovník wellnessu", "upratovačka wellnessu", "plavčík", "brigádnik wellnessu", "masér", "brigádnik masér"],
	"Prevádzka a údržba": ["riaditeľ", "prevádzkár", "údržbár", "ekonómka"],
	"Iné": []
}

const DEFAULT_SHIFT_HOURS = 8.0
const HALF_DAY_SHIFT_HOURS = 6.0
const NIGHT_SHIFT_HOURS = 12.0
const HALF_DAY_SLOTS = ["am", "pm"]
const NIGHT_SHIFT_SLOT = "night"
const HALF_DAY_TOTAL_SLOTS = ["am", "pm", "day", "night"]
const BRIGADIER_POSITION = "brigádnik"
const BRIGADIER_MIN_SHIFT_HOURS = 4.0
const BRIGADIER_MAX_SHIFT_HOURS = 12.0
const BRIGADIER_MONTHLY_HOUR_LIMIT = 100.0
const RECEPTION_SECTION = "Recepcia"
const RECEPTION_BRIGADIER_DAY_MIN_HOURS = 4.0
const RECEPTION_BRIGADIER_DAY_MAX_HOURS = 7.0
const RECEPTION_BRIGADIER_NIGHT_HOURS = 12.0
const NIGHT_SHIFT_DISPLAY_PREFIX = "☾ "
const OPERATIONS_SECTION = "Prevádzka a údržba"
const DIRECTOR_POSITION = "riaditeľ"
const EMPLOYEE_SATISFACTION_MIN = 1.0
const EMPLOYEE_SATISFACTION_MAX = 5.0
const OVERWORK_SATISFACTION_PENALTY = 0.1
const OVERWORK_14_DAY_LIMIT = 96.0
const OVERWORK_4_DAY_LIMIT = 44.0
const OVERWORK_CONSECUTIVE_DAY_LIMIT = 8
const MISSED_TIME_OFF_SATISFACTION_PENALTY = 0.2
const DIRECTOR_RESIGNATION_SATISFACTION_LIMIT = 1.0
const DIRECTOR_RESIGNATION_STAFF_PENALTY = 0.7
const DIRECTOR_RATING_IMMUNITY_MONTHS = 1
const DIRECTOR_HOTEL_RATING_DROP_DELTA = -0.5
const DIRECTOR_HIGH_RATING_FLOOR_RATING = 4.9
const DIRECTOR_HIGH_RATING_SATISFACTION_FLOOR = 3.0
const RESIGNATION_CHANCE_14 = 0.01
const RESIGNATION_CHANCE_13 = 0.03
const RESIGNATION_CHANCE_12 = 0.05
const RESIGNATION_CHANCE_11 = 0.10
const RESIGNATION_CHANCE_10 = 0.25
const EXPECTED_SALARY_BASE_YEAR = 2000
const EXPECTED_SALARY_YEARLY_GROWTH = 1.073
const DEFAULT_HIRE_COST = 10.0
const HIRE_COST_YEARLY_GROWTH = 1.073
const POSITION_UNLOCK_COST = 1000.0
const HIRE_COST_BY_POSITION = {
	"gazdiná": 16.0,
	"chyžná": 10.0,
	"brigádnik housekeeping": 10.0,
	"vedúci recepcie": 20.0,
	"denný recepčný": 15.0,
	"nočný recepčný": 10.0,
	"brigádnik recepcia": 10.0,
	"šéfkuchár": 20.0,
	"kuchár": 16.0,
	"pomocná sila": 12.0,
	"brigádnik kuchyne": 12.0,
	"brigádnik pomocnej sily": 12.0,
	"vrchný čašník": 16.0,
	"čašník": 12.0,
	"brigádnik čašník": 12.0,
	"barman": 15.0,
	"vedúci wellnessu": 16.0,
	"pracovník wellnessu": 15.0,
	"upratovačka wellnessu": 10.0,
	"brigádnik wellnessu": 10.0,
	"plavčík": 10.0,
	"masér": 15.0,
	"brigádnik masér": 15.0,
	"riaditeľ": 70.0,
	"prevádzkár": 25.0,
	"údržbár": 20.0,
	"ekonómka": 20.0
}
const DEFAULT_UNLOCKED_POSITIONS_BY_SECTION = {
	"Housekeeping": [],
	"Recepcia": [],
	"Kuchyňa": [],
	"Reštaurácia a bar": [],
	"Wellness": [],
	"Prevádzka a údržba": ["riaditeľ"],
	"Iné": []
}
const BRIGADIER_UNLOCK_BY_POSITION = {
	"chyžná": "brigádnik housekeeping",
	"denný recepčný": "brigádnik recepcia",
	"kuchár": "brigádnik kuchyne",
	"pomocná sila": "brigádnik pomocnej sily",
	"čašník": "brigádnik čašník",
	"pracovník wellnessu": "brigádnik wellnessu",
	"masér": "brigádnik masér"
}
const BRIGADIER_DEFAULT_HOURLY_WAGE_BASE = 0.84
const BRIGADIER_EXPECTED_MONTHLY_HOURS = 100.0
const BRIGADIER_EXPECTED_WAGE_BONUS = 1.05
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
const POSITION_DEFINITIONS = {
	"gazdiná": {"salary_category": 3},
	"chyžná": {"salary_category": 1},
	"brigádnik housekeeping": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"vedúci recepcie": {"salary_category": 4, "slot_hours": {"am": 4.0, "pm": 4.0}},
	"denný recepčný": {"salary_category": 3},
	"nočný recepčný": {"salary_category": 2, "slot_hours": {"day": 12.0}},
	"brigádnik recepcia": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"šéfkuchár": {"salary_category": 5},
	"kuchár": {"salary_category": 4, "shift_options": [8.0, 12.0]},
	"pomocná sila": {"salary_category": 1, "shift_options": [8.0, 12.0]},
	"brigádnik kuchyne": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"brigádnik pomocnej sily": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"vrchný čašník": {"salary_category": 3, "slot_hours": {"am": 4.0, "pm": 4.0}},
	"čašník": {"salary_category": 2},
	"brigádnik čašník": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"barman": {"salary_category": 3, "slot_hours": {"day": 12.0}},
	"vedúci wellnessu": {"salary_category": 4},
	"pracovník wellnessu": {"salary_category": 2, "slot_hours": {"day": 12.0}},
	"upratovačka wellnessu": {"salary_category": 1, "slot_hours": {"day": 12.0}},
	"brigádnik wellnessu": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"plavčík": {"salary_category": 2, "slot_hours": {"day": 12.0}},
	"masér": {"salary_category": 3, "slot_hours": {"day": 8.0}},
	"brigádnik masér": {
		"salary_category": 1,
		"brigadier": true,
		"min_shift_hours": BRIGADIER_MIN_SHIFT_HOURS,
		"max_shift_hours": BRIGADIER_MAX_SHIFT_HOURS,
		"monthly_hour_limit": BRIGADIER_MONTHLY_HOUR_LIMIT
	},
	"riaditeľ": {"salary_category": 6, "shift_options": [8.0, 12.0]},
	"prevádzkár": {"salary_category": 4, "slot_hours": {"day": 12.0}},
	"údržbár": {"salary_category": 3, "slot_hours": {"day": 12.0}},
	"ekonómka": {"salary_category": 4}
}
const VACATION_DAYS_PER_YEAR = 25
const VACATION_DAY_HOURS = 8.0
const OVERTIME_SETTLEMENT_STREAK = 3

var employees_by_section = {}
var schedule = {}
var time_off_requests = {}
var generated_time_off_months = {}
var employee_balance_state = {}
var employee_overwork_state = {}
var employee_time_off_penalty_state = {}
var employee_year_state = {}
var director_profit_satisfaction_months = {}
var monthly_salary_expenses = {}
var monthly_salary_details = {}
var monthly_salary_estimate_snapshots = {}
var monthly_salary_estimate_details = {}
var monthly_employee_bonuses = {}
var unlocked_positions_by_section = {}
var holidays = []
var first_names = []
var reception_auto_assign_enabled = false
var current_hotel_rating = 1.0


func _ready():
	employees_by_section = DEFAULT_EMPLOYEES.duplicate(true)
	initialize_unlocked_positions()
	load_first_names()
	initialize_default_employees()
	load_holidays()


func initialize_unlocked_positions():
	unlocked_positions_by_section = DEFAULT_UNLOCKED_POSITIONS_BY_SECTION.duplicate(true)
	for section in employees_by_section.keys():
		if not unlocked_positions_by_section.has(section):
			unlocked_positions_by_section[section] = []
		for employee in employees_by_section[section]:
			var position = str(employee.get("position", ""))
			if position != "" and not unlocked_positions_by_section[section].has(position):
				unlocked_positions_by_section[section].append(position)


func initialize_default_employees(year = -1):
	var target_year = resolve_salary_year(year)
	for section in employees_by_section.keys():
		for employee in employees_by_section[section]:
			if not employee.has("name") or str(employee.get("name", "")).strip_edges() == "":
				employee["name"] = generate_employee_name(str(section), str(employee.get("position", "")))
			prepare_new_employee(employee, target_year, true)


func prepare_new_employee(employee: Dictionary, year = -1, override_wage = true) -> Dictionary:
	var target_year = resolve_salary_year(year)
	if override_wage or not employee.has("wage"):
		employee["wage"] = get_recommended_hourly_wage_for_employee(employee, target_year)
	if not employee.has("satisfaction"):
		employee["satisfaction"] = 3.0
	if not employee.has("hired_since"):
		employee["hired_since"] = get_current_date_text()
	if not employee.has("hired_since_timestamp"):
		employee["hired_since_timestamp"] = Datum.get_timestamp()
	return employee


func add_employee(section: String, employee: Dictionary, year = -1) -> Dictionary:
	if not employees_by_section.has(section):
		return {"ok": false, "message": "Oddelenie nenájdené."}
	var prepared_employee = prepare_new_employee(employee.duplicate(true), year, true)
	employees_by_section[section].append(prepared_employee)
	return {"ok": true, "employee": prepared_employee}


func get_hireable_positions(section: String) -> Array:
	var result = []
	for position in get_all_hireable_positions(section):
		if is_position_unlocked(section, str(position)):
			result.append(position)
	return result


func get_all_hireable_positions(section: String) -> Array:
	return HIREABLE_POSITIONS_BY_SECTION.get(section, []).duplicate()


func is_position_unlocked(section: String, position: String) -> bool:
	return unlocked_positions_by_section.get(section, []).has(position)


func get_position_unlock_options(section: String) -> Array:
	var options = []
	for position in get_all_hireable_positions(section):
		var position_text = str(position)
		if is_brigadier_unlock_side_effect(position_text):
			continue
		if is_position_unlocked(section, position_text):
			continue
		options.append({
			"id": "position_unlock:" + position_text,
			"title": "odomknúť pozíciu: " + position_text,
			"price": POSITION_UNLOCK_COST,
			"position": position_text,
			"type": "position_unlock"
		})
	return options


func is_brigadier_unlock_side_effect(position: String) -> bool:
	for linked_position in BRIGADIER_UNLOCK_BY_POSITION.values():
		if str(linked_position) == position:
			return true
	return false


func unlock_position_with_payment(section: String, position: String, finance_manager = null) -> Dictionary:
	if not get_all_hireable_positions(section).has(position):
		return {"ok": false, "message": "Pozícia nie je dostupná v tomto oddelení."}
	if is_position_unlocked(section, position):
		return {"ok": false, "message": "Pozícia je už odomknutá."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	if not bool(finance_manager.pay_investment(POSITION_UNLOCK_COST)):
		return {"ok": false, "message": "Nedostatok peňazí na odomknutie pozície."}
	unlock_position(section, position)
	print("zamestnanci debug: odomknutá pozícia ", position, " (", section, ")")
	return {"ok": true, "message": ""}


func unlock_position(section: String, position: String):
	if not unlocked_positions_by_section.has(section):
		unlocked_positions_by_section[section] = []
	if not unlocked_positions_by_section[section].has(position):
		unlocked_positions_by_section[section].append(position)
	var linked_brigadier = str(BRIGADIER_UNLOCK_BY_POSITION.get(position, ""))
	if linked_brigadier != "" and get_all_hireable_positions(section).has(linked_brigadier) and not unlocked_positions_by_section[section].has(linked_brigadier):
		unlocked_positions_by_section[section].append(linked_brigadier)


func get_employee_hire_cost(position: String, year = -1, _section = "") -> float:
	var target_year = resolve_salary_year(year)
	var base_cost = float(HIRE_COST_BY_POSITION.get(position, DEFAULT_HIRE_COST))
	var years_passed = max(target_year - EXPECTED_SALARY_BASE_YEAR, 0)
	return round_money(base_cost * pow(HIRE_COST_YEARLY_GROWTH, years_passed))


func hire_employee(section: String, position: String, finance_manager = null) -> Dictionary:
	if not employees_by_section.has(section):
		return {"ok": false, "message": "Oddelenie nenájdené."}
	if not get_all_hireable_positions(section).has(position):
		return {"ok": false, "message": "Pozícia nie je dostupná."}
	if not is_position_unlocked(section, position):
		return {"ok": false, "message": "Pozícia ešte nie je odomknutá."}
	var hire_cost = get_employee_hire_cost(position, -1, section)
	if hire_cost > 0.0:
		if finance_manager == null or not finance_manager.has_method("pay_investment"):
			return {"ok": false, "message": "Financie nie sú dostupné."}
		if not bool(finance_manager.pay_investment(hire_cost)):
			return {"ok": false, "message": "Nedostatok peňazí na prijatie zamestnanca."}
	var start_timestamp = Datum.get_timestamp() + SECONDS_PER_DAY
	var employee = {
		"id": generate_employee_id(section, position),
		"position": position,
		"name": generate_employee_name(section, position),
		"satisfaction": 3.0,
		"hired_since": format_date_text(start_timestamp),
		"hired_since_timestamp": start_timestamp
	}
	var result = add_employee(section, employee)
	if bool(result.get("ok", false)):
		result["hire_cost"] = hire_cost
		print("zamestnanci debug: prijatý nový zamestnanec ", str(result["employee"].get("name", "")), " - ", position, " (", section, "), náklad: ", hire_cost)
	return result


func generate_employee_id(section: String, position: String) -> String:
	var base = (section + "_" + position).to_lower()
	var cleaned = ""
	for i in range(base.length()):
		var character = base.substr(i, 1)
		if character.is_valid_identifier() or character.is_valid_int():
			cleaned += character
		else:
			cleaned += "_"
	return cleaned + "_" + str(Time.get_ticks_msec()) + "_" + str(get_employees(section).size() + 1)


func generate_employee_name(section: String, position: String) -> String:
	if first_names.is_empty():
		return "Nový zamestnanec"
	return str(first_names.pick_random())


func load_first_names():
	var file = FileAccess.open(FIRST_NAMES_PATH, FileAccess.READ)
	if file == null:
		push_warning("zamestnanci debug: zoznam mien sa nepodarilo načítať")
		first_names = []
		return
	var parsed = JSON.parse_string(file.get_as_text())
	first_names = []
	if parsed is Array:
		for name in parsed:
			var text = str(name).strip_edges()
			if text != "":
				first_names.append(text)


func load_holidays():
	var file = FileAccess.open(HOLIDAYS_PATH, FileAccess.READ)
	if file == null:
		push_warning("zamestnanci debug: sviatky sa nepodarilo načítať")
		holidays = []
		return
	var parsed = JSON.parse_string(file.get_as_text())
	holidays = parsed if parsed is Array else []


func get_sections() -> Array:
	return employees_by_section.keys()


func get_departments_manager():
	return get_node_or_null("/root/HotelManagement/Oddelenia")


func get_employees(section: String) -> Array:
	return employees_by_section.get(section, [])


func get_employee(section: String, employee_id: String) -> Dictionary:
	for employee in get_employees(section):
		if str(employee.get("id", "")) == employee_id:
			return employee
	return {}


func get_position_definition(position: String) -> Dictionary:
	return POSITION_DEFINITIONS.get(position, {}).duplicate(true)


func get_employee_position_definition(employee: Dictionary) -> Dictionary:
	return get_position_definition(str(employee.get("position", "")))


func get_position_salary_category(position: String) -> int:
	var definition = get_position_definition(position)
	return int(definition.get("salary_category", 1))


func set_employee_wage(section: String, employee_id: String, wage: float) -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"ok": false, "message": "Zamestnanec nenájdený."}
	employee["wage"] = round_money(max(float(wage), 0.0))
	return {"ok": true, "message": ""}


func get_employee_bonus_action_state(section: String, employee_id: String, year = -1, month = -1) -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"enabled": false, "message": "Zamestnanec nenájdený.", "amount": 0.0}
	if is_employee_resigned(section, employee_id):
		return {"enabled": false, "message": "Zamestnanec má výpoveď.", "amount": 0.0}
	if not can_grant_employee_bonuses():
		return {"enabled": false, "message": "Prémiu odomkne zamestnaná ekonómka.", "amount": 0.0}
	var target = resolve_bonus_month(year, month)
	var key = get_month_key(int(target["year"]), int(target["month"]))
	var amount = get_employee_month_bonus(section, employee_id, int(target["year"]), int(target["month"]))
	if monthly_salary_expenses.has(key):
		return {"enabled": false, "message": "Mesiac je už uzavretý.", "amount": amount}
	if amount > 0.0:
		return {"enabled": false, "message": "Prémiu tento mesiac už dostal: " + format_money(amount), "amount": amount}
	return {"enabled": true, "message": "", "amount": 0.0}


func can_grant_employee_bonuses() -> bool:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("can_grant_employee_bonuses"):
		return bool(departments.can_grant_employee_bonuses())
	return false


func grant_employee_bonus(section: String, employee_id: String, amount: float, year = -1, month = -1) -> Dictionary:
	var state = get_employee_bonus_action_state(section, employee_id, year, month)
	if not bool(state.get("enabled", false)):
		return {"ok": false, "message": str(state.get("message", "Prémiu nie je možné zadať."))}
	var rounded_amount = round_money(max(float(amount), 0.0))
	if rounded_amount <= 0.0:
		return {"ok": false, "message": "Zadaj sumu vyššiu ako 0 €."}
	var target = resolve_bonus_month(year, month)
	var key = get_employee_bonus_key(section, employee_id, int(target["year"]), int(target["month"]))
	monthly_employee_bonuses[key] = rounded_amount
	snapshot_month_salary_estimate(int(target["year"]), int(target["month"]))
	print("zamestnanci debug: prémia ", section, " / ", employee_id, ": ", format_money(rounded_amount))
	return {"ok": true, "message": "", "amount": rounded_amount}


func resolve_bonus_month(year = -1, month = -1) -> Dictionary:
	if int(year) > 0 and int(month) > 0:
		return {"year": int(year), "month": int(month)}
	var today = Datum.get_date_dict()
	return {"year": int(today["year"]), "month": int(today["month"])}


func get_employee_month_bonus(section: String, employee_id: String, year: int, month: int) -> float:
	return float(monthly_employee_bonuses.get(get_employee_bonus_key(section, employee_id, year, month), 0.0))


func get_employee_bonus_key(section: String, employee_id: String, year: int, month: int) -> String:
	return get_month_key(year, month) + "|" + section + "|" + employee_id


func fire_employee(section: String, employee_id: String) -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"ok": false, "message": "Zamestnanec nenájdený."}
	var already_resigned = bool(employee.get("resigned", false))
	var today = Datum.get_timestamp()
	employee["resigned"] = true
	employee["resignation_date"] = today
	employee["employment_end_timestamp"] = today + SECONDS_PER_DAY
	clear_future_employee_shifts(section, employee_id)
	if not already_resigned and section == OPERATIONS_SECTION and str(employee.get("position", "")) == DIRECTOR_POSITION:
		apply_staff_satisfaction_delta_after_director_resignation(employee_id, -DIRECTOR_RESIGNATION_STAFF_PENALTY)
	return {"ok": true, "message": ""}


func is_employee_resigned(section: String, employee_id: String) -> bool:
	var employee = get_employee(section, employee_id)
	return bool(employee.get("resigned", false)) if not employee.is_empty() else false


func is_employee_active_on_date(section: String, employee_id: String, timestamp: int) -> bool:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return false
	return is_employee_dictionary_active_on_date(employee, timestamp)


func is_employee_dictionary_active_on_date(employee: Dictionary, timestamp: int) -> bool:
	var hired_since = int(employee.get("hired_since_timestamp", 0))
	if hired_since > 0 and timestamp < hired_since:
		return false
	var end_timestamp = int(employee.get("employment_end_timestamp", 0))
	if end_timestamp > 0 and timestamp >= end_timestamp:
		return false
	return true


func is_employee_in_notice_period(section: String, employee_id: String) -> bool:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return false
	return bool(employee.get("resigned", false)) and is_employee_dictionary_active_on_date(employee, Datum.get_timestamp())


func clear_future_employee_shifts(section: String, employee_id: String):
	var employee = get_employee(section, employee_id)
	var end_timestamp = int(employee.get("employment_end_timestamp", Datum.get_timestamp() + SECONDS_PER_DAY))
	for key in schedule.keys().duplicate():
		var parts = str(key).split("|")
		if parts.size() < 4:
			continue
		if str(parts[0]) != section or str(parts[1]) != employee_id:
			continue
		if int(parts[2]) >= end_timestamp:
			schedule.erase(key)


func is_brigadier_employee(section: String, employee_id: String) -> bool:
	var employee = get_employee(section, employee_id)
	return is_brigadier(employee)


func is_brigadier(employee: Dictionary) -> bool:
	var definition = get_employee_position_definition(employee)
	return bool(definition.get("brigadier", str(employee.get("position", "")).begins_with(BRIGADIER_POSITION)))


func get_all_employee_entries() -> Array:
	var result = []
	for section in employees_by_section.keys():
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
			set_employee_satisfaction_value(section, employee, normalized, "debug")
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
	var definition = get_employee_position_definition(employee)
	var options = definition.get("shift_options", [])
	return options.duplicate() if options is Array else []


func set_brigadier_shift_hours(section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> Dictionary:
	if not can_change_shift(timestamp):
		return {"ok": false, "message": "Tento deň sa už nedá meniť."}
	if is_employee_resigned(section, employee_id):
		return {"ok": false, "message": "Zamestnanec už dal výpoveď."}
	if not is_brigadier_employee(section, employee_id):
		return {"ok": false, "message": "Tento zamestnanec nie je brigádnik."}
	var normalized_slot = get_brigadier_storage_slot(section, slot, hours)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	if hours <= 0.0:
		schedule.erase(key)
		evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)
		return {"ok": true, "message": ""}
	var validation = validate_brigadier_shift_hours(section, employee_id, timestamp, normalized_slot, hours)
	if not bool(validation.get("ok", false)):
		return validation
	var employee = get_employee(section, employee_id)
	var definition = get_employee_position_definition(employee)
	var min_hours = float(definition.get("min_shift_hours", BRIGADIER_MIN_SHIFT_HOURS))
	var max_hours = float(definition.get("max_shift_hours", BRIGADIER_MAX_SHIFT_HOURS))
	var monthly_limit = float(definition.get("monthly_hour_limit", BRIGADIER_MONTHLY_HOUR_LIMIT))
	var normalized_hours = round(hours) if is_reception_brigadier_shift(section, employee_id) else round(clamp(hours, min_hours, max_hours))
	var month_hours = get_employee_month_hours_excluding_key(section, employee_id, timestamp, key)
	if month_hours + normalized_hours > monthly_limit:
		return {
			"ok": false,
			"message": "Brigádnik nemôže mať viac ako " + format_hours(monthly_limit) + " hodín za mesiac."
		}
	schedule[key] = normalized_hours
	evaluate_employee_overwork_satisfaction(section, employee_id, timestamp)
	return {"ok": true, "message": ""}


func get_brigadier_storage_slot(section: String, slot: String, hours: float) -> String:
	var normalized_slot = normalize_shift_slot(section, slot)
	if section == RECEPTION_SECTION and normalized_slot == "pm" and is_equal_approx(float(hours), RECEPTION_BRIGADIER_NIGHT_HOURS):
		return NIGHT_SHIFT_SLOT
	return normalized_slot


func validate_brigadier_shift_hours(section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> Dictionary:
	if not is_reception_brigadier_shift(section, employee_id):
		return {"ok": true, "message": ""}
	var normalized_slot = normalize_shift_slot(section, slot)
	var normalized_hours = round(float(hours))
	if normalized_slot == "am":
		if normalized_hours < RECEPTION_BRIGADIER_DAY_MIN_HOURS or normalized_hours > RECEPTION_BRIGADIER_DAY_MAX_HOURS:
			return {"ok": false, "message": "Recepčný brigádnik môže mať ráno iba 4-7 hodín."}
		if get_shift_hours_slot(section, employee_id, timestamp, NIGHT_SHIFT_SLOT) > 0.0:
			return {"ok": false, "message": "Po rannej zmene nemôže nasledovať nočná v ten istý deň."}
		if get_shift_hours_slot(section, employee_id, timestamp - SECONDS_PER_DAY, NIGHT_SHIFT_SLOT) > 0.0:
			return {"ok": false, "message": "Po nočnej zmene musí mať ráno voľno."}
		return {"ok": true, "message": ""}
	if normalized_slot == "pm":
		if normalized_hours >= RECEPTION_BRIGADIER_DAY_MIN_HOURS and normalized_hours <= RECEPTION_BRIGADIER_DAY_MAX_HOURS:
			if get_shift_hours_slot(section, employee_id, timestamp, NIGHT_SHIFT_SLOT) > 0.0:
				return {"ok": false, "message": "V jednom poobednom políčku môže byť iba jedna zmena."}
			return {"ok": true, "message": ""}
		if is_equal_approx(normalized_hours, RECEPTION_BRIGADIER_NIGHT_HOURS):
			return validate_reception_brigadier_night_shift(section, employee_id, timestamp)
	if normalized_slot == NIGHT_SHIFT_SLOT and is_equal_approx(normalized_hours, RECEPTION_BRIGADIER_NIGHT_HOURS):
		return validate_reception_brigadier_night_shift(section, employee_id, timestamp)
	return {"ok": false, "message": "Recepčný brigádnik môže mať 4-7 hodín alebo nočnú 12 h zmenu iba poobede."}


func validate_reception_brigadier_night_shift(section: String, employee_id: String, timestamp: int) -> Dictionary:
	if get_shift_hours_slot(section, employee_id, timestamp, "am") > 0.0:
		return {"ok": false, "message": "Pred nočnou zmenou musí mať ráno voľno."}
	if get_shift_hours_slot(section, employee_id, timestamp, "pm") > 0.0:
		return {"ok": false, "message": "V jednom poobednom políčku môže byť iba jedna zmena."}
	if get_shift_hours_slot(section, employee_id, timestamp + SECONDS_PER_DAY, "am") > 0.0:
		return {"ok": false, "message": "Po nočnej zmene musí mať ráno voľno."}
	return {"ok": true, "message": ""}


func is_reception_brigadier_shift(section: String, employee_id: String) -> bool:
	return section == RECEPTION_SECTION and is_brigadier_employee(section, employee_id)


func can_set_brigadier_shift_hours(section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> Dictionary:
	if not can_change_shift(timestamp):
		return {"ok": false, "message": "Tento deň sa už nedá meniť."}
	if is_employee_resigned(section, employee_id):
		return {"ok": false, "message": "Zamestnanec už dal výpoveď."}
	if not is_brigadier_employee(section, employee_id):
		return {"ok": false, "message": "Tento zamestnanec nie je brigádnik."}
	var normalized_slot = get_brigadier_storage_slot(section, slot, hours)
	if float(hours) <= 0.0:
		return {"ok": true, "message": ""}
	var validation = validate_brigadier_shift_hours(section, employee_id, timestamp, normalized_slot, hours)
	if not bool(validation.get("ok", false)):
		return validation
	var employee = get_employee(section, employee_id)
	var definition = get_employee_position_definition(employee)
	var monthly_limit = float(definition.get("monthly_hour_limit", BRIGADIER_MONTHLY_HOUR_LIMIT))
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	var normalized_hours = round(float(hours))
	var month_hours = get_employee_month_hours_excluding_key(section, employee_id, timestamp, key)
	if month_hours + normalized_hours > monthly_limit:
		return {"ok": false, "message": "Brigádnik nemôže mať viac ako " + format_hours(monthly_limit) + " hodín za mesiac."}
	return {"ok": true, "message": ""}


func get_brigadier_available_hours_for_shift(section: String, employee_id: String, timestamp: int, slot: String) -> float:
	if not is_brigadier_employee(section, employee_id):
		return 0.0
	var normalized_slot = normalize_shift_slot(section, slot)
	var key = get_schedule_key(section, employee_id, timestamp, normalized_slot)
	var month_hours = get_employee_month_hours_excluding_key(section, employee_id, timestamp, key)
	var employee = get_employee(section, employee_id)
	var definition = get_employee_position_definition(employee)
	var monthly_limit = float(definition.get("monthly_hour_limit", BRIGADIER_MONTHLY_HOUR_LIMIT))
	return max(monthly_limit - month_hours, 0.0)


func evaluate_employee_overwork_satisfaction(section: String, employee_id: String, reference_timestamp: int):
	if reference_timestamp > Datum.get_timestamp():
		return
	if not is_employee_active_on_date(section, employee_id, reference_timestamp):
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
	apply_employee_satisfaction_delta(section, employee_id, -OVERWORK_SATISFACTION_PENALTY, "prepracovanie " + day_key)
	print("zamestnanci debug: prepracovanie ", str(employee.get("name", "")), " ", day_key, " -", "%.1f" % OVERWORK_SATISFACTION_PENALTY, " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func evaluate_all_employee_overwork_for_day(reference_timestamp: int):
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		evaluate_employee_overwork_satisfaction(section, str(employee.get("id", "")), reference_timestamp)


func evaluate_all_employee_daily_satisfaction_for_day(reference_timestamp: int, resignation_chance_multiplier = 1.0, prevent_resignations = false) -> Dictionary:
	var summary = {
		"resigned": [],
		"prevented": [],
		"checked": 0
	}
	for entry in get_all_employee_entries():
		var section = str(entry.get("section", ""))
		var employee = entry.get("employee", {})
		var employee_id = str(employee.get("id", ""))
		evaluate_employee_overwork_satisfaction(section, employee_id, reference_timestamp)
		evaluate_employee_missed_time_off_satisfaction(section, employee_id, reference_timestamp)
		var resignation = evaluate_employee_resignation_chance_for_day(section, employee_id, reference_timestamp, float(resignation_chance_multiplier), bool(prevent_resignations))
		if bool(resignation.get("checked", false)):
			summary["checked"] = int(summary.get("checked", 0)) + 1
		if bool(resignation.get("resigned", false)):
			summary["resigned"].append(resignation)
		elif bool(resignation.get("prevented", false)):
			summary["prevented"].append(resignation)
	return summary


func evaluate_employee_resignation_chance_for_day(section: String, employee_id: String, reference_timestamp: int, chance_multiplier = 1.0, prevent_resignations = false) -> Dictionary:
	if not is_employee_active_on_date(section, employee_id, reference_timestamp):
		return {"checked": false, "resigned": false, "prevented": false}
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"checked": false, "resigned": false, "prevented": false}
	var base_chance = get_employee_resignation_base_chance(employee)
	if base_chance <= 0.0:
		return {"checked": false, "resigned": false, "prevented": false}
	var result = {
		"checked": true,
		"resigned": false,
		"prevented": false,
		"section": section,
		"employee_id": employee_id,
		"name": str(employee.get("name", "")),
		"position": str(employee.get("position", "")),
		"satisfaction": get_employee_satisfaction_score(employee),
		"base_chance": base_chance,
		"final_chance": clamp(base_chance * float(chance_multiplier), 0.0, 1.0)
	}
	if bool(prevent_resignations):
		result["prevented"] = true
		print("zamestnanci debug: výpoveď pre nespokojnosť zabránená: ", result["name"], " (", format_satisfaction(float(result["satisfaction"])), "/5)")
		return result
	if randf() <= float(result["final_chance"]):
		fire_employee(section, employee_id)
		result["resigned"] = true
		print("zamestnanci debug: výpoveď pre nespokojnosť: ", result["name"], " (", format_satisfaction(float(result["satisfaction"])), "/5, šanca ", "%.1f" % (float(result["final_chance"]) * 100.0), "%)")
	return result


func get_employee_resignation_base_chance(employee: Dictionary) -> float:
	var score = get_employee_satisfaction_score(employee)
	if score <= 1.0:
		return RESIGNATION_CHANCE_10
	if score <= 1.1:
		return RESIGNATION_CHANCE_11
	if score <= 1.2:
		return RESIGNATION_CHANCE_12
	if score <= 1.3:
		return RESIGNATION_CHANCE_13
	if score <= 1.4:
		return RESIGNATION_CHANCE_14
	return 0.0


func evaluate_employee_missed_time_off_satisfaction(section: String, employee_id: String, reference_timestamp: int):
	if not is_employee_active_on_date(section, employee_id, reference_timestamp):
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
	apply_employee_satisfaction_delta(section, employee_id, -MISSED_TIME_OFF_SATISFACTION_PENALTY, "nesplnené voľno " + day_key)
	print("zamestnanci debug: nesplnené voľno ", str(employee.get("name", "")), " ", day_key, " -", "%.1f" % MISSED_TIME_OFF_SATISFACTION_PENALTY, " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func get_employee_overwork_violations(section: String, employee_id: String, reference_timestamp: int) -> Array:
	var violations = []
	if get_employee_hours_in_last_days(section, employee_id, reference_timestamp, 14) > OVERWORK_14_DAY_LIMIT:
		violations.append("hours_14_days")
	if get_employee_hours_in_last_days(section, employee_id, reference_timestamp, 4) > OVERWORK_4_DAY_LIMIT:
		violations.append("hours_4_days")
	if get_employee_consecutive_work_days_until(section, employee_id, reference_timestamp) >= OVERWORK_CONSECUTIVE_DAY_LIMIT:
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


func get_employee_consecutive_work_days_until(section: String, employee_id: String, reference_timestamp: int) -> int:
	if get_shift_hours(section, employee_id, reference_timestamp) <= 0.0:
		return 0
	var total = 1
	var current = reference_timestamp - SECONDS_PER_DAY
	while get_shift_hours(section, employee_id, current) > 0.0:
		total += 1
		current -= SECONDS_PER_DAY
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
	var normalized_slot = normalize_shift_slot(section, str(slot))
	var employee = get_employee(section, employee_id)
	if section == RECEPTION_SECTION and is_brigadier(employee) and normalized_slot == "pm":
		var night_hours = get_shift_hours_slot(section, employee_id, timestamp, NIGHT_SHIFT_SLOT)
		if night_hours > 0.0:
			return NIGHT_SHIFT_DISPLAY_PREFIX + format_hours(night_hours)
	var hours = get_shift_hours_slot(section, employee_id, timestamp, normalized_slot) if is_half_day_section(section) else get_shift_hours(section, employee_id, timestamp)
	if hours > 0.0:
		if section == RECEPTION_SECTION and ["nočný recepčný", "nočná recepčná"].has(str(employee.get("position", ""))):
			return NIGHT_SHIFT_DISPLAY_PREFIX + format_hours(hours)
		if section == RECEPTION_SECTION and normalized_slot == NIGHT_SHIFT_SLOT:
			return NIGHT_SHIFT_DISPLAY_PREFIX + format_hours(hours)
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
	var departments = get_departments_manager()
	if departments != null and departments.has_method("is_half_day_section"):
		return bool(departments.is_half_day_section(section))
	return false


func get_default_shift_hours(section: String, slot = "") -> float:
	if str(slot) == NIGHT_SHIFT_SLOT:
		return NIGHT_SHIFT_HOURS
	if is_half_day_section(section) and str(slot) != "day":
		return HALF_DAY_SHIFT_HOURS
	return DEFAULT_SHIFT_HOURS


func get_employee_default_shift_hours(section: String, employee_id: String, slot = "") -> float:
	var employee = get_employee(section, employee_id)
	var definition = get_employee_position_definition(employee)
	var slot_hours = definition.get("slot_hours", {})
	if slot_hours is Dictionary and slot_hours.has(str(slot)):
		return float(slot_hours[str(slot)])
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
	return max(get_employee_month_work_fund_hours(section, employee_id, year, month) + get_employee_carried_fund_adjustment_hours(section, employee_id), 0.0)


func get_employee_month_work_fund_hours(section: String, employee_id: String, year: int, month: int) -> float:
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		if not is_employee_active_on_date(section, employee_id, timestamp):
			continue
		var d = Time.get_datetime_dict_from_unix_time(timestamp)
		var weekday = int(d["weekday"])
		if weekday >= 1 and weekday <= 5 and not is_holiday(timestamp):
			total += DEFAULT_SHIFT_HOURS
	return total


func is_employee_partial_employment_month(section: String, employee_id: String, year: int, month: int) -> bool:
	return is_employee_hire_month(section, employee_id, year, month) or is_employee_termination_month(section, employee_id, year, month)


func is_employee_hire_month(section: String, employee_id: String, year: int, month: int) -> bool:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return false
	var month_start = create_date(year, month, 1)
	var next_month_start = shift_months_timestamp(month_start, 1)
	var hired_since = int(employee.get("hired_since_timestamp", 0))
	return hired_since > month_start and hired_since < next_month_start


func is_employee_termination_month(section: String, employee_id: String, year: int, month: int) -> bool:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return false
	var month_start = create_date(year, month, 1)
	var next_month_start = shift_months_timestamp(month_start, 1)
	var end_timestamp = int(employee.get("employment_end_timestamp", 0))
	return end_timestamp > month_start and end_timestamp <= next_month_start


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
		if not is_employee_active_on_date(section, employee_id, timestamp):
			continue
		total += get_shift_hours(section, employee_id, timestamp)
	return total


func get_employee_month_paid_vacation_hours(section: String, employee_id: String, year: int, month: int) -> float:
	if is_brigadier_employee(section, employee_id):
		return 0.0
	var total = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		if not is_employee_active_on_date(section, employee_id, timestamp):
			continue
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
	lines.append("očakávaná mzda za tento mesiac: " + format_money(get_employee_expected_salary_for_month(section, employee_id, year, month)))
	if not is_brigadier(employee):
		lines.append(get_employee_personal_fund_tooltip_line(section, employee_id, year, month))
	lines.append("mzda minulý mesiac: " + format_money(last_salary))
	lines.append("predpokladaná mzda za aktuálny mesiac: " + format_money(float(current_summary.get("total", 0.0))))
	var current_bonus = get_employee_month_bonus(section, employee_id, year, month)
	if current_bonus > 0.0:
		lines.append("prémia tento mesiac: " + format_money(current_bonus))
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


func format_date_text(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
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
	var base_fund = get_employee_month_work_fund_hours(section, employee_id, year, month)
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
		if salary <= 0.0:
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


func purge_employees_after_month_close(current_date: int) -> int:
	var removed = 0
	for section in employees_by_section.keys():
		var employees = employees_by_section[section]
		for i in range(employees.size() - 1, -1, -1):
			var employee = employees[i]
			var end_timestamp = int(employee.get("employment_end_timestamp", 0))
			if end_timestamp > 0 and end_timestamp <= current_date:
				clear_employee_runtime_data(section, str(employee.get("id", "")))
				employees.remove_at(i)
				removed += 1
	if removed > 0:
		print("zamestnanci debug: trvalo vymazaní zamestnanci po uzávierke mesiaca: ", removed)
	return removed


func clear_employee_runtime_data(section: String, employee_id: String):
	var state_key = get_employee_state_key(section, employee_id)
	employee_balance_state.erase(state_key)
	employee_overwork_state.erase(state_key)
	employee_time_off_penalty_state.erase(state_key)
	employee_year_state.erase(state_key)
	for key in schedule.keys().duplicate():
		var parts = str(key).split("|")
		if parts.size() >= 2 and str(parts[0]) == section and str(parts[1]) == employee_id:
			schedule.erase(key)
	for key in time_off_requests.keys().duplicate():
		var parts = str(key).split("|")
		if parts.size() >= 2 and str(parts[0]) == section and str(parts[1]) == employee_id:
			time_off_requests.erase(key)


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
		var expected_salary = get_employee_expected_salary_for_month(section, employee_id, year, int(employee_summary.get("month", summary.get("month", 1))))
		var delta = get_salary_satisfaction_delta(salary, expected_salary)
		employee_summary["expected_salary"] = round_money(expected_salary)
		employee_summary["satisfaction_delta"] = delta
		employee_summary["satisfaction_before"] = get_employee_satisfaction_score(employee)
		if is_equal_approx(delta, 0.0):
			employee_summary["satisfaction_after"] = get_employee_satisfaction_score(employee)
			continue
		apply_employee_satisfaction_delta(section, employee_id, delta, "mzda")
		employee_summary["satisfaction_after"] = get_employee_satisfaction_score(employee)
		print("zamestnanci debug: spokojnosť ", str(employee.get("name", "")), " ", format_signed_satisfaction(delta), " -> ", format_satisfaction(get_employee_satisfaction_score(employee)))


func apply_director_hotel_rating_change(old_rating: float, new_rating: float) -> Dictionary:
	var old_value = clamp(float(old_rating), 1.0, 5.0)
	var new_value = clamp(float(new_rating), 1.0, 5.0)
	current_hotel_rating = new_value
	if is_equal_approx(old_value, new_value):
		return {"changed": false, "delta": 0.0, "directors": []}
	var delta = round((new_value - old_value) * 10.0) / 10.0 if new_value > old_value else DIRECTOR_HOTEL_RATING_DROP_DELTA
	var result = apply_director_hotel_rating_delta(delta, old_value, new_value)
	result["delta"] = delta
	return result


func apply_director_hotel_rating_delta(delta: float, old_value: float, new_value: float) -> Dictionary:
	var changed = []
	var immune = []
	var reason = "hodnotenie hotela " + format_satisfaction(old_value) + " -> " + format_satisfaction(new_value)
	for employee in get_employees(OPERATIONS_SECTION):
		if bool(employee.get("resigned", false)):
			continue
		if str(employee.get("position", "")) != DIRECTOR_POSITION:
			continue
		if is_director_rating_immune(employee):
			immune.append({
				"employee_id": str(employee.get("id", "")),
				"name": str(employee.get("name", ""))
			})
			continue
		var before = get_employee_satisfaction_score(employee)
		apply_employee_satisfaction_delta(OPERATIONS_SECTION, str(employee.get("id", "")), delta, reason)
		var after = get_employee_satisfaction_score(employee)
		changed.append({
			"employee_id": str(employee.get("id", "")),
			"name": str(employee.get("name", "")),
			"before": before,
			"after": after,
			"delta": delta,
			"reason": reason
		})
		print("zamestnanci debug: spokojnosť riaditeľa ", str(employee.get("name", "")), " ", format_signed_satisfaction(delta), " -> ", format_satisfaction(after), " (", reason, ")")
	if not immune.is_empty():
		print("zamestnanci debug: hodnotenie hotela ignorované pre riaditeľov v prvom mesiaci: ", immune.size())
	return {"changed": not changed.is_empty(), "directors": changed, "immune_directors": immune}


func is_director_rating_immune(employee: Dictionary) -> bool:
	var hired_since = int(employee.get("hired_since_timestamp", 0))
	if hired_since <= 0:
		return false
	var immunity_end = shift_months_timestamp(hired_since, DIRECTOR_RATING_IMMUNITY_MONTHS)
	return Datum.get_timestamp() < immunity_end


func apply_director_month_profit_satisfaction(finance_month_data: Dictionary) -> Dictionary:
	if finance_month_data.is_empty():
		return {"changed": false, "delta": 0.0, "directors": []}
	var year = int(finance_month_data.get("year", 0))
	var month = int(finance_month_data.get("month", 0))
	var key = get_month_key(year, month)
	if director_profit_satisfaction_months.has(key):
		return director_profit_satisfaction_months[key]
	var net_profit = float(finance_month_data.get("net_profit", 0.0))
	var opening_balance = max(abs(float(finance_month_data.get("opening_balance", 0.0))), 1.0)
	var ratio = net_profit / opening_balance
	var delta = get_director_profit_satisfaction_delta(ratio)
	var changed_directors = apply_director_satisfaction_delta(delta, "mesačný zisk " + format_money(net_profit) + " (" + "%.1f" % (ratio * 100.0) + "%)")
	var result = {
		"changed": not changed_directors.is_empty(),
		"delta": delta,
		"ratio": ratio,
		"net_profit": net_profit,
		"opening_balance": opening_balance,
		"directors": changed_directors
	}
	director_profit_satisfaction_months[key] = result
	return result


func get_director_profit_satisfaction_delta(ratio: float) -> float:
	if ratio <= 0.0:
		if ratio >= -0.05:
			return -0.1
		if ratio >= -0.10:
			return -0.3
		return -0.5
	if ratio <= 0.05:
		return 0.1
	if ratio <= 0.10:
		return 0.2
	return 0.3


func apply_director_satisfaction_delta(delta: float, reason: String) -> Array:
	var changed = []
	if is_equal_approx(delta, 0.0):
		return changed
	for employee in get_employees(OPERATIONS_SECTION):
		if bool(employee.get("resigned", false)):
			continue
		if str(employee.get("position", "")) != DIRECTOR_POSITION:
			continue
		var before = get_employee_satisfaction_score(employee)
		apply_employee_satisfaction_delta(OPERATIONS_SECTION, str(employee.get("id", "")), delta, reason)
		var after = get_employee_satisfaction_score(employee)
		changed.append({
			"employee_id": str(employee.get("id", "")),
			"name": str(employee.get("name", "")),
			"before": before,
			"after": after,
			"delta": delta,
			"reason": reason
		})
		print("zamestnanci debug: spokojnosť riaditeľa ", str(employee.get("name", "")), " ", format_signed_satisfaction(delta), " -> ", format_satisfaction(after), " (", reason, ")")
	return changed


func get_employee_expected_salary(employee: Dictionary, year: int) -> float:
	if is_brigadier(employee):
		return round_money(get_brigadier_default_hourly_wage(year) * BRIGADIER_EXPECTED_MONTHLY_HOURS * BRIGADIER_EXPECTED_WAGE_BONUS)
	var category = get_employee_salary_category(employee)
	var base_salary = float(EXPECTED_SALARY_BY_CATEGORY.get(category, EXPECTED_SALARY_BY_CATEGORY[1]))
	var year_offset = max(year - EXPECTED_SALARY_BASE_YEAR, 0)
	return round_money(base_salary * pow(EXPECTED_SALARY_YEARLY_GROWTH, year_offset))


func get_employee_expected_salary_for_month(section: String, employee_id: String, year: int, month: int) -> float:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return 0.0
	var full_expected_salary = get_employee_expected_salary(employee, year)
	if is_brigadier(employee):
		return round_money(full_expected_salary * get_employee_active_month_ratio(section, employee_id, year, month))
	var full_fund = get_month_work_fund_hours(year, month)
	if full_fund <= 0.0:
		return full_expected_salary
	var personal_work_fund = get_employee_month_work_fund_hours(section, employee_id, year, month)
	return round_money(full_expected_salary * clamp(personal_work_fund / full_fund, 0.0, 1.0))


func get_employee_active_month_ratio(section: String, employee_id: String, year: int, month: int) -> float:
	var days_in_month = get_days_in_month(year, month)
	if days_in_month <= 0:
		return 1.0
	var active_days = 0
	for day in range(1, days_in_month + 1):
		if is_employee_active_on_date(section, employee_id, create_date(year, month, day)):
			active_days += 1
	return clamp(float(active_days) / float(days_in_month), 0.0, 1.0)


func get_employee_recommended_hourly_wage(section: String, employee_id: String, year = -1) -> float:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return 0.0
	return get_recommended_hourly_wage_for_employee(employee, resolve_salary_year(year))


func get_recommended_hourly_wage_for_employee(employee: Dictionary, year: int) -> float:
	if is_brigadier(employee):
		return get_brigadier_default_hourly_wage(year)
	return round_money(get_employee_expected_salary(employee, year) / 167.0)


func get_brigadier_default_hourly_wage(year: int) -> float:
	var year_offset = max(year - EXPECTED_SALARY_BASE_YEAR, 0)
	return round_money(BRIGADIER_DEFAULT_HOURLY_WAGE_BASE * pow(EXPECTED_SALARY_YEARLY_GROWTH, year_offset))


func resolve_salary_year(year = -1) -> int:
	var target_year = int(year)
	if target_year < 0:
		target_year = int(Datum.get_date_dict()["year"])
	return target_year


func get_employee_salary_category(employee: Dictionary) -> int:
	return get_position_salary_category(str(employee.get("position", "")))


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


func apply_employee_satisfaction_delta(section: String, employee_id: String, delta: float, reason = "") -> Dictionary:
	var employee = get_employee(section, employee_id)
	if employee.is_empty():
		return {"changed": false, "before": 0.0, "after": 0.0}
	var before = get_employee_satisfaction_score(employee)
	set_employee_satisfaction_value(section, employee, before + float(delta), str(reason))
	var after = get_employee_satisfaction_score(employee)
	return {"changed": not is_equal_approx(before, after), "before": before, "after": after}


func set_employee_satisfaction_value(section: String, employee: Dictionary, value: float, reason = ""):
	var before = get_employee_satisfaction_score(employee)
	var after = round_satisfaction(float(value))
	if should_apply_director_high_rating_satisfaction_floor(section, employee):
		after = max(after, DIRECTOR_HIGH_RATING_SATISFACTION_FLOOR)
	employee["satisfaction"] = after
	check_director_resignation_threshold(section, employee, before, after, str(reason))


func should_apply_director_high_rating_satisfaction_floor(section: String, employee: Dictionary) -> bool:
	if section != OPERATIONS_SECTION:
		return false
	if str(employee.get("position", "")) != DIRECTOR_POSITION:
		return false
	return current_hotel_rating >= DIRECTOR_HIGH_RATING_FLOOR_RATING


func check_director_resignation_threshold(section: String, employee: Dictionary, before: float, after: float, reason: String):
	if section != OPERATIONS_SECTION:
		return
	if str(employee.get("position", "")) != DIRECTOR_POSITION:
		return
	if bool(employee.get("resigned", false)):
		return
	if before <= DIRECTOR_RESIGNATION_SATISFACTION_LIMIT:
		return
	if after > DIRECTOR_RESIGNATION_SATISFACTION_LIMIT:
		return
	var employee_id = str(employee.get("id", ""))
	fire_employee(section, employee_id)
	print("zamestnanci debug: riaditeľ ", str(employee.get("name", "")), " dal výpoveď pre spokojnosť ", format_satisfaction(after), "/5 (", reason, ")")


func apply_staff_satisfaction_delta_after_director_resignation(director_id: String, delta: float) -> Array:
	var affected = []
	for section in employees_by_section.keys():
		for employee in employees_by_section[section]:
			var employee_id = str(employee.get("id", ""))
			if section == OPERATIONS_SECTION and employee_id == director_id:
				continue
			if not is_employee_dictionary_active_on_date(employee, Datum.get_timestamp()):
				continue
			var before = get_employee_satisfaction_score(employee)
			employee["satisfaction"] = round_satisfaction(before + float(delta))
			var after = get_employee_satisfaction_score(employee)
			affected.append({
				"section": section,
				"employee_id": employee_id,
				"name": str(employee.get("name", "")),
				"before": before,
				"after": after,
				"delta": delta
			})
	print("zamestnanci debug: výpoveď riaditeľa znížila spokojnosť zamestnancov o ", format_signed_satisfaction(delta), ", počet: ", affected.size())
	return affected


func calculate_employee_month_salary(section: String, employee: Dictionary, year: int, month: int, mutate_balances: bool) -> Dictionary:
	var employee_id = str(employee.get("id", ""))
	var wage = float(employee.get("wage", 0.0))
	var bonus_pay = get_employee_month_bonus(section, employee_id, year, month)
	if is_brigadier(employee):
		var brigadier_pay = calculate_employee_scheduled_pay(section, employee_id, wage, year, month, -1.0)
		var brigadier_total = round_money(brigadier_pay + bonus_pay)
		return {
			"section": section,
			"employee_id": employee_id,
			"name": str(employee.get("name", "")),
			"regular_pay": round_money(brigadier_pay),
			"settlement_pay": 0.0,
			"bonus_pay": round_money(bonus_pay),
			"total": brigadier_total,
			"balance": 0.0
		}
	var fund = get_employee_personal_month_fund_hours(section, employee_id, year, month)
	var scheduled_hours = get_employee_month_scheduled_hours(section, employee_id, year, month)
	var vacation_hours = get_employee_month_paid_vacation_hours(section, employee_id, year, month)
	var counted_hours = scheduled_hours + vacation_hours
	var balance = counted_hours - fund
	if is_employee_termination_month(section, employee_id, year, month):
		var termination_regular_pay = calculate_employee_scheduled_pay(section, employee_id, wage, year, month, -1.0) + vacation_hours * wage
		var termination_total = round_money(termination_regular_pay + bonus_pay)
		return {
			"section": section,
			"employee_id": employee_id,
			"name": str(employee.get("name", "")),
			"regular_pay": round_money(termination_regular_pay),
			"settlement_pay": 0.0,
			"bonus_pay": round_money(bonus_pay),
			"total": termination_total,
			"balance": balance,
			"partial_month": true,
			"termination_month": true
		}
	var paid_cap = fund if balance > 0.0 else -1.0
	var regular_pay = calculate_employee_scheduled_pay(section, employee_id, wage, year, month, paid_cap)
	var paid_hours_from_schedule = min(max(paid_cap, 0.0), scheduled_hours) if paid_cap >= 0.0 else scheduled_hours
	var remaining_paid_cap = max(paid_cap - paid_hours_from_schedule, 0.0) if paid_cap >= 0.0 else vacation_hours
	var paid_vacation_hours = min(vacation_hours, remaining_paid_cap) if paid_cap >= 0.0 else vacation_hours
	regular_pay += paid_vacation_hours * wage
	var settlement_pay = update_employee_balance_state(section, employee_id, balance, wage, mutate_balances)
	var total = round_money(regular_pay + settlement_pay + bonus_pay)
	return {
		"section": section,
		"employee_id": employee_id,
		"name": str(employee.get("name", "")),
		"regular_pay": round_money(regular_pay),
		"settlement_pay": round_money(settlement_pay),
		"bonus_pay": round_money(bonus_pay),
		"total": total,
		"balance": balance
	}


func calculate_employee_scheduled_pay(section: String, employee_id: String, wage: float, year: int, month: int, paid_hour_cap: float) -> float:
	var total = 0.0
	var paid_hours = 0.0
	for day in range(1, get_days_in_month(year, month) + 1):
		var timestamp = create_date(year, month, day)
		if not is_employee_active_on_date(section, employee_id, timestamp):
			continue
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


func get_section_scheduled_hours_for_day(section: String, timestamp: int) -> float:
	var total = 0.0
	for employee in get_employees(section):
		var employee_id = str(employee.get("id", ""))
		if not is_employee_active_on_date(section, employee_id, timestamp):
			continue
		total += get_shift_hours(section, employee_id, timestamp)
	return total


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
