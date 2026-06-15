extends Node

const SECTION_ID = "Prevádzka a údržba"
const OPERATOR_POSITION = "prevádzkár"
const DIRECTOR_POSITION = "riaditeľ"
const MAINTENANCE_POSITION = "údržbár"
const DEFAULT_PROFIT_BONUS_PER_MANAGER = 0.10
const DEFAULT_REVIEW_BONUS_PER_MANAGER = 0.2
const DEFAULT_DIRECTOR_REVIEW_BONUS = 0.5
const DEFAULT_MAINTENANCE_ENERGY_REDUCTION = 0.01
const DEFAULT_MAINTENANCE_REPAIR_POINTS_PER_HOUR = 3.0
const ECONOMIST_POSITION = "ekonómka"
const DEFAULT_ECONOMIST_TAX_REDUCTION = 0.01
const DEFAULT_ECONOMIST_CONTRIBUTION_REDUCTION = 0.01
const DEFAULT_ECONOMIST_LOAN_INTEREST_REDUCTION = 0.05
const DIRECTOR_SUBSTITUTE_SHIFT_HOURS = 12.0
const SATISFIED_MANAGER_THRESHOLD = 4.5

var oddelenia = null
var zamestnanci = null
var profit_bonus_per_manager = DEFAULT_PROFIT_BONUS_PER_MANAGER
var review_bonus_per_manager = DEFAULT_REVIEW_BONUS_PER_MANAGER
var director_review_bonus = DEFAULT_DIRECTOR_REVIEW_BONUS
var maintenance_energy_reduction = DEFAULT_MAINTENANCE_ENERGY_REDUCTION
var maintenance_repair_points_per_hour = DEFAULT_MAINTENANCE_REPAIR_POINTS_PER_HOUR
var economist_tax_reduction = DEFAULT_ECONOMIST_TAX_REDUCTION
var economist_contribution_reduction = DEFAULT_ECONOMIST_CONTRIBUTION_REDUCTION
var economist_loan_interest_reduction = DEFAULT_ECONOMIST_LOAN_INTEREST_REDUCTION


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func get_workload_status(_timestamp: int) -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func get_daily_effect(timestamp: int) -> Dictionary:
	var manager_count = get_operations_manager_count(timestamp)
	var satisfied_count = get_satisfied_operations_manager_count(timestamp)
	var director_count = get_director_entries_on_duty(timestamp).size()
	return {
		"operations_managers": manager_count,
		"satisfied_operations_managers": satisfied_count,
		"directors_on_duty": director_count,
		"profit_multiplier": get_profit_multiplier(timestamp),
		"review_rating_bonus": get_review_rating_bonus(timestamp),
		"resignation_chance_multiplier": get_resignation_chance_multiplier(timestamp),
		"prevent_resignations": false
	}


func get_economy_effect(timestamp = -1) -> Dictionary:
	var target_timestamp = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	var has_economist = has_economist_employed(target_timestamp)
	return {
		"has_economist": has_economist,
		"tax_multiplier": max(1.0 - economist_tax_reduction, 0.0) if has_economist else 1.0,
		"contribution_multiplier": max(1.0 - economist_contribution_reduction, 0.0) if has_economist else 1.0,
		"loan_interest_multiplier": max(1.0 - economist_loan_interest_reduction, 0.0) if has_economist else 1.0,
		"employee_bonus_enabled": has_economist
	}


func get_maintenance_effect(timestamp = -1) -> Dictionary:
	var target_timestamp = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	var maintenance_employed = has_maintenance_worker_employed(target_timestamp)
	var maintenance_hours = get_maintenance_worker_hours(target_timestamp)
	var repair_capacity = maintenance_hours * maintenance_repair_points_per_hour
	return {
		"has_maintenance": maintenance_employed,
		"energy_multiplier": max(1.0 - maintenance_energy_reduction, 0.0) if maintenance_employed else 1.0,
		"repair_points_per_hour": maintenance_repair_points_per_hour,
		"maintenance_hours": maintenance_hours,
		"repair_capacity": repair_capacity
	}


func process_maintenance_day(timestamp: int, rooms_manager) -> Dictionary:
	var effect = get_maintenance_effect(timestamp)
	var capacity = float(effect.get("repair_capacity", 0.0))
	var repair_summary = {}
	if capacity > 0.0 and rooms_manager != null and rooms_manager.has_method("repair_random_rooms_by_points"):
		repair_summary = rooms_manager.repair_random_rooms_by_points(capacity)
	return {
		"maintenance_hours": float(effect.get("maintenance_hours", 0.0)),
		"repair_capacity": capacity,
		"repair_used": float(repair_summary.get("used", 0.0)) if repair_summary is Dictionary else 0.0,
		"rooms": repair_summary.get("rooms", []) if repair_summary is Dictionary else []
	}


func has_economist_employed(timestamp = -1) -> bool:
	if zamestnanci == null:
		return false
	var target_timestamp = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	for employee in zamestnanci.get_employees(SECTION_ID):
		if str(employee.get("position", "")) != ECONOMIST_POSITION:
			continue
		if zamestnanci.has_method("is_employee_dictionary_active_on_date") and not bool(zamestnanci.is_employee_dictionary_active_on_date(employee, target_timestamp)):
			continue
		return true
	return false


func has_maintenance_worker_employed(timestamp = -1) -> bool:
	if zamestnanci == null:
		return false
	var target_timestamp = Datum.get_timestamp() if int(timestamp) < 0 else int(timestamp)
	for employee in zamestnanci.get_employees(SECTION_ID):
		if str(employee.get("position", "")) != MAINTENANCE_POSITION:
			continue
		if zamestnanci.has_method("is_employee_dictionary_active_on_date") and not bool(zamestnanci.is_employee_dictionary_active_on_date(employee, target_timestamp)):
			continue
		return true
	return false


func get_maintenance_worker_hours(timestamp: int) -> float:
	var total = 0.0
	for employee in get_maintenance_worker_entries_on_duty(timestamp):
		total += float(zamestnanci.get_shift_hours(SECTION_ID, str(employee.get("id", "")), timestamp))
	return total


func get_maintenance_worker_entries_on_duty(timestamp: int) -> Array:
	var result = []
	if zamestnanci == null:
		return result
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if str(employee.get("position", "")) != MAINTENANCE_POSITION:
			continue
		if float(zamestnanci.get_shift_hours(SECTION_ID, employee_id, timestamp)) > 0.0:
			result.append(employee)
	return result


func get_operations_manager_count(timestamp: int) -> int:
	return get_operations_manager_entries_on_duty(timestamp).size()


func get_satisfied_operations_manager_count(timestamp: int) -> int:
	var count = 0
	for employee in get_operations_manager_entries_on_duty(timestamp):
		if get_employee_satisfaction(employee) >= SATISFIED_MANAGER_THRESHOLD:
			count += 1
	return count


func get_profit_multiplier(timestamp: int) -> float:
	return 1.0 + float(get_profit_bonus_entries_on_duty(timestamp).size()) * profit_bonus_per_manager


func get_review_rating_bonus(timestamp: int) -> float:
	return float(get_operator_entries_on_duty(timestamp).size()) * review_bonus_per_manager + float(get_director_entries_on_duty(timestamp).size()) * director_review_bonus


func get_resignation_chance_multiplier(timestamp: int) -> float:
	return pow(0.5, get_operations_manager_count(timestamp))


func has_satisfied_operations_manager_on_duty(timestamp: int) -> bool:
	return get_satisfied_operations_manager_count(timestamp) > 0


func get_operations_manager_entries_on_duty(timestamp: int) -> Array:
	var result = get_operator_entries_on_duty(timestamp)
	for director in get_director_entries_on_duty(timestamp, DIRECTOR_SUBSTITUTE_SHIFT_HOURS):
		result.append(director)
	return result


func get_profit_bonus_entries_on_duty(timestamp: int) -> Array:
	var result = get_operator_entries_on_duty(timestamp)
	for director in get_director_entries_on_duty(timestamp):
		result.append(director)
	return result


func get_operator_entries_on_duty(timestamp: int) -> Array:
	var result = []
	if zamestnanci == null:
		return result
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if is_emergency_substitute_employee(timestamp, employee_id):
			continue
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if str(employee.get("position", "")) != OPERATOR_POSITION:
			continue
		if float(zamestnanci.get_shift_hours(SECTION_ID, employee_id, timestamp)) > 0.0:
			result.append(employee)
	return result


func get_director_entries_on_duty(timestamp: int, minimum_hours = 0.0) -> Array:
	var result = []
	if zamestnanci == null:
		return result
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if is_emergency_substitute_employee(timestamp, employee_id):
			continue
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if str(employee.get("position", "")) != DIRECTOR_POSITION:
			continue
		var hours = float(zamestnanci.get_shift_hours(SECTION_ID, employee_id, timestamp))
		if hours > 0.0 and hours >= float(minimum_hours):
			result.append(employee)
	return result


func get_emergency_substitution_candidates(timestamp: int) -> Array:
	var result = []
	if zamestnanci == null:
		return result
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if is_emergency_substitute_employee(timestamp, employee_id):
			continue
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		var position = str(employee.get("position", ""))
		if position != OPERATOR_POSITION and position != DIRECTOR_POSITION:
			continue
		var hours = float(zamestnanci.get_shift_hours(SECTION_ID, employee_id, timestamp))
		if hours <= 0.0:
			continue
		result.append({
			"section": SECTION_ID,
			"employee_id": employee_id,
			"id": employee_id,
			"name": str(employee.get("name", "")),
			"position": position,
			"hours": hours
		})
	return result


func is_emergency_substitute_employee(timestamp: int, employee_id: String) -> bool:
	return oddelenia != null and oddelenia.has_method("is_emergency_substitute_employee") and bool(oddelenia.is_emergency_substitute_employee(timestamp, employee_id))


func get_employee_satisfaction(employee: Dictionary) -> float:
	if zamestnanci != null and zamestnanci.has_method("get_employee_satisfaction_score"):
		return float(zamestnanci.get_employee_satisfaction_score(employee))
	return clamp(float(employee.get("satisfaction", 3.0)), 1.0, 5.0)


func apply_economist_upgrade_effect(effect_type: String, effect: Dictionary) -> bool:
	match effect_type:
		"economist_tax_reduction_set":
			economist_tax_reduction = clamp(float(effect.get("value", DEFAULT_ECONOMIST_TAX_REDUCTION)), 0.0, 1.0)
		"economist_tax_reduction_delta":
			economist_tax_reduction = clamp(economist_tax_reduction + float(effect.get("value", 0.0)), 0.0, 1.0)
		"economist_contribution_reduction_set":
			economist_contribution_reduction = clamp(float(effect.get("value", DEFAULT_ECONOMIST_CONTRIBUTION_REDUCTION)), 0.0, 1.0)
		"economist_contribution_reduction_delta":
			economist_contribution_reduction = clamp(economist_contribution_reduction + float(effect.get("value", 0.0)), 0.0, 1.0)
		"economist_loan_interest_reduction_set":
			economist_loan_interest_reduction = clamp(float(effect.get("value", DEFAULT_ECONOMIST_LOAN_INTEREST_REDUCTION)), 0.0, 1.0)
		"economist_loan_interest_reduction_delta":
			economist_loan_interest_reduction = clamp(economist_loan_interest_reduction + float(effect.get("value", 0.0)), 0.0, 1.0)
		_:
			return false
	return true


func apply_maintenance_upgrade_effect(effect_type: String, effect: Dictionary) -> bool:
	match effect_type:
		"maintenance_energy_reduction_set":
			maintenance_energy_reduction = clamp(float(effect.get("value", DEFAULT_MAINTENANCE_ENERGY_REDUCTION)), 0.0, 1.0)
		"maintenance_energy_reduction_delta":
			maintenance_energy_reduction = clamp(maintenance_energy_reduction + float(effect.get("value", 0.0)), 0.0, 1.0)
		"maintenance_repair_points_per_hour_set":
			maintenance_repair_points_per_hour = max(float(effect.get("value", DEFAULT_MAINTENANCE_REPAIR_POINTS_PER_HOUR)), 0.0)
		"maintenance_repair_points_per_hour_delta":
			maintenance_repair_points_per_hour = max(maintenance_repair_points_per_hour + float(effect.get("value", 0.0)), 0.0)
		"maintenance_repair_points_per_hour_multiplier":
			maintenance_repair_points_per_hour = max(maintenance_repair_points_per_hour * float(effect.get("value", 1.0)), 0.0)
		_:
			return false
	return true


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	if apply_economist_upgrade_effect(effect_type, effect):
		return
	if apply_maintenance_upgrade_effect(effect_type, effect):
		return
	match effect_type:
		"operations_profit_bonus_set":
			profit_bonus_per_manager = max(float(effect.get("value", DEFAULT_PROFIT_BONUS_PER_MANAGER)), 0.0)
		"operations_profit_bonus_delta":
			profit_bonus_per_manager = max(profit_bonus_per_manager + float(effect.get("value", 0.0)), 0.0)
		"operations_profit_bonus_multiplier":
			profit_bonus_per_manager = max(profit_bonus_per_manager * float(effect.get("value", 1.0)), 0.0)
		"operations_review_bonus_set":
			review_bonus_per_manager = max(float(effect.get("value", DEFAULT_REVIEW_BONUS_PER_MANAGER)), 0.0)
		"operations_review_bonus_delta":
			review_bonus_per_manager = max(review_bonus_per_manager + float(effect.get("value", 0.0)), 0.0)
		"operations_review_bonus_multiplier":
			review_bonus_per_manager = max(review_bonus_per_manager * float(effect.get("value", 1.0)), 0.0)
		"director_review_bonus_set":
			director_review_bonus = max(float(effect.get("value", DEFAULT_DIRECTOR_REVIEW_BONUS)), 0.0)
		"director_review_bonus_delta":
			director_review_bonus = max(director_review_bonus + float(effect.get("value", 0.0)), 0.0)
		"director_review_bonus_multiplier":
			director_review_bonus = max(director_review_bonus * float(effect.get("value", 1.0)), 0.0)
		_:
			print("oddelenia prevádzka a údržba debug: efekt vylepšenia pripravený: ", effect)
