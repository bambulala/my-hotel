extends Node

const SECTION_ID = "Kuchyňa"
const DEFAULT_COOK_BREAKFAST_MINUTES = 30.0
const DEFAULT_COOK_DINNER_MINUTES = 50.0
const DEFAULT_COOK_BREAKFAST_SPEED_COEFFICIENT = 1.0
const DEFAULT_COOK_DINNER_SPEED_COEFFICIENT = 1.0
const DEFAULT_HELPER_BREAKFAST_MINUTES = 20.0
const DEFAULT_HELPER_DINNER_MINUTES = 40.0
const DEFAULT_HELPER_BREAKFAST_SPEED_COEFFICIENT = 1.0
const DEFAULT_HELPER_DINNER_SPEED_COEFFICIENT = 1.0
const MIN_MEAL_WORKLOAD_MINUTES = 0.0
const COOK_WORKLOAD_POSITIONS = ["šéfkuchár", "kuchár", "brigádnik kuchyne"]
const HELPER_WORKLOAD_POSITIONS = ["pomocná sila", "brigádnik pomocnej sily"]
const MEAL_UPGRADE_MAX_LEVEL = 12
const MEAL_UPGRADE_COST = 1000.0

var oddelenia = null
var zamestnanci = null
var reservations = []
var breakfast_upgrade_level = 0
var dinner_upgrade_level = 0
var cook_breakfast_minutes = DEFAULT_COOK_BREAKFAST_MINUTES
var cook_dinner_minutes = DEFAULT_COOK_DINNER_MINUTES
var cook_breakfast_speed_coefficient = DEFAULT_COOK_BREAKFAST_SPEED_COEFFICIENT
var cook_dinner_speed_coefficient = DEFAULT_COOK_DINNER_SPEED_COEFFICIENT
var helper_breakfast_minutes = DEFAULT_HELPER_BREAKFAST_MINUTES
var helper_dinner_minutes = DEFAULT_HELPER_DINNER_MINUTES
var helper_breakfast_speed_coefficient = DEFAULT_HELPER_BREAKFAST_SPEED_COEFFICIENT
var helper_dinner_speed_coefficient = DEFAULT_HELPER_DINNER_SPEED_COEFFICIENT


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func get_meal_upgrade_level(meal_id: String) -> int:
	if meal_id == "dinner":
		return dinner_upgrade_level
	return breakfast_upgrade_level


func get_upgrade_options() -> Array:
	return [
		build_meal_upgrade_option("breakfast", "UPG RAŇAJKY"),
		build_meal_upgrade_option("dinner", "UPG VEČERE")
	]


func build_meal_upgrade_option(meal_id: String, title: String) -> Dictionary:
	var level = get_meal_upgrade_level(meal_id)
	if level >= MEAL_UPGRADE_MAX_LEVEL:
		return {
			"id": meal_id,
			"title": title + " MAX",
			"price": 0.0,
			"level": level,
			"maxed": true
		}
	return {
		"id": meal_id,
		"title": title + " " + str(level + 1),
		"price": MEAL_UPGRADE_COST,
		"level": level,
		"maxed": false
	}


func buy_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	var meal_id = str(upgrade_id)
	if not ["breakfast", "dinner"].has(meal_id):
		return {"ok": false, "message": "Vylepšenie kuchyne sa nenašlo."}
	if get_meal_upgrade_level(meal_id) >= MEAL_UPGRADE_MAX_LEVEL:
		return {"ok": false, "message": "Vylepšenie je už na maxime."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	var upgrade_title = "UPG VEČERE" if meal_id == "dinner" else "UPG RAŇAJKY"
	upgrade_title += " " + str(get_meal_upgrade_level(meal_id) + 1)
	if not bool(finance_manager.pay_investment(MEAL_UPGRADE_COST, "Vylepšenie kuchyne: " + upgrade_title)):
		return {"ok": false, "message": "Nedostatok peňazí."}
	if meal_id == "dinner":
		dinner_upgrade_level += 1
	else:
		breakfast_upgrade_level += 1
	return {"ok": true, "message": ""}


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_daily_aggregate(timestamp: int) -> Dictionary:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_daily_reservation_aggregate"):
		return source.get_daily_reservation_aggregate(timestamp)
	return {}


func get_meal_counts(timestamp: int) -> Dictionary:
	var aggregate = get_daily_aggregate(timestamp)
	if not aggregate.is_empty():
		return {"breakfast": int(aggregate.get("breakfast", 0)), "dinner": int(aggregate.get("dinner", 0))}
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


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room))
	return result


func get_workload_status(timestamp: int) -> Dictionary:
	var cook = get_workload_row_status(timestamp, "cook")
	var helper = get_workload_row_status(timestamp, "helper")
	var messages = []
	if not bool(cook.get("covered", true)):
		messages.append("Kuchyňa - kuchári: chýba " + format_hours(float(cook.get("remaining", 0.0))))
	if not bool(helper.get("covered", true)):
		messages.append("Kuchyňa - pomocná sila: chýba " + format_hours(float(helper.get("remaining", 0.0))))
	return {
		"text": "",
		"remaining": float(cook.get("remaining", 0.0)) + float(helper.get("remaining", 0.0)),
		"covered": bool(cook.get("covered", true)) and bool(helper.get("covered", true)),
		"needed": float(cook.get("needed", 0.0)) + float(helper.get("needed", 0.0)),
		"scheduled": float(cook.get("scheduled", 0.0)) + float(helper.get("scheduled", 0.0)),
		"rows": {
			"cook": cook,
			"helper": helper
		},
		"messages": messages
	}


func get_workload_row_status(timestamp: int, row_type: String) -> Dictionary:
	var counts = get_meal_counts(timestamp)
	var breakfast = int(counts.get("breakfast", 0))
	var dinner = int(counts.get("dinner", 0))
	var needed = get_needed_hours_for_row(row_type, breakfast, dinner)
	var scheduled = get_scheduled_hours_for_row(timestamp, row_type)
	var remaining = max(needed - scheduled, 0.0)
	var covered = remaining <= 0.001
	return {
		"text": "ok" if covered else format_hours(remaining),
		"remaining": remaining,
		"covered": covered,
		"needed": needed,
		"scheduled": scheduled,
		"breakfast": breakfast,
		"dinner": dinner,
		"tooltip": get_workload_tooltip(row_type, needed, scheduled),
		"text_color": Color(0.0, 0.42, 0.08) if covered else Color.BLACK
	}


func get_needed_hours_for_row(row_type: String, breakfast: int, dinner: int) -> float:
	if row_type == "helper":
		return get_helper_needed_hours(breakfast, dinner)
	return get_cook_needed_hours(breakfast, dinner)


func get_cook_needed_hours(breakfast: int, dinner: int) -> float:
	return calculate_scaled_meal_time_hours(float(breakfast), cook_breakfast_minutes, cook_breakfast_speed_coefficient) + calculate_scaled_meal_time_hours(float(dinner), cook_dinner_minutes, cook_dinner_speed_coefficient)


func get_helper_needed_hours(breakfast: int, dinner: int) -> float:
	return calculate_scaled_meal_time_hours(float(breakfast), helper_breakfast_minutes, helper_breakfast_speed_coefficient) + calculate_scaled_meal_time_hours(float(dinner), helper_dinner_minutes, helper_dinner_speed_coefficient)


func calculate_scaled_meal_time_hours(meal_count: float, base_minutes: float, speed_coefficient: float) -> float:
	if meal_count <= 0.0:
		return 0.0
	var safe_speed = max(speed_coefficient, 0.01)
	return (clamp_workload_minutes(base_minutes) * pow(meal_count, 0.9) / safe_speed) / 60.0


func get_scheduled_hours_for_row(timestamp: int, row_type: String) -> float:
	var positions = HELPER_WORKLOAD_POSITIONS if row_type == "helper" else COOK_WORKLOAD_POSITIONS
	return get_scheduled_hours_for_positions(timestamp, positions)


func get_scheduled_hours_for_positions(timestamp: int, positions: Array) -> float:
	if zamestnanci == null:
		return 0.0
	var total = 0.0
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if not positions.has(str(employee.get("position", ""))):
			continue
		total += float(zamestnanci.get_shift_hours(SECTION_ID, employee_id, timestamp))
	return total


func get_workload_tooltip(row_type: String, needed: float, scheduled: float) -> String:
	var label = "pomocná sila" if row_type == "helper" else "kuchári"
	return label + ": potrebné " + format_hours(needed) + ", naplánované " + format_hours(scheduled)


func format_hours(hours: float) -> String:
	if zamestnanci != null and zamestnanci.has_method("format_workload_hours"):
		return str(zamestnanci.format_workload_hours(hours))
	if zamestnanci != null and zamestnanci.has_method("format_hours"):
		return str(zamestnanci.format_hours(hours))
	var rounded = round(hours * 10.0) / 10.0
	if hours > 0.0 and rounded <= 0.0:
		rounded = 0.1
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func clamp_workload_minutes(value: float) -> float:
	return max(value, MIN_MEAL_WORKLOAD_MINUTES)

func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"cook_breakfast_minutes_set":
			cook_breakfast_minutes = clamp_workload_minutes(value)
		"cook_breakfast_minutes_delta":
			cook_breakfast_minutes = clamp_workload_minutes(cook_breakfast_minutes + value)
		"cook_breakfast_minutes_multiplier":
			cook_breakfast_minutes = clamp_workload_minutes(cook_breakfast_minutes * value)
		"cook_dinner_minutes_set":
			cook_dinner_minutes = clamp_workload_minutes(value)
		"cook_dinner_minutes_delta":
			cook_dinner_minutes = clamp_workload_minutes(cook_dinner_minutes + value)
		"cook_dinner_minutes_multiplier":
			cook_dinner_minutes = clamp_workload_minutes(cook_dinner_minutes * value)
		"cook_breakfast_speed_set":
			cook_breakfast_speed_coefficient = max(value, 0.01)
		"cook_breakfast_speed_delta":
			cook_breakfast_speed_coefficient = max(cook_breakfast_speed_coefficient + value, 0.01)
		"cook_breakfast_speed_multiplier":
			cook_breakfast_speed_coefficient = max(cook_breakfast_speed_coefficient * value, 0.01)
		"cook_dinner_speed_set":
			cook_dinner_speed_coefficient = max(value, 0.01)
		"cook_dinner_speed_delta":
			cook_dinner_speed_coefficient = max(cook_dinner_speed_coefficient + value, 0.01)
		"cook_dinner_speed_multiplier":
			cook_dinner_speed_coefficient = max(cook_dinner_speed_coefficient * value, 0.01)
		"helper_breakfast_minutes_set":
			helper_breakfast_minutes = clamp_workload_minutes(value)
		"helper_breakfast_minutes_delta":
			helper_breakfast_minutes = clamp_workload_minutes(helper_breakfast_minutes + value)
		"helper_breakfast_minutes_multiplier":
			helper_breakfast_minutes = clamp_workload_minutes(helper_breakfast_minutes * value)
		"helper_dinner_minutes_set":
			helper_dinner_minutes = clamp_workload_minutes(value)
		"helper_dinner_minutes_delta":
			helper_dinner_minutes = clamp_workload_minutes(helper_dinner_minutes + value)
		"helper_dinner_minutes_multiplier":
			helper_dinner_minutes = clamp_workload_minutes(helper_dinner_minutes * value)
		"helper_breakfast_speed_set":
			helper_breakfast_speed_coefficient = max(value, 0.01)
		"helper_breakfast_speed_delta":
			helper_breakfast_speed_coefficient = max(helper_breakfast_speed_coefficient + value, 0.01)
		"helper_breakfast_speed_multiplier":
			helper_breakfast_speed_coefficient = max(helper_breakfast_speed_coefficient * value, 0.01)
		"helper_dinner_speed_set":
			helper_dinner_speed_coefficient = max(value, 0.01)
		"helper_dinner_speed_delta":
			helper_dinner_speed_coefficient = max(helper_dinner_speed_coefficient + value, 0.01)
		"helper_dinner_speed_multiplier":
			helper_dinner_speed_coefficient = max(helper_dinner_speed_coefficient * value, 0.01)
		_:
			print("oddelenia kuchyňa debug: efekt vylepšenia pripravený: ", effect)
