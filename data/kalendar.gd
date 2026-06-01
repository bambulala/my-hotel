extends Node

const SECONDS_PER_DAY = 86400
const SLOT_MORNING = "doobeda"
const SLOT_AFTERNOON = "poobede"
const HOLIDAYS_PATH = "res://data/holidays.json"

var holidays = []
var rooms = []
var days = []
var easter_days_by_year = {}


func _ready():
	load_calendar_data()


func load_calendar_data():
	holidays = load_json(HOLIDAYS_PATH)
	print("kalendar debug: nacitane sviatky: ", holidays.size())


func setup_model(source_rooms: Array, reservations: Array, future_days: int):
	if holidays.is_empty():
		load_calendar_data()

	rooms = get_visible_rooms(source_rooms)
	days.clear()

	var today = Datum.get_timestamp()
	var current = get_calendar_start_date(today, reservations)
	var end = today + future_days * SECONDS_PER_DAY
	while current <= end:
		days.append(build_day_entry(current))
		current += SECONDS_PER_DAY

	print("kalendar debug: model ", format_date(days[0]["timestamp"] if not days.is_empty() else today), " - ", format_date(end), ", dni: ", days.size(), ", izby: ", rooms.size())


func get_days() -> Array:
	return days


func get_rooms() -> Array:
	return rooms


func get_visible_rooms(source_rooms: Array) -> Array:
	var result = []
	if source_rooms.is_empty():
		for number in range(101, 111):
			var even = number % 2 == 0
			result.append({
				"number": number,
				"type": "single" if number == 101 else "double",
				"category": "standard",
				"level": 1,
				"floor": 1,
				"capacity": 1 if number == 101 else 2,
				"unlocked": true,
				"double_bed": even and number != 101,
				"bathroom": "bathtub" if even else "shower",
				"mountain_view": true
			})
		return result

	for room in source_rooms:
		if bool(room.get("unlocked", true)):
			result.append(room)
	return result


func get_calendar_start_date(today: int, reservations: Array) -> int:
	var start = today
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival > 0 and departure <= today:
			start = min(start, arrival)
		elif arrival > 0 and arrival < today and departure > today:
			start = min(start, arrival)
	return start


func build_day_entry(timestamp: int) -> Dictionary:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var weekday = get_weekday_short(int(d["weekday"]))
	var holiday = is_holiday(timestamp)
	var is_today = timestamp == Datum.get_timestamp()
	var header = weekday
	if holiday:
		header = "sv " + weekday
	return {
		"timestamp": timestamp,
		"date": "%02d.%02d.%04d" % [d["day"], d["month"], d["year"]],
		"short_date": "%d.%d" % [d["day"], d["month"]],
		"day": int(d["day"]),
		"month": int(d["month"]),
		"year": int(d["year"]),
		"header": header,
		"weekday": weekday,
		"weekday_num": int(d["weekday"]),
		"is_holiday": holiday,
		"is_today": is_today
	}


func is_holiday(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var month_day = "%02d-%02d" % [d["month"], d["day"]]
	return month_day in holidays or is_easter_day(timestamp)


func is_easter_day(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(d["year"])
	ensure_easter_days_for_year(year)
	if not easter_days_by_year.has(year):
		return false
	var easter = easter_days_by_year[year]
	return timestamp in [
		easter.get("thursday", null),
		easter.get("friday", null),
		easter.get("saturday", null)
	]


func ensure_easter_days_for_year(year: int):
	if easter_days_by_year.has(year):
		return
	var current_year = int(Datum.get_date_dict()["year"])
	if year == current_year and not Datum.easter_days.is_empty():
		easter_days_by_year[year] = Datum.easter_days.duplicate(true)
	elif Datum.has_method("generate_easter_dates"):
		easter_days_by_year[year] = Datum.generate_easter_dates(year)


func get_weekday_short(weekday: int) -> String:
	match weekday:
		0:
			return "ne"
		1:
			return "po"
		2:
			return "ut"
		3:
			return "str"
		4:
			return "stv"
		5:
			return "pi"
		6:
			return "so"
		_:
			return "?"


func get_day_index(timestamp: int) -> int:
	for i in range(days.size()):
		if int(days[i]["timestamp"]) == timestamp:
			return i
	return -1


func get_room_index(room_number: int) -> int:
	for i in range(rooms.size()):
		if int(rooms[i]["number"]) == room_number:
			return i
	return -1


func get_room_by_number(room_number: int) -> Dictionary:
	for room in rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func get_slot_key(timestamp: int, slot: String) -> String:
	return str(timestamp) + "_" + slot


func get_reservation_slots(arrival_timestamp: int, departure_timestamp: int) -> Array:
	var slots = []
	var current = arrival_timestamp
	while current <= departure_timestamp:
		if current == arrival_timestamp:
			slots.append(get_slot_key(current, SLOT_AFTERNOON))
		elif current == departure_timestamp:
			slots.append(get_slot_key(current, SLOT_MORNING))
		else:
			slots.append(get_slot_key(current, SLOT_MORNING))
			slots.append(get_slot_key(current, SLOT_AFTERNOON))
		current += SECONDS_PER_DAY
	return slots


func is_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == "rejected_today"


func load_json(path: String):
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("kalendar debug: nepodarilo sa otvorit JSON " + path)
		return []
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed == null:
		push_error("kalendar debug: nepodarilo sa precitat JSON " + path)
		return []
	return parsed


func create_date(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func format_date(timestamp: int) -> String:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d.%02d.%04d" % [d["day"], d["month"], d["year"]]
