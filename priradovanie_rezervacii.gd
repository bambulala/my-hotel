extends Node

var reservation_source
var rooms_manager
var room_index_valid = false
var indexed_calendar_rooms = []
var indexed_rooms_by_type = {}
var indexed_rooms_by_number = {}

const STATUS_REJECTED_TODAY = "rejected_today"
const STATUS_CONFIRMED_REJECTION_PENDING = "confirmed_rejection_pending"
const STATUS_CONFIRMED_REJECTED = "confirmed_rejected"
const AUTO_ASSIGN_MODE_OFF = "off"
const AUTO_ASSIGN_MODE_STRICT = "strict"
const AUTO_ASSIGN_MODE_MANUAL = "manual"
const AUTO_ASSIGN_MODE_MAXIMIZE = "maximize"
const AUTO_ASSIGN_PRICE_EPSILON = 0.001


func setup(source_node, rooms_node):
	reservation_source = source_node
	rooms_manager = rooms_node
	invalidate_room_index()


func refresh_sources(source_node, rooms_node):
	setup(source_node, rooms_node)


func invalidate_reservation_aggregates():
	if reservation_source != null and reservation_source.has_method("invalidate_daily_aggregates"):
		reservation_source.invalidate_daily_aggregates()

func auto_assign_reservations(source_node = null, employees_manager = null, force = false, mode = AUTO_ASSIGN_MODE_STRICT) -> Dictionary:
	if source_node != null:
		reservation_source = source_node
	var auto_assign_mode = normalize_auto_assign_mode(str(mode))
	if auto_assign_mode == AUTO_ASSIGN_MODE_OFF:
		return {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": false, "mode": auto_assign_mode}
	if not force and not can_use_auto_assignment(employees_manager):
		return {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": false, "mode": auto_assign_mode}
	if reservation_source == null:
		return {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": true, "mode": auto_assign_mode}
	var source_reservations = get_auto_assignment_source_reservations_sorted()
	var assigned_count = 0
	var failed_count = 0
	var rejected_count = 0
	for reservation in source_reservations:
		if should_skip_auto_assignment(reservation):
			continue
		var assigned_rooms = find_auto_assignment_for_mode(reservation, auto_assign_mode)
		if not assigned_rooms.is_empty():
			reservation["assigned_rooms"] = assigned_rooms.duplicate()
			reservation["status"] = "assigned"
			update_reservation_accommodation_price(reservation)
			assigned_count += 1
			invalidate_reservation_aggregates()
		elif should_reject_unassigned_auto_assignment(reservation, auto_assign_mode):
			failed_count += 1
			reject_reservation_from_auto_assignment(reservation)
			rejected_count += 1
			invalidate_reservation_aggregates()
		else:
			failed_count += 1
	print("priraďovanie rezervácií debug: auto assign assigned=", assigned_count, ", rejected=", rejected_count, ", partial=0, failed=", failed_count)
	return {"assigned": assigned_count, "partial": 0, "failed": failed_count, "rejected": rejected_count, "enabled": true, "mode": auto_assign_mode}


func normalize_auto_assign_mode(mode: String) -> String:
	if [AUTO_ASSIGN_MODE_OFF, AUTO_ASSIGN_MODE_STRICT, AUTO_ASSIGN_MODE_MANUAL, AUTO_ASSIGN_MODE_MAXIMIZE].has(mode):
		return mode
	return AUTO_ASSIGN_MODE_STRICT


func find_auto_assignment_for_mode(reservation: Dictionary, mode: String) -> Array:
	var strict_assignment = find_best_complete_auto_assignment(reservation, true)
	if not strict_assignment.is_empty():
		return strict_assignment
	if mode == AUTO_ASSIGN_MODE_MAXIMIZE:
		return find_best_complete_auto_assignment(reservation, false)
	return []


func should_reject_unassigned_auto_assignment(reservation: Dictionary, mode: String) -> bool:
	if mode == AUTO_ASSIGN_MODE_MANUAL:
		return find_best_complete_auto_assignment(reservation, false).is_empty()
	return mode == AUTO_ASSIGN_MODE_STRICT or mode == AUTO_ASSIGN_MODE_MAXIMIZE


func get_auto_assignment_source_reservations_sorted() -> Array:
	if reservation_source == null:
		return []
	var source_reservations = []
	if "today_new_reservations" in reservation_source:
		source_reservations = reservation_source.today_new_reservations.duplicate()
	elif "all_reservations" in reservation_source:
		source_reservations = reservation_source.all_reservations.duplicate()
	source_reservations.sort_custom(sort_auto_assignment_reservations)
	return source_reservations


func sort_auto_assignment_reservations(a: Dictionary, b: Dictionary) -> bool:
	var a_nights = int(a.get("stay", {}).get("nights", 0))
	var b_nights = int(b.get("stay", {}).get("nights", 0))
	if a_nights != b_nights:
		return a_nights > b_nights
	var a_priority = get_auto_assignment_requirement_priority(a)
	var b_priority = get_auto_assignment_requirement_priority(b)
	if a_priority != b_priority:
		return a_priority < b_priority
	var a_arrival = int(a.get("stay", {}).get("arrival", 0))
	var b_arrival = int(b.get("stay", {}).get("arrival", 0))
	if a_arrival != b_arrival:
		return a_arrival < b_arrival
	return int(a.get("id", 0)) < int(b.get("id", 0))


func get_auto_assignment_requirement_priority(reservation: Dictionary) -> int:
	if has_specific_room_number_requirement(reservation):
		return 0
	if has_any_auto_assignment_requirement(reservation):
		return 1
	return 2


func has_specific_room_number_requirement(reservation: Dictionary) -> bool:
	for requirement in reservation.get("requirements", []):
		if str(requirement.get("id", "")) == "specific_room":
			return true
	var room_request = reservation.get("room_request", {})
	return bool(room_request.get("specific_request", false)) and str(room_request.get("request_kind", "")) == "room"


func has_any_auto_assignment_requirement(reservation: Dictionary) -> bool:
	if has_specific_room_type_request(reservation):
		return true
	for requirement in reservation.get("requirements", []):
		if str(requirement.get("id", "")) != "":
			return true
	return false


func find_best_complete_auto_assignment(reservation: Dictionary, require_requirements = true) -> Array:
	var candidates = get_hard_auto_assignment_room_candidates(reservation)
	if candidates.is_empty():
		return []
	var min_room_count = get_min_auto_assignment_room_count(reservation, require_requirements)
	var max_room_count = get_max_auto_assignment_room_count(reservation, candidates, require_requirements)
	for room_count in range(min_room_count, max_room_count + 1):
		var state = {
			"best_room_request_rank": -1,
			"best_price": -1.0,
			"best_assignments": []
		}
		collect_best_auto_assignment_combinations(reservation, candidates, room_count, 0, [], 0.0, state, require_requirements)
		var best_assignments = state.get("best_assignments", [])
		if not best_assignments.is_empty():
			return best_assignments[randi() % best_assignments.size()].duplicate()
	return []


func get_hard_auto_assignment_room_candidates(reservation: Dictionary) -> Array:
	var result = []
	for room in get_calendar_rooms():
		var room_number = int(room.get("number", 0))
		if room_number <= 0:
			continue
		if is_room_closed(room):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		result.append(room)
	result.sort_custom(sort_rooms_by_price_desc)
	return result


func get_min_auto_assignment_room_count(reservation: Dictionary, require_requirements: bool) -> int:
	if not require_requirements:
		return 1
	var requested_rooms = reservation.get("room_request", {}).get("rooms", [])
	if has_specific_room_type_request(reservation) and not allows_partial_room_type_request(reservation) and not requested_rooms.is_empty():
		return requested_rooms.size()
	return 1


func get_max_auto_assignment_room_count(reservation: Dictionary, candidates: Array, require_requirements: bool) -> int:
	var guests = int(reservation.get("stay", {}).get("guest_count", 1))
	if not require_requirements:
		return min(max(guests, 1), candidates.size())
	var requested_rooms = reservation.get("room_request", {}).get("rooms", [])
	if has_specific_room_type_request(reservation) and not allows_partial_room_type_request(reservation) and not requested_rooms.is_empty():
		return min(requested_rooms.size(), candidates.size())
	var requested_count = requested_rooms.size() if requested_rooms is Array else 0
	return min(max(guests, requested_count, 1), candidates.size())


func collect_best_auto_assignment_combinations(reservation: Dictionary, candidates: Array, target_count: int, start_index: int, selected_rooms: Array, current_price: float, state: Dictionary, require_requirements: bool):
	var remaining_slots = target_count - selected_rooms.size()
	if remaining_slots <= 0:
		if is_auto_assignment_complete_candidate_valid(reservation, selected_rooms, require_requirements):
			update_best_auto_assignment_state(reservation, selected_rooms, current_price, state)
		return
	if candidates.size() - start_index < remaining_slots:
		return
	var best_possible_price = current_price + get_max_remaining_candidate_price(candidates, start_index, remaining_slots)
	if not has_specific_room_type_request(reservation) and best_possible_price + AUTO_ASSIGN_PRICE_EPSILON < float(state.get("best_price", -1.0)):
		return
	var guests = int(reservation.get("stay", {}).get("guest_count", 1))
	for i in range(start_index, candidates.size() - remaining_slots + 1):
		var room = candidates[i]
		var room_number = int(room.get("number", 0))
		var next_rooms = selected_rooms.duplicate()
		next_rooms.append(room_number)
		if get_rooms_capacity(next_rooms) > guests + 2:
			continue
		collect_best_auto_assignment_combinations(
			reservation,
			candidates,
			target_count,
			i + 1,
			next_rooms,
			current_price + get_auto_assignment_room_price(room_number),
			state,
			require_requirements
		)


func is_auto_assignment_complete_candidate_valid(reservation: Dictionary, room_numbers: Array, require_requirements: bool) -> bool:
	if get_rooms_capacity(room_numbers) < int(reservation.get("stay", {}).get("guest_count", 1)):
		return false
	if not can_assign_rooms(reservation, room_numbers):
		return false
	if require_requirements and not do_rooms_fulfill_requirements(reservation, room_numbers):
		return false
	return true


func update_best_auto_assignment_state(reservation: Dictionary, room_numbers: Array, price: float, state: Dictionary):
	var room_request_rank = get_auto_assignment_room_request_rank(reservation, room_numbers)
	var best_rank = int(state.get("best_room_request_rank", -1))
	var best_price = float(state.get("best_price", -1.0))
	if room_request_rank > best_rank:
		state["best_room_request_rank"] = room_request_rank
		state["best_price"] = price
		state["best_assignments"] = [room_numbers.duplicate()]
	elif room_request_rank == best_rank and price > best_price + AUTO_ASSIGN_PRICE_EPSILON:
		state["best_price"] = price
		state["best_assignments"] = [room_numbers.duplicate()]
	elif room_request_rank == best_rank and is_equal_approx(price, best_price):
		var assignments = state.get("best_assignments", [])
		assignments.append(room_numbers.duplicate())
		state["best_assignments"] = assignments


func get_auto_assignment_room_request_rank(reservation: Dictionary, room_numbers: Array) -> int:
	if not has_specific_room_type_request(reservation):
		return 2
	if room_type_request_exactly_fulfilled(reservation, room_numbers):
		return 2
	if room_type_request_substitute_fulfilled(reservation, room_numbers):
		return 1
	return 0


func get_max_remaining_candidate_price(candidates: Array, start_index: int, count: int) -> float:
	var total = 0.0
	var added = 0
	for i in range(start_index, candidates.size()):
		total += float(candidates[i].get("base_price_per_night", candidates[i].get("price_per_night", 0.0)))
		added += 1
		if added >= count:
			break
	return total

func reject_reservation_from_auto_assignment(reservation: Dictionary):
	reservation["status"] = STATUS_REJECTED_TODAY
	reservation["assigned_rooms"] = []
	update_reservation_accommodation_price(reservation)


func can_use_auto_assignment(employees_manager) -> bool:
	if employees_manager != null and employees_manager.has_method("can_auto_assign_reservations"):
		return bool(employees_manager.can_auto_assign_reservations())
	return false


func should_skip_auto_assignment(reservation: Dictionary) -> bool:
	if is_rejected_reservation(reservation):
		return true
	if is_assignment_complete(reservation):
		return true
	if not get_assigned_room_numbers(reservation).is_empty():
		return true
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	var today = Datum.get_timestamp()
	return departure <= today or arrival < today


func pick_auto_assignment_room(reservation: Dictionary, require_requirements = true) -> int:
	var candidates = []
	if not require_requirements:
		for room in get_room_selector_rooms(reservation):
			var room_number = int(room.get("number", 0))
			if is_auto_assignment_room_candidate_viable(reservation, room_number, false):
				candidates.append(room_number)
		if candidates.is_empty():
			return 0
		return int(candidates[randi() % candidates.size()])
	for option in get_room_selector_options(reservation):
		if str(option.get("action", "")) != "toggle_room":
			continue
		if not bool(option.get("valid", false)):
			continue
		var room_number = int(option.get("room_number", 0))
		if not is_auto_assignment_room_candidate_viable(reservation, room_number, true):
			continue
		candidates.append(room_number)
	if candidates.is_empty():
		return 0
	return int(candidates[randi() % candidates.size()])


func is_auto_assignment_room_candidate_viable(reservation: Dictionary, room_number: int, require_requirements = true) -> bool:
	var candidate_rooms = get_assigned_room_numbers(reservation)
	if candidate_rooms.has(room_number):
		return false
	candidate_rooms.append(room_number)
	if not can_assign_rooms(reservation, candidate_rooms):
		return false
	if require_requirements and not partial_room_type_request_can_still_match(reservation, candidate_rooms):
		return false
	if require_requirements and get_rooms_capacity(candidate_rooms) >= int(reservation.get("stay", {}).get("guest_count", 1)):
		return do_rooms_fulfill_requirements(reservation, candidate_rooms)
	return true


func get_auto_assignment_room_price(room_number: int) -> float:
	var room = get_room_by_number(room_number)
	return float(room.get("base_price_per_night", room.get("price_per_night", 0.0)))


func can_change_room_assignment(reservation: Dictionary) -> bool:
	if str(reservation.get("status", "")) == STATUS_CONFIRMED_REJECTED:
		return false
	var stay = reservation.get("stay", {})
	var arrival = int(stay.get("arrival", 0))
	var departure = int(stay.get("departure", 0))
	if arrival <= 0:
		return false
	var today = Datum.get_timestamp()
	if departure > 0 and departure <= today:
		return false
	if today < arrival:
		return true
	if today == arrival:
		return is_same_day_arrival_still_unresolved(reservation)
	return false


func is_same_day_arrival_still_unresolved(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	if status == STATUS_CONFIRMED_REJECTION_PENDING:
		return false
	if status == STATUS_REJECTED_TODAY:
		return true
	if status == "new" or status == "partial" or status == "":
		return not is_assignment_complete(reservation)
	return false

func get_room_selector_options(reservation: Dictionary) -> Array:
	if not can_change_room_assignment(reservation):
		return []
	var options = []
	if not get_assigned_room_numbers(reservation).is_empty():
		options.append({"label": "vymazať výber", "action": "clear", "valid": true, "state": "control"})
	var suitable_options = []
	var substitute_options = []
	var invalid_options = []
	for room in get_room_selector_rooms(reservation):
		var room_number = int(room["number"])
		var candidate_rooms = get_assigned_room_numbers(reservation)
		candidate_rooms.append(room_number)
		var state = get_room_choice_state_for_current_step(reservation, room, candidate_rooms)
		var option = {
			"label": str(room_number),
			"action": "toggle_room",
			"room_number": room_number,
			"valid": state != "invalid",
			"state": state
		}
		if state == "invalid":
			invalid_options.append(option)
		elif state == "substitute":
			substitute_options.append(option)
		else:
			suitable_options.append(option)
	options.append_array(suitable_options)
	options.append_array(substitute_options)
	options.append_array(invalid_options)
	options.append({"label": "odmietnuť", "action": "reject", "valid": true, "state": "control"})
	return options


func get_room_selector_text(reservation: Dictionary) -> String:
	if is_assignment_complete(reservation):
		return join_reservation_room_numbers(reservation)
	if is_rejected_reservation(reservation):
		return "odmietnutá"
	var remaining_rooms = get_remaining_room_count(reservation)
	return "vyber ešte " + format_room_count_text(max(remaining_rooms, 1))


func apply_room_choice(reservation_id: int, action: String, room_number: int) -> Dictionary:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return {"ok": false, "message": "rezervácia sa nenašla: " + str(reservation_id)}
	if not can_change_room_assignment(reservation):
		return {"ok": false, "reservation": reservation, "message": "Rezerváciu už nie je možné meniť."}

	if action == "reject":
		if requires_confirmed_rejection_warning(reservation_id):
			reservation["status"] = STATUS_CONFIRMED_REJECTION_PENDING
			reservation["confirmed_rejection_requested_on"] = Datum.get_timestamp()
			reservation["assigned_rooms"] = []
			invalidate_reservation_aggregates()
			return {"ok": true, "reservation": reservation, "message": "potvrdená rezervácia " + str(reservation_id) + " čaká na definitívne odmietnutie"}
		reservation["status"] = STATUS_REJECTED_TODAY
		reservation["assigned_rooms"] = []
		update_reservation_accommodation_price(reservation)
		invalidate_reservation_aggregates()
		return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " odmietnutá"}

	if action == "clear":
		reservation["status"] = "new"
		reservation["assigned_rooms"] = []
		update_reservation_accommodation_price(reservation)
		invalidate_reservation_aggregates()
		return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " bez priradenej izby"}

	var rooms = get_assigned_room_numbers(reservation)
	if action == "toggle_room":
		if rooms.has(room_number):
			rooms.erase(room_number)
		else:
			rooms.append(room_number)
		if not can_assign_rooms(reservation, rooms):
			return {"ok": false, "reservation": reservation, "message": "izba už nie je voľná alebo kapacitne nesedí"}
		reservation["assigned_rooms"] = rooms.duplicate()
		reservation["status"] = "assigned" if is_assignment_complete(reservation) else "partial"
		update_reservation_accommodation_price(reservation)
		invalidate_reservation_aggregates()
		return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " výber izieb: " + str(rooms)}

	if not rooms.has(room_number):
		rooms.append(room_number)
	if not can_assign_rooms(reservation, rooms):
		return {"ok": false, "reservation": reservation, "message": "izba už nie je voľná pre rezerváciu"}
	reservation["assigned_rooms"] = rooms.duplicate()
	reservation["status"] = "assigned" if is_assignment_complete(reservation) else "partial"
	update_reservation_accommodation_price(reservation)
	invalidate_reservation_aggregates()
	return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " priradená na izby: " + str(rooms)}


func get_move_room_options(reservation_id: int, from_room: int) -> Array:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty() or not can_change_room_assignment(reservation):
		return []
	var assigned_rooms = get_assigned_room_numbers(reservation)
	if not assigned_rooms.has(from_room):
		return []

	var options = []
	var moved_guest_count = max(get_room_guest_count(reservation, from_room), 1)
	var total_guests = int(reservation.get("stay", {}).get("guest_count", 1))
	for room in get_calendar_rooms():
		var room_number = int(room.get("number", 0))
		if room_number == from_room or assigned_rooms.has(room_number):
			continue
		if is_room_closed(room):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		if not should_show_room_for_remaining_guests(room, moved_guest_count, total_guests):
			continue
		var candidate_rooms = replace_assigned_room(assigned_rooms, from_room, room_number)
		if get_rooms_capacity(candidate_rooms) < total_guests:
			continue
		if not can_assign_rooms(reservation, candidate_rooms):
			continue
		var state = get_room_choice_state_for_full_assignment(reservation, room, candidate_rooms)
		options.append({
			"room_number": room_number,
			"state": state,
			"valid": state != "invalid"
		})
	return options


func move_assigned_room(reservation_id: int, from_room: int, to_room: int) -> Dictionary:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return {"ok": false, "message": "rezervácia sa nenašla: " + str(reservation_id)}
	if not can_change_room_assignment(reservation):
		return {"ok": false, "reservation": reservation, "message": "Rezerváciu už nie je možné meniť."}
	var assigned_rooms = get_assigned_room_numbers(reservation)
	if not assigned_rooms.has(from_room):
		return {"ok": false, "reservation": reservation, "message": "Pôvodná izba nie je v rezervácii."}
	if assigned_rooms.has(to_room):
		return {"ok": false, "reservation": reservation, "message": "Cieľová izba už je v rezervácii."}
	if is_room_closed_by_number(to_room):
		return {"ok": false, "reservation": reservation, "message": "Cieľová izba je uzavretá."}
	if not is_room_available_for_reservation(to_room, reservation):
		return {"ok": false, "reservation": reservation, "message": "Cieľová izba nie je voľná."}

	var moved_rooms = replace_assigned_room(assigned_rooms, from_room, to_room)
	if get_rooms_capacity(moved_rooms) < int(reservation.get("stay", {}).get("guest_count", 1)):
		return {"ok": false, "reservation": reservation, "message": "Cieľová izba nemá dostatočnú kapacitu."}
	if not can_assign_rooms(reservation, moved_rooms):
		return {"ok": false, "reservation": reservation, "message": "Izbu sa nepodarilo priradiť."}

	reservation["assigned_rooms"] = moved_rooms.duplicate()
	reservation["status"] = "assigned" if is_assignment_complete(reservation) else "partial"
	update_reservation_accommodation_price(reservation)
	invalidate_reservation_aggregates()
	return {
		"ok": true,
		"reservation": reservation,
		"message": "rezervácia " + str(reservation_id) + " presunutá z izby " + str(from_room) + " na izbu " + str(to_room)
	}


func get_move_room_warning_text(reservation_id: int, from_room: int, to_room: int) -> String:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return ""
	var assigned_rooms = get_assigned_room_numbers(reservation)
	if not assigned_rooms.has(from_room):
		return ""
	var candidate_rooms = replace_assigned_room(assigned_rooms, from_room, to_room)
	var missing = []
	if has_specific_room_type_request(reservation) and not room_type_request_fulfilled(reservation, candidate_rooms):
		missing.append("typ izby")
	for requirement in reservation.get("requirements", []):
		var requirement_id = str(requirement.get("id", ""))
		var fulfilled = true
		if requirement_id == "adjacent_rooms":
			fulfilled = are_rooms_adjacent(candidate_rooms)
		else:
			fulfilled = is_requirement_fulfilled_by_any_room(requirement, candidate_rooms)
		if not fulfilled:
			missing.append(str(requirement.get("text", requirement.get("label", "požiadavka"))))
	if missing.is_empty():
		return ""
	var missing_text = PackedStringArray()
	for item in missing:
		missing_text.append(str(item))
	return "daná izba nespĺňa požiadavku: " + ", ".join(missing_text) + ", naozaj chceš presunúť?"


func replace_assigned_room(assigned_rooms: Array, from_room: int, to_room: int) -> Array:
	var result = []
	for room_number in assigned_rooms:
		result.append(to_room if int(room_number) == from_room else int(room_number))
	return result


func update_reservation_accommodation_price(reservation: Dictionary):
	if is_accommodation_price_locked(reservation):
		update_reservation_total_price(reservation)
		return
	var assigned_rooms = get_assigned_room_numbers(reservation)
	var nightly_price = calculate_assigned_accommodation_nightly_price(reservation, assigned_rooms)
	var nights = int(reservation.get("stay", {}).get("nights", 0))
	var prices = reservation.get("prices", {})
	prices["accommodation_per_night"] = round_money(nightly_price)
	prices["accommodation"] = round_money(nightly_price * nights)
	reservation["prices"] = prices
	update_reservation_total_price(reservation)


func update_reservation_accommodation_price_for_lock(reservation: Dictionary):
	var prices = reservation.get("prices", {})
	prices["accommodation_locked"] = false
	reservation["prices"] = prices
	update_reservation_accommodation_price(reservation)


func update_reservation_total_price(reservation: Dictionary):
	var prices = reservation.get("prices", {})
	prices["total"] = round_money(float(prices.get("breakfast", 0.0)) + float(prices.get("dinner", 0.0)) + float(prices.get("accommodation", 0.0)) + float(prices.get("extras", 0.0)))
	reservation["prices"] = prices


func is_accommodation_price_locked(reservation: Dictionary) -> bool:
	return bool(reservation.get("prices", {}).get("accommodation_locked", false))


func is_confirmed_reservation(reservation: Dictionary) -> bool:
	if reservation_source != null and reservation_source.has_method("is_today_new_reservation"):
		if bool(reservation_source.is_today_new_reservation(reservation)):
			return false
	return is_accommodation_price_locked(reservation)


func requires_confirmed_rejection_warning(reservation_id: int) -> bool:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return false
	return is_confirmed_reservation(reservation) and not is_rejected_reservation(reservation)


func get_confirmed_rejection_warning_text(reservation_id: int) -> String:
	var reservation = find_reservation_by_id(reservation_id)
	if reservation.is_empty():
		return "Naozaj chceš odmietnuť túto rezerváciu?"
	return "Naozaj chceš odmietnuť potvrdenú rezerváciu?\n" + format_rejection_warning_reservation_line(reservation) + "\nHostia môžu zanechať negatívne hodnotenie."


func get_confirmed_rejection_bulk_warning_text(reservation_ids: Array) -> String:
	var lines = PackedStringArray()
	lines.append("Nasledujúce rezervácie môžu zanechať negatívne hodnotenie:")
	for reservation_id_value in reservation_ids:
		var reservation = find_reservation_by_id(int(reservation_id_value))
		if reservation.is_empty():
			continue
		lines.append(format_rejection_warning_reservation_line(reservation))
	lines.append("")
	lines.append("Naozaj ich chceš odmietnuť?")
	return "\n".join(lines)


func format_rejection_warning_reservation_line(reservation: Dictionary) -> String:
	var reservation_id = int(reservation.get("id", -1))
	var guest_name = get_rejection_warning_guest_name(reservation)
	var stay = reservation.get("stay", {})
	var arrival_text = format_rejection_warning_date(int(stay.get("arrival", 0)))
	var departure_text = format_rejection_warning_date(int(stay.get("departure", 0)))
	return "#" + str(reservation_id) + " - " + guest_name + " (" + arrival_text + " - " + departure_text + ")"


func get_rejection_warning_guest_name(reservation: Dictionary) -> String:
	var guest = reservation.get("guest", {})
	var guest_name = (str(guest.get("first_name", "")) + " " + str(guest.get("last_name", ""))).strip_edges()
	if guest_name.is_empty():
		guest_name = "rezervácia #" + str(int(reservation.get("id", -1)))
	return guest_name


func format_rejection_warning_date(timestamp: int) -> String:
	if timestamp <= 0:
		return "?"
	if reservation_source != null and "generator" in reservation_source and reservation_source.generator != null and reservation_source.generator.has_method("format_date"):
		return str(reservation_source.generator.format_date(timestamp))
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d.%02d.%04d" % [d.day, d.month, d.year]


func get_rejectable_unassigned_reservations() -> Array:
	if reservation_source == null:
		return []
	var source_reservations = reservation_source.all_reservations if "all_reservations" in reservation_source else []
	var result = []
	for reservation in source_reservations:
		if not (reservation is Dictionary):
			continue
		if is_rejected_reservation(reservation):
			continue
		if is_assignment_complete(reservation):
			continue
		if not can_change_room_assignment(reservation):
			continue
		result.append(reservation)
	if reservation_source.has_method("reservation_goes_before"):
		result.sort_custom(func(a, b): return reservation_source.reservation_goes_before(a, b))
	return result


func refresh_today_new_reservation_prices(source_node = null) -> int:
	if source_node != null:
		reservation_source = source_node
	if reservation_source == null or not ("today_new_reservations" in reservation_source):
		return 0
	var refreshed_count = 0
	for reservation in reservation_source.today_new_reservations:
		if is_rejected_reservation(reservation):
			continue
		if not is_assignment_complete(reservation):
			continue
		if is_accommodation_price_locked(reservation):
			continue
		update_reservation_accommodation_price(reservation)
		refreshed_count += 1
	return refreshed_count


func seal_today_new_reservation_prices(source_node = null) -> int:
	if source_node != null:
		reservation_source = source_node
	if reservation_source == null or not ("today_new_reservations" in reservation_source):
		return 0
	var sealed_count = 0
	for reservation in reservation_source.today_new_reservations:
		if is_rejected_reservation(reservation):
			continue
		if not is_assignment_complete(reservation):
			continue
		if is_accommodation_price_locked(reservation):
			continue
		update_reservation_accommodation_price_for_lock(reservation)
		var prices = reservation.get("prices", {})
		prices["accommodation_locked"] = true
		prices["accommodation_locked_on"] = Datum.get_timestamp()
		prices["accommodation_locked_rooms"] = get_assigned_room_numbers(reservation)
		reservation["prices"] = prices
		sealed_count += 1
	if sealed_count > 0:
		print("priraďovanie rezervácií debug: zapečatené ceny ubytovania: ", sealed_count)
	return sealed_count


func calculate_assigned_accommodation_nightly_price(reservation: Dictionary, room_numbers: Array) -> float:
	if room_numbers.is_empty():
		return 0.0
	var assigned_price = get_rooms_nightly_price(room_numbers)
	if not has_specific_room_type_request(reservation):
		return assigned_price
	if room_type_request_exactly_fulfilled(reservation, room_numbers):
		return assigned_price
	var request_price = get_room_request_price_cap(reservation)
	if assigned_price >= request_price and request_price > 0.0:
		return request_price
	return assigned_price


func get_rooms_nightly_price(room_numbers: Array) -> float:
	var total = 0.0
	for room_number in room_numbers:
		var room = get_room_by_number(int(room_number))
		total += float(room.get("base_price_per_night", room.get("price_per_night", 0.0)))
	return round_money(total)


func get_room_selector_rooms(reservation: Dictionary) -> Array:
	var result = []
	var selected = get_assigned_room_numbers(reservation)
	var remaining_guests = get_remaining_guest_count(reservation)
	if remaining_guests <= 0:
		return result
	var total_guests = int(reservation.get("stay", {}).get("guest_count", 1))
	for room in get_indexed_room_candidates(reservation, remaining_guests, total_guests):
		var room_number = int(room["number"])
		if selected.has(room_number):
			continue
		if is_room_closed(room):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		result.append(room)
	return result
func should_show_room_for_remaining_guests(room: Dictionary, remaining_guests: int, total_guests: int) -> bool:
	var capacity = int(room.get("capacity", 2))
	if capacity <= 0:
		return false
	if total_guests == 1:
		return capacity <= 2
	if remaining_guests % 2 == 0 and capacity == 1:
		return false
	if capacity > total_guests + 2:
		return false
	return true


func get_room_choice_state_for_current_step(reservation: Dictionary, room: Dictionary, candidate_rooms: Array) -> String:
	if should_block_single_guest_larger_room(reservation, room):
		return "invalid"
	if get_rooms_capacity(candidate_rooms) < int(reservation.get("stay", {}).get("guest_count", 1)):
		return "valid"
	if not has_specific_room_type_request(reservation):
		return "valid" if do_rooms_fulfill_requirements(reservation, candidate_rooms) else "invalid"
	if room_type_request_exactly_fulfilled(reservation, candidate_rooms):
		return "valid" if do_selected_rooms_fulfill_regular_requirements(reservation, candidate_rooms) else "invalid"
	if room_type_request_fulfilled(reservation, candidate_rooms):
		return "substitute" if do_selected_rooms_fulfill_regular_requirements(reservation, candidate_rooms) else "invalid"
	return "invalid"


func get_room_choice_state_for_full_assignment(reservation: Dictionary, room: Dictionary, candidate_rooms: Array) -> String:
	if get_rooms_capacity(candidate_rooms) < int(reservation.get("stay", {}).get("guest_count", 1)):
		return "invalid"
	if should_block_single_guest_larger_room(reservation, room):
		return "invalid"
	if not has_specific_room_type_request(reservation):
		return "valid" if do_rooms_fulfill_requirements(reservation, candidate_rooms) else "invalid"
	if room_type_request_exactly_fulfilled(reservation, candidate_rooms):
		return "valid" if do_selected_rooms_fulfill_regular_requirements(reservation, candidate_rooms) else "invalid"
	if room_type_request_fulfilled(reservation, candidate_rooms):
		return "substitute" if do_selected_rooms_fulfill_regular_requirements(reservation, candidate_rooms) else "invalid"
	return "invalid"


func should_block_single_guest_larger_room(reservation: Dictionary, room: Dictionary) -> bool:
	if int(reservation.get("stay", {}).get("guest_count", 1)) != 1:
		return false
	if int(room.get("capacity", 2)) <= 1:
		return false
	if room_matches_specific_request(reservation, room):
		return false
	if not reservation.get("requirements", []).is_empty() and room_fulfills_regular_requirements(reservation, room):
		return false
	return true


func room_matches_specific_request(reservation: Dictionary, room: Dictionary) -> bool:
	if not has_specific_room_type_request(reservation):
		return false
	var request_kind = str(reservation.get("room_request", {}).get("request_kind", "type"))
	for request in reservation.get("room_request", {}).get("rooms", []):
		if does_room_match_room_request(room, request, request_kind):
			return true
	return false


func room_fulfills_regular_requirements(reservation: Dictionary, room: Dictionary) -> bool:
	var room_number = int(room.get("number", 0))
	for requirement in reservation.get("requirements", []):
		if str(requirement.get("id", "")) == "adjacent_rooms":
			continue
		if not is_requirement_fulfilled(requirement, room, [room_number]):
			return false
	return true


func get_remaining_guest_count(reservation: Dictionary) -> int:
	var guests = int(reservation.get("stay", {}).get("guest_count", 1))
	return max(guests - get_selected_room_capacity(reservation), 0)


func get_selected_room_capacity(reservation: Dictionary) -> int:
	return get_rooms_capacity(get_assigned_room_numbers(reservation))


func get_remaining_room_count(reservation: Dictionary) -> int:
	var remaining_guests = get_remaining_guest_count(reservation)
	if remaining_guests <= 0:
		return 0
	var total_guests = int(reservation.get("stay", {}).get("guest_count", 1))
	var selected = get_assigned_room_numbers(reservation)
	var available_capacities = []
	for room in get_indexed_room_candidates(reservation, remaining_guests, total_guests):
		var room_number = int(room["number"])
		if selected.has(room_number):
			continue
		if is_room_closed(room):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		available_capacities.append(int(room.get("capacity", 2)))
	available_capacities.sort()
	available_capacities.reverse()
	var used = 0
	var covered = 0
	for capacity in available_capacities:
		if covered >= remaining_guests:
			break
		covered += capacity
		used += 1
	return used
func is_assignment_complete(reservation: Dictionary) -> bool:
	return get_assigned_room_numbers(reservation).size() > 0 and get_remaining_guest_count(reservation) <= 0


func can_assign_rooms(reservation: Dictionary, selected_rooms: Array) -> bool:
	if selected_rooms.is_empty():
		return true
	var unique_rooms = []
	for room_number in selected_rooms:
		if unique_rooms.has(int(room_number)):
			return false
		unique_rooms.append(int(room_number))
		if is_room_closed_by_number(int(room_number)):
			return false
		if not is_room_available_for_reservation(int(room_number), reservation):
			return false
	if get_rooms_capacity(selected_rooms) > int(reservation.get("stay", {}).get("guest_count", 1)) + 2:
		return false
	return true


func get_rooms_capacity(room_numbers: Array) -> int:
	var capacity = 0
	for room_number in room_numbers:
		var room = get_room_by_number(int(room_number))
		capacity += int(room.get("capacity", 0))
	return capacity


func is_room_available_for_reservation(room_number: int, reservation: Dictionary) -> bool:
	if reservation_source != null and reservation_source.has_method("is_room_available_for_reservation"):
		return bool(reservation_source.is_room_available_for_reservation(room_number, reservation))
	return true


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	if reservation_source != null and reservation_source.has_method("get_assigned_room_numbers"):
		return reservation_source.get_assigned_room_numbers(reservation)
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room.get("number", 0)) if room is Dictionary else int(room))
	return result


func reservation_requirements_fulfilled(reservation: Dictionary) -> bool:
	return do_rooms_fulfill_requirements(reservation, get_assigned_room_numbers(reservation))


func do_rooms_fulfill_requirements(reservation: Dictionary, room_numbers: Array) -> bool:
	var requirements = reservation.get("requirements", [])
	if room_numbers.is_empty():
		return requirements.is_empty() and not has_specific_room_type_request(reservation)
	if not room_type_request_fulfilled(reservation, room_numbers):
		return false
	if requirements.is_empty():
		return true
	for requirement in requirements:
		if str(requirement.get("id", "")) == "adjacent_rooms":
			if not are_rooms_adjacent(room_numbers):
				return false
			continue
		if not is_requirement_fulfilled_by_any_room(requirement, room_numbers):
			return false
	return true


func has_specific_room_type_request(reservation: Dictionary) -> bool:
	return bool(reservation.get("room_request", {}).get("specific_request", false))


func allows_partial_room_type_request(reservation: Dictionary) -> bool:
	return bool(reservation.get("room_request", {}).get("partial_match", false))


func room_type_request_fulfilled(reservation: Dictionary, room_numbers: Array) -> bool:
	if not has_specific_room_type_request(reservation):
		return true
	if room_type_request_exactly_fulfilled(reservation, room_numbers):
		return true
	return room_type_request_substitute_fulfilled(reservation, room_numbers)


func room_type_request_exactly_fulfilled(reservation: Dictionary, room_numbers: Array) -> bool:
	var requested_rooms = reservation.get("room_request", {}).get("rooms", [])
	if requested_rooms.is_empty():
		return true
	if room_numbers.size() < requested_rooms.size():
		return false
	if not allows_partial_room_type_request(reservation) and room_numbers.size() != requested_rooms.size():
		return false
	var used_indexes = []
	for request in requested_rooms:
		var matched = false
		for i in range(room_numbers.size()):
			if used_indexes.has(i):
				continue
			var room = get_room_by_number(int(room_numbers[i]))
			if does_room_match_room_request(room, request, str(reservation.get("room_request", {}).get("request_kind", "type"))):
				used_indexes.append(i)
				matched = true
				break
		if not matched:
			return false
	return true


func room_type_request_substitute_fulfilled(reservation: Dictionary, room_numbers: Array) -> bool:
	var requested_rooms = reservation.get("room_request", {}).get("rooms", [])
	if requested_rooms.is_empty():
		return true
	var request_kind = str(reservation.get("room_request", {}).get("request_kind", "type"))
	if request_kind == "room":
		return false
	if room_numbers.size() < requested_rooms.size():
		return false
	if not allows_partial_room_type_request(reservation) and room_numbers.size() != requested_rooms.size():
		return false
	var used_indexes = []
	for request in requested_rooms:
		var matched = false
		for i in range(room_numbers.size()):
			if used_indexes.has(i):
				continue
			var room = get_room_by_number(int(room_numbers[i]))
			if does_room_satisfy_type_request_or_better(room, request):
				used_indexes.append(i)
				matched = true
				break
		if not matched:
			return false
	return true


func does_room_satisfy_type_request_or_better(room: Dictionary, request: Dictionary) -> bool:
	if room.is_empty():
		return false
	if str(room.get("type", "")) == str(request.get("type", "")):
		return true
	var requested_capacity = get_requested_room_capacity(request)
	var room_capacity = int(room.get("capacity", 0))
	if room_capacity < requested_capacity:
		return false
	var requested_price = float(request.get("base_price_per_night", 0.0))
	var room_price = float(room.get("base_price_per_night", room.get("price_per_night", 0.0)))
	return requested_price > 0.0 and room_price >= requested_price


func get_requested_room_capacity(request: Dictionary) -> int:
	if request.has("capacity"):
		return int(request.get("capacity", 1))
	match str(request.get("type", "")):
		"single":
			return 1
		"triple":
			return 3
		"suite":
			return 3
		"apartment":
			return 4
		_:
			return 2


func partial_room_type_request_can_still_match(reservation: Dictionary, room_numbers: Array) -> bool:
	if not has_specific_room_type_request(reservation):
		return true
	var requested_rooms = reservation.get("room_request", {}).get("rooms", [])
	if requested_rooms.is_empty():
		return true
	if not allows_partial_room_type_request(reservation) and room_numbers.size() > requested_rooms.size():
		return false
	var used_indexes = []
	var request_kind = str(reservation.get("room_request", {}).get("request_kind", "type"))
	for room_number in room_numbers:
		var room = get_room_by_number(int(room_number))
		var matched = false
		for i in range(requested_rooms.size()):
			if used_indexes.has(i):
				continue
			if does_room_match_room_request(room, requested_rooms[i], request_kind) or (request_kind != "room" and does_room_satisfy_type_request_or_better(room, requested_rooms[i])):
				used_indexes.append(i)
				matched = true
				break
		if not matched and not allows_partial_room_type_request(reservation):
			return false
	return true


func does_room_match_room_request(room: Dictionary, request: Dictionary, request_kind: String) -> bool:
	if room.is_empty():
		return false
	if request_kind == "room":
		return int(room.get("number", 0)) == int(request.get("number", -1))
	return str(room.get("type", "")) == str(request.get("type", ""))


func get_room_request_price_cap(reservation: Dictionary) -> float:
	var total = 0.0
	var request_kind = str(reservation.get("room_request", {}).get("request_kind", "type"))
	for request in reservation.get("room_request", {}).get("rooms", []):
		total += get_single_room_request_price_cap(request, request_kind)
	return round_money(total)


func get_single_room_request_price_cap(request: Dictionary, request_kind: String) -> float:
	var best = 0.0
	for room in get_calendar_rooms():
		if does_room_match_room_request(room, request, request_kind):
			best = max(best, float(room.get("base_price_per_night", room.get("price_per_night", 0.0))))
	return best


func do_selected_rooms_fulfill_regular_requirements(reservation: Dictionary, room_numbers: Array) -> bool:
	for requirement in reservation.get("requirements", []):
		if str(requirement.get("id", "")) == "adjacent_rooms":
			continue
		if not is_requirement_fulfilled_by_any_room(requirement, room_numbers):
			return false
	return true


func is_requirement_fulfilled_by_any_room(requirement: Dictionary, room_numbers: Array) -> bool:
	for room_number in room_numbers:
		var room = get_room_by_number(int(room_number))
		if is_requirement_fulfilled(requirement, room, room_numbers):
			return true
	return false


func is_requirement_fulfilled(requirement: Dictionary, room: Dictionary, assigned_rooms: Array) -> bool:
	if room.is_empty():
		return false
	var requirement_id = str(requirement.get("id", ""))
	match requirement_id:
		"double_bed":
			return bool(room.get("double_bed", false))
		"floor":
			return int(room.get("floor", -1)) == int(requirement.get("value", -2))
		"mountain_view":
			return bool(room.get("mountain_view", false))
		"adjacent_rooms":
			return are_rooms_adjacent(assigned_rooms)
		"bathroom":
			return str(room.get("bathroom", "")) == str(requirement.get("value", ""))
		"specific_room":
			return int(room.get("number", 0)) == int(requirement.get("value", -1))
		_:
			return false


func get_room_guest_count(reservation: Dictionary, room_number: int) -> int:
	var total = int(reservation.get("stay", {}).get("guest_count", 1))
	var assigned_rooms = get_assigned_room_numbers(reservation)
	var remaining = total
	for assigned_room_number in assigned_rooms:
		var room = get_room_by_number(int(assigned_room_number))
		var capacity = int(room.get("capacity", 2))
		var room_guest_count = min(capacity, remaining)
		if int(assigned_room_number) == room_number:
			return room_guest_count
		remaining -= room_guest_count
	return 0


func get_calendar_rooms() -> Array:
	ensure_room_index()
	return indexed_calendar_rooms


func invalidate_room_index():
	room_index_valid = false
	indexed_calendar_rooms.clear()
	indexed_rooms_by_type.clear()
	indexed_rooms_by_number.clear()


func ensure_room_index():
	if room_index_valid:
		return
	indexed_calendar_rooms.clear()
	indexed_rooms_by_type.clear()
	indexed_rooms_by_number.clear()
	if rooms_manager != null and rooms_manager.has_method("get_calendar_rooms"):
		for room in rooms_manager.get_calendar_rooms():
			if not bool(room.get("unlocked", false)):
				continue
			var room_number = int(room.get("number", 0))
			if room_number <= 0:
				continue
			indexed_calendar_rooms.append(room)
			indexed_rooms_by_number[room_number] = room
			var room_type = str(room.get("type", ""))
			if not indexed_rooms_by_type.has(room_type):
				indexed_rooms_by_type[room_type] = []
			indexed_rooms_by_type[room_type].append(room)
	for room_type in indexed_rooms_by_type.keys():
		indexed_rooms_by_type[room_type].sort_custom(sort_rooms_by_price_desc)
	indexed_calendar_rooms.sort_custom(sort_rooms_by_price_desc)
	room_index_valid = true


func sort_rooms_by_price_desc(a: Dictionary, b: Dictionary) -> bool:
	var a_price = float(a.get("base_price_per_night", a.get("price_per_night", 0.0)))
	var b_price = float(b.get("base_price_per_night", b.get("price_per_night", 0.0)))
	if not is_equal_approx(a_price, b_price):
		return a_price > b_price
	return int(a.get("number", 0)) < int(b.get("number", 0))


func get_indexed_room_candidates(reservation: Dictionary, remaining_guests: int, total_guests: int) -> Array:
	ensure_room_index()
	var ordered_rooms = []
	var used_rooms = {}
	for room_type in get_requested_room_types_for_candidate_order(reservation):
		for room in indexed_rooms_by_type.get(room_type, []):
			var room_number = int(room.get("number", 0))
			if used_rooms.has(room_number):
				continue
			used_rooms[room_number] = true
			ordered_rooms.append(room)
	for room in indexed_calendar_rooms:
		var room_number = int(room.get("number", 0))
		if used_rooms.has(room_number):
			continue
		used_rooms[room_number] = true
		ordered_rooms.append(room)
	var result = []
	for room in ordered_rooms:
		if should_show_room_for_remaining_guests(room, remaining_guests, total_guests):
			result.append(room)
	return result


func get_requested_room_types_for_candidate_order(reservation: Dictionary) -> Array:
	var result = []
	if not has_specific_room_type_request(reservation):
		return result
	for request in reservation.get("room_request", {}).get("rooms", []):
		var room_type = str(request.get("type", ""))
		if room_type != "" and indexed_rooms_by_type.has(room_type) and not result.has(room_type):
			result.append(room_type)
	return result


func is_room_closed(room: Dictionary) -> bool:
	if room.is_empty():
		return true
	if rooms_manager != null and rooms_manager.has_method("is_room_closed"):
		return bool(rooms_manager.is_room_closed(room))
	return bool(room.get("closed", false)) or float(room.get("technical_condition", 100.0)) <= 0.0


func is_room_closed_by_number(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	return room.is_empty() or is_room_closed(room)


func clear_assignments_for_closed_rooms(closed_rooms: Array, today: int) -> Dictionary:
	if reservation_source == null or not ("all_reservations" in reservation_source):
		return {"count": 0, "active": 0, "future": 0, "reservations": []}
	var closed_lookup = {}
	for room_number in closed_rooms:
		closed_lookup[int(room_number)] = true
	var affected = []
	var active_count = 0
	var future_count = 0
	for reservation in reservation_source.all_reservations:
		if not (reservation is Dictionary):
			continue
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if departure <= today:
			continue
		var assigned_rooms = get_assigned_room_numbers(reservation)
		var contains_closed = false
		for room_number in assigned_rooms:
			if closed_lookup.has(int(room_number)):
				contains_closed = true
				break
		if not contains_closed:
			continue
		reservation["assigned_rooms"] = []
		reservation["status"] = "new"
		update_reservation_accommodation_price(reservation)
		if arrival <= today and departure > today:
			active_count += 1
		else:
			future_count += 1
		affected.append(int(reservation.get("id", -1)))
	return {"count": affected.size(), "active": active_count, "future": future_count, "reservations": affected}


func get_room_by_number(room_number: int) -> Dictionary:
	ensure_room_index()
	if indexed_rooms_by_number.has(room_number):
		return indexed_rooms_by_number[room_number]
	if rooms_manager != null and rooms_manager.has_method("get_room_by_number"):
		return rooms_manager.get_room_by_number(room_number)
	return {}
func find_reservation_by_id(reservation_id: int) -> Dictionary:
	if reservation_source != null and reservation_source.has_method("find_reservation_by_id"):
		return reservation_source.find_reservation_by_id(reservation_id)
	return {}


func is_rejected_reservation(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	return status == STATUS_REJECTED_TODAY or status == STATUS_CONFIRMED_REJECTION_PENDING or status == STATUS_CONFIRMED_REJECTED


func join_room_numbers(room_numbers: Array) -> String:
	var text = []
	for room_number in room_numbers:
		text.append(str(room_number))
	return ", ".join(text)


func join_reservation_room_numbers(reservation: Dictionary) -> String:
	var detailed_rooms = get_reservation_detailed_room_lookup(reservation)
	var text = []
	for room_number in get_assigned_room_numbers(reservation):
		var clean_room_number = int(room_number)
		text.append(str(clean_room_number) + (" ★" if detailed_rooms.has(clean_room_number) else ""))
	return ", ".join(text)


func get_reservation_detailed_room_lookup(reservation: Dictionary) -> Dictionary:
	var lookup = {}
	var room_detailing = reservation.get("room_detailing", {})
	if not (room_detailing is Dictionary):
		return lookup
	for room_number in room_detailing.get("rooms", []):
		var clean_room_number = int(room_number)
		if clean_room_number > 0:
			lookup[clean_room_number] = true
	return lookup


func format_room_count_text(count: int) -> String:
	if count == 1:
		return "1 izbu"
	if count >= 2 and count <= 4:
		return str(count) + " izby"
	return str(count) + " izieb"


func are_rooms_adjacent(room_numbers: Array) -> bool:
	if room_numbers.size() <= 1:
		return false
	var sorted_rooms = room_numbers.duplicate()
	sorted_rooms.sort()
	for i in range(1, sorted_rooms.size()):
		if get_room_floor(int(sorted_rooms[i])) != get_room_floor(int(sorted_rooms[i - 1])):
			return false
		if int(sorted_rooms[i]) != int(sorted_rooms[i - 1]) + 1:
			return false
	return true


func get_room_floor(room_number: int) -> int:
	var room = get_room_by_number(room_number)
	if not room.is_empty():
		return int(room.get("floor", int(room_number / 100)))
	return int(room_number / 100)


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0
