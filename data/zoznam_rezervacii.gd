extends Node

var all_reservations = []
var today_new_reservations = []
var start_boost_used = false

const STATUS_REJECTED_TODAY = "rejected_today"
const STATUS_CONFIRMED_REJECTION_PENDING = "confirmed_rejection_pending"
const STATUS_CONFIRMED_REJECTED = "confirmed_rejected"
const CONFIRMED_REJECTION_REVIEW_CHANCE = 0.15

const START_BOOST_RESERVATION_COUNT = 10
const START_BOOST_YEAR = 2000
const START_BOOST_MONTH = 1
const START_BOOST_ARRIVAL_MIN_DAY = 2
const START_BOOST_ARRIVAL_MAX_DAY = 5

@onready var generator = get_node_or_null("../Generovanie")


func _ready():
	if generator == null:
		push_error("zoznam rezervacii: node Generovanie sa nenasiel pri " + str(get_path()))
		return
	if generator.has_method("load_generation_data"):
		generator.load_generation_data()
	generate_reservations_for_today(true)
	print_reservation_list()


func generate_reservations_for_today(include_start_boost = false):
	today_new_reservations.clear()
	var amount = generator.gen_daily_reservation_count()
	for i in range(amount):
		var reservation = generator.gen_res(false, false)
		add_reservation(reservation)
	if include_start_boost and not start_boost_used:
		generate_start_boost_reservations()
		start_boost_used = true
	print_new_reservations()


func generate_start_boost_reservations():
	for i in range(START_BOOST_RESERVATION_COUNT):
		var reservation = generator.gen_res(false, false)
		var arrival_day = START_BOOST_ARRIVAL_MIN_DAY + (i % (START_BOOST_ARRIVAL_MAX_DAY - START_BOOST_ARRIVAL_MIN_DAY + 1))
		set_reservation_arrival_day(reservation, START_BOOST_YEAR, START_BOOST_MONTH, arrival_day)
		add_reservation(reservation)
	print("zoznam rezervácií debug: štartovací boost +", START_BOOST_RESERVATION_COUNT, " rezervácií, príchody ", START_BOOST_ARRIVAL_MIN_DAY, ".-", START_BOOST_ARRIVAL_MAX_DAY, ".", START_BOOST_MONTH, ".", START_BOOST_YEAR)


func add_reservation(reservation: Dictionary):
	all_reservations.append(reservation)
	today_new_reservations.append(reservation)


func set_reservation_arrival_day(reservation: Dictionary, year: int, month: int, day: int):
	var arrival = create_date(year, month, day)
	var nights = int(reservation.get("stay", {}).get("nights", 1))
	reservation["stay"]["arrival"] = arrival
	reservation["stay"]["departure"] = arrival + max(nights, 1) * 86400
	reservation["stay"]["arrival_offset"] = int((arrival - Datum.get_timestamp()) / 86400)


func debug_generate_reservations(amount: int):
	today_new_reservations.clear()
	for i in range(max(amount, 0)):
		var reservation = generator.gen_res(false, false)
		add_reservation(reservation)
	print("zoznam rezervácií debug: debug vygenerovaných rezervácií: ", today_new_reservations.size())
	print_new_reservations()


func debug_clear_all_reservations() -> int:
	var removed = all_reservations.size()
	all_reservations.clear()
	today_new_reservations.clear()
	print("zoznam rezervácií debug: debug vymazané všetky rezervácie, počet: ", removed)
	return removed


func print_new_reservations():
	print(generator.format_date(Datum.get_timestamp()), " nové rezervácie: ")
	for reservation in today_new_reservations:
		print(generator.format_reservation_debug(reservation))


func print_reservation_list():
	print("zoznam rezervácií, počet: ", all_reservations.size())
	for reservation in get_sorted_reservations():
		print(format_reservation_row(reservation))


func format_meal_summary(service_data: Dictionary) -> String:
	var has_breakfast = bool(service_data.get("breakfast", {}).get("selected", false))
	var has_dinner = bool(service_data.get("dinner", {}).get("selected", false))
	if has_breakfast and has_dinner:
		return "polpenzia"
	if has_breakfast:
		return "raňajky"
	if has_dinner:
		return "večere"
	return "-"


func get_meal_price(reservation: Dictionary) -> float:
	var prices = reservation.get("prices", {})
	return round_money(float(prices.get("breakfast", 0.0)) + float(prices.get("dinner", 0.0)))


func get_accommodation_price(reservation: Dictionary) -> float:
	return round_money(float(reservation.get("prices", {}).get("accommodation", 0.0)))


func get_extras_price(reservation: Dictionary) -> float:
	return round_money(float(reservation.get("prices", {}).get("extras", 0.0)))


func get_total_table_price(reservation: Dictionary) -> float:
	return round_money(get_meal_price(reservation) + get_accommodation_price(reservation) + get_extras_price(reservation))


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0

func get_sorted_reservations() -> Array:
	var sorted = all_reservations.duplicate()
	sorted.sort_custom(func(a, b): return reservation_goes_before(a, b))
	return sorted


func reservation_goes_before(a: Dictionary, b: Dictionary) -> bool:
	var a_category = get_reservation_sort_category(a)
	var b_category = get_reservation_sort_category(b)
	if a_category != b_category:
		return a_category < b_category
	if a_category == 0:
		return int(a["id"]) > int(b["id"])
	if a_category == 6:
		return int(a["id"]) > int(b["id"])
	var a_arrival = int(a["stay"]["arrival"])
	var b_arrival = int(b["stay"]["arrival"])
	if a_arrival != b_arrival:
		return a_arrival < b_arrival
	return get_first_assigned_room_number(a) < get_first_assigned_room_number(b)


func get_reservation_sort_category(reservation: Dictionary) -> int:
	var today = Datum.get_timestamp()
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	if is_today_new_reservation(reservation):
		return 0
	if is_permanently_rejected_reservation(reservation):
		return 6
	if is_pending_confirmed_rejection(reservation):
		return 1
	if not has_assigned_room(reservation) or is_temporary_rejected_reservation(reservation):
		return 1
	if arrival == today:
		return 2
	if arrival < today and departure > today:
		return 3
	if departure == today:
		return 4
	if arrival > today:
		return 5
	return 6


func is_today_new_reservation(reservation: Dictionary) -> bool:
	var reservation_id = int(reservation.get("id", -1))
	for today_reservation in today_new_reservations:
		if int(today_reservation.get("id", -2)) == reservation_id:
			return true
	return false


func has_assigned_room(reservation: Dictionary) -> bool:
	return reservation.get("assigned_rooms", []).size() > 0


func find_reservation_by_id(reservation_id: int) -> Dictionary:
	for reservation in all_reservations:
		if int(reservation.get("id", -1)) == reservation_id:
			return reservation
	return {}


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		if room is Dictionary:
			result.append(int(room.get("number", 0)))
		else:
			result.append(int(room))
	return result


func is_room_available_for_reservation(room_number: int, reservation: Dictionary) -> bool:
	var calendar = get_node_or_null("/root/HotelManagement/Kalendar")
	if calendar != null and calendar.has_method("is_room_blocked_for_reservation"):
		if bool(calendar.is_room_blocked_for_reservation(room_number, reservation)):
			return false
	var target_slots = get_reservation_slots(reservation)
	for other in all_reservations:
		if int(other.get("id", -1)) == int(reservation.get("id", -2)):
			continue
		if is_rejected_reservation(other):
			continue
		if not get_assigned_room_numbers(other).has(room_number):
			continue
		if slots_overlap(target_slots, get_reservation_slots(other)):
			return false
	return true


func get_reservation_slots(reservation: Dictionary) -> Array:
	var slots = []
	var stay = reservation.get("stay", {})
	var arrival = int(stay.get("arrival", 0))
	var departure = int(stay.get("departure", 0))
	var current = arrival
	while current <= departure:
		if current == arrival:
			slots.append(get_slot_key(current, "poobede"))
		elif current == departure:
			slots.append(get_slot_key(current, "doobeda"))
		else:
			slots.append(get_slot_key(current, "doobeda"))
			slots.append(get_slot_key(current, "poobede"))
		current += 86400
	return slots


func get_slot_key(timestamp: int, slot: String) -> String:
	return str(timestamp) + "_" + slot


func slots_overlap(a: Array, b: Array) -> bool:
	for slot in a:
		if b.has(slot):
			return true
	return false


func has_unresolved_reservations(room_completion_checker: Callable) -> bool:
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		if room_completion_checker.is_valid():
			if not bool(room_completion_checker.call(reservation)):
				return true
		elif not has_assigned_room(reservation):
			return true
	return false


func is_rejected_reservation(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	return status == STATUS_REJECTED_TODAY or status == STATUS_CONFIRMED_REJECTION_PENDING or status == STATUS_CONFIRMED_REJECTED


func is_temporary_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == STATUS_REJECTED_TODAY


func is_pending_confirmed_rejection(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == STATUS_CONFIRMED_REJECTION_PENDING


func is_permanently_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == STATUS_CONFIRMED_REJECTED


func remove_rejected_reservations() -> Array:
	var removed = []
	for i in range(all_reservations.size() - 1, -1, -1):
		if is_temporary_rejected_reservation(all_reservations[i]):
			removed.append(all_reservations[i])
			all_reservations.remove_at(i)
	remove_reservations_from_array_by_ids(today_new_reservations, get_reservation_ids(removed))
	if generator != null and "generated_reservations" in generator:
		remove_reservations_from_array_by_ids(generator.generated_reservations, get_reservation_ids(removed))
	return removed


func remove_old_checked_out_reservations(current_date: int, history_months: int) -> Array:
	var cutoff = shift_months_timestamp(current_date, -history_months)
	var removed = []
	for i in range(all_reservations.size() - 1, -1, -1):
		var reservation = all_reservations[i]
		if should_remove_old_checked_out_reservation(reservation, cutoff):
			removed.append(reservation)
			all_reservations.remove_at(i)
	remove_reservations_from_array_by_ids(today_new_reservations, get_reservation_ids(removed))
	if generator != null and "generated_reservations" in generator:
		remove_reservations_from_array_by_ids(generator.generated_reservations, get_reservation_ids(removed))
	return removed


func should_remove_old_checked_out_reservation(reservation: Dictionary, cutoff: int) -> bool:
	if is_temporary_rejected_reservation(reservation) or is_pending_confirmed_rejection(reservation):
		return false
	if is_permanently_rejected_reservation(reservation):
		var finalized_on = int(reservation.get("rejection_finalized_on", 0))
		return finalized_on > 0 and finalized_on < cutoff
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	return departure > 0 and departure < cutoff


func update_day_statuses(today: int, room_completion_checker: Callable):
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		var arrival = int(reservation.get("stay", {}).get("arrival", 0))
		var departure = int(reservation.get("stay", {}).get("departure", 0))
		var complete = false
		if room_completion_checker.is_valid():
			complete = bool(room_completion_checker.call(reservation))
		else:
			complete = has_assigned_room(reservation)
		if departure <= today:
			reservation["status"] = "checked_out"
		elif arrival <= today and departure > today:
			reservation["status"] = "checked_in"
		elif complete:
			reservation["status"] = "assigned"
		elif has_assigned_room(reservation):
			reservation["status"] = "partial"
		else:
			reservation["status"] = "new"


func process_arrivals_for_date(date: int, room_completion_checker: Callable) -> int:
	var count = 0
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		var complete = bool(room_completion_checker.call(reservation)) if room_completion_checker.is_valid() else has_assigned_room(reservation)
		if int(reservation.get("stay", {}).get("arrival", 0)) == date and complete:
			reservation["status"] = "checked_in"
			count += 1
	return count


func process_departures_for_date(date: int, total_price_getter: Callable, review_creator: Callable) -> Dictionary:
	var earned = 0.0
	var departing_count = 0
	var review_count = 0
	var departed_reservations = []
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("departure", 0)) == date:
			if total_price_getter.is_valid():
				earned += float(total_price_getter.call(reservation))
			else:
				earned += float(reservation.get("prices", {}).get("total", 0.0))
			reservation["status"] = "checked_out"
			if review_creator.is_valid() and bool(review_creator.call(reservation)):
				review_count += 1
			departing_count += 1
			departed_reservations.append(reservation)
	print("zoznam rezervacii debug: odubytovane dnes: ", departing_count, ", recenzie: ", review_count, ", zarobene: ", earned)
	return {
		"count": departing_count,
		"earned": earned,
		"reviews": review_count,
		"reservations": departed_reservations
	}


func process_confirmed_rejections_for_date(date: int) -> Dictionary:
	var finalized_count = 0
	var review_count = 0
	var finalized_reservations = []
	for reservation in all_reservations:
		if not is_pending_confirmed_rejection(reservation):
			continue
		reservation["status"] = STATUS_CONFIRMED_REJECTED
		reservation["assigned_rooms"] = []
		reservation["rejection_finalized_on"] = date
		zero_reservation_prices(reservation)
		if maybe_create_confirmed_rejection_review(reservation):
			review_count += 1
		finalized_count += 1
		finalized_reservations.append(reservation)
	if finalized_count > 0:
		print("zoznam rezervacii debug: definitivne odmietnute potvrdene rezervacie: ", finalized_count, ", negativne recenzie: ", review_count)
	return {
		"count": finalized_count,
		"reviews": review_count,
		"reservations": finalized_reservations
	}


func zero_reservation_prices(reservation: Dictionary):
	var prices = reservation.get("prices", {})
	prices["breakfast"] = 0.0
	prices["dinner"] = 0.0
	prices["accommodation"] = 0.0
	prices["accommodation_per_night"] = 0.0
	prices["extras"] = 0.0
	prices["total"] = 0.0
	prices["accommodation_locked"] = true
	reservation["prices"] = prices


func maybe_create_confirmed_rejection_review(reservation: Dictionary) -> bool:
	if reservation.has("review"):
		return bool(reservation.get("review", {}).get("left", false))
	if randf() > CONFIRMED_REJECTION_REVIEW_CHANCE:
		reservation["review"] = {
			"left": false,
			"group": "zrusena potvrdena rezervacia",
			"requirements_fulfilled": false
		}
		return false
	reservation["review"] = {
		"left": true,
		"rating": 1.0,
		"group": "zrusena potvrdena rezervacia",
		"requirements_fulfilled": false
	}
	return true


func get_reservation_ids(source: Array) -> Array:
	var ids = []
	for reservation in source:
		ids.append(int(reservation.get("id", -1)))
	return ids


func remove_reservations_from_array_by_ids(target: Array, ids: Array):
	for i in range(target.size() - 1, -1, -1):
		if ids.has(int(target[i].get("id", -2))):
			target.remove_at(i)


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


func create_date(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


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
	return year % 400 == 0 or (year % 4 == 0 and year % 100 != 0)


func get_first_assigned_room_number(reservation: Dictionary) -> int:
	var rooms = reservation.get("assigned_rooms", [])
	if rooms.is_empty():
		return 999999
	var first_room = rooms[0]
	if first_room is Dictionary:
		return int(first_room.get("number", 999999))
	return int(first_room)


func get_room_text(reservation: Dictionary) -> String:
	if is_rejected_reservation(reservation):
		return "odmietnutá"
	if not has_assigned_room(reservation):
		return "bez izby"
	return str(get_first_assigned_room_number(reservation))


func get_guest_name(reservation: Dictionary) -> String:
	return str(reservation["guest"]["first_name"]) + " " + str(reservation["guest"]["last_name"])


func format_reservation_row(reservation: Dictionary) -> String:
	return "izba: %s | id: %d | host: %s | osoby: %d | noci: %d | príchod: %s | odchod: %s | typ izby: %s | strava: %s | požiadavky: %s | cena: %s | status: %s" % [
		get_room_text(reservation),
		int(reservation["id"]),
		get_guest_name(reservation),
		int(reservation["stay"]["guest_count"]),
		int(reservation["stay"]["nights"]),
		generator.format_date(reservation["stay"]["arrival"]),
		generator.format_date(reservation["stay"]["departure"]),
		str(reservation["room_request"].get("text", "")),
		generator.format_services(reservation["services"]),
		generator.format_requirements(reservation["requirements"]),
		generator.format_price(float(reservation["prices"]["total"])),
		str(reservation.get("status", "new"))
	]
