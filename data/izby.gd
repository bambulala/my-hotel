extends Node

signal rooms_changed

const ROOM_UNLOCK_DOUBLE_BASE_COST = 2000.0
const ROOM_TYPE_COST_COEFFICIENTS = {
	"single": 0.75,
	"double": 1.0,
	"triple": 1.25,
	"suite": 1.5,
	"apartment": 2.25
}
const FLOOR_UNLOCK_BASE_COST = 250000.0
const ROOM_LEVELS_PER_CATEGORY = 10
const ROOM_UPGRADE_BASE_COSTS_2L = {
	"standard": {
		2: 120.0,
		3: 180.0,
		4: 900.0,
		5: 210.0,
		6: 250.0,
		7: 350.0,
		8: 1600.0,
		9: 180.0,
		10: 250.0
	},
	"superior": {
		1: 6000.0,
		2: 450.0,
		3: 650.0,
		4: 2400.0,
		5: 700.0,
		6: 800.0,
		7: 900.0,
		8: 4500.0,
		9: 500.0,
		10: 700.0
	},
	"deluxe": {
		1: 10000.0,
		2: 900.0,
		3: 1400.0,
		4: 4000.0,
		5: 1200.0,
		6: 1700.0,
		7: 2000.0,
		8: 6500.0,
		9: 1500.0,
		10: 2500.0
	}
}
const BATHROOM_CHANGE_BASE_COST = 800.0
const BED_CHANGE_BASE_COST = 500.0
const ROOM_CHANGE_LEVEL_GROWTH = 1.05
const MAX_FLOORS = 13
const TECHNICAL_MAX_CONDITION = 100.0
const TECHNICAL_WARNING_THRESHOLD = 10.0
const STANDARD_TO_SUPERIOR_REQUIRED_ROOMS = 40
const SUPERIOR_TO_DELUXE_REQUIRED_ROOMS = 30
const PRICE_MULTIPLIERS = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75]
const ROOM_PRICE_TABLE_PATH = "res://data/ceny_izieb.json"
const ROOM_UPGRADE_DISPLAY_NAMES = {
	"standard": {
		2: "Fén",
		3: "Zrkadlo",
		4: "Renovácia kúpeľne",
		5: "Zatemňovacie závesy",
		6: "Pracovný stôl",
		7: "Šatníková skriňa",
		8: "Renovácia spálne",
		9: "Plagátové obrazy",
		10: "Koberec"
	},
	"superior": {
		1: "Upgrade na Superior",
		2: "Pohovka",
		3: "Balkónové sedenie",
		4: "Renovácia interiéru",
		5: "Smart TV",
		6: "Balkónové sedenie",
		7: "Relaxačné kreslo",
		8: "Nový nábytok",
		9: "Dizajnové obrazy",
		10: "Dizajnové dekorácie"
	},
	"deluxe": {
		1: "Upgrade na Deluxe",
		2: "King Size posteľ",
		3: "Panoramatické okno",
		4: "Mramorová kúpeľňa",
		5: "Dizajnová sedačka",
		6: "Inteligentná izba",
		7: "Walk-in šatník",
		8: "Exkluzívne doplnky",
		9: "Umelecké obrazy",
		10: "Luxusné dekorácie"
	}
}
const REPAIR_LEVEL_COEFFICIENTS = {
	"standard": [0.1, 0.15, 0.2, 0.25, 0.3, 0.35, 0.4, 0.43, 0.47, 0.5],
	"superior": [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.33, 4.67, 5.0],
	"deluxe": [10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 16.67, 17.33, 18.0]
}

var rooms = []
var room_price_step = 2
var room_price_table = {}
var price_bonus_multiplier = 1.0
var price_bonus_flat = 0.0
var new_room_unlock_cost_bonus = 0.0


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


func add_floor_rooms(floor_number: int):
	for number in range(floor_number * 100 + 1, floor_number * 100 + 11):
		var room_type = "single" if number % 100 == 1 else "double"
		rooms.append(create_room(number, room_type, floor_number == 1 and number <= 110, "mountain"))
	for number in range(floor_number * 100 + 11, floor_number * 100 + 31):
		rooms.append(create_room(number, "double", false, "mountain" if number % 100 >= 25 else "valley"))
	for number in range(floor_number * 100 + 31, floor_number * 100 + 33):
		rooms.append(create_room(number, "suite", false, "mountain"))
	rooms.append(create_room(floor_number * 100 + 33, "triple", false, "mountain"))
	for number in range(floor_number * 100 + 34, floor_number * 100 + 36):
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
		"price_per_night": 0.0,
		"technical_condition": TECHNICAL_MAX_CONDITION,
		"closed": false,
		"detailed": false,
		"detail_rating_bonus": 0.0
	}


func get_all_rooms() -> Array:
	ensure_all_rooms_technical_state()
	return rooms


func get_calendar_rooms() -> Array:
	ensure_all_rooms_technical_state()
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
			ensure_room_technical_state(room)
			return room
	return {}


func is_room_detailed(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	return not room.is_empty() and bool(room.get("detailed", false))


func get_room_detailing_bonus(room_number: int) -> float:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return 0.0
	return max(float(room.get("detail_rating_bonus", 0.0)), 0.0)


func get_detailed_room_numbers() -> Array:
	ensure_all_rooms_technical_state()
	var result = []
	for room in rooms:
		if bool(room.get("unlocked", false)) and bool(room.get("detailed", false)):
			result.append(int(room.get("number", 0)))
	result.sort()
	return result


func set_room_detailing(room_number: int, rating_bonus: float = 0.0, emit_change: bool = true) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if not bool(room.get("unlocked", false)) or is_room_closed(room):
		return false
	if bool(room.get("detailed", false)):
		return false
	room["detailed"] = true
	room["detail_rating_bonus"] = max(rating_bonus, 0.0)
	if emit_change:
		rooms_changed.emit()
	return true


func detail_random_available_rooms(candidates: Array, room_count: int, rating_bonus: float = 0.0) -> Array:
	if room_count <= 0 or candidates.is_empty():
		return []
	var unique_candidates = []
	for raw_room_number in candidates:
		var room_number = int(raw_room_number)
		if room_number > 0 and not unique_candidates.has(room_number):
			unique_candidates.append(room_number)
	unique_candidates.shuffle()
	var detailed_rooms = []
	for room_number in unique_candidates:
		if detailed_rooms.size() >= room_count:
			break
		if set_room_detailing(room_number, rating_bonus, false):
			detailed_rooms.append(room_number)
	if not detailed_rooms.is_empty():
		rooms_changed.emit()
	return detailed_rooms


func clear_room_detailing(room_number: int, emit_change: bool = true) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not bool(room.get("detailed", false)):
		return false
	room["detailed"] = false
	room["detail_rating_bonus"] = 0.0
	if emit_change:
		rooms_changed.emit()
	return true

func clear_room_detailing_for_rooms(room_numbers: Array) -> Array:
	var cleared = []
	for raw_room_number in room_numbers:
		var room_number = int(raw_room_number)
		if clear_room_detailing(room_number, false):
			cleared.append(room_number)
	if not cleared.is_empty():
		rooms_changed.emit()
	return cleared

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
	for floor_number in range(1, MAX_FLOORS + 1):
		if not has_floor(floor_number):
			add_floor_rooms(floor_number)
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
	var next_room_number = get_next_unlockable_room_number()
	if next_room_number <= 0:
		return 0
	var floor_number = int(next_room_number / 100)
	if floor_number > MAX_FLOORS:
		return 0
	if not has_floor(floor_number):
		add_floor_rooms(floor_number)
	var unlocked_count = 0
	for room in rooms:
		if int(room.get("floor", 0)) == floor_number and not bool(room.get("unlocked", false)):
			room["unlocked"] = true
			restore_room_technical_condition(room)
			unlocked_count += 1
	update_room_prices()
	rooms_changed.emit()
	print("izby debug: debug odomknuté poschodie ", floor_number, ", izby: ", unlocked_count)
	return unlocked_count


func debug_upgrade_all_unlocked_rooms_to_next_level() -> int:
	var upgraded_count = 0
	for room in rooms:
		if bool(room.get("unlocked", false)) and can_upgrade_room_level(room):
			upgrade_room_level_without_signal(room)
			upgraded_count += 1
	if upgraded_count > 0:
		update_room_prices()
		rooms_changed.emit()
	print("izby debug: debug upgrade odomknutých izieb o level, izby: ", upgraded_count)
	return upgraded_count


func debug_upgrade_all_unlocked_rooms_to_max_level() -> int:
	var upgraded_count = 0
	var changed = true
	while changed:
		changed = false
		for room in rooms:
			if bool(room.get("unlocked", false)) and can_upgrade_room_level(room):
				upgrade_room_level_without_signal(room)
				upgraded_count += 1
				changed = true
	if upgraded_count > 0:
		update_room_prices()
		rooms_changed.emit()
	print("izby debug: debug max upgrade odomknutých izieb, kroky: ", upgraded_count)
	return upgraded_count


func get_highest_floor() -> int:
	var highest = 0
	for room in rooms:
		highest = max(highest, int(room.get("floor", 0)))
	return highest


func get_unlocked_floor_count() -> int:
	var floors = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		var floor_number = int(room.get("floor", 0))
		if floor_number > 0 and not floors.has(floor_number):
			floors.append(floor_number)
	return floors.size()


func has_floor(floor_number: int) -> bool:
	for room in rooms:
		if int(room.get("floor", 0)) == floor_number:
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


func get_room_unlock_cost(room_number: int = 0, year: int = -1) -> float:
	var room = get_room_by_number(room_number)
	var room_type = str(room.get("type", "double")) if not room.is_empty() else "double"
	return round_money((get_room_type_unlock_base_cost(room_type) + new_room_unlock_cost_bonus + get_new_floor_unlock_cost(room_number, year)) * get_room_cost_yearly_factor(year))


func get_new_floor_unlock_cost(room_number: int, _year: int = -1) -> float:
	return FLOOR_UNLOCK_BASE_COST if is_new_floor_unlock_room(room_number) else 0.0


func is_new_floor_unlock_room(room_number: int) -> bool:
	if room_number <= 0 or room_number % 100 != 1:
		return false
	var floor_number = int(room_number / 100)
	if floor_number <= 1:
		return false
	for room in rooms:
		if int(room.get("floor", 0)) == floor_number and bool(room.get("unlocked", false)):
			return false
	return true


func get_room_upgrade_cost(room_number: int = 0, year: int = -1) -> float:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return 0.0
	var next_upgrade = get_next_room_upgrade_target(room)
	if next_upgrade.is_empty():
		return 0.0
	var base_cost = get_room_upgrade_base_cost_2l(str(next_upgrade.get("category", "standard")), int(next_upgrade.get("level", 1)))
	var coefficient = get_room_type_cost_coefficient(str(room.get("type", "double")))
	return round_money(base_cost * coefficient * get_room_cost_yearly_factor(year))


func get_room_change_cost(room_number: int = 0, year: int = -1, change_type: String = "bathroom") -> float:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return 0.0
	var base_cost = BED_CHANGE_BASE_COST if change_type == "bed" else BATHROOM_CHANGE_BASE_COST
	return round_money(base_cost * get_room_change_level_factor(room) * get_room_cost_yearly_factor(year))


func get_room_type_unlock_base_cost(room_type: String) -> float:
	return ROOM_UNLOCK_DOUBLE_BASE_COST * get_room_type_cost_coefficient(room_type)


func get_room_type_cost_coefficient(room_type: String) -> float:
	return float(ROOM_TYPE_COST_COEFFICIENTS.get(room_type, ROOM_TYPE_COST_COEFFICIENTS["double"]))


func get_next_room_upgrade_target(room: Dictionary) -> Dictionary:
	if is_room_max_level(room):
		return {}
	var category = str(room.get("category", "standard"))
	var level = int(clamp(int(room.get("level", 1)), 1, ROOM_LEVELS_PER_CATEGORY))
	if level < ROOM_LEVELS_PER_CATEGORY:
		return {"category": category, "level": level + 1}
	if category == "standard":
		return {"category": "superior", "level": 1}
	if category == "superior":
		return {"category": "deluxe", "level": 1}
	return {}


func get_room_upgrade_base_cost_2l(category: String, level: int) -> float:
	var category_costs = ROOM_UPGRADE_BASE_COSTS_2L.get(category, {})
	return float(category_costs.get(level, 0.0))


func get_room_cost_yearly_factor(year: int = -1) -> float:
	var target_year = year
	if target_year < 0:
		target_year = int(Datum.get_date_dict().get("year", 2000))
	var economy = get_economy_manager()
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier(target_year))
	return 1.0


func get_economy_manager():
	return get_node_or_null("/root/HotelManagement/Ekonomika")


func get_room_change_level_factor(room: Dictionary) -> float:
	return pow(ROOM_CHANGE_LEVEL_GROWTH, max(get_room_progression_level(room) - 1, 0))


func get_room_progression_level(room: Dictionary) -> int:
	var category = str(room.get("category", "standard"))
	var level = int(clamp(int(room.get("level", 1)), 1, ROOM_LEVELS_PER_CATEGORY))
	match category:
		"superior":
			return ROOM_LEVELS_PER_CATEGORY + level
		"deluxe":
			return ROOM_LEVELS_PER_CATEGORY * 2 + level
	return level


func get_room_price_multiplier() -> float:
	var index = int(clamp(room_price_step, 0, PRICE_MULTIPLIERS.size() - 1))
	return float(PRICE_MULTIPLIERS[index])


func get_room_base_price(room: Dictionary) -> float:
	var category = str(room.get("category", "standard"))
	var level = str(clamp(int(room.get("level", 1)), 1, ROOM_LEVELS_PER_CATEGORY))
	var room_type = str(room.get("type", "double"))
	var category_prices = room_price_table.get(category, {})
	var level_prices = category_prices.get(level, {})
	if level_prices.has(room_type):
		return float(level_prices[room_type])
	push_error("izby debug: chýba cena izby pre " + category + " lvl " + level + " / " + room_type)
	return 0.0


func calculate_room_price_per_night(room: Dictionary) -> float:
	var scaled_base_price = get_room_base_price(room) * get_room_price_multiplier() * price_bonus_multiplier
	return round_money(scaled_base_price + price_bonus_flat)


func update_room_prices():
	for room in rooms:
		var price = calculate_room_price_per_night(room)
		room["base_price_per_night"] = price
		room["price_per_night"] = price


func get_generation_room_offers() -> Array:
	ensure_all_rooms_technical_state()
	update_room_prices()
	var offers = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		if is_room_closed(room):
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
	ensure_all_rooms_technical_state()
	var counts = {"standard": 0, "superior": 0, "deluxe": 0}
	var total = 0
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		if is_room_closed(room):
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
	ensure_room_technical_state(room)
	var parts = []
	parts.append(str(room["number"]))
	parts.append(get_room_short_type(room) + " " + str(room.get("category", "standard")) + " lvl " + str(room.get("level", 1)))
	parts.append("kapacita " + str(int(room.get("capacity", 0))) + " os.")
	parts.append(format_bathroom(str(room.get("bathroom", ""))))
	if can_change_bed(room):
		parts.append("manzelska postel" if bool(room.get("double_bed", false)) else "oddelene lozka")
	parts.append("vyhlad na hory" if bool(room.get("mountain_view", false)) else "vyhlad do doliny")
	parts.append("stav " + format_technical_condition(room))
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
	return str(room.get("category", "standard")) == "deluxe" and int(room.get("level", 1)) >= ROOM_LEVELS_PER_CATEGORY


func count_unlocked_rooms_by_category(category: String) -> int:
	var count = 0
	for room in rooms:
		if bool(room.get("unlocked", false)) and str(room.get("category", "standard")) == category:
			count += 1
	return count


func get_room_category_upgrade_block_reason(room: Dictionary) -> String:
	var category = str(room.get("category", "standard"))
	var level = int(room.get("level", 1))
	if level < ROOM_LEVELS_PER_CATEGORY:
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
	var next_upgrade = get_next_room_upgrade_target(room)
	if next_upgrade.is_empty():
		return ""
	return get_room_upgrade_display_name(str(next_upgrade.get("category", "standard")), int(next_upgrade.get("level", 1)))


func get_room_upgrade_display_name(category: String, level: int) -> String:
	var names = ROOM_UPGRADE_DISPLAY_NAMES.get(category, {})
	if names.has(level):
		return str(names[level])
	return category + " " + str(level)


func upgrade_room_level(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_upgrade_room_level(room):
		return false
	upgrade_room_level_without_signal(room)
	update_room_prices()
	rooms_changed.emit()
	return true


func upgrade_room_level_without_signal(room: Dictionary):
	var category = str(room.get("category", "standard"))
	var level = int(room.get("level", 1))
	if level < ROOM_LEVELS_PER_CATEGORY:
		room["level"] = level + 1
	elif category == "standard":
		room["category"] = "superior"
		room["level"] = 1
	elif category == "superior":
		room["category"] = "deluxe"
		room["level"] = 1
	restore_room_technical_condition(room)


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
	restore_room_technical_condition(room)
	update_room_prices()
	rooms_changed.emit()
	if opens_new_floor:
		print("izby debug: odomknuté nové poschodie ", int(room_number / 100), " cez izbu ", room_number)
	return true


func ensure_all_rooms_technical_state():
	for room in rooms:
		ensure_room_technical_state(room)


func ensure_room_technical_state(room: Dictionary):
	if room.is_empty():
		return
	if not room.has("technical_condition"):
		room["technical_condition"] = TECHNICAL_MAX_CONDITION
	if not room.has("closed"):
		room["closed"] = false
	room["technical_condition"] = clamp(float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)), 0.0, TECHNICAL_MAX_CONDITION)
	if float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)) <= 0.0:
		room["closed"] = true


func restore_room_technical_condition(room: Dictionary):
	room["technical_condition"] = TECHNICAL_MAX_CONDITION
	room["closed"] = false


func is_room_closed(room: Dictionary) -> bool:
	ensure_room_technical_state(room)
	return bool(room.get("closed", false)) or float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)) <= 0.0


func is_room_closed_by_number(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	return room.is_empty() or is_room_closed(room)


func get_room_technical_condition(room_number: int) -> float:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return 0.0
	return float(room.get("technical_condition", TECHNICAL_MAX_CONDITION))


func format_technical_condition(room: Dictionary) -> String:
	ensure_room_technical_state(room)
	return "%d/100" % int(round(float(room.get("technical_condition", TECHNICAL_MAX_CONDITION))))


func get_room_repair_level_coefficient(room: Dictionary) -> float:
	var category = str(room.get("category", "standard"))
	var level = int(clamp(int(room.get("level", 1)), 1, ROOM_LEVELS_PER_CATEGORY))
	var values = REPAIR_LEVEL_COEFFICIENTS.get(category, REPAIR_LEVEL_COEFFICIENTS["standard"])
	return float(values[level - 1])


func get_yearly_repair_factor(year: int) -> float:
	return pow(1.07, max(year - 2000, 0))


func get_room_repair_cost(room_number: int, year: int = 2000) -> float:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return 0.0
	var missing = max(TECHNICAL_MAX_CONDITION - float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)), 0.0)
	if missing <= 0.0:
		return 0.0
	return round_money(missing * get_room_repair_level_coefficient(room) * get_yearly_repair_factor(year))


func repair_room_to_full(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	restore_room_technical_condition(room)
	rooms_changed.emit()
	return true


func apply_nightly_wear(room_numbers: Array) -> Dictionary:
	ensure_all_rooms_technical_state()
	var unique_rooms = []
	for room_number in room_numbers:
		var normalized = int(room_number)
		if normalized > 0 and not unique_rooms.has(normalized):
			unique_rooms.append(normalized)
	var worn = []
	var low_rooms = []
	var newly_closed = []
	for room_number in unique_rooms:
		var room = get_room_by_number(room_number)
		if room.is_empty() or not bool(room.get("unlocked", false)):
			continue
		var before = float(room.get("technical_condition", TECHNICAL_MAX_CONDITION))
		var after = clamp(before - 1.0, 0.0, TECHNICAL_MAX_CONDITION)
		room["technical_condition"] = after
		worn.append({"room": room_number, "before": before, "after": after})
		if after <= 0.0:
			if not bool(room.get("closed", false)):
				newly_closed.append(room_number)
			room["closed"] = true
		elif after <= TECHNICAL_WARNING_THRESHOLD:
			low_rooms.append(room_number)
	var summary = {
		"worn": worn,
		"low_rooms": low_rooms,
		"newly_closed_rooms": newly_closed
	}
	if not worn.is_empty():
		rooms_changed.emit()
	return summary


func repair_random_rooms_by_points(points: float) -> Dictionary:
	ensure_all_rooms_technical_state()
	var remaining = max(points, 0.0)
	var repaired_rooms = []
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	while remaining > 0.0:
		var candidates = get_priority_repairable_rooms()
		if candidates.is_empty():
			break
		var room = candidates[rng.randi_range(0, candidates.size() - 1)]
		var room_number = int(room.get("number", 0))
		var before = float(room.get("technical_condition", TECHNICAL_MAX_CONDITION))
		var missing = TECHNICAL_MAX_CONDITION - before
		var repair_points = min(remaining, missing)
		room["technical_condition"] = clamp(before + repair_points, 0.0, TECHNICAL_MAX_CONDITION)
		if float(room["technical_condition"]) > 0.0:
			room["closed"] = false
		remaining -= repair_points
		repaired_rooms.append({"room": room_number, "before": before, "after": float(room["technical_condition"]), "points": repair_points})
	var used = max(points, 0.0) - remaining
	if used > 0.0:
		rooms_changed.emit()
	return {"capacity": max(points, 0.0), "used": used, "unused": remaining, "rooms": repaired_rooms}


func get_repairable_rooms() -> Array:
	var result = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		if float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)) < TECHNICAL_MAX_CONDITION:
			result.append(room)
	return result


func get_priority_repairable_rooms() -> Array:
	var urgent = []
	var other = []
	for room in get_repairable_rooms():
		if float(room.get("technical_condition", TECHNICAL_MAX_CONDITION)) < 50.0:
			urgent.append(room)
		else:
			other.append(room)
	return urgent if not urgent.is_empty() else other


func get_room_repair_warnings(year: int = 2000) -> Array:
	ensure_all_rooms_technical_state()
	var warnings = []
	for room in rooms:
		if not bool(room.get("unlocked", false)):
			continue
		var condition = float(room.get("technical_condition", TECHNICAL_MAX_CONDITION))
		if condition <= TECHNICAL_WARNING_THRESHOLD:
			warnings.append({
				"room": int(room.get("number", 0)),
				"condition": condition,
				"cost": get_room_repair_cost(int(room.get("number", 0)), year),
				"closed": is_room_closed(room)
			})
	return warnings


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
		"price_bonus_flat", "price_bonus_amount":
			price_bonus_flat = round_money(price_bonus_flat + float(effect.get("value", 0.0)))
			update_room_prices()
			rooms_changed.emit()
			print("izby debug: aplikovaný flat cenový bonus izieb: ", price_bonus_flat)
		"new_room_unlock_cost_delta":
			new_room_unlock_cost_bonus = round_money(new_room_unlock_cost_bonus + float(effect.get("value", 0.0)))
			rooms_changed.emit()
			print("izby debug: bonus ceny novej izby: ", new_room_unlock_cost_bonus)
		_:
			print("izby debug: efekt zatiaľ nemá handler: ", effect)
