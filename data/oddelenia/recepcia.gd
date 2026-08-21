extends Node

const SECTION_ID = "Recepcia"
const SECONDS_PER_DAY = 86400
const DEFAULT_RESERVATION_ADMIN_MINUTES = 10.0
const DEFAULT_CHECKIN_PERSON_MINUTES = 30.0
const DEFAULT_CHECKOUT_PERSON_MINUTES = 30.0
const MIN_RECEPTION_WORKLOAD_MINUTES = 0.0
const REQUIRED_DAY_RECEPTIONIST_HOURS_PER_HALF = 6.0
const REQUIRED_NIGHT_RECEPTIONIST_HOURS = 12.0
const WORKLOAD_POSITIONS = ["vedúci recepcie", "denný recepčný", "denná recepčná", "brigádnik recepcia"]
const DAY_RECEPTIONIST_POSITIONS = ["denný recepčný", "denná recepčná"]
const NIGHT_RECEPTIONIST_POSITIONS = ["nočný recepčný", "nočná recepčná"]
const BRIGADIER_POSITIONS = ["brigádnik recepcia"]
const RECEPTION_RETAIL_UPGRADES = [
	{
		"id": "counter_hygiene",
		"title": "Pultový predaj - základná hygiena",
		"price": 100.0,
		"unlocks": "souvenir_shelf",
		"effects": [
			{
				"target": "extras",
				"type": "unlock_reception_retail_extra",
				"extra_id": "counter_hygiene",
				"label": "hygiena",
				"chance": 0.05,
				"min_price": 0.20,
				"max_price": 1.50,
				"price_step": 0.10
			}
		],
		"description": "Odomkne predaj základnej hygieny na recepcii. Každý ubytovaný hosť má denne 5 % šancu na nákup v hodnote 0.20-1.50 €. Odomkne policu so suvenírmi."
	},
	{
		"id": "souvenir_shelf",
		"title": "Polica so suvenírmi a magnetkami",
		"price": 200.0,
		"requires": "counter_hygiene",
		"unlocks": "reception_fridge",
		"effects": [
			{
				"target": "extras",
				"type": "unlock_reception_retail_extra",
				"extra_id": "souvenir_shelf",
				"label": "suveníry",
				"chance": 0.075,
				"min_price": 0.50,
				"max_price": 2.50,
				"price_step": 0.10
			}
		],
		"description": "Odomkne predaj suvenírov a magnetiek. Každý ubytovaný hosť má denne 7.5 % šancu na nákup v hodnote 0.50-2.50 €. Odomkne chladničku s nápojmi."
	},
	{
		"id": "reception_fridge",
		"title": "Chladnička s nápojmi a občerstvením",
		"price": 400.0,
		"requires": "souvenir_shelf",
		"unlocks": "luxury_goods",
		"effects": [
			{
				"target": "extras",
				"type": "unlock_reception_retail_extra",
				"extra_id": "reception_fridge",
				"label": "nápoje a občerstvenie",
				"chance": 0.10,
				"min_price": 1.00,
				"max_price": 5.00,
				"price_step": 0.10
			}
		],
		"description": "Odomkne predaj nápojov a občerstvenia na recepcii. Každý ubytovaný hosť má denne 10 % šancu na nákup v hodnote 1.00-5.00 €. Odomkne luxusný tovar."
	},
	{
		"id": "luxury_goods",
		"title": "Luxusný tovar",
		"price": 5000.0,
		"requires": "reception_fridge",
		"effects": [
			{
				"target": "extras",
				"type": "unlock_reception_retail_extra",
				"extra_id": "luxury_goods",
				"label": "luxusný tovar",
				"chance": 0.125,
				"min_price": 1.00,
				"max_price": 30.00,
				"price_step": 0.10
			}
		],
		"description": "Odomkne predaj luxusného tovaru na recepcii. Každý ubytovaný hosť má denne 12.5 % šancu na nákup v hodnote 1.00-30.00 €."
	}
]

var oddelenia = null
var zamestnanci = null
var reservations = []
var reservation_admin_minutes = DEFAULT_RESERVATION_ADMIN_MINUTES
var checkin_person_minutes = DEFAULT_CHECKIN_PERSON_MINUTES
var checkout_person_minutes = DEFAULT_CHECKOUT_PERSON_MINUTES
var night_shift_unlocked = false
var purchased_upgrades = []


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func get_upgrade_options() -> Array:
	var options = []
	for upgrade in RECEPTION_RETAIL_UPGRADES:
		var upgrade_id = str(upgrade.get("id", ""))
		if purchased_upgrades.has(upgrade_id):
			continue
		var required_id = str(upgrade.get("requires", ""))
		if required_id != "" and not purchased_upgrades.has(required_id):
			continue
		var option = upgrade.duplicate(true)
		option["price"] = get_upgrade_cost(upgrade)
		option["type"] = "reception_upgrade"
		options.append(option)
		break
	return options


func buy_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	var upgrade = get_upgrade_definition(upgrade_id)
	if upgrade.is_empty():
		return {"ok": false, "message": "Vylepšenie recepcie sa nenašlo."}
	if purchased_upgrades.has(upgrade_id):
		return {"ok": false, "message": "Vylepšenie už je zakúpené."}
	var required_id = str(upgrade.get("requires", ""))
	if required_id != "" and not purchased_upgrades.has(required_id):
		return {"ok": false, "message": "Najprv treba zakúpiť predchádzajúce vylepšenie vetvy."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	var price = get_upgrade_cost(upgrade)
	if not bool(finance_manager.pay_investment(price, "Vylepšenie recepcie: " + str(upgrade.get("title", upgrade_id)))):
		return {"ok": false, "message": "Nedostatok peňazí."}
	purchased_upgrades.append(upgrade_id)
	apply_reception_upgrade_effects(upgrade)
	print("oddelenia recepcia debug: zakúpené vylepšenie ", upgrade_id, ", cena ", price)
	return {"ok": true, "message": ""}


func get_upgrade_definition(upgrade_id: String) -> Dictionary:
	for upgrade in RECEPTION_RETAIL_UPGRADES:
		if str(upgrade.get("id", "")) == upgrade_id:
			return upgrade.duplicate(true)
	return {}


func get_upgrade_cost(upgrade: Dictionary) -> float:
	return round_money(float(upgrade.get("price", 0.0)) * get_general_price_multiplier())


func apply_reception_upgrade_effects(upgrade: Dictionary):
	var effects = upgrade.get("effects", [])
	if not (effects is Array):
		return
	for effect in effects:
		if not (effect is Dictionary):
			continue
		if oddelenia != null and oddelenia.has_method("apply_upgrade_effect"):
			oddelenia.apply_upgrade_effect(effect)


func get_general_price_multiplier() -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier())
	return 1.0


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_daily_aggregate(timestamp: int) -> Dictionary:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_daily_reservation_aggregate"):
		return source.get_daily_reservation_aggregate(timestamp)
	return {}


func get_guest_flow_counts(timestamp: int) -> Dictionary:
	var aggregate = get_daily_aggregate(timestamp)
	if not aggregate.is_empty():
		return {
			"arrivals": int(aggregate.get("arrivals", 0)),
			"departures": int(aggregate.get("departures", 0)),
			"arrival_guests": int(aggregate.get("arrival_guests", 0)),
			"departure_guests": int(aggregate.get("departure_guests", 0))
		}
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


func get_reception_day_state(timestamp: int) -> Dictionary:
	if is_hotel_closed_day(timestamp):
		return {
			"hotel_closed": true,
			"arrival_guests": 0,
			"departure_guests": 0,
			"stayover_guests": 0,
			"active_hotel_guests": 0,
			"am_required": false,
			"pm_required": false,
			"night_required": false
		}
	var aggregate = get_daily_aggregate(timestamp)
	var arrival_guests = 0
	var departure_guests = 0
	var stayover_guests = 0
	var active_hotel_guests = 0
	if not aggregate.is_empty():
		arrival_guests = int(aggregate.get("arrival_guests", 0))
		departure_guests = int(aggregate.get("departure_guests", 0))
		stayover_guests = int(aggregate.get("stayover_guests", 0))
		active_hotel_guests = int(aggregate.get("active_hotel_guests", 0))
	else:
		var fallback = build_reception_day_state_from_reservations(timestamp)
		arrival_guests = int(fallback.get("arrival_guests", 0))
		departure_guests = int(fallback.get("departure_guests", 0))
		stayover_guests = int(fallback.get("stayover_guests", 0))
		active_hotel_guests = int(fallback.get("active_hotel_guests", 0))
	return {
		"hotel_closed": false,
		"arrival_guests": arrival_guests,
		"departure_guests": departure_guests,
		"stayover_guests": stayover_guests,
		"active_hotel_guests": active_hotel_guests,
		"am_required": departure_guests > 0 or stayover_guests > 0,
		"pm_required": arrival_guests > 0 or stayover_guests > 0,
		"night_required": active_hotel_guests > 0
	}


func build_reception_day_state_from_reservations(timestamp: int) -> Dictionary:
	var arrival_guests = 0
	var departure_guests = 0
	var stayover_guests = 0
	var active_hotel_guests = 0
	for reservation in reservations:
		if not should_count_reservation_flow(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		var guest_count = int(stay.get("guest_count", 0))
		if arrival == timestamp:
			arrival_guests += guest_count
		if departure == timestamp:
			departure_guests += guest_count
		if arrival < timestamp and departure > timestamp:
			stayover_guests += guest_count
		if arrival <= timestamp and timestamp < departure:
			active_hotel_guests += guest_count
	return {
		"arrival_guests": arrival_guests,
		"departure_guests": departure_guests,
		"stayover_guests": stayover_guests,
		"active_hotel_guests": active_hotel_guests
	}


func is_hotel_closed_day(timestamp: int) -> bool:
	var calendar = get_node_or_null("/root/HotelManagement/Kalendar")
	return calendar != null and calendar.has_method("is_hotel_closed_day") and bool(calendar.is_hotel_closed_day(timestamp))


func is_reception_slot_required(timestamp: int, slot: String) -> bool:
	var state = get_reception_day_state(timestamp)
	if slot == "am":
		if is_night_shift_unlocked():
			return bool(state.get("am_required", false))
		return int(state.get("departure_guests", 0)) > 0
	if is_night_shift_unlocked():
		return bool(state.get("pm_required", false))
	return int(state.get("arrival_guests", 0)) > 0


func is_night_reception_required(timestamp: int) -> bool:
	return bool(get_reception_day_state(timestamp).get("night_required", false))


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
	var slot_required = is_reception_slot_required(timestamp, slot)
	var require_admin_work = slot_required
	var reservation_hours = get_daily_reservation_admin_hours() * 0.5 if require_admin_work else 0.0
	var guest_hours = float(guest_count) * (get_check_person_minutes_for_slot(slot) / 60.0)
	var needed = reservation_hours + guest_hours
	var scheduled = get_scheduled_hours_for_positions(timestamp, slot, WORKLOAD_POSITIONS)
	var day_receptionist_hours = get_day_reception_coverage_hours(timestamp, slot)
	var workload_remaining = max(needed - scheduled, 0.0)
	var mandatory_remaining = max(REQUIRED_DAY_RECEPTIONIST_HOURS_PER_HALF - day_receptionist_hours, 0.0) if slot_required else 0.0
	var remaining = max(workload_remaining, mandatory_remaining)
	var covered = remaining <= 0.001
	var slot_name = "doobeda" if slot == "am" else "poobede"
	var workload_ok = workload_remaining <= 0.001
	var fully_ok = workload_ok and mandatory_remaining <= 0.001 and (not is_night_reception_required(timestamp) or is_night_coverage_satisfied(timestamp))
	var status_color = Color(0.88, 1.0, 0.82) if fully_ok else Color(1.0, 0.78, 0.58)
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
		"color": status_color,
		"text_color": Color(0.0, 0.42, 0.08) if fully_ok else Color.BLACK,
		"tooltip": "",
		"message": "chýba " + format_hours(remaining) + " (" + slot_name + ")"
	}


func get_night_workload_status(timestamp: int) -> Dictionary:
	if not is_night_shift_unlocked() or not is_night_reception_required(timestamp):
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


func is_night_shift_unlocked() -> bool:
	return night_shift_unlocked


func is_night_coverage_satisfied(timestamp: int) -> bool:
	if not is_night_shift_unlocked() or not is_night_reception_required(timestamp):
		return true
	return bool(get_night_workload_status(timestamp).get("covered", true))


func has_receptionist_on_duty(timestamp: int) -> bool:
	return get_scheduled_hours_for_positions(timestamp, "am", WORKLOAD_POSITIONS) > 0.0 or get_scheduled_hours_for_positions(timestamp, "pm", WORKLOAD_POSITIONS) > 0.0 or get_night_reception_coverage_hours(timestamp) > 0.0


func get_daily_reservation_admin_hours() -> float:
	var generator = get_node_or_null("/root/HotelManagement/Rezervacie/Generovanie")
	var max_reservations = 15
	if generator != null and generator.has_method("get_daily_reservation_max_count"):
		max_reservations = int(generator.get_daily_reservation_max_count())
	return float(max_reservations) * (clamp_workload_minutes(reservation_admin_minutes) / 60.0)


func get_check_person_minutes_for_slot(slot: String) -> float:
	if slot == "am":
		return clamp_workload_minutes(checkout_person_minutes)
	return clamp_workload_minutes(checkin_person_minutes)


func format_hours(value: float) -> String:
	if zamestnanci != null and zamestnanci.has_method("format_workload_hours"):
		return str(zamestnanci.format_workload_hours(value))
	if zamestnanci != null and zamestnanci.has_method("format_hours"):
		return str(zamestnanci.format_hours(value))
	var rounded = round(value * 10.0) / 10.0
	if value > 0.0 and rounded <= 0.0:
		rounded = 0.1
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func clamp_workload_minutes(value: float) -> float:
	return max(value, MIN_RECEPTION_WORKLOAD_MINUTES)

func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"reservation_admin_minutes_set":
			reservation_admin_minutes = clamp_workload_minutes(value)
		"reservation_admin_minutes_delta":
			reservation_admin_minutes = clamp_workload_minutes(reservation_admin_minutes + value)
		"reservation_admin_minutes_multiplier":
			reservation_admin_minutes = clamp_workload_minutes(reservation_admin_minutes * value)
		"check_person_minutes_set":
			checkin_person_minutes = clamp_workload_minutes(value)
			checkout_person_minutes = clamp_workload_minutes(value)
		"check_person_minutes_delta":
			checkin_person_minutes = clamp_workload_minutes(checkin_person_minutes + value)
			checkout_person_minutes = clamp_workload_minutes(checkout_person_minutes + value)
		"check_person_minutes_multiplier":
			checkin_person_minutes = clamp_workload_minutes(checkin_person_minutes * value)
			checkout_person_minutes = clamp_workload_minutes(checkout_person_minutes * value)
		"checkin_person_minutes_set", "check_in_person_minutes_set":
			checkin_person_minutes = clamp_workload_minutes(value)
		"checkin_person_minutes_delta", "check_in_person_minutes_delta":
			checkin_person_minutes = clamp_workload_minutes(checkin_person_minutes + value)
		"checkin_person_minutes_multiplier", "check_in_person_minutes_multiplier":
			checkin_person_minutes = clamp_workload_minutes(checkin_person_minutes * value)
		"checkout_person_minutes_set", "check_out_person_minutes_set":
			checkout_person_minutes = clamp_workload_minutes(value)
		"checkout_person_minutes_delta", "check_out_person_minutes_delta":
			checkout_person_minutes = clamp_workload_minutes(checkout_person_minutes + value)
		"checkout_person_minutes_multiplier", "check_out_person_minutes_multiplier":
			checkout_person_minutes = clamp_workload_minutes(checkout_person_minutes * value)
		"unlock_night_shift":
			night_shift_unlocked = true
		"lock_night_shift":
			night_shift_unlocked = false
		_:
			print("oddelenia recepcia debug: efekt vylepšenia pripravený: ", effect)
	return
