extends Node

signal rooms_changed

const ROOM_UNLOCK_COST = 1000.0
const ROOM_UPGRADE_COST = 1000.0
const ROOM_CHANGE_COST = 1000.0
const STANDARD_TO_SUPERIOR_REQUIRED_ROOMS = 40
const SUPERIOR_TO_DELUXE_REQUIRED_ROOMS = 30
const PRICE_MULTIPLIERS = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75]
const ROOM_PRICE_TABLE_PATH = "res://data/ceny_izieb.json"

var reservation_source
var rooms = []
var room_price_step = 2
var room_price_table = {}
var price_bonus_multiplier = 1.0


func _ready():
	reservation_source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	load_room_price_table()
	initialize_rooms()


func load_room_price_table():
	var file = FileAccess.open(ROOM_PRICE_TABLE_PATH, FileAccess.READ)
	if file == null:
		room_price_table = {}
		push_error("izby debug: ceny izieb sa nepodarilo načítať z " + ROOM_PRICE_TABLE_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		room_price_table = parsed
		print("izby debug: ceny izieb načítané z JSON")
	else:
		room_price_table = {}
		push_error("izby debug: ceny izieb majú neplatný JSON")


func initialize_rooms():
	rooms.clear()
	add_floor_rooms(1)
	update_room_prices()


func add_floor_rooms(floor: int):
	for number in range(floor * 100 + 1, floor * 100 + 11):
		var room_type = "single" if number % 100 == 1 else "double"
		rooms.append(create_room(number, room_type, floor == 1 and number <= 110, "mountain"))
	for number in range(floor * 100 + 11, floor * 100 + 31):
		rooms.append(create_room(number, "double", false, "mountain" if number % 100 >= 25 else "valley"))
	for number in range(floor * 100 + 31, floor * 100 + 33):
		rooms.append(create_room(number, "suite", false, "mountain"))
	rooms.append(create_room(floor * 100 + 33, "triple", false, "mountain"))
	for number in range(floor * 100 + 34, floor * 100 + 36):
		rooms.append(create_room(number, "apartment", false, "mountain"))


func create_room(number: int, room_type: String, unlocked: bool, view: String) -> Dictionary:
	var even = number % 2 == 0
	return {
		"number": number,
		"type": room_type,
		"category": "standard",
		"level": 1,
		"floor": int(number / 100),
		"capacity": get_room_capacity(room_type),
		"unlocked": unlocked,
		"double_bed": even and room_type == "double",
		"bathroom": "bathtub" if even else "shower",
		"mountain_view": view == "mountain",
		"view": view,
		"base_price_per_night": 0.0,
		"price_per_night": 0.0
	}


func get_all_rooms() -> Array:
	return rooms


func get_calendar_rooms() -> Array:
	update_room_prices()
	var unlocked = []
	for room in rooms:
		if bool(room.get("unlocked", false)):
			unlocked.append(room.duplicate(true))
	return unlocked


func get_room_by_number(room_number: int) -> Dictionary:
	for room in rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func debug_unlock_all_rooms() -> int:
	var unlocked_count = 0
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			room["unlocked"] = true
			unlocked_count += 1
	update_room_prices()
	rooms_changed.emit()
	print("izby debug: debug odomknuté všetky izby, nové: ", unlocked_count)
	return unlocked_count


func debug_unlock_next_floor() -> int:
	var next_floor = get_highest_floor() + 1
	if next_floor < 2:
		next_floor = 2
	if not has_floor(next_floor):
		add_floor_rooms(next_floor)
	var unlocked_count = 0
	for room in rooms:
		if int(room.get("floor", 0)) == next_floor and not bool(room.get("unlocked", false)):
			room["unlocked"] = true
			unlocked_count += 1
	update_room_prices()
	rooms_changed.emit()
	print("izby debug: debug odomknuté poschodie ", next_floor, ", izby: ", unlocked_count)
	return unlocked_count


func get_highest_floor() -> int:
	var highest = 0
	for room in rooms:
		highest = max(highest, int(room.get("floor", 0)))
	return highest


func has_floor(floor: int) -> bool:
	for room in rooms:
		if int(room.get("floor", 0)) == floor:
			return true
	return false


func get_room_capacity(room_type: String) -> int:
	match room_type:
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


func set_room_price_step(value: int):
	room_price_step = int(clamp(value, 0, PRICE_MULTIPLIERS.size() - 1))
	update_room_prices()
	rooms_changed.emit()


func get_room_price_step() -> int:
	return room_price_step


func get_room_price_steps_count() -> int:
	return PRICE_MULTIPLIERS.size()


func get_room_unlock_cost() -> float:
	return ROOM_UNLOCK_COST


func get_room_upgrade_cost() -> float:
	return ROOM_UPGRADE_COST


func get_room_change_cost() -> float:
	return ROOM_CHANGE_COST


func get_room_price_multiplier() -> float:
	var index = int(clamp(room_price_step, 0, PRICE_MULTIPLIERS.size() - 1))
	return float(PRICE_MULTIPLIERS[index])


func get_room_base_price(room: Dictionary) -> float:
	var category = str(room.get("category", "standard"))
	var level = str(clamp(int(room.get("level", 1)), 1, 5))
	var room_type = str(room.get("type", "double"))
	var category_prices = room_price_table.get(category, {})
	var level_prices = category_prices.get(level, {})
	if level_prices.has(room_type):
		return float(level_prices[room_type])
	push_error("izby debug: chýba cena izby pre " + category + " lvl " + level + " / " + room_type)
	return 0.0


func calculate_room_price_per_night(room: Dictionary) -> float:
	return round_money(get_room_base_price(room) * get_room_price_multiplier() * price_bonus_multiplier)


func update_room_prices():
	for room in rooms:
		var price = calculate_room_price_per_night(room)
		room["base_price_per_night"] = price
		room["price_per_night"] = price


func get_generation_room_offers() -> Array:
	update_room_prices()
	var offers = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		offers.append({
			"number": int(room.get("number", 0)),
			"type": str(room.get("type", "double")),
			"category": str(room.get("category", "standard")),
			"level": int(room.get("level", 1)),
			"capacity": int(room.get("capacity", 2)),
			"base_price_per_night": round_money(float(room.get("base_price_per_night", 0.0))),
			"unlocked": true
		})
	return offers


func get_generation_category_distribution() -> Array:
	var counts = {"standard": 0, "superior": 0, "deluxe": 0}
	var total = 0
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		var category = str(room.get("category", "standard"))
		counts[category] = int(counts.get(category, 0)) + 1
		total += 1
	if total <= 0:
		return [
			{"category": "standard", "chance": 1.0},
			{"category": "superior", "chance": 0.0},
			{"category": "deluxe", "chance": 0.0}
		]
	return [
		{"category": "standard", "chance": float(counts.get("standard", 0)) / float(total)},
		{"category": "superior", "chance": float(counts.get("superior", 0)) / float(total)},
		{"category": "deluxe", "chance": float(counts.get("deluxe", 0)) / float(total)}
	]


func get_room_description(room: Dictionary) -> String:
	var parts = []
	parts.append(str(room["number"]))
	parts.append(get_room_short_type(room) + " " + str(room.get("category", "standard")) + " lvl " + str(room.get("level", 1)))
	parts.append("kapacita " + str(int(room.get("capacity", 0))) + " os.")
	parts.append(format_bathroom(str(room.get("bathroom", ""))))
	if can_change_bed(room):
		parts.append("manzelska postel" if bool(room.get("double_bed", false)) else "oddelene lozka")
	parts.append("vyhlad na hory" if bool(room.get("mountain_view", false)) else "vyhlad do doliny")
	parts.append(format_money(float(room.get("base_price_per_night", calculate_room_price_per_night(room)))) + "/noc")
	return " | ".join(parts)


func get_room_short_type(room: Dictionary) -> String:
	match str(room.get("type", "double")):
		"single":
			return "1L"
		"double":
			return "2L"
		"triple":
			return "3L"
		"suite":
			return "suite"
		"apartment":
			return "apartman"
		_:
			return str(room.get("type", ""))


func format_bathroom(value: String) -> String:
	return "vana" if value == "bathtub" else "sprcha"


func can_change_bed(room: Dictionary) -> bool:
	return str(room.get("type", "")) == "double"


func get_opposite_bathroom_label(room: Dictionary) -> String:
	return "sprchu" if str(room.get("bathroom", "")) == "bathtub" else "vanu"


func get_opposite_bed_label(room: Dictionary) -> String:
	return "oddelene lozka" if bool(room.get("double_bed", false)) else "manzelsku postel"


func is_room_max_level(room: Dictionary) -> bool:
	return str(room.get("category", "standard")) == "deluxe" and int(room.get("level", 1)) >= 5


func count_unlocked_rooms_by_category(category: String) -> int:
	var count = 0
	for room in rooms:
		if bool(room.get("unlocked", false)) and str(room.get("category", "standard")) == category:
			count += 1
	return count


func get_room_category_upgrade_block_reason(room: Dictionary) -> String:
	var category = str(room.get("category", "standard"))
	var level = int(room.get("level", 1))
	if level < 5:
		return ""
	if category == "standard":
		var standard_count = count_unlocked_rooms_by_category("standard")
		if standard_count < STANDARD_TO_SUPERIOR_REQUIRED_ROOMS:
			return "Na superior potrebujes aspon %d odomknutych standard izieb. Teraz mas %d." % [STANDARD_TO_SUPERIOR_REQUIRED_ROOMS, standard_count]
	if category == "superior":
		var superior_count = count_unlocked_rooms_by_category("superior")
		if superior_count < SUPERIOR_TO_DELUXE_REQUIRED_ROOMS:
			return "Na deluxe potrebujes aspon %d odomknutych superior izieb. Teraz mas %d." % [SUPERIOR_TO_DELUXE_REQUIRED_ROOMS, superior_count]
	return ""


func can_upgrade_room_level(room: Dictionary) -> bool:
	return not is_room_max_level(room) and get_room_category_upgrade_block_reason(room) == ""


func get_next_room_level_label(room: Dictionary) -> String:
	if is_room_max_level(room):
		return ""
	var category = str(room.get("category", "standard"))
	var level = int(room.get("level", 1))
	if level < 5:
		return category + " lvl " + str(level + 1)
	if category == "standard":
		return "superior lvl 1"
	if category == "superior":
		return "deluxe lvl 1"
	return ""


func upgrade_room_level(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_upgrade_room_level(room):
		return false
	var category = str(room.get("category", "standard"))
	var level = int(room.get("level", 1))
	if level < 5:
		room["level"] = level + 1
	elif category == "standard":
		room["category"] = "superior"
		room["level"] = 1
	elif category == "superior":
		room["category"] = "deluxe"
		room["level"] = 1
	update_room_prices()
	rooms_changed.emit()
	return true


func change_room_bathroom(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	room["bathroom"] = "shower" if str(room.get("bathroom", "")) == "bathtub" else "bathtub"
	rooms_changed.emit()
	return true


func change_room_bed(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_change_bed(room):
		return false
	room["double_bed"] = not bool(room.get("double_bed", false))
	rooms_changed.emit()
	return true


func unlock_room(room_number: int, bathroom: String, double_bed: bool) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	room["unlocked"] = true
	room["bathroom"] = bathroom
	if can_change_bed(room):
		room["double_bed"] = double_bed
	update_room_prices()
	rooms_changed.emit()
	return true


func update_reservation_accommodation_price(reservation: Dictionary):
	var assigned_rooms = get_assigned_room_numbers(reservation)
	var nightly_price = calculate_assigned_accommodation_nightly_price(reservation, assigned_rooms)
	var nights = int(reservation.get("stay", {}).get("nights", 0))
	var prices = reservation.get("prices", {})
	prices["accommodation_per_night"] = round_money(nightly_price)
	prices["accommodation"] = round_money(nightly_price * nights)
	prices["total"] = round_money(float(prices.get("breakfast", 0.0)) + float(prices.get("dinner", 0.0)) + float(prices.get("accommodation", 0.0)) + float(prices.get("extras", 0.0)))
	reservation["prices"] = prices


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


func get_room_selector_options(reservation: Dictionary) -> Array:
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


func get_room_selector_rooms(reservation: Dictionary) -> Array:
	var result = []
	var selected = get_assigned_room_numbers(reservation)
	var remaining_guests = get_remaining_guest_count(reservation)
	if remaining_guests <= 0:
		return result
	var total_guests = int(reservation.get("stay", {}).get("guest_count", 1))
	for room in get_calendar_rooms():
		var room_number = int(room["number"])
		if selected.has(room_number):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		if not should_show_room_for_remaining_guests(room, remaining_guests, total_guests):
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
	if int(reservation.get("stay", {}).get("guest_count", 1)) == 1 and int(room.get("capacity", 2)) > 1:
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


func get_remaining_guest_count(reservation: Dictionary) -> int:
	var guests = int(reservation.get("stay", {}).get("guest_count", 1))
	return max(guests - get_selected_room_capacity(reservation), 0)


func get_selected_room_capacity(reservation: Dictionary) -> int:
	return get_rooms_capacity(get_assigned_room_numbers(reservation))


func get_remaining_room_count(reservation: Dictionary) -> int:
	var remaining_guests = get_remaining_guest_count(reservation)
	if remaining_guests <= 0:
		return 0
	var available_capacities = []
	for room in get_calendar_rooms():
		var room_number = int(room["number"])
		if get_assigned_room_numbers(reservation).has(room_number):
			continue
		if not is_room_available_for_reservation(room_number, reservation):
			continue
		if should_show_room_for_remaining_guests(room, remaining_guests, int(reservation.get("stay", {}).get("guest_count", 1))):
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
	var request_price = get_room_request_price_cap(reservation)
	if allows_partial_room_type_request(reservation):
		return partial_room_type_substitute_fulfilled(room_numbers, request_price)
	return request_price > 0.0 and get_rooms_nightly_price(room_numbers) >= request_price


func partial_room_type_substitute_fulfilled(room_numbers: Array, request_price: float) -> bool:
	if request_price <= 0.0:
		return false
	for room_number in room_numbers:
		var room = get_room_by_number(int(room_number))
		if float(room.get("base_price_per_night", room.get("price_per_night", 0.0))) >= request_price:
			return true
	return false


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


func does_room_match_room_request(room: Dictionary, request: Dictionary, request_kind: String) -> bool:
	if room.is_empty():
		return false
	if request_kind == "room":
		return int(room.get("number", 0)) == int(request.get("number", -1))
	if str(room.get("type", "")) != str(request.get("type", "")):
		return false
	if request_kind == "standard" or request_kind == "level":
		if str(room.get("category", "")) != str(request.get("category", "")):
			return false
	if request_kind == "level":
		if int(room.get("level", 0)) != int(request.get("level", 0)):
			return false
	return true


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


func are_rooms_adjacent(room_numbers: Array) -> bool:
	if room_numbers.size() <= 1:
		return false
	var sorted_rooms = room_numbers.duplicate()
	sorted_rooms.sort()
	for i in range(1, sorted_rooms.size()):
		if int(sorted_rooms[i]) != int(sorted_rooms[i - 1]) + 1:
			return false
	return true


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_money(value: float) -> String:
	return "%.2f €" % round_money(value)


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	match effect_type:
		"price_bonus_percent":
			price_bonus_multiplier += float(effect.get("value", 0.0))
			update_room_prices()
			rooms_changed.emit()
			print("izby debug: aplikovaný cenový bonus izieb, multiplier: ", price_bonus_multiplier)
		_:
			print("izby debug: efekt zatiaľ nemá handler: ", effect)
