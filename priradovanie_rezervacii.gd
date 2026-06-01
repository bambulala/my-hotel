extends Node

var reservation_source
var rooms_manager


func setup(source_node, rooms_node):
	reservation_source = source_node
	rooms_manager = rooms_node
	if rooms_manager != null and "reservation_source" in rooms_manager:
		rooms_manager.reservation_source = reservation_source


func refresh_sources(source_node, rooms_node):
	setup(source_node, rooms_node)


func can_change_room_assignment(reservation: Dictionary) -> bool:
	var arrival = int(reservation.get("stay", {}).get("arrival", 0))
	if arrival <= 0:
		return false
	return Datum.get_timestamp() < arrival


func get_room_selector_options(reservation: Dictionary) -> Array:
	if not can_change_room_assignment(reservation):
		return []
	if rooms_manager != null and rooms_manager.has_method("get_room_selector_options"):
		return rooms_manager.get_room_selector_options(reservation)
	return []


func get_room_selector_text(reservation: Dictionary) -> String:
	if is_assignment_complete(reservation):
		return join_room_numbers(get_assigned_room_numbers(reservation))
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
		reservation["status"] = "rejected_today"
		reservation["assigned_rooms"] = []
		return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " odmietnutá"}

	if action == "clear":
		reservation["status"] = "new"
		reservation["assigned_rooms"] = []
		update_reservation_accommodation_price(reservation)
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
		return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " výber izieb: " + str(rooms)}

	if not rooms.has(room_number):
		rooms.append(room_number)
	if not can_assign_rooms(reservation, rooms):
		return {"ok": false, "reservation": reservation, "message": "izba už nie je voľná pre rezerváciu"}
	reservation["assigned_rooms"] = rooms.duplicate()
	reservation["status"] = "assigned" if is_assignment_complete(reservation) else "partial"
	update_reservation_accommodation_price(reservation)
	return {"ok": true, "reservation": reservation, "message": "rezervácia " + str(reservation_id) + " priradená na izby: " + str(rooms)}


func update_reservation_accommodation_price(reservation: Dictionary):
	if rooms_manager != null and rooms_manager.has_method("update_reservation_accommodation_price"):
		rooms_manager.update_reservation_accommodation_price(reservation)


func calculate_assigned_accommodation_nightly_price(reservation: Dictionary, room_numbers: Array) -> float:
	if rooms_manager != null and rooms_manager.has_method("calculate_assigned_accommodation_nightly_price"):
		return float(rooms_manager.calculate_assigned_accommodation_nightly_price(reservation, room_numbers))
	return 0.0


func get_rooms_nightly_price(room_numbers: Array) -> float:
	if rooms_manager != null and rooms_manager.has_method("get_rooms_nightly_price"):
		return float(rooms_manager.get_rooms_nightly_price(room_numbers))
	return 0.0


func get_room_selector_rooms(reservation: Dictionary) -> Array:
	if rooms_manager != null and rooms_manager.has_method("get_room_selector_rooms"):
		return rooms_manager.get_room_selector_rooms(reservation)
	return []


func should_show_room_for_remaining_guests(room: Dictionary, remaining_guests: int, total_guests: int) -> bool:
	if rooms_manager != null and rooms_manager.has_method("should_show_room_for_remaining_guests"):
		return bool(rooms_manager.should_show_room_for_remaining_guests(room, remaining_guests, total_guests))
	return true


func get_room_choice_state_for_current_step(reservation: Dictionary, room: Dictionary, candidate_rooms: Array) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_room_choice_state_for_current_step"):
		return str(rooms_manager.get_room_choice_state_for_current_step(reservation, room, candidate_rooms))
	return "valid"


func get_remaining_guest_count(reservation: Dictionary) -> int:
	if rooms_manager != null and rooms_manager.has_method("get_remaining_guest_count"):
		return int(rooms_manager.get_remaining_guest_count(reservation))
	return 0


func get_selected_room_capacity(reservation: Dictionary) -> int:
	if rooms_manager != null and rooms_manager.has_method("get_selected_room_capacity"):
		return int(rooms_manager.get_selected_room_capacity(reservation))
	return 0


func get_remaining_room_count(reservation: Dictionary) -> int:
	if rooms_manager != null and rooms_manager.has_method("get_remaining_room_count"):
		return int(rooms_manager.get_remaining_room_count(reservation))
	return 0


func is_assignment_complete(reservation: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("is_assignment_complete"):
		return bool(rooms_manager.is_assignment_complete(reservation))
	return get_assigned_room_numbers(reservation).size() > 0


func can_assign_rooms(reservation: Dictionary, rooms: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("can_assign_rooms"):
		return bool(rooms_manager.can_assign_rooms(reservation, rooms))
	return true


func get_rooms_capacity(room_numbers: Array) -> int:
	if rooms_manager != null and rooms_manager.has_method("get_rooms_capacity"):
		return int(rooms_manager.get_rooms_capacity(room_numbers))
	return 0


func is_room_available_for_reservation(room_number: int, reservation: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("is_room_available_for_reservation"):
		return bool(rooms_manager.is_room_available_for_reservation(room_number, reservation))
	if reservation_source != null and reservation_source.has_method("is_room_available_for_reservation"):
		return bool(reservation_source.is_room_available_for_reservation(room_number, reservation))
	return true


func reservation_requirements_fulfilled(reservation: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("reservation_requirements_fulfilled"):
		return bool(rooms_manager.reservation_requirements_fulfilled(reservation))
	return true


func do_rooms_fulfill_requirements(reservation: Dictionary, room_numbers: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("do_rooms_fulfill_requirements"):
		return bool(rooms_manager.do_rooms_fulfill_requirements(reservation, room_numbers))
	return true


func has_specific_room_type_request(reservation: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("has_specific_room_type_request"):
		return bool(rooms_manager.has_specific_room_type_request(reservation))
	return false


func room_type_request_fulfilled(reservation: Dictionary, room_numbers: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("room_type_request_fulfilled"):
		return bool(rooms_manager.room_type_request_fulfilled(reservation, room_numbers))
	return true


func room_type_request_exactly_fulfilled(reservation: Dictionary, room_numbers: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("room_type_request_exactly_fulfilled"):
		return bool(rooms_manager.room_type_request_exactly_fulfilled(reservation, room_numbers))
	return true


func does_room_match_room_request(room: Dictionary, request: Dictionary, request_kind: String) -> bool:
	if rooms_manager != null and rooms_manager.has_method("does_room_match_room_request"):
		return bool(rooms_manager.does_room_match_room_request(room, request, request_kind))
	return false


func get_room_request_price_cap(reservation: Dictionary) -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_request_price_cap"):
		return float(rooms_manager.get_room_request_price_cap(reservation))
	return 0.0


func do_selected_rooms_fulfill_regular_requirements(reservation: Dictionary, room_numbers: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("do_selected_rooms_fulfill_regular_requirements"):
		return bool(rooms_manager.do_selected_rooms_fulfill_regular_requirements(reservation, room_numbers))
	return true


func is_requirement_fulfilled_by_any_room(requirement: Dictionary, room_numbers: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("is_requirement_fulfilled_by_any_room"):
		return bool(rooms_manager.is_requirement_fulfilled_by_any_room(requirement, room_numbers))
	return false


func is_requirement_fulfilled(requirement: Dictionary, room: Dictionary, assigned_rooms: Array) -> bool:
	if rooms_manager != null and rooms_manager.has_method("is_requirement_fulfilled"):
		return bool(rooms_manager.is_requirement_fulfilled(requirement, room, assigned_rooms))
	return false


func get_room_guest_count(reservation: Dictionary, room_number: int) -> int:
	if rooms_manager != null and rooms_manager.has_method("get_room_guest_count"):
		return int(rooms_manager.get_room_guest_count(reservation, room_number))
	return 0


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	if reservation_source != null and reservation_source.has_method("get_assigned_room_numbers"):
		return reservation_source.get_assigned_room_numbers(reservation)
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room.get("number", 0)) if room is Dictionary else int(room))
	return result


func find_reservation_by_id(reservation_id: int) -> Dictionary:
	if reservation_source != null and reservation_source.has_method("find_reservation_by_id"):
		return reservation_source.find_reservation_by_id(reservation_id)
	return {}


func is_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == "rejected_today"


func join_room_numbers(room_numbers: Array) -> String:
	var text = []
	for room_number in room_numbers:
		text.append(str(room_number))
	return ", ".join(text)


func format_room_count_text(count: int) -> String:
	if count == 1:
		return "1 izbu"
	if count >= 2 and count <= 4:
		return str(count) + " izby"
	return str(count) + " izieb"
