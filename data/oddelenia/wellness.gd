extends Node

const SECTION_ID = "Wellness"
const SERVICE_POSITIONS = ["vedúci wellnessu", "pracovník wellnessu", "brigádnik wellnessu"]
const CLEANING_POSITIONS = ["upratovačka wellnessu"]
const LIFEGUARD_POSITION = "plavčík"
const LIFEGUARD_CLEANING_SHARE = 0.5
const DEFAULT_HOTEL_GUEST_CHANCE = 0.5
const DEFAULT_SERVICE_MINUTES_PER_GUEST = 20.0
const DEFAULT_CLEANING_FIX_HOURS = 2.0
const DEFAULT_CLEANING_MINUTES_PER_GUEST = 15.0
const MIN_WELLNESS_WORKLOAD_MINUTES = 0.0
const MIN_WELLNESS_CLEANING_FIX_HOURS = 0.0
const DEFAULT_EXTERNAL_GUEST_MIN = 0
const DEFAULT_EXTERNAL_GUEST_MAX = 5
const UNSERVED_RATING_PENALTY = 0.3
const DIRTY_RATING_PENALTY = 0.1

var oddelenia = null
var zamestnanci = null
var reservations = []
var processed_days = {}
var hotel_guest_chance = DEFAULT_HOTEL_GUEST_CHANCE
var service_minutes_per_guest = DEFAULT_SERVICE_MINUTES_PER_GUEST
var cleaning_fix_hours = DEFAULT_CLEANING_FIX_HOURS
var cleaning_minutes_per_guest = DEFAULT_CLEANING_MINUTES_PER_GUEST
var external_guest_min = DEFAULT_EXTERNAL_GUEST_MIN
var external_guest_max = DEFAULT_EXTERNAL_GUEST_MAX
var pool_unlocked = false


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_workload_status(timestamp: int) -> Dictionary:
	var guest_count = get_active_hotel_guest_count(timestamp)
	var max_service_hours = get_service_hours_for_guests(guest_count)
	var max_cleaning_hours = get_cleaning_hours_for_guests(guest_count)
	var service_hours = get_scheduled_service_hours(timestamp)
	var cleaner_hours = get_scheduled_cleaning_hours(timestamp)
	var lifeguard_hours = get_scheduled_lifeguard_hours(timestamp)
	var lifeguard_cleaning_hours = get_lifeguard_cleaning_hours(timestamp)
	var service_remaining = max(max_service_hours - service_hours, 0.0)
	var cleaning_after_cleaner = max(max_cleaning_hours - cleaner_hours, 0.0)
	var cleaning_after_lifeguard = max(cleaning_after_cleaner - lifeguard_cleaning_hours, 0.0)
	var service_left_after_guests = max(service_hours - max_service_hours, 0.0)
	var cleaning_remaining = max(cleaning_after_lifeguard - service_left_after_guests, 0.0)
	var lifeguard_covered = not pool_unlocked or lifeguard_hours > 0.0
	var wellness_workload_text = "ok" if service_remaining <= 0.0 and cleaning_remaining <= 0.0 and lifeguard_covered else format_hours(service_remaining) + "/" + format_hours(cleaning_remaining)
	var messages = []
	if not lifeguard_covered:
		messages.append("Wellness: bazén nemá vykrytého plavčíka.")
	return {
		"text": "",
		"remaining": service_remaining + cleaning_remaining,
		"covered": lifeguard_covered,
		"needed": max_service_hours + max_cleaning_hours,
		"scheduled": service_hours + cleaner_hours + lifeguard_cleaning_hours,
		"messages": messages,
		"rows": {
			"wellness_guests": {
				"text": str(guest_count),
				"remaining": 0.0,
				"covered": true,
				"needed": float(guest_count),
				"scheduled": 0.0,
				"tooltip": "ubytovaní hostia, ktorí môžu navštíviť wellness: " + str(guest_count)
			},
			"wellness_max": {
				"text": wellness_workload_text,
				"remaining": service_remaining + cleaning_remaining,
				"covered": lifeguard_covered,
				"needed": max_service_hours + max_cleaning_hours,
				"scheduled": service_hours + cleaner_hours + lifeguard_cleaning_hours,
				"tooltip": "ostáva obsluha: " + format_hours(service_remaining) + ", ostáva upratovanie: " + format_hours(cleaning_remaining) + "\nmax. obsluha: " + format_hours(max_service_hours) + ", max. upratovanie: " + format_hours(max_cleaning_hours)
			}
		}
	}


func process_day(timestamp: int) -> Dictionary:
	var day_key = get_day_key(timestamp)
	if processed_days.has(day_key):
		var stored = processed_days[day_key].duplicate(true)
		stored["newly_processed"] = false
		return stored
	var service_hours = get_scheduled_service_hours(timestamp)
	var cleaner_hours = get_scheduled_cleaning_hours(timestamp)
	var lifeguard_cleaning_hours = get_lifeguard_cleaning_hours(timestamp)
	var service_capacity = int(floor(service_hours / get_service_hours_for_one_guest()))
	var entries = roll_hotel_wellness_visitors(timestamp)
	var wanted_visitors = get_entry_total(entries, "wanted")
	var remaining_service_capacity = max(service_capacity, 0)
	var served_visitors = 0
	var unserved_visitors = 0
	for entry in entries:
		var wanted = int(entry.get("wanted", 0))
		var served = min(wanted, remaining_service_capacity)
		entry["served"] = served
		entry["unserved"] = max(wanted - served, 0)
		remaining_service_capacity -= served
		served_visitors += served
		unserved_visitors += int(entry.get("unserved", 0))
		apply_rating_penalty_for_entry(entry, int(entry.get("unserved", 0)), UNSERVED_RATING_PENALTY, "wellness bez obsluhy", timestamp)

	var service_hours_used = get_service_hours_for_guests(served_visitors)
	var cleaning_needed = get_cleaning_hours_for_guests(served_visitors)
	var cleaning_after_cleaner = max(cleaning_needed - cleaner_hours, 0.0)
	var cleaning_done_by_lifeguard = min(lifeguard_cleaning_hours, cleaning_after_cleaner)
	var cleaning_after_lifeguard = max(cleaning_after_cleaner - cleaning_done_by_lifeguard, 0.0)
	var service_hours_after_guests = max(service_hours - service_hours_used, 0.0)
	var cleaning_done_by_service = min(service_hours_after_guests, cleaning_after_lifeguard)
	var cleaning_deficit = max(cleaning_after_lifeguard - cleaning_done_by_service, 0.0)
	var dirty_guest_count = get_guest_count_from_cleaning_deficit(cleaning_deficit, served_visitors)
	apply_dirty_wellness_penalties(entries, dirty_guest_count, timestamp)

	var service_hours_free = max(service_hours_after_guests - cleaning_done_by_service, 0.0)
	var external_guests = roll_external_guest_count()
	var external_capacity = int(floor(service_hours_free / get_external_hours_for_one_guest()))
	var served_external = min(external_guests, max(external_capacity, 0))
	var summary = {
		"hotel_guests": get_active_hotel_guest_count(timestamp),
		"wanted_hotel_visitors": wanted_visitors,
		"served_hotel_visitors": served_visitors,
		"unserved_hotel_visitors": unserved_visitors,
		"dirty_hotel_visitors": dirty_guest_count,
		"external_guests": external_guests,
		"served_external_guests": served_external,
		"service_hours": service_hours,
		"cleaner_hours": cleaner_hours,
		"lifeguard_cleaning_hours": lifeguard_cleaning_hours,
		"service_hours_needed": service_hours_used,
		"cleaning_hours_needed": cleaning_needed,
		"cleaning_hours_deficit": cleaning_deficit,
		"free_service_hours": service_hours_free,
		"newly_processed": true
	}
	processed_days[day_key] = summary.duplicate(true)
	print("oddelenia wellness debug: ", day_key, " wellness hostia ", served_visitors, "/", wanted_visitors, ", bez obsluhy ", unserved_visitors, ", neupratané ", dirty_guest_count, ", externí ", served_external, "/", external_guests)
	return summary


func roll_hotel_wellness_visitors(timestamp: int) -> Array:
	var result = []
	for reservation in get_active_hotel_reservations(timestamp):
		if not is_active_hotel_reservation(reservation, timestamp):
			continue
		var guests = int(reservation.get("stay", {}).get("guest_count", 0))
		var wanted = 0
		for _i in range(max(guests, 0)):
			if randf() <= hotel_guest_chance:
				wanted += 1
		if wanted > 0:
			result.append({
				"reservation": reservation,
				"guest_count": guests,
				"wanted": wanted,
				"served": 0,
				"unserved": 0
			})
	return result


func apply_dirty_wellness_penalties(entries: Array, dirty_guest_count: int, timestamp: int):
	var remaining_dirty = max(dirty_guest_count, 0)
	for entry in entries:
		if remaining_dirty <= 0:
			return
		var served = int(entry.get("served", 0))
		if served <= 0:
			continue
		var affected = min(served, remaining_dirty)
		apply_rating_penalty_for_entry(entry, affected, DIRTY_RATING_PENALTY, "wellness neuprataný", timestamp)
		remaining_dirty -= affected


func apply_rating_penalty_for_entry(entry: Dictionary, affected_guests: int, penalty_per_guest: float, reason: String, timestamp: int):
	if affected_guests <= 0:
		return
	var reservation = entry.get("reservation", {})
	if not (reservation is Dictionary) or reservation.is_empty():
		return
	var reservation_guests = max(int(entry.get("guest_count", reservation.get("stay", {}).get("guest_count", 1))), 1)
	var weighted_penalty = round_rating_penalty(float(penalty_per_guest) * float(affected_guests) / float(reservation_guests))
	if weighted_penalty <= 0.0:
		return
	reservation["rating_penalty"] = round_rating_penalty(float(reservation.get("rating_penalty", 0.0)) + weighted_penalty)
	var items = reservation.get("rating_penalty_items", [])
	if not (items is Array):
		items = []
	items.append({
		"source": "wellness",
		"reason": reason,
		"timestamp": timestamp,
		"affected_guests": affected_guests,
		"penalty": weighted_penalty
	})
	reservation["rating_penalty_items"] = items


func get_guest_count_from_cleaning_deficit(cleaning_deficit: float, served_visitors: int) -> int:
	if served_visitors <= 0 or cleaning_deficit <= 0.0:
		return 0
	var per_guest_hours = get_cleaning_hours_for_one_guest()
	if per_guest_hours <= 0.0:
		return 0
	return min(int(ceil(cleaning_deficit / per_guest_hours)), served_visitors)


func get_entry_total(entries: Array, key: String) -> int:
	var total = 0
	for entry in entries:
		total += int(entry.get(key, 0))
	return total


func get_daily_aggregate(timestamp: int) -> Dictionary:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_daily_reservation_aggregate"):
		return source.get_daily_reservation_aggregate(timestamp)
	return {}


func get_active_hotel_reservations(timestamp: int) -> Array:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_reservations_active_on"):
		return source.get_reservations_active_on(timestamp)
	return reservations


func get_active_hotel_guest_count(timestamp: int) -> int:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("active_hotel_guests"):
		return int(aggregate.get("active_hotel_guests", 0))
	var total = 0
	for reservation in get_active_hotel_reservations(timestamp):
		if is_active_hotel_reservation(reservation, timestamp):
			total += int(reservation.get("stay", {}).get("guest_count", 0))
	return total


func is_active_hotel_reservation(reservation: Dictionary, timestamp: int) -> bool:
	var status = str(reservation.get("status", ""))
	if status in ["new", "partial", "rejected_today", "checked_out"]:
		return false
	if get_assigned_room_numbers(reservation).is_empty():
		return false
	var stay = reservation.get("stay", {})
	return timestamp >= int(stay.get("arrival", 0)) and timestamp < int(stay.get("departure", 0))


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		if room is Dictionary:
			result.append(int(room.get("number", 0)))
		else:
			result.append(int(room))
	return result


func get_scheduled_service_hours(timestamp: int) -> float:
	return get_scheduled_hours_for_positions(timestamp, SERVICE_POSITIONS)


func get_scheduled_cleaning_hours(timestamp: int) -> float:
	return get_scheduled_hours_for_positions(timestamp, CLEANING_POSITIONS)


func get_scheduled_lifeguard_hours(timestamp: int) -> float:
	return get_scheduled_hours_for_positions(timestamp, [LIFEGUARD_POSITION])


func get_lifeguard_cleaning_hours(timestamp: int) -> float:
	return get_scheduled_lifeguard_hours(timestamp) * LIFEGUARD_CLEANING_SHARE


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


func get_service_hours_for_guests(guest_count: int) -> float:
	return float(max(guest_count, 0)) * get_service_hours_for_one_guest()


func get_cleaning_hours_for_guests(guest_count: int) -> float:
	return max(cleaning_fix_hours, MIN_WELLNESS_CLEANING_FIX_HOURS) + float(max(guest_count, 0)) * get_cleaning_hours_for_one_guest()


func get_service_hours_for_one_guest() -> float:
	return clamp_workload_minutes(service_minutes_per_guest) / 60.0


func get_cleaning_hours_for_one_guest() -> float:
	return clamp_workload_minutes(cleaning_minutes_per_guest) / 60.0


func get_external_hours_for_one_guest() -> float:
	return get_service_hours_for_one_guest() + get_cleaning_hours_for_one_guest()


func roll_external_guest_count() -> int:
	var safe_min = min(external_guest_min, external_guest_max)
	var safe_max = max(external_guest_min, external_guest_max)
	return randi_range(max(safe_min, 0), max(safe_max, 0))


func clamp_workload_minutes(value: float) -> float:
	return max(value, MIN_WELLNESS_WORKLOAD_MINUTES)

func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"wellness_pool_unlocked":
			pool_unlocked = bool(effect.get("value", true))
		"wellness_hotel_guest_chance_set":
			hotel_guest_chance = clamp(value, 0.0, 1.0)
		"wellness_hotel_guest_chance_delta":
			hotel_guest_chance = clamp(hotel_guest_chance + value, 0.0, 1.0)
		"wellness_service_minutes_set":
			service_minutes_per_guest = clamp_workload_minutes(value)
		"wellness_service_minutes_delta":
			service_minutes_per_guest = clamp_workload_minutes(service_minutes_per_guest + value)
		"wellness_service_minutes_multiplier":
			service_minutes_per_guest = clamp_workload_minutes(service_minutes_per_guest * value)
		"wellness_cleaning_fix_hours_set":
			cleaning_fix_hours = max(value, MIN_WELLNESS_CLEANING_FIX_HOURS)
		"wellness_cleaning_fix_hours_delta":
			cleaning_fix_hours = max(cleaning_fix_hours + value, MIN_WELLNESS_CLEANING_FIX_HOURS)
		"wellness_cleaning_minutes_set":
			cleaning_minutes_per_guest = clamp_workload_minutes(value)
		"wellness_cleaning_minutes_delta":
			cleaning_minutes_per_guest = clamp_workload_minutes(cleaning_minutes_per_guest + value)
		"wellness_cleaning_minutes_multiplier":
			cleaning_minutes_per_guest = clamp_workload_minutes(cleaning_minutes_per_guest * value)
		"wellness_external_guest_min_set":
			external_guest_min = max(int(effect.get("value", 0)), 0)
		"wellness_external_guest_max_set":
			external_guest_max = max(int(effect.get("value", 0)), 0)
		"wellness_external_guest_min_delta":
			external_guest_min = max(external_guest_min + int(effect.get("value", 0)), 0)
		"wellness_external_guest_max_delta":
			external_guest_max = max(external_guest_max + int(effect.get("value", 0)), 0)
		_:
			print("oddelenia wellness debug: efekt vylepšenia pripravený: ", effect)


func get_day_key(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]


func round_rating_penalty(value: float) -> float:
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
