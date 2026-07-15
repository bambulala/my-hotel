extends Node

const SECONDS_PER_DAY = 86400
const DEFAULT_ASSIGN_DAYS = 30
const REGULAR_FUND_TOLERANCE = 20.0
const BRIGADIER_TARGET_MIN = 70.0
const BRIGADIER_TARGET_MAX = 80.0
const BRIGADIER_TARGET_IDEAL = 75.0
const HARD_OVERWORK_SCORE = 100000.0
const SCORE_PHASE_STEP = 1000000.0
const MAX_ATTEMPTS_PER_DAY = 260

const SHIFT_SECTIONS = ["Housekeeping", "Recepcia", "Kuchyňa", "Reštaurácia a bar", "Wellness"]
const HALF_DAY_SECTIONS = ["Recepcia", "Reštaurácia a bar"]
const NIGHT_SHIFT_SLOT = "night"

const COVER_POSITIONS = {
	"Housekeeping": ["gazdiná", "chyžná", "brigádnik housekeeping"],
	"Recepcia": ["vedúci recepcie", "denný recepčný", "nočný recepčný", "brigádnik recepcia"],
	"Kuchyňa": ["šéfkuchár", "kuchár", "pomocná sila", "brigádnik kuchyne", "brigádnik pomocnej sily"],
	"Reštaurácia a bar": ["vrchný čašník", "čašník", "brigádnik čašník", "barman"],
	"Wellness": ["vedúci wellnessu", "pracovník wellnessu", "upratovačka wellnessu", "brigádnik wellnessu", "plavčík"]
}

const HIRE_POSITION_BY_SECTION = {
	"Housekeeping": "chyžná",
	"Recepcia": "denný recepčný",
	"Kuchyňa": "kuchár",
	"Reštaurácia a bar": "čašník",
	"Wellness": "pracovník wellnessu"
}


func auto_assign_range(start_timestamp: int, day_count: int = DEFAULT_ASSIGN_DAYS, finance_manager = null) -> Dictionary:
	var total = create_empty_stats()
	for offset in range(max(day_count, 0)):
		var day_result = cover_workloads_for_date(start_timestamp + offset * SECONDS_PER_DAY, finance_manager)
		merge_stats(total, day_result)
	return total


func cover_workloads_for_date(timestamp: int, finance_manager = null) -> Dictionary:
	var stats = create_empty_stats()
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("get_uncovered_workload_details_for_date"):
		return stats
	var blocked_keys = []
	for _guard in range(MAX_ATTEMPTS_PER_DAY):
		var details = departments.get_uncovered_workload_details_for_date(timestamp)
		if float(details.get("remaining_after_substitution", 0.0)) <= 0.001:
			stats["covered"] = true
			return stats
		var candidate = pick_shift_candidate(timestamp, blocked_keys)
		if candidate.is_empty():
			if try_open_hiring_for_missing_staff(timestamp, finance_manager):
				stats["hires_started"] = int(stats.get("hires_started", 0)) + 1
			stats["missing_hours"] = float(details.get("remaining_after_substitution", 0.0))
			return stats
		if bool(candidate.get("trigger_hiring", false)) and try_open_hiring_for_missing_staff(timestamp, finance_manager):
			stats["hires_started"] = int(stats.get("hires_started", 0)) + 1
		var result = apply_shift_candidate(candidate)
		var candidate_key = str(candidate.get("key", ""))
		if not bool(result.get("ok", false)):
			blocked_keys.append(candidate_key)
			continue
		var after = departments.get_uncovered_workload_details_for_date(timestamp)
		if float(after.get("remaining_after_substitution", 0.0)) < float(details.get("remaining_after_substitution", 0.0)) - 0.001:
			stats["shifts"] = int(stats.get("shifts", 0)) + 1
			if bool(candidate.get("brigadier", false)):
				stats["brigadier_shifts"] = int(stats.get("brigadier_shifts", 0)) + 1
			else:
				stats["regular_shifts"] = int(stats.get("regular_shifts", 0)) + 1
		else:
			clear_shift_candidate(candidate)
			blocked_keys.append(candidate_key)
	stats["missing_hours"] = float(departments.get_uncovered_workload_details_for_date(timestamp).get("remaining_after_substitution", 0.0))
	return stats


func pick_shift_candidate(timestamp: int, blocked_keys: Array) -> Dictionary:
	var employees = get_employees_manager()
	var departments = get_departments_manager()
	if employees == null or departments == null:
		return {}
	var best = {}
	var best_score = INF
	for section in SHIFT_SECTIONS:
		if departments.has_method("is_department_active_on_date") and not bool(departments.is_department_active_on_date(section, timestamp)):
			continue
		var allowed_positions = COVER_POSITIONS.get(section, [])
		for employee in employees.get_employees(section):
			if not (employee is Dictionary):
				continue
			var employee_id = str(employee.get("id", ""))
			var position = str(employee.get("position", ""))
			if not allowed_positions.has(position):
				continue
			if employees.has_method("is_employee_active_on_date") and not bool(employees.is_employee_active_on_date(section, employee_id, timestamp)):
				continue
			for slot in get_candidate_slots(section, position):
				for hours in get_candidate_hours(employees, section, employee_id, position, slot):
					var key = section + "|" + employee_id + "|" + str(timestamp) + "|" + slot + "|" + str(hours)
					if blocked_keys.has(key):
						continue
					if has_shift(employees, section, employee_id, timestamp, slot):
						continue
					if not can_apply_shift(employees, section, employee_id, timestamp, slot, hours):
						continue
					var is_brigadier = employees.has_method("is_brigadier_employee") and bool(employees.is_brigadier_employee(section, employee_id))
					var rating = get_shift_candidate_rating(employees, section, employee_id, timestamp, slot, hours, is_brigadier)
					var score = float(rating.get("score", INF))
					if score < best_score:
						best_score = score
						best = {
							"section": section,
							"employee_id": employee_id,
							"position": position,
							"slot": slot,
							"hours": hours,
							"timestamp": timestamp,
							"key": key,
							"score": score,
							"brigadier": is_brigadier,
							"trigger_hiring": bool(rating.get("trigger_hiring", false))
						}
	return best


func get_candidate_slots(section: String, position: String) -> Array:
	if section == "Recepcia":
		if position == "nočný recepčný":
			return ["day"] if is_reception_night_shift_unlocked() else []
		if position == "brigádnik recepcia":
			return ["am", "pm"]
		return ["am", "pm"]
	if section == "Reštaurácia a bar":
		return ["day"] if position == "barman" else ["am", "pm"]
	return ["day"]


func get_candidate_hours(employees, section: String, employee_id: String, position: String, slot: String) -> Array:
	var is_brigadier = employees.has_method("is_brigadier_employee") and bool(employees.is_brigadier_employee(section, employee_id))
	if is_brigadier:
		if section == "Recepcia":
			var options = [6.0, 7.0, 5.0, 4.0]
			if slot == "pm" and is_reception_night_shift_unlocked():
				options.append(12.0)
			return options
		return [8.0, 6.0, 10.0, 12.0, 4.0]
	if employees.has_method("get_regular_shift_options"):
		var options = employees.get_regular_shift_options(section, employee_id)
		if options is Array and not options.is_empty():
			return options
	if employees.has_method("get_employee_default_shift_hours"):
		return [float(employees.get_employee_default_shift_hours(section, employee_id, slot))]
	return [8.0]


func has_shift(employees, section: String, employee_id: String, timestamp: int, slot: String) -> bool:
	if HALF_DAY_SECTIONS.has(section) and employees.has_method("get_shift_hours_slot"):
		return float(employees.get_shift_hours_slot(section, employee_id, timestamp, slot)) > 0.0
	if employees.has_method("get_shift_hours"):
		return float(employees.get_shift_hours(section, employee_id, timestamp)) > 0.0
	return false


func can_apply_shift(employees, section: String, employee_id: String, timestamp: int, slot: String, hours: float) -> bool:
	if employees.has_method("is_brigadier_employee") and bool(employees.is_brigadier_employee(section, employee_id)):
		if employees.has_method("can_set_brigadier_shift_hours"):
			return bool(employees.can_set_brigadier_shift_hours(section, employee_id, timestamp, slot, hours).get("ok", false))
		return false
	return true


func apply_shift_candidate(candidate: Dictionary) -> Dictionary:
	var employees = get_employees_manager()
	if employees == null:
		return {"ok": false, "message": "zamestnanci nedostupní"}
	var section = str(candidate.get("section", ""))
	var employee_id = str(candidate.get("employee_id", ""))
	var timestamp = int(candidate.get("timestamp", 0))
	var slot = str(candidate.get("slot", "day"))
	var hours = float(candidate.get("hours", 0.0))
	if bool(candidate.get("brigadier", false)):
		if employees.has_method("set_brigadier_shift_hours"):
			return employees.set_brigadier_shift_hours(section, employee_id, timestamp, slot, hours)
		return {"ok": false, "message": "brigádnické zmeny nedostupné"}
	if employees.has_method("set_shift_hours"):
		return employees.set_shift_hours(section, employee_id, timestamp, slot, hours)
	return {"ok": false, "message": "zmeny nedostupné"}


func clear_shift_candidate(candidate: Dictionary):
	var employees = get_employees_manager()
	if employees == null:
		return
	var section = str(candidate.get("section", ""))
	var employee_id = str(candidate.get("employee_id", ""))
	var timestamp = int(candidate.get("timestamp", 0))
	var slot = str(candidate.get("slot", "day"))
	if bool(candidate.get("brigadier", false)):
		if employees.has_method("set_brigadier_shift_hours"):
			employees.set_brigadier_shift_hours(section, employee_id, timestamp, get_clear_slot(candidate), 0.0)
	elif employees.has_method("set_shift_hours"):
		employees.set_shift_hours(section, employee_id, timestamp, slot, 0.0)


func get_clear_slot(candidate: Dictionary) -> String:
	if str(candidate.get("section", "")) == "Recepcia" and str(candidate.get("slot", "")) == "pm" and is_equal_approx(float(candidate.get("hours", 0.0)), 12.0):
		return NIGHT_SHIFT_SLOT
	return str(candidate.get("slot", "day"))


func get_shift_candidate_rating(employees, section: String, employee_id: String, timestamp: int, _slot: String, hours: float, is_brigadier: bool) -> Dictionary:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(d["year"])
	var month = int(d["month"])
	var month_hours = 0.0
	var fund = 160.0
	if employees.has_method("get_employee_month_hours"):
		month_hours = float(employees.get_employee_month_hours(section, employee_id, year, month))
	if employees.has_method("get_employee_personal_month_fund_hours"):
		fund = max(float(employees.get_employee_personal_month_fund_hours(section, employee_id, year, month)), 1.0)
	var projected_hours = month_hours + hours
	var density_penalty = get_density_penalty(employees, section, employee_id, timestamp, hours)
	var has_time_off = employees.has_method("has_time_off_request") and bool(employees.has_time_off_request(section, employee_id, timestamp))
	var satisfaction_risk = has_time_off or density_penalty >= HARD_OVERWORK_SCORE
	if is_brigadier:
		return get_brigadier_candidate_rating(month_hours, projected_hours, density_penalty, satisfaction_risk)
	return get_regular_candidate_rating(month_hours, projected_hours, fund, density_penalty, satisfaction_risk)


func get_regular_candidate_rating(month_hours: float, projected_hours: float, fund: float, density_penalty: float, satisfaction_risk: bool) -> Dictionary:
	var current_balance = month_hours - fund
	var projected_balance = projected_hours - fund
	var soft_density = min(density_penalty, HARD_OVERWORK_SCORE - 1.0)
	var phase = 0
	var trigger_hiring = false
	var local_score = 0.0
	if satisfaction_risk:
		phase = 5
		trigger_hiring = true
		local_score = max(projected_balance, 0.0) * 120.0 + abs(current_balance) + soft_density
	elif current_balance < -REGULAR_FUND_TOLERANCE:
		phase = 0
		local_score = current_balance + soft_density
	elif projected_balance <= REGULAR_FUND_TOLERANCE:
		phase = 2
		local_score = current_balance + abs(projected_balance) * 0.1 + soft_density
	else:
		phase = 4
		trigger_hiring = true
		local_score = projected_balance * 80.0 + soft_density
	return {
		"score": phase * SCORE_PHASE_STEP + local_score,
		"trigger_hiring": trigger_hiring
	}


func get_brigadier_candidate_rating(month_hours: float, projected_hours: float, density_penalty: float, satisfaction_risk: bool) -> Dictionary:
	var soft_density = min(density_penalty, HARD_OVERWORK_SCORE - 1.0)
	var phase = 1
	var local_score = 0.0
	if projected_hours > 100.0:
		return {"score": 9 * SCORE_PHASE_STEP + projected_hours * 100.0, "trigger_hiring": false}
	if satisfaction_risk:
		phase = 6
		local_score = projected_hours * 20.0 + soft_density
	elif month_hours < BRIGADIER_TARGET_MIN:
		phase = 1
		local_score = month_hours + abs(projected_hours - BRIGADIER_TARGET_IDEAL) * 0.1 + soft_density
	else:
		phase = 3
		local_score = month_hours + max(projected_hours - BRIGADIER_TARGET_MAX, 0.0) * 30.0 + soft_density
	return {
		"score": phase * SCORE_PHASE_STEP + local_score,
		"trigger_hiring": false
	}


func get_density_penalty(employees, section: String, employee_id: String, timestamp: int, hours: float) -> float:
	var current_day_hours = float(employees.get_shift_hours(section, employee_id, timestamp)) if employees.has_method("get_shift_hours") else 0.0
	var last_14 = current_day_hours + hours
	var last_4 = current_day_hours + hours
	for index in range(1, 14):
		var day_hours = float(employees.get_shift_hours(section, employee_id, timestamp - index * SECONDS_PER_DAY)) if employees.has_method("get_shift_hours") else 0.0
		last_14 += day_hours
		if index < 4:
			last_4 += day_hours
	var consecutive = 1 if current_day_hours + hours > 0.0 else 0
	for index in range(1, 12):
		var previous_hours = float(employees.get_shift_hours(section, employee_id, timestamp - index * SECONDS_PER_DAY)) if employees.has_method("get_shift_hours") else 0.0
		if previous_hours <= 0.0:
			break
		consecutive += 1
	var penalty = 0.0
	if last_14 > 96.0 or last_4 > 44.0 or consecutive > 8:
		penalty += HARD_OVERWORK_SCORE
	penalty += max(last_14 - 80.0, 0.0) * 20.0
	penalty += max(last_4 - 32.0, 0.0) * 35.0
	penalty += max(consecutive - 5, 0) * 160.0
	return penalty


func try_open_hiring_for_missing_staff(timestamp: int, finance_manager = null) -> bool:
	var employees = get_employees_manager()
	var departments = get_departments_manager()
	if employees == null or departments == null or finance_manager == null:
		return false
	for section in SHIFT_SECTIONS:
		if departments.has_method("is_department_unlocked") and not bool(departments.is_department_unlocked(section)):
			continue
		var position = str(HIRE_POSITION_BY_SECTION.get(section, ""))
		if position == "":
			continue
		if employees.has_method("is_position_unlocked") and not bool(employees.is_position_unlocked(section, position)):
			continue
		if employees.has_method("has_pending_hiring_search_in_position") and bool(employees.has_pending_hiring_search_in_position(section, position)):
			continue
		if employees.has_method("can_hire_position") and not bool(employees.can_hire_position(section, position)):
			continue
		if not should_start_hiring(employees, section, position, timestamp):
			continue
		var result = employees.hire_employee(section, position, finance_manager)
		if bool(result.get("ok", false)):
			return true
	return false


func should_start_hiring(employees, section: String, position: String, timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(d["year"])
	var month = int(d["month"])
	for employee in employees.get_employees(section):
		if not (employee is Dictionary):
			continue
		if str(employee.get("position", "")) != position:
			continue
		var employee_id = str(employee.get("id", ""))
		if employees.has_method("is_employee_active_on_date") and not bool(employees.is_employee_active_on_date(section, employee_id, timestamp)):
			continue
		var month_hours = float(employees.get_employee_month_hours(section, employee_id, year, month)) if employees.has_method("get_employee_month_hours") else 0.0
		var fund = float(employees.get_employee_personal_month_fund_hours(section, employee_id, year, month)) if employees.has_method("get_employee_personal_month_fund_hours") else 0.0
		if month_hours - fund > REGULAR_FUND_TOLERANCE:
			return true
	return false


func is_reception_night_shift_unlocked() -> bool:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("is_reception_night_shift_unlocked"):
		return bool(departments.is_reception_night_shift_unlocked())
	return false


func create_empty_stats() -> Dictionary:
	return {
		"covered": false,
		"shifts": 0,
		"regular_shifts": 0,
		"brigadier_shifts": 0,
		"hires_started": 0,
		"missing_hours": 0.0
	}


func merge_stats(target: Dictionary, source: Dictionary):
	target["shifts"] = int(target.get("shifts", 0)) + int(source.get("shifts", 0))
	target["regular_shifts"] = int(target.get("regular_shifts", 0)) + int(source.get("regular_shifts", 0))
	target["brigadier_shifts"] = int(target.get("brigadier_shifts", 0)) + int(source.get("brigadier_shifts", 0))
	target["hires_started"] = int(target.get("hires_started", 0)) + int(source.get("hires_started", 0))
	target["missing_hours"] = float(target.get("missing_hours", 0.0)) + float(source.get("missing_hours", 0.0))
	target["covered"] = bool(target.get("covered", false)) or bool(source.get("covered", false))


func get_employees_manager():
	return get_node_or_null("/root/HotelManagement/Zamestnanci")


func get_departments_manager():
	return get_node_or_null("/root/HotelManagement/Oddelenia")
