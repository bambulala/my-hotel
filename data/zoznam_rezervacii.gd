extends Node

const ROOM_DETAILING_REVIEW_CHANCE_BONUS = 0.10
const SECONDS_PER_DAY = 86400
const HOTEL_CLOSURE_RESERVATION_LOSS_CHANCE = 0.50

var all_reservations = []
var today_new_reservations = []
var start_boost_used = false
var daily_aggregate_cache = {}
var room_slot_occupancy_cache = {}
var room_slot_occupancy_cache_valid = false
var reservation_day_index_cache = {}
var reservation_day_index_valid = false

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
	call_deferred("generate_initial_reservations")


func generate_initial_reservations():
	generate_reservations_for_today(true)
	print_reservation_list()


func prepare_generator_for_generation() -> bool:
	if generator == null:
		push_error("zoznam rezervacii: rezervacie sa negeneruju, node Generovanie chyba")
		return false
	request_generator_synchronization()
	if generator.has_method("has_synchronized_room_offers") and not bool(generator.has_synchronized_room_offers()):
		push_error("zoznam rezervacii: rezervacie sa negeneruju, generator nema synchronizovane izby")
		return false
	return true


func request_generator_synchronization():
	var node = get_tree().current_scene
	while node != null:
		if node.has_method("sync_generator_context"):
			node.sync_generator_context()
			return
		node = node.get_parent()


func generate_reservations_for_today(include_start_boost = false):
	today_new_reservations.clear()
	if not prepare_generator_for_generation():
		return 0
	var amount = generator.gen_daily_reservation_count()
	generate_exact_reservation_count(amount, false)
	if include_start_boost and not start_boost_used:
		generate_start_boost_reservations()
		start_boost_used = true
	print_new_reservations()
	return today_new_reservations.size()


func calculate_daily_reservation_count_for_today() -> int:
	today_new_reservations.clear()
	if not prepare_generator_for_generation():
		return 0
	return int(generator.gen_daily_reservation_count())


func generate_reservations_for_today_amount(amount: int) -> int:
	today_new_reservations.clear()
	if not prepare_generator_for_generation():
		return 0
	generate_exact_reservation_count(amount, false)
	print_new_reservations()
	return today_new_reservations.size()


func generate_exact_reservation_count(amount: int, debug_output := false):
	for i in range(max(amount, 0)):
		var reservation = generator.gen_res(false, debug_output)
		reservation = prepare_generated_reservation_for_display(reservation)
		if not reservation.is_empty():
			add_reservation(reservation)


func generate_start_boost_reservations():
	for i in range(START_BOOST_RESERVATION_COUNT):
		var reservation = generator.gen_res(false, false)
		var arrival_day = START_BOOST_ARRIVAL_MIN_DAY + (i % (START_BOOST_ARRIVAL_MAX_DAY - START_BOOST_ARRIVAL_MIN_DAY + 1))
		set_reservation_arrival_day(reservation, START_BOOST_YEAR, START_BOOST_MONTH, arrival_day)
		reservation = prepare_generated_reservation_for_display(reservation)
		if not reservation.is_empty():
			add_reservation(reservation)
	print("zoznam rezervácií debug: štartovací boost +", START_BOOST_RESERVATION_COUNT, " rezervácií, príchody ", START_BOOST_ARRIVAL_MIN_DAY, ".-", START_BOOST_ARRIVAL_MAX_DAY, ".", START_BOOST_MONTH, ".", START_BOOST_YEAR)


func add_reservation(reservation: Dictionary):
	all_reservations.append(reservation)
	today_new_reservations.append(reservation)
	invalidate_reservation_indexes()


func set_reservation_arrival_day(reservation: Dictionary, year: int, month: int, day: int):
	var arrival = create_date(year, month, day)
	set_reservation_arrival_timestamp(reservation, arrival)


func set_reservation_arrival_timestamp(reservation: Dictionary, arrival: int):
	var nights = int(reservation.get("stay", {}).get("nights", 1))
	reservation["stay"]["arrival"] = arrival
	reservation["stay"]["departure"] = arrival + max(nights, 1) * SECONDS_PER_DAY
	reservation["stay"]["arrival_offset"] = int((arrival - Datum.get_timestamp()) / SECONDS_PER_DAY)


func prepare_generated_reservation_for_display(reservation: Dictionary) -> Dictionary:
	if reservation.is_empty():
		return {}
	var calendar = get_calendar_manager()
	if not reservation_overlaps_hotel_closure(calendar, reservation):
		return reservation
	var original_arrival = int(reservation.get("stay", {}).get("arrival", 0))
	if randf() < HOTEL_CLOSURE_RESERVATION_LOSS_CHANCE:
		release_generated_reservation_id(reservation)
		print("zoznam rezervacii debug: rezervacia #", reservation.get("id", "?"), " sa nezobrazila pre zatvoreny hotel")
		return {}
	var replacement_arrival = find_open_arrival_for_reservation(reservation, calendar)
	if replacement_arrival <= 0:
		release_generated_reservation_id(reservation)
		print("zoznam rezervacii debug: rezervacia #", reservation.get("id", "?"), " nema otvoreny nahradny termin")
		return {}
	set_reservation_arrival_timestamp(reservation, replacement_arrival)
	print("zoznam rezervacii debug: rezervacia #", reservation.get("id", "?"), " presunuta kvoli zatvoreniu hotela: ", original_arrival, " -> ", replacement_arrival)
	return reservation


func get_calendar_manager():
	return get_node_or_null("/root/HotelManagement/Kalendar")


func reservation_overlaps_hotel_closure(calendar, reservation: Dictionary) -> bool:
	if calendar == null or not ("hotel_closed_days" in calendar) or calendar.hotel_closed_days.is_empty():
		return false
	if not calendar.has_method("get_hotel_closure_slots"):
		return false
	var reservation_slots = get_reservation_slots(reservation)
	for day_key in calendar.hotel_closed_days.keys():
		if slots_overlap(reservation_slots, calendar.get_hotel_closure_slots(int(day_key))):
			return true
	return false


func find_open_arrival_for_reservation(reservation: Dictionary, calendar) -> int:
	var max_offset = 75
	if generator != null and generator.has_method("get_max_arrival_range_days"):
		max_offset = max(int(generator.get_max_arrival_range_days()), 1)
	var valid_arrivals = []
	for offset in range(1, max_offset + 1):
		var candidate_arrival = Datum.get_timestamp() + offset * SECONDS_PER_DAY
		var candidate = reservation.duplicate(true)
		set_reservation_arrival_timestamp(candidate, candidate_arrival)
		if not reservation_overlaps_hotel_closure(calendar, candidate):
			valid_arrivals.append(candidate_arrival)
	if valid_arrivals.is_empty():
		return 0
	return int(valid_arrivals.pick_random())


func release_generated_reservation_id(reservation: Dictionary):
	if generator == null or not ("next_reservation_id" in generator):
		return
	var reservation_id = int(reservation.get("id", -1))
	if reservation_id > 0 and int(generator.next_reservation_id) == reservation_id + 1:
		generator.next_reservation_id = reservation_id
	if "last_reservation" in generator and generator.last_reservation is Dictionary and int(generator.last_reservation.get("id", -1)) == reservation_id:
		generator.last_reservation = {}


func debug_generate_reservations(amount: int):
	today_new_reservations.clear()
	if not prepare_generator_for_generation():
		return
	for i in range(max(amount, 0)):
		var reservation = generator.gen_res(false, false)
		reservation = prepare_generated_reservation_for_display(reservation)
		if not reservation.is_empty():
			add_reservation(reservation)
	print("zoznam rezervácií debug: debug vygenerovaných rezervácií: ", today_new_reservations.size())
	print_new_reservations()


func debug_clear_all_reservations() -> int:
	var removed = all_reservations.size()
	all_reservations.clear()
	today_new_reservations.clear()
	invalidate_reservation_indexes()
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
	var status = str(reservation.get("status", ""))
	if is_today_new_reservation(reservation):
		return 0
	if is_permanently_rejected_reservation(reservation):
		return 6
	if is_pending_confirmed_rejection(reservation):
		return 1
	if status == "partial" or not has_assigned_room(reservation) or is_temporary_rejected_reservation(reservation):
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
	if has_room_interval_conflict(room_number, reservation):
		return false
	ensure_room_slot_occupancy_cache()
	var reservation_id = int(reservation.get("id", -2))
	for slot_key in get_reservation_slots(reservation):
		var slot_rooms = room_slot_occupancy_cache.get(slot_key, {})
		if not slot_rooms.has(room_number):
			continue
		if int(slot_rooms.get(room_number, -1)) != reservation_id:
			return false
	return true


func has_room_interval_conflict(room_number: int, reservation: Dictionary) -> bool:
	var reservation_id = int(reservation.get("id", -2))
	var requested_slots = get_reservation_slots(reservation)
	if requested_slots.is_empty():
		return false
	for other in all_reservations:
		if not (other is Dictionary):
			continue
		if int(other.get("id", -1)) == reservation_id:
			continue
		if is_rejected_reservation(other):
			continue
		if not get_assigned_room_numbers(other).has(room_number):
			continue
		if slots_overlap(requested_slots, get_reservation_slots(other)):
			return true
	return false


func ensure_room_slot_occupancy_cache():
	if room_slot_occupancy_cache_valid:
		return
	room_slot_occupancy_cache.clear()
	for reservation in all_reservations:
		if not (reservation is Dictionary):
			continue
		if is_rejected_reservation(reservation):
			continue
		var reservation_id = int(reservation.get("id", -1))
		if reservation_id < 0:
			continue
		var assigned_rooms = get_assigned_room_numbers(reservation)
		if assigned_rooms.is_empty():
			continue
		for slot_key in get_reservation_slots(reservation):
			if not room_slot_occupancy_cache.has(slot_key):
				room_slot_occupancy_cache[slot_key] = {}
			var slot_rooms = room_slot_occupancy_cache[slot_key]
			for assigned_room in assigned_rooms:
				slot_rooms[int(assigned_room)] = reservation_id
	room_slot_occupancy_cache_valid = true


func ensure_reservation_day_index():
	if reservation_day_index_valid:
		return
	reservation_day_index_cache.clear()
	for reservation in all_reservations:
		if not (reservation is Dictionary):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival <= 0 or departure <= 0:
			continue
		get_reservation_day_bucket(arrival)["arrivals"].append(reservation)
		get_reservation_day_bucket(departure)["departures"].append(reservation)
		var current = arrival
		while current <= departure:
			get_reservation_day_bucket(current)["meal_candidates"].append(reservation)
			if current < departure:
				get_reservation_day_bucket(current)["active_candidates"].append(reservation)
			current += 86400
	reservation_day_index_valid = true


func get_reservation_day_bucket(timestamp: int) -> Dictionary:
	var key = get_day_key(timestamp)
	if not reservation_day_index_cache.has(key):
		reservation_day_index_cache[key] = {
			"arrivals": [],
			"departures": [],
			"active_candidates": [],
			"meal_candidates": []
		}
	return reservation_day_index_cache[key]


func get_reservations_arriving_on(timestamp: int) -> Array:
	ensure_reservation_day_index()
	return get_reservation_day_bucket(timestamp).get("arrivals", []).duplicate()


func get_reservations_departing_on(timestamp: int) -> Array:
	ensure_reservation_day_index()
	return get_reservation_day_bucket(timestamp).get("departures", []).duplicate()


func get_reservations_active_on(timestamp: int) -> Array:
	ensure_reservation_day_index()
	return get_reservation_day_bucket(timestamp).get("active_candidates", []).duplicate()


func get_meal_candidate_reservations_for_date(timestamp: int) -> Array:
	ensure_reservation_day_index()
	return get_reservation_day_bucket(timestamp).get("meal_candidates", []).duplicate()


func invalidate_reservation_day_index():
	reservation_day_index_cache.clear()
	reservation_day_index_valid = false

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
	var today = Datum.get_timestamp()
	normalize_expired_unresolved_reservations(today, room_completion_checker)
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var departure = int(stay.get("departure", 0))
		if departure > 0 and departure <= today:
			continue
		if room_completion_checker.is_valid():
			if not bool(room_completion_checker.call(reservation)):
				return true
		elif not has_assigned_room(reservation):
			return true
	return false


func normalize_expired_unresolved_reservations(today: int, room_completion_checker: Callable) -> int:
	var normalized = 0
	for reservation in all_reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		if arrival <= 0 or arrival >= today:
			continue
		var complete = bool(room_completion_checker.call(reservation)) if room_completion_checker.is_valid() else has_assigned_room(reservation)
		if complete:
			continue
		reservation["status"] = STATUS_REJECTED_TODAY
		reservation["assigned_rooms"] = []
		reservation["expired_unresolved_on"] = today
		zero_reservation_prices(reservation)
		normalized += 1
	if normalized > 0:
		invalidate_reservation_indexes()
		invalidate_daily_aggregates()
		print("zoznam rezervacii debug: prepadnute nepriradene rezervacie: ", normalized)
	return normalized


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
	if not removed.is_empty():
		invalidate_reservation_indexes()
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
	if not removed.is_empty():
		invalidate_reservation_indexes()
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
	invalidate_daily_aggregates()
	var touched = []
	touched.append_array(get_reservations_departing_on(today))
	touched.append_array(get_reservations_arriving_on(today))
	touched.append_array(get_reservations_active_on(today))
	for reservation in deduplicate_reservation_array(touched):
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
		elif arrival <= today and departure > today and complete:
			reservation["status"] = "checked_in"
		elif complete:
			reservation["status"] = "assigned"
		elif has_assigned_room(reservation):
			reservation["status"] = "partial"
		else:
			reservation["status"] = "new"

func process_arrivals_for_date(date: int, room_completion_checker: Callable) -> int:
	invalidate_daily_aggregates()
	var count = 0
	for reservation in get_reservations_arriving_on(date):
		if is_rejected_reservation(reservation):
			continue
		var complete = bool(room_completion_checker.call(reservation)) if room_completion_checker.is_valid() else has_assigned_room(reservation)
		if complete:
			reservation["status"] = "checked_in"
			consume_room_detailing_for_arrival(reservation)
			count += 1
	return count

func consume_room_detailing_for_arrival(reservation: Dictionary):
	if bool(reservation.get("room_detailing", {}).get("used", false)):
		return
	var rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	if rooms_manager == null or not rooms_manager.has_method("is_room_detailed"):
		return
	var assigned_rooms = get_assigned_room_numbers(reservation)
	if assigned_rooms.is_empty():
		return
	var detailed_rooms = []
	var total_bonus = 0.0
	for room_number in assigned_rooms:
		var clean_room_number = int(room_number)
		if not bool(rooms_manager.is_room_detailed(clean_room_number)):
			continue
		detailed_rooms.append(clean_room_number)
		if rooms_manager.has_method("get_room_detailing_bonus"):
			total_bonus += float(rooms_manager.get_room_detailing_bonus(clean_room_number))
	var weighted_bonus = 0.0
	if not detailed_rooms.is_empty():
		weighted_bonus = total_bonus / float(max(assigned_rooms.size(), 1))
		if rooms_manager.has_method("clear_room_detailing_for_rooms"):
			rooms_manager.clear_room_detailing_for_rooms(detailed_rooms)
		elif rooms_manager.has_method("clear_room_detailing"):
			for room_number in detailed_rooms:
				rooms_manager.clear_room_detailing(int(room_number))
	reservation["room_detailing"] = {
		"used": not detailed_rooms.is_empty(),
		"rooms": detailed_rooms,
		"room_count": assigned_rooms.size(),
		"rating_bonus": weighted_bonus,
		"review_chance_bonus": ROOM_DETAILING_REVIEW_CHANCE_BONUS if not detailed_rooms.is_empty() else 0.0
	}
	reservation["room_detailing_rating_bonus"] = weighted_bonus
	reservation["room_detailing_review_chance_bonus"] = ROOM_DETAILING_REVIEW_CHANCE_BONUS if not detailed_rooms.is_empty() else 0.0
	if not detailed_rooms.is_empty():
		print("zoznam rezervacii debug: doladenie pouzite rezervaciou #", reservation.get("id", "?"), ", izby: ", detailed_rooms, ", bonus: ", weighted_bonus)


func process_departures_for_date(date: int, total_price_getter: Callable, review_creator: Callable) -> Dictionary:
	invalidate_daily_aggregates()
	var earned = 0.0
	var departing_count = 0
	var review_count = 0
	var departed_reservations = []
	for reservation in get_reservations_departing_on(date):
		if is_rejected_reservation(reservation):
			continue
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
	invalidate_daily_aggregates()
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



func invalidate_daily_aggregates():
	daily_aggregate_cache.clear()
	invalidate_room_slot_occupancy_cache()


func invalidate_room_slot_occupancy_cache():
	room_slot_occupancy_cache.clear()
	room_slot_occupancy_cache_valid = false


func invalidate_reservation_indexes():
	invalidate_daily_aggregates()
	invalidate_reservation_day_index()


func get_daily_reservation_aggregate(timestamp: int) -> Dictionary:
	var key = get_day_key(timestamp)
	if daily_aggregate_cache.has(key):
		return daily_aggregate_cache[key].duplicate(true)
	var aggregate = build_daily_reservation_aggregate(timestamp)
	daily_aggregate_cache[key] = aggregate.duplicate(true)
	return aggregate


func build_daily_reservation_aggregate(timestamp: int) -> Dictionary:
	var aggregate = {
		"arrivals": 0,
		"departures": 0,
		"arrival_guests": 0,
		"departure_guests": 0,
		"arriving_rooms": [],
		"departing_rooms": [],
		"stayover_rooms": 0,
		"stayover_guests": 0,
		"active_hotel_guests": 0,
		"breakfast": 0,
		"dinner": 0
	}
	for reservation in get_reservations_arriving_on(timestamp):
		if not is_countable_reservation_for_daily_aggregate(reservation):
			continue
		var stay = reservation.get("stay", {})
		var guest_count = int(stay.get("guest_count", 0))
		var assigned_rooms = get_assigned_room_numbers(reservation)
		if assigned_rooms.is_empty():
			continue
		aggregate["arrivals"] = int(aggregate["arrivals"]) + 1
		aggregate["arrival_guests"] = int(aggregate["arrival_guests"]) + guest_count
		aggregate["arriving_rooms"] = merge_room_numbers(aggregate["arriving_rooms"], assigned_rooms)
	for reservation in get_reservations_departing_on(timestamp):
		if not is_countable_reservation_for_daily_aggregate(reservation):
			continue
		var stay = reservation.get("stay", {})
		var guest_count = int(stay.get("guest_count", 0))
		var assigned_rooms = get_assigned_room_numbers(reservation)
		if assigned_rooms.is_empty():
			continue
		aggregate["departures"] = int(aggregate["departures"]) + 1
		aggregate["departure_guests"] = int(aggregate["departure_guests"]) + guest_count
		aggregate["departing_rooms"] = merge_room_numbers(aggregate["departing_rooms"], assigned_rooms)
	for reservation in get_reservations_active_on(timestamp):
		if not is_countable_reservation_for_daily_aggregate(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		var guest_count = int(stay.get("guest_count", 0))
		var assigned_rooms = get_assigned_room_numbers(reservation)
		if assigned_rooms.is_empty():
			continue
		if arrival < timestamp and departure > timestamp:
			aggregate["stayover_rooms"] = int(aggregate["stayover_rooms"]) + assigned_rooms.size()
			aggregate["stayover_guests"] = int(aggregate["stayover_guests"]) + guest_count
		if arrival <= timestamp and timestamp < departure:
			aggregate["active_hotel_guests"] = int(aggregate["active_hotel_guests"]) + guest_count
	for reservation in get_meal_candidate_reservations_for_date(timestamp):
		if not is_countable_reservation_for_daily_aggregate(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		var guest_count = int(stay.get("guest_count", 0))
		if get_assigned_room_numbers(reservation).is_empty():
			continue
		add_meals_to_daily_aggregate(aggregate, reservation, timestamp, arrival, departure, guest_count)
	return aggregate

func is_countable_reservation_for_daily_aggregate(reservation: Dictionary) -> bool:
	if is_rejected_reservation(reservation):
		return false
	var status = str(reservation.get("status", ""))
	if ["new", "partial"].has(status):
		return false
	return true


func add_meals_to_daily_aggregate(aggregate: Dictionary, reservation: Dictionary, timestamp: int, arrival: int, departure: int, guest_count: int):
	var services = reservation.get("services", {})
	if not (services is Dictionary):
		return
	if bool(services.get("breakfast", {}).get("selected", false)) and timestamp > arrival and timestamp <= departure:
		aggregate["breakfast"] = int(aggregate["breakfast"]) + guest_count
	if bool(services.get("dinner", {}).get("selected", false)) and timestamp >= arrival and timestamp < departure:
		aggregate["dinner"] = int(aggregate["dinner"]) + guest_count


func get_day_key(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(date.get("year", 0)), int(date.get("month", 0)), int(date.get("day", 0))]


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

func get_reservation_ids(source: Array) -> Array:
	var ids = []
	for reservation in source:
		ids.append(int(reservation.get("id", -1)))
	return ids


func remove_reservations_from_array_by_ids(target: Array, ids: Array):
	for i in range(target.size() - 1, -1, -1):
		if ids.has(int(target[i].get("id", -2))):
			target.remove_at(i)


func deduplicate_reservation_array(source: Array) -> Array:
	var result = []
	var seen = {}
	for reservation in source:
		if not (reservation is Dictionary):
			continue
		var reservation_id = int(reservation.get("id", -1))
		if seen.has(reservation_id):
			continue
		seen[reservation_id] = true
		result.append(reservation)
	return result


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
