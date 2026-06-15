extends Node

const SECTION_ID = "Housekeeping"
const BASE_FIX_HOURS = 5.5
const FIX_HOURS_PER_EXTRA_FLOOR = 0.5
const FIX_HOURS_PER_UNLOCKED_DEPARTMENT = 0.5
const DEPARTURE_HOURS = 1.0
const STAY_HOURS = 20.0 / 60.0
const TUTORIAL_UPGRADE_ID = "daily_room_cleaning"
const HOUSEKEEPING_UPGRADES = [
	{
		"id": TUTORIAL_UPGRADE_ID,
		"title": "Denné upratovanie izieb",
		"price": 100.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.05}
		],
		"description": "Zavedie denné upratovanie izieb a zvýši cenu ubytovania o 5 %. Odomkne začiatky ďalších housekeeping vetiev."
	}
]

var oddelenia = null
var zamestnanci = null
var reservations = []
var dirty_rooms = {}
var upgrade_fix_hours_bonus = 0.0
var purchased_upgrades = []


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_section_id() -> String:
	return SECTION_ID


func get_upgrade_options() -> Array:
	var options = []
	for upgrade in HOUSEKEEPING_UPGRADES:
		var upgrade_id = str(upgrade.get("id", ""))
		if purchased_upgrades.has(upgrade_id):
			continue
		var required_id = str(upgrade.get("requires", ""))
		if required_id != "" and not purchased_upgrades.has(required_id):
			continue
		var option = upgrade.duplicate(true)
		option["price"] = get_upgrade_cost(upgrade)
		option["type"] = "housekeeping_upgrade"
		options.append(option)
		break
	return options


func buy_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	var upgrade = get_upgrade_definition(upgrade_id)
	if upgrade.is_empty():
		return {"ok": false, "message": "Vylepšenie housekeepingu sa nenašlo."}
	if purchased_upgrades.has(upgrade_id):
		return {"ok": false, "message": "Vylepšenie už je zakúpené."}
	var required_id = str(upgrade.get("requires", ""))
	if required_id != "" and not purchased_upgrades.has(required_id):
		return {"ok": false, "message": "Najprv treba zakúpiť predchádzajúce vylepšenie vetvy."}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	var price = get_upgrade_cost(upgrade)
	if not bool(finance_manager.pay_investment(price)):
		return {"ok": false, "message": "Nedostatok peňazí."}
	purchased_upgrades.append(upgrade_id)
	apply_housekeeping_upgrade_effects(upgrade)
	print("oddelenia housekeeping debug: zakúpené vylepšenie ", upgrade_id, ", cena ", price)
	return {"ok": true, "message": "Vylepšenie housekeepingu zakúpené."}


func get_upgrade_definition(upgrade_id: String) -> Dictionary:
	for upgrade in HOUSEKEEPING_UPGRADES:
		if str(upgrade.get("id", "")) == upgrade_id:
			return upgrade.duplicate(true)
	return {}


func get_upgrade_cost(upgrade: Dictionary) -> float:
	return round_money(float(upgrade.get("price", 0.0)) * get_general_price_multiplier())


func apply_housekeeping_upgrade_effects(upgrade: Dictionary):
	var effects = upgrade.get("effects", [])
	if not (effects is Array):
		return
	for effect in effects:
		if effect is Dictionary and oddelenia != null and oddelenia.has_method("apply_upgrade_effect"):
			oddelenia.apply_upgrade_effect(effect)


func has_required_tutorial_upgrade() -> bool:
	return purchased_upgrades.has(TUTORIAL_UPGRADE_ID)


func get_general_price_multiplier() -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier())
	return 1.0


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func get_workload_status(timestamp: int) -> Dictionary:
	var details = get_workload_details(timestamp)
	var needed = float(details.get("total_needed", 0.0))
	var minimum_needed = float(details.get("minimum_needed", needed))
	var scheduled = get_scheduled_hours(timestamp)
	var remaining = needed - scheduled
	var minimum_remaining = minimum_needed - scheduled
	var deferrable_hours = float(details.get("deferrable_hours", 0.0))
	var carried_hours = float(details.get("carried_hours", 0.0))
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
			"deferred_hours": 0.0,
			"carried_hours": carried_hours,
			"tooltip": ""
		}
	if minimum_remaining <= 0.0 and deferrable_hours > 0.0:
		var deferred_work = calculate_deferred_work(details, scheduled)
		var deferred_rooms = int(deferred_work.get("count", 0))
		var deferred_hours = float(deferred_work.get("hours", 0.0))
		if deferred_hours <= 0.0:
			return {
				"text": "ok",
				"remaining": remaining,
				"covered": true,
				"warning": false,
				"needed": needed,
				"minimum_needed": minimum_needed,
				"scheduled": scheduled,
				"deferred_rooms": 0,
				"deferred_hours": 0.0,
				"carried_hours": carried_hours,
				"tooltip": ""
			}
		return {
			"text": "ok! (" + format_hours(deferred_hours) + ")",
			"remaining": remaining,
			"covered": true,
			"warning": true,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": deferred_rooms,
			"deferred_hours": deferred_hours,
			"carried_hours": carried_hours,
			"tooltip": "ostava " + format_hours(deferred_hours) + " hodin upratovania do dalsieho dna",
			"color": Color(1.0, 0.58, 0.58)
		}
	var text = format_hours(remaining)
	if carried_hours > 0.0:
		text += " (" + format_hours(carried_hours) + ")"
	return {
		"text": text,
		"remaining": remaining,
		"covered": false,
		"warning": false,
		"needed": needed,
		"minimum_needed": minimum_needed,
		"scheduled": scheduled,
		"deferred_rooms": 0,
		"deferred_hours": 0.0,
		"carried_hours": carried_hours,
		"tooltip": ""
	}

func get_needed_hours(timestamp: int) -> float:
	return float(get_workload_details(timestamp).get("total_needed", 0.0))


func get_workload_details(timestamp: int) -> Dictionary:
	sanitize_dirty_rooms()
	var stayover_count = get_stayover_room_count(timestamp)
	var departing_rooms = get_departing_room_numbers(timestamp)
	var arriving_rooms = get_arriving_room_numbers(timestamp)
	var carried_rooms = get_carried_room_numbers_for_timestamp(timestamp)
	var carried_hours_by_room = get_carried_room_hours_by_room_for_timestamp(timestamp)
	var room_work = merge_room_numbers(departing_rooms, carried_rooms)
	var has_hotel_guest_activity = stayover_count > 0 or not departing_rooms.is_empty() or not arriving_rooms.is_empty()
	var deferrable_rooms = []
	var nondeferrable_rooms = []
	var deferrable_hours_by_room = {}
	var nondeferrable_hours_by_room = {}
	var deferrable_hours = 0.0
	var nondeferrable_hours = 0.0
	var carried_hours = 0.0
	for room_number in room_work:
		var room_hours = get_room_work_hours(int(room_number), departing_rooms, carried_hours_by_room)
		if carried_hours_by_room.has(str(room_number)):
			carried_hours += float(carried_hours_by_room[str(room_number)])
		if arriving_rooms.has(room_number):
			nondeferrable_rooms.append(room_number)
			nondeferrable_hours_by_room[str(room_number)] = room_hours
			nondeferrable_hours += room_hours
		else:
			deferrable_rooms.append(room_number)
			deferrable_hours_by_room[str(room_number)] = room_hours
			deferrable_hours += room_hours
	var fix_hours = get_fix_hours()
	var base_hours = fix_hours + stayover_count * STAY_HOURS if has_hotel_guest_activity else 0.0
	var total_needed = base_hours + deferrable_hours + nondeferrable_hours
	var minimum_needed = base_hours + nondeferrable_hours
	return {
		"base_hours": base_hours,
		"fix_hours": fix_hours,
		"has_hotel_guest_activity": has_hotel_guest_activity,
		"stayover_count": stayover_count,
		"departing_rooms": departing_rooms,
		"arriving_rooms": arriving_rooms,
		"carried_rooms": carried_rooms,
		"carried_hours": carried_hours,
		"room_work": room_work,
		"deferrable_rooms": deferrable_rooms,
		"nondeferrable_rooms": nondeferrable_rooms,
		"deferrable_hours_by_room": deferrable_hours_by_room,
		"nondeferrable_hours_by_room": nondeferrable_hours_by_room,
		"deferrable_count": deferrable_rooms.size(),
		"nondeferrable_count": nondeferrable_rooms.size(),
		"deferrable_hours": deferrable_hours,
		"nondeferrable_hours": nondeferrable_hours,
		"total_needed": total_needed,
		"minimum_needed": minimum_needed
	}

func get_carried_room_numbers_for_timestamp(timestamp: int) -> Array:
	if not should_include_carried_rooms(timestamp):
		return []
	return get_dirty_room_numbers()


func get_carried_room_hours_by_room_for_timestamp(timestamp: int) -> Dictionary:
	var result = {}
	if not should_include_carried_rooms(timestamp):
		return result
	for key in dirty_rooms.keys():
		var room_number = int(dirty_rooms[key].get("room", int(key)))
		result[str(room_number)] = float(dirty_rooms[key].get("hours", DEPARTURE_HOURS))
	return result


func should_include_carried_rooms(timestamp: int) -> bool:
	var today = Datum.get_timestamp()
	return timestamp == today or timestamp == today + 86400


func get_room_work_hours(room_number: int, departing_rooms: Array, carried_hours_by_room: Dictionary) -> float:
	var hours = 0.0
	if carried_hours_by_room.has(str(room_number)):
		hours += float(carried_hours_by_room[str(room_number)])
	if departing_rooms.has(room_number):
		hours += DEPARTURE_HOURS
	return hours if hours > 0.0 else DEPARTURE_HOURS


func get_fix_hours() -> float:
	return BASE_FIX_HOURS + get_extra_floor_fix_hours() + get_unlocked_department_fix_hours() + upgrade_fix_hours_bonus


func get_extra_floor_fix_hours() -> float:
	var rooms = get_node_or_null("/root/HotelManagement/Izby")
	var floor_count = 1
	if rooms != null and rooms.has_method("get_unlocked_floor_count"):
		floor_count = int(rooms.get_unlocked_floor_count())
	return max(floor_count - 1, 0) * FIX_HOURS_PER_EXTRA_FLOOR


func get_unlocked_department_fix_hours() -> float:
	if oddelenia == null or not oddelenia.has_method("is_department_unlocked"):
		return 0.0
	var bonus = 0.0
	for section in ["Recepcia"]:
		if bool(oddelenia.is_department_unlocked(section)):
			bonus += FIX_HOURS_PER_UNLOCKED_DEPARTMENT
	return bonus


func calculate_deferred_room_count(details: Dictionary, scheduled: float) -> int:
	return int(calculate_deferred_work(details, scheduled).get("count", 0))


func calculate_deferred_work(details: Dictionary, scheduled: float) -> Dictionary:
	var deferrable_rooms = details.get("deferrable_rooms", [])
	if not (deferrable_rooms is Array) or deferrable_rooms.is_empty():
		return {"count": 0, "hours": 0.0, "rooms": []}
	var base_hours = float(details.get("base_hours", 0.0))
	var nondeferrable_hours = float(details.get("nondeferrable_hours", 0.0))
	var hours_after_mandatory = max(0.0, scheduled - base_hours - nondeferrable_hours)
	var hours_by_room = details.get("deferrable_hours_by_room", {})
	var deferred_rooms = []
	var deferred_hours = 0.0
	for room_number in deferrable_rooms:
		var room_key = str(int(room_number))
		var room_hours = float(hours_by_room.get(room_key, DEPARTURE_HOURS)) if hours_by_room is Dictionary else DEPARTURE_HOURS
		if hours_after_mandatory >= room_hours:
			hours_after_mandatory -= room_hours
		else:
			deferred_rooms.append(int(room_number))
			deferred_hours += room_hours
	return {"count": deferred_rooms.size(), "hours": deferred_hours, "rooms": deferred_rooms}


func process_day(timestamp: int) -> Dictionary:
	sanitize_dirty_rooms()
	var details = get_workload_details(timestamp)
	var scheduled = get_scheduled_hours(timestamp)
	var status = get_workload_status(timestamp)
	if not bool(status.get("covered", false)):
		return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}
	var deferred_work = calculate_deferred_work(details, scheduled)
	var deferred_count = int(deferred_work.get("count", 0))
	var deferred_hours = float(deferred_work.get("hours", 0.0))
	var deferred_rooms = deferred_work.get("rooms", [])
	var hours_by_room = details.get("deferrable_hours_by_room", {})
	var next_dirty = {}
	for room_number in deferred_rooms:
		var room_key = str(int(room_number))
		next_dirty[str(room_number)] = {
			"room": int(room_number),
			"hours": float(hours_by_room.get(room_key, DEPARTURE_HOURS)) if hours_by_room is Dictionary else DEPARTURE_HOURS,
			"since": timestamp
		}
	dirty_rooms = next_dirty
	if deferred_count > 0:
		print("oddelenia housekeeping debug: neupratane izby prenesene: ", deferred_count, ", hodiny: ", deferred_hours)
	return {"deferred_rooms": deferred_count, "deferred_hours": deferred_hours, "rooms": deferred_rooms}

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


func get_scheduled_hours(timestamp: int) -> float:
	if zamestnanci != null and zamestnanci.has_method("get_section_scheduled_hours_for_day"):
		return float(zamestnanci.get_section_scheduled_hours_for_day(SECTION_ID, timestamp))
	return 0.0


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room))
	return result


func get_dirty_room_numbers() -> Array:
	sanitize_dirty_rooms()
	var result = []
	for key in dirty_rooms.keys():
		result.append(int(dirty_rooms[key].get("room", int(key))))
	result.sort()
	return result


func sanitize_dirty_rooms():
	if dirty_rooms.is_empty():
		return
	for key in dirty_rooms.keys().duplicate():
		var room_number = int(dirty_rooms[key].get("room", int(key)))
		if not is_unlocked_room_number(room_number):
			dirty_rooms.erase(key)
			continue
		if str(key) != str(room_number):
			var data = dirty_rooms[key]
			dirty_rooms.erase(key)
			dirty_rooms[str(room_number)] = data


func is_unlocked_room_number(room_number: int) -> bool:
	var rooms = get_node_or_null("/root/HotelManagement/Izby")
	if rooms == null or not rooms.has_method("get_room_by_number"):
		return true
	var room = rooms.get_room_by_number(room_number)
	return not room.is_empty() and bool(room.get("unlocked", false))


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


func format_hours(hours: float) -> String:
	if zamestnanci != null and zamestnanci.has_method("format_hours"):
		return str(zamestnanci.format_hours(hours))
	return "%.1fh" % hours


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"housekeeping_fix_hours_set":
			upgrade_fix_hours_bonus = value
		"housekeeping_fix_hours_delta":
			upgrade_fix_hours_bonus += value
		_:
			print("oddelenia housekeeping debug: efekt vylepšenia pripravený: ", effect)
