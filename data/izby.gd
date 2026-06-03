extends Node

signal rooms_changed

const ROOM_UNLOCK_COST = 1000.0
const FLOOR_UNLOCK_COST = 0.0
const ROOM_UPGRADE_COST = 1000.0
const ROOM_CHANGE_COST = 1000.0
const MAX_FLOORS = 13
const STANDARD_TO_SUPERIOR_REQUIRED_ROOMS = 40
const SUPERIOR_TO_DELUXE_REQUIRED_ROOMS = 30
const PRICE_MULTIPLIERS = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75]
const ROOM_PRICE_TABLE_PATH = "res://data/ceny_izieb.json"

var rooms = []
var room_price_step = 2
var room_price_table = {}
var price_bonus_multiplier = 1.0


func _ready():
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
	var visible_rooms = []
	var next_locked_number = get_next_unlockable_room_number()
	for room in rooms:
		if bool(room.get("unlocked", false)):
			visible_rooms.append(room.duplicate(true))
		elif int(room.get("number", 0)) == next_locked_number:
			var locked_room = room.duplicate(true)
			locked_room["unlock_candidate"] = true
			visible_rooms.append(locked_room)
	return visible_rooms


func get_room_by_number(room_number: int) -> Dictionary:
	for room in rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func get_next_unlockable_room_number() -> int:
	ensure_next_floor_unlock_candidate()
	var candidates = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			candidates.append(int(room.get("number", 0)))
	candidates.sort()
	return int(candidates[0]) if not candidates.is_empty() else 0


func ensure_next_floor_unlock_candidate():
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			return
	var next_floor = get_highest_floor() + 1
	if next_floor <= MAX_FLOORS:
		add_floor_rooms(next_floor)
		update_room_prices()
		print("izby debug: pripravené nové poschodie ", next_floor, " cez izbu ", next_floor * 100 + 1)


func can_unlock_room(room_number: int) -> bool:
	return room_number > 0 and room_number == get_next_unlockable_room_number()


func debug_unlock_all_rooms() -> int:
	for floor in range(1, MAX_FLOORS + 1):
		if not has_floor(floor):
			add_floor_rooms(floor)
	var unlocked_count = 0
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			room["unlocked"] = true
			unlocked_count += 1
	update_room_prices()
	rooms_changed.emit()
	print("izby debug: debug odomknuté všetky izby, nové: ", unlocked_count)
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


func get_room_unlock_cost(room_number: int = 0) -> float:
	return ROOM_UNLOCK_COST + get_new_floor_unlock_cost(room_number)


func get_new_floor_unlock_cost(room_number: int) -> float:
	return FLOOR_UNLOCK_COST if is_new_floor_unlock_room(room_number) else 0.0


func is_new_floor_unlock_room(room_number: int) -> bool:
	if room_number <= 0 or room_number % 100 != 1:
		return false
	var floor = int(room_number / 100)
	if floor <= 1:
		return false
	for room in rooms:
		if int(room.get("floor", 0)) == floor and bool(room.get("unlocked", false)):
			return false
	return true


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
	if room.is_empty() or not can_unlock_room(room_number):
		return false
	var opens_new_floor = is_new_floor_unlock_room(room_number)
	room["unlocked"] = true
	room["bathroom"] = bathroom
	if can_change_bed(room):
		room["double_bed"] = double_bed
	update_room_prices()
	rooms_changed.emit()
	if opens_new_floor:
		print("izby debug: odomknuté nové poschodie ", int(room_number / 100), " cez izbu ", room_number)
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
