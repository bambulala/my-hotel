extends Node

const SECTION_ID = "Reštaurácia a bar"
const DEFAULT_WAITER_BREAKFAST_MINUTES = 20.0
const DEFAULT_WAITER_DINNER_MINUTES = 40.0
const MIN_WAITER_WORKLOAD_MINUTES = 0.0
const WAITER_WORKLOAD_POSITIONS = ["vrchný čašník", "čašník", "brigádnik čašník"]
const BAR_UNLOCK_BASE_COST = 5000.0

var oddelenia = null
var zamestnanci = null
var reservations = []
var waiter_breakfast_minutes = DEFAULT_WAITER_BREAKFAST_MINUTES
var waiter_dinner_minutes = DEFAULT_WAITER_DINNER_MINUTES
var bar_unlocked = false


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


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
	var waiter = get_waiter_workload_status(timestamp)
	var bar = get_bar_workload_status(timestamp)
	var messages = []
	if not bool(waiter.get("covered", true)):
		var slots = waiter.get("slots", {})
		var missing = []
		if slots is Dictionary:
			var am = slots.get("am", {})
			var pm = slots.get("pm", {})
			if am is Dictionary and not bool(am.get("covered", true)):
				missing.append("raňajky " + format_hours(float(am.get("remaining", 0.0))))
			if pm is Dictionary and not bool(pm.get("covered", true)):
				missing.append("večere " + format_hours(float(pm.get("remaining", 0.0))))
		messages.append("Reštaurácia a bar - čašníci: chýba " + ", ".join(missing))
	return {
		"text": str(waiter.get("text", "")),
		"remaining": float(waiter.get("remaining", 0.0)),
		"covered": bool(waiter.get("covered", true)),
		"needed": float(waiter.get("needed", 0.0)),
		"scheduled": float(waiter.get("scheduled", 0.0)),
		"slots": waiter.get("slots", {}),
		"rows": {
			"waiters": waiter,
			"bar": bar
		},
		"messages": messages
	}


func get_waiter_workload_status(timestamp: int) -> Dictionary:
	var counts = get_meal_counts(timestamp)
	var breakfast = int(counts.get("breakfast", 0))
	var dinner = int(counts.get("dinner", 0))
	var breakfast_status = get_waiter_slot_status(timestamp, "am", breakfast, waiter_breakfast_minutes, "raňajky")
	var dinner_status = get_waiter_slot_status(timestamp, "pm", dinner, waiter_dinner_minutes, "večere")
	return {
		"text": "",
		"remaining": float(breakfast_status.get("remaining", 0.0)) + float(dinner_status.get("remaining", 0.0)),
		"covered": bool(breakfast_status.get("covered", true)) and bool(dinner_status.get("covered", true)),
		"needed": float(breakfast_status.get("needed", 0.0)) + float(dinner_status.get("needed", 0.0)),
		"scheduled": float(breakfast_status.get("scheduled", 0.0)) + float(dinner_status.get("scheduled", 0.0)),
		"slots": {
			"am": breakfast_status,
			"pm": dinner_status
		}
	}


func get_waiter_slot_status(timestamp: int, slot: String, meal_count: int, minutes_per_meal: float, label: String) -> Dictionary:
	var needed = float(meal_count) * clamp_workload_minutes(minutes_per_meal) / 60.0
	var scheduled = get_scheduled_waiter_hours_for_slot(timestamp, slot)
	var remaining = max(needed - scheduled, 0.0)
	var covered = remaining <= 0.001
	return {
		"text": "ok" if covered else format_hours(remaining),
		"remaining": remaining,
		"covered": covered,
		"needed": needed,
		"scheduled": scheduled,
		"meal_count": meal_count,
		"tooltip": label + ": potrebné " + format_hours(needed) + ", naplánované " + format_hours(scheduled),
		"text_color": Color(0.0, 0.42, 0.08) if covered else Color.BLACK
	}


func get_scheduled_waiter_hours_for_slot(timestamp: int, slot: String) -> float:
	if zamestnanci == null:
		return 0.0
	var total = 0.0
	for employee in zamestnanci.get_employees(SECTION_ID):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(SECTION_ID, employee_id, timestamp)):
			continue
		if not WAITER_WORKLOAD_POSITIONS.has(str(employee.get("position", ""))):
			continue
		if zamestnanci.has_method("get_shift_hours_slot"):
			total += float(zamestnanci.get_shift_hours_slot(SECTION_ID, employee_id, timestamp, slot))
	return total


func get_bar_workload_status(timestamp: int) -> Dictionary:
	if not bar_unlocked:
		return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}
	if oddelenia != null and oddelenia.has_method("get_bar_workload_status"):
		return oddelenia.get_bar_workload_status(timestamp)
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func get_upgrade_options() -> Array:
	if bar_unlocked:
		return []
	return [{
		"id": "unlock_bar",
		"title": "bar",
		"price": get_bar_unlock_cost(),
		"type": "department_upgrade",
		"description": "Odomkne bar a pozíciu barman."
	}]


func buy_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	if upgrade_id != "unlock_bar":
		return {"ok": false, "message": "Vylepšenie reštaurácie sa nenašlo."}
	if bar_unlocked:
		return {"ok": false, "message": "Bar je už odomknutý."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	if not bool(finance_manager.pay_investment(get_bar_unlock_cost(), "Odomknutie baru")):
		return {"ok": false, "message": "Nedostatok peňazí."}
	bar_unlocked = true
	if zamestnanci != null and zamestnanci.has_method("unlock_position"):
		zamestnanci.unlock_position(SECTION_ID, "barman")
	return {"ok": true, "message": "Bar odomknutý."}


func get_bar_unlock_cost(year: int = -1) -> float:
	var target_year = year
	if target_year < 0:
		target_year = int(Datum.get_date_dict().get("year", 2000))
	return round_money(BAR_UNLOCK_BASE_COST * get_general_price_multiplier(target_year))


func get_general_price_multiplier(year: int = -1) -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier(year))
	return 1.0


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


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
	return max(value, MIN_WAITER_WORKLOAD_MINUTES)

func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"waiter_breakfast_minutes_set":
			waiter_breakfast_minutes = clamp_workload_minutes(value)
		"waiter_breakfast_minutes_delta":
			waiter_breakfast_minutes = clamp_workload_minutes(waiter_breakfast_minutes + value)
		"waiter_breakfast_minutes_multiplier":
			waiter_breakfast_minutes = clamp_workload_minutes(waiter_breakfast_minutes * value)
		"waiter_dinner_minutes_set":
			waiter_dinner_minutes = clamp_workload_minutes(value)
		"waiter_dinner_minutes_delta":
			waiter_dinner_minutes = clamp_workload_minutes(waiter_dinner_minutes + value)
		"waiter_dinner_minutes_multiplier":
			waiter_dinner_minutes = clamp_workload_minutes(waiter_dinner_minutes * value)
		_:
			print("oddelenia reštaurácia a bar debug: efekt vylepšenia pripravený: ", effect)
