extends Node

const SECONDS_PER_DAY = 86400
const SLOT_MORNING = "doobeda"
const SLOT_AFTERNOON = "poobede"
const HOLIDAYS_PATH = "res://data/holidays.json"

var holidays = []
var rooms = []
var days = []
var easter_days_by_year = {}
var hotel_closed_days = {}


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
		push_warning("Kalendar: zoznam izieb je prázdny, kalendár nebude zobrazovať fallback izby.")
		return result

	for room in source_rooms:
		if bool(room.get("unlocked", true)) or bool(room.get("unlock_candidate", false)):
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
	var holiday = is_holiday(timestamp)
	var is_today = timestamp == Datum.get_timestamp()
	return {
		"timestamp": timestamp,
		"date": "%02d.%02d.%04d" % [d["day"], d["month"], d["year"]],
		"short_date": "%d.%d" % [d["day"], d["month"]],
		"day": int(d["day"]),
		"month": int(d["month"]),
		"year": int(d["year"]),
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


func close_hotel_day(timestamp: int, source_rooms: Array, reservations: Array) -> Dictionary:
	var day = normalize_day_timestamp(timestamp)
	if is_hotel_closed_day(day):
		return {"ok": false, "message": "Hotel je v tento deň už zatvorený."}
	if has_reservation_on_hotel_closure_day(day, reservations):
		return {"ok": false, "message": "Nie je možné zatvoriť hotel, existujú rezervácie!"}
	hotel_closed_days[str(day)] = true
	print("kalendar debug: zatvorený hotel ", format_date(day), ", blokovaných izieb: ", get_blockable_rooms(source_rooms).size())
	return {"ok": true, "message": "Hotel zatvorený: " + format_date(day)}


func open_hotel_day(timestamp: int) -> Dictionary:
	var day = normalize_day_timestamp(timestamp)
	if not is_hotel_closed_day(day):
		return {"ok": false, "message": "Hotel v tento deň nie je zatvorený."}
	hotel_closed_days.erase(str(day))
	print("kalendar debug: otvorený hotel ", format_date(day))
	return {"ok": true, "message": "Hotel otvorený: " + format_date(day)}


func is_hotel_closed_day(timestamp: int) -> bool:
	return bool(hotel_closed_days.get(str(normalize_day_timestamp(timestamp)), false))


func is_room_blocked_for_reservation(room_number: int, reservation: Dictionary) -> bool:
	if hotel_closed_days.is_empty():
		return false
	var reservation_slots = get_reservation_slots_from_reservation(reservation)
	for day_key in hotel_closed_days.keys():
		if slots_overlap(reservation_slots, get_hotel_closure_slots(int(day_key))):
			return true
	return false


func has_reservation_on_hotel_closure_day(timestamp: int, reservations: Array) -> bool:
	var closure_slots = get_hotel_closure_slots(timestamp)
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if get_assigned_room_numbers(reservation).is_empty():
			continue
		if slots_overlap(closure_slots, get_reservation_slots_from_reservation(reservation)):
			return true
	return false


func get_hotel_closure_slots(timestamp: int) -> Array:
	var day = normalize_day_timestamp(timestamp)
	return [
		get_slot_key(day, SLOT_AFTERNOON),
		get_slot_key(day + SECONDS_PER_DAY, SLOT_MORNING)
	]


func get_hotel_closure_entries(source_rooms: Array) -> Array:
	var entries = []
	var blockable_rooms = get_blockable_rooms(source_rooms)
	for day_key in hotel_closed_days.keys():
		var day = int(day_key)
		for room in blockable_rooms:
			entries.append({
				"room_number": int(room.get("number", 0)),
				"arrival": day,
				"departure": day + SECONDS_PER_DAY
			})
	return entries


func get_blockable_rooms(source_rooms: Array) -> Array:
	var result = []
	for room in source_rooms:
		if bool(room.get("unlocked", false)) and not bool(room.get("closed", false)):
			result.append(room)
	return result


func get_reservation_slots_from_reservation(reservation: Dictionary) -> Array:
	var stay = reservation.get("stay", {})
	return get_reservation_slots(int(stay.get("arrival", 0)), int(stay.get("departure", 0)))


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room.get("number", 0)) if room is Dictionary else int(room))
	return result


func normalize_day_timestamp(timestamp: int) -> int:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return create_date(int(d["year"]), int(d["month"]), int(d["day"]))


func get_slot_key(timestamp: int, slot: String) -> String:
	return str(timestamp) + "_" + slot


func slots_overlap(a: Array, b: Array) -> bool:
	for slot in a:
		if b.has(slot):
			return true
	return false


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
