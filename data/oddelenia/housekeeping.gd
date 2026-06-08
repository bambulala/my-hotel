extends Node

const SECTION_ID = "Housekeeping"
const BASE_FIX_HOURS = 5.5
const FIX_HOURS_PER_EXTRA_FLOOR = 0.5
const FIX_HOURS_PER_UNLOCKED_DEPARTMENT = 0.5
const DEPARTURE_HOURS = 1.0
const STAY_HOURS = 20.0 / 60.0

var oddelenia = null
var zamestnanci = null
var reservations = []
var dirty_rooms = {}
var upgrade_fix_hours_bonus = 0.0


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_section_id() -> String:
	return SECTION_ID


func get_workload_status(timestamp: int) -> Dictionary:
	var details = get_workload_details(timestamp)
	var needed = float(details.get("total_needed", 0.0))
	var minimum_needed = float(details.get("minimum_needed", needed))
	var scheduled = get_scheduled_hours(timestamp)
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
		var deferred_rooms = calculate_deferred_room_count(details, scheduled)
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


func get_needed_hours(timestamp: int) -> float:
	return float(get_workload_details(timestamp).get("total_needed", 0.0))


func get_workload_details(timestamp: int) -> Dictionary:
	var stayover_count = get_stayover_room_count(timestamp)
	var departing_rooms = get_departing_room_numbers(timestamp)
	var arriving_rooms = get_arriving_room_numbers(timestamp)
	var carried_rooms = get_dirty_room_numbers()
	var room_work = merge_room_numbers(departing_rooms, carried_rooms)
	var has_hotel_guest_activity = stayover_count > 0 or not departing_rooms.is_empty() or not arriving_rooms.is_empty()
	var deferrable_rooms = []
	var nondeferrable_rooms = []
	for room_number in room_work:
		if arriving_rooms.has(room_number):
			nondeferrable_rooms.append(room_number)
		else:
			deferrable_rooms.append(room_number)
	var fix_hours = get_fix_hours()
	var base_hours = fix_hours + stayover_count * STAY_HOURS if has_hotel_guest_activity else 0.0
	var total_needed = base_hours + room_work.size() * DEPARTURE_HOURS
	var minimum_needed = base_hours + nondeferrable_rooms.size() * DEPARTURE_HOURS
	return {
		"base_hours": base_hours,
		"fix_hours": fix_hours,
		"has_hotel_guest_activity": has_hotel_guest_activity,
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
	var deferrable_rooms = details.get("deferrable_rooms", [])
	var deferrable_count = deferrable_rooms.size() if deferrable_rooms is Array else int(details.get("deferrable_count", 0))
	var base_hours = float(details.get("base_hours", 0.0))
	var nondeferrable_count = int(details.get("nondeferrable_count", 0))
	var hours_after_mandatory = max(0.0, scheduled - base_hours - nondeferrable_count * DEPARTURE_HOURS)
	var cleaned_deferrable = int(floor(hours_after_mandatory / DEPARTURE_HOURS)) if DEPARTURE_HOURS > 0.0 else deferrable_count
	return clamp(deferrable_count - cleaned_deferrable, 0, deferrable_count)


func process_day(timestamp: int) -> Dictionary:
	var details = get_workload_details(timestamp)
	var scheduled = get_scheduled_hours(timestamp)
	var status = get_workload_status(timestamp)
	if not bool(status.get("covered", false)):
		return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}
	var deferrable_rooms = details.get("deferrable_rooms", [])
	var deferred_count = calculate_deferred_room_count(details, scheduled)
	var deferred_rooms = []
	for i in range(deferrable_rooms.size()):
		var room_number = int(deferrable_rooms[i])
		if i >= deferrable_rooms.size() - deferred_count:
			deferred_rooms.append(room_number)
	var next_dirty = {}
	for room_number in deferred_rooms:
		next_dirty[str(room_number)] = {
			"room": room_number,
			"hours": DEPARTURE_HOURS,
			"since": timestamp
		}
	dirty_rooms = next_dirty
	var deferred_hours = deferred_count * DEPARTURE_HOURS
	if deferred_count > 0:
		print("oddelenia housekeeping debug: neupratané izby prenesené: ", deferred_count, ", hodiny: ", deferred_hours)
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
	var result = []
	for key in dirty_rooms.keys():
		result.append(int(dirty_rooms[key].get("room", int(key))))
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
