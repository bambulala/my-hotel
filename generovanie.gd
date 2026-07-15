extends Node

const SECONDS_PER_DAY = 86400
const WEEKDAY_SUNDAY = 0
const WEEKDAY_FRIDAY = 5
const WEEKDAY_SATURDAY = 6

var zoznam_mien = []
var zoznam_priezvisk = []
var pocet_osob_distribution = []
var nights_distribution = []
var prichody_distribution = []
var holidays = []
var special_requirements_distribution = []
var room_type_distribution = {}
var room_offers_synchronized = false
var meal_settings = {}
var generation_settings = {}

var generated_reservations = []
var next_reservation_id = 1
var last_reservation = {}
var daily_reservation_advertisement_multiplier = 1.0
var daily_reservation_upgrade_bonus_percent = 0.0
var daily_reservation_season_bonus_percent = 0.0
var daily_reservation_demand_percent = 1.0

var meno
var priezvisko
var pocet_osob
var pocet_noci
var datum_prichodu
var datum_odchodu
var arrival_offset
var arrival_date
var departure_date
var suma_ranajok = 0.0
var suma_vecere = 0.0
var cena_ubytovania = 0.0
var spolu = 0.0
var special_requirements = []
var room_request = {}
var services = {}

var weekend_bonus = 0.5
var holiday_bonus = 0.7
var weekend_stay_chance = 0.70
var holiday_stay_chance = 0.20
var holiday_base_weight = 8.0
var holiday_weekend_link_weight = 4.0
var holiday_chain_weight = 3.0
var weekend_stay_distribution = [
	{"arrival_weekday": WEEKDAY_FRIDAY, "nights": 2, "chance": 0.60},
	{"arrival_weekday": WEEKDAY_FRIDAY, "nights": 1, "chance": 0.20},
	{"arrival_weekday": WEEKDAY_SATURDAY, "nights": 1, "chance": 0.20}
]
var easter_days_by_year = {}
var unlocked_floor_count = 1


func _ready():
	randomize()
	load_generation_data()
	var today = Datum.get_date_dict()
	print("generovanie dátum: ", Datum.get_date_string())


func load_generation_data():
	zoznam_mien = load_json("res://data/zoznam_mien.json")
	zoznam_priezvisk = load_json("res://data/zoznam_priezvisiek.json")
	pocet_osob_distribution = load_json("res://data/pocet_osob.json")
	nights_distribution = load_json("res://data/pocet_noci.json")
	prichody_distribution = load_json("res://data/prichody_distribution.json")
	holidays = load_json("res://data/holidays.json")
	special_requirements_distribution = load_json("res://data/specialne_poziadavky.json")
	room_type_distribution = load_json("res://data/typ_izby_distribution.json")
	room_offers_synchronized = false
	meal_settings = load_json("res://data/stravovanie.json")
	generation_settings = load_json("res://data/generovanie_settings.json")

	weekend_bonus = float(generation_settings.get("weekend_bonus", weekend_bonus))
	holiday_bonus = float(generation_settings.get("holiday_bonus", holiday_bonus))
	load_stay_profile_settings(generation_settings.get("stay_profiles", {}))
	var daily_settings = generation_settings.get("daily_reservations", {})
	daily_reservation_demand_percent = float(daily_settings.get("final_percent", daily_reservation_demand_percent))
	daily_reservation_season_bonus_percent = get_seasonal_daily_reservation_bonus_percent()

	validate_distribution(pocet_osob_distribution, "pocet_osob")
	validate_distribution(nights_distribution, "pocet_noci")
	validate_distribution(prichody_distribution, "prichody")
	validate_special_requirements(special_requirements_distribution)
	validate_room_type_distribution(room_type_distribution)
	validate_meal_settings(meal_settings)
	preload_easter_days(3)


func load_json(path):
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Nepodarilo sa otvorit JSON: " + path)
		return []
	var text = file.get_as_text()
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("Nepodarilo sa precitat JSON: " + path)
		return []
	return parsed


func load_stay_profile_settings(settings) -> void:
	if not (settings is Dictionary):
		return
	weekend_stay_chance = clamp(float(settings.get("weekend_chance", weekend_stay_chance)), 0.0, 1.0)
	holiday_stay_chance = clamp(float(settings.get("holiday_chance", holiday_stay_chance)), 0.0, 1.0)
	holiday_base_weight = max(float(settings.get("holiday_base_weight", holiday_base_weight)), 0.0)
	holiday_weekend_link_weight = max(float(settings.get("holiday_weekend_link_weight", holiday_weekend_link_weight)), 0.0)
	holiday_chain_weight = max(float(settings.get("holiday_chain_weight", holiday_chain_weight)), 0.0)
	var configured_weekends = settings.get("weekend_stays", [])
	if configured_weekends is Array and not configured_weekends.is_empty():
		weekend_stay_distribution = configured_weekends.duplicate(true)
		validate_distribution(weekend_stay_distribution, "víkendové pobyty")


func gen_res(store = true, debug_output = true) -> Dictionary:
	if not can_generate_with_current_room_offers():
		push_error("generovanie: rezervacia sa negeneruje, ponuky izieb este nie su synchronizovane z Izby")
		return {}
	meno = gen_meno()
	priezvisko = gen_priezvisko()
	pocet_osob = gen_pocet_osob()
	var stay_plan = gen_stay_plan()
	pocet_noci = int(stay_plan.get("nights", 1))
	arrival_offset = int(stay_plan.get("arrival_offset", 1))
	datum_prichodu = int(stay_plan.get("arrival", Datum.get_timestamp() + arrival_offset * SECONDS_PER_DAY))
	arrival_date = datum_prichodu
	datum_odchodu = gen_datum_odchodu(datum_prichodu, pocet_noci)
	room_request = gen_room_request(pocet_osob, pocet_noci)
	if is_specific_room_number_request(room_request):
		special_requirements = [build_specific_room_requirement(room_request)]
		room_request = build_no_room_type_request(room_request)
	else:
		special_requirements = gen_special_requirements()
	cena_ubytovania = 0.0
	services = gen_services(pocet_osob, pocet_noci)
	suma_ranajok = round_money(float(services["breakfast"]["total_price"]))
	suma_vecere = round_money(float(services["dinner"]["total_price"]))
	spolu = round_money(cena_ubytovania + suma_ranajok + suma_vecere)

	var reservation = {
		"id": next_reservation_id,
		"created_on": Datum.get_timestamp(),
		"status": "new",
		"guest": {
			"first_name": meno,
			"last_name": priezvisko
		},
		"stay": {
			"guest_count": pocet_osob,
			"nights": pocet_noci,
			"arrival": datum_prichodu,
			"departure": datum_odchodu,
			"arrival_offset": arrival_offset
		},
		"room_request": room_request,
		"requirements": special_requirements,
		"services": services,
		"prices": {
			"breakfast": suma_ranajok,
			"dinner": suma_vecere,
			"accommodation_per_night": 0.0,
			"accommodation": cena_ubytovania,
			"extras": 0.0,
			"total": spolu,
			"currency": "EUR"
		},
		"assigned_rooms": []
	}

	next_reservation_id += 1
	last_reservation = reservation
	if store:
		generated_reservations.append(reservation)
	if debug_output:
		print(format_reservation_debug(reservation))
	return reservation


func gen_reservations(amount: int, store = true, debug_output = true) -> Array:
	var reservations = []
	if not can_generate_with_current_room_offers():
		push_error("generovanie: rezervacie sa negeneruju, ponuky izieb este nie su synchronizovane z Izby")
		return reservations
	for i in range(max(amount, 0)):
		var reservation = gen_res(store, debug_output)
		if not reservation.is_empty():
			reservations.append(reservation)
	return reservations


func gen_daily_reservation_count() -> int:
	if not can_generate_with_current_room_offers():
		push_error("generovanie: pocet rezervacii je 0, ponuky izieb este nie su synchronizovane z Izby")
		return 0
	var daily_range = get_effective_daily_reservation_range()
	var min_amount = int(daily_range.get("min", 0))
	var max_amount = int(daily_range.get("max", min_amount))
	var picked_amount = randi_range(min_amount, max_amount)
	print("generovanie debug: denný rozsah rezervácií ", min_amount, "-", max_amount, ", vybrané: ", picked_amount, ", bonus: ", get_total_daily_reservation_bonus_percent(), ", dopyt: ", daily_reservation_demand_percent, ", reklama x", daily_reservation_advertisement_multiplier)
	return max(picked_amount, 0)


func get_daily_reservation_max_count() -> int:
	return int(get_effective_daily_reservation_range().get("max", 0))


func get_effective_daily_reservation_range() -> Dictionary:
	var daily_settings = generation_settings.get("daily_reservations", {})
	var base_min = float(daily_settings.get("min", 5))
	var base_max = float(daily_settings.get("max", base_min))
	var bonus_multiplier = 1.0 + get_total_daily_reservation_bonus_percent()
	var demand_multiplier = clamp(daily_reservation_demand_percent, 0.0, 1.0)
	var advertisement_multiplier = max(daily_reservation_advertisement_multiplier, 0.0)
	var min_amount = int(round(base_min * bonus_multiplier * demand_multiplier * advertisement_multiplier))
	var max_amount = int(round(base_max * bonus_multiplier * demand_multiplier * advertisement_multiplier))
	min_amount = max(min_amount, 0)
	max_amount = max(max_amount, min_amount)
	return {"min": min_amount, "max": max_amount}


func get_total_daily_reservation_bonus_percent() -> float:
	return max(0.0, daily_reservation_upgrade_bonus_percent + daily_reservation_season_bonus_percent)


func get_seasonal_daily_reservation_bonus_percent() -> float:
	var date = Datum.get_date_dict()
	var month = int(date.get("month", 1))
	if [1, 7, 8, 12].has(month):
		return 0.30
	return 0.0


func gen_daily_reservations(store = true, debug_output = true) -> Array:
	return gen_reservations(gen_daily_reservation_count(), store, debug_output)


func clear_generated_reservations():
	generated_reservations.clear()


func set_pocet_osob_distribution(distribution: Array):
	if validate_distribution(distribution, "pocet_osob"):
		pocet_osob_distribution = distribution.duplicate(true)


func set_nights_distribution(distribution: Array):
	if validate_distribution(distribution, "pocet_noci"):
		nights_distribution = distribution.duplicate(true)


func set_arrival_distribution(distribution: Array):
	if validate_distribution(distribution, "prichody"):
		prichody_distribution = distribution.duplicate(true)


func set_daily_reservation_range(min_amount: int, max_amount: int):
	if max_amount < min_amount:
		max_amount = min_amount
	generation_settings["daily_reservations"] = {
		"min": max(min_amount, 0),
		"max": max(max_amount, 0),
		"final_percent": daily_reservation_demand_percent
	}


func set_daily_reservation_modifiers(advertisement_multiplier: float, demand_percent: float, upgrade_bonus_percent = 0.0, season_bonus_percent = 0.0):
	daily_reservation_advertisement_multiplier = max(advertisement_multiplier, 0.0)
	daily_reservation_demand_percent = clamp(demand_percent, 0.0, 1.0)
	daily_reservation_upgrade_bonus_percent = max(float(upgrade_bonus_percent), 0.0)
	daily_reservation_season_bonus_percent = max(float(season_bonus_percent), 0.0)


func add_daily_reservation_upgrade_bonus_percent(value: float):
	daily_reservation_upgrade_bonus_percent = max(daily_reservation_upgrade_bonus_percent + float(value), 0.0)


func set_special_requirements_distribution(distribution: Array):
	if validate_special_requirements(distribution):
		special_requirements_distribution = distribution.duplicate(true)


func set_unlocked_floor_count(value: int):
	unlocked_floor_count = clamp(value, 1, 13)


func set_room_type_distribution(distribution: Dictionary, synchronized = null):
	if validate_room_type_distribution(distribution):
		room_type_distribution = distribution.duplicate(true)
		if synchronized != null:
			room_offers_synchronized = bool(synchronized)


func set_meal_settings(settings: Dictionary):
	if validate_meal_settings(settings):
		meal_settings = settings.duplicate(true)


func can_generate_with_current_room_offers() -> bool:
	return has_synchronized_room_offers()

func has_synchronized_room_offers() -> bool:
	return room_offers_synchronized and not room_type_distribution.get("available_room_offers", []).is_empty()

func apply_generation_upgrade(upgrade: Dictionary):
	if upgrade.has("pocet_osob_distribution"):
		set_pocet_osob_distribution(upgrade["pocet_osob_distribution"])
	if upgrade.has("nights_distribution"):
		set_nights_distribution(upgrade["nights_distribution"])
	if upgrade.has("arrival_distribution"):
		set_arrival_distribution(upgrade["arrival_distribution"])
	if upgrade.has("special_requirements_distribution"):
		set_special_requirements_distribution(upgrade["special_requirements_distribution"])
	if upgrade.has("room_type_distribution"):
		set_room_type_distribution(upgrade["room_type_distribution"])
	if upgrade.has("meal_settings"):
		set_meal_settings(upgrade["meal_settings"])
	if upgrade.has("daily_reservations"):
		var daily = upgrade["daily_reservations"]
		set_daily_reservation_range(int(daily.get("min", 5)), int(daily.get("max", 10)))
		if daily.has("final_percent"):
			daily_reservation_demand_percent = clamp(float(daily["final_percent"]), 0.0, 1.0)
		if daily.has("bonus_percent"):
			add_daily_reservation_upgrade_bonus_percent(float(daily["bonus_percent"]))
	if upgrade.has("weekend_bonus"):
		weekend_bonus = clamp(float(upgrade["weekend_bonus"]), 0.0, 1.0)
	if upgrade.has("holiday_bonus"):
		holiday_bonus = clamp(float(upgrade["holiday_bonus"]), 0.0, 1.0)
	if upgrade.has("stay_profiles"):
		load_stay_profile_settings(upgrade["stay_profiles"])


func validate_distribution(distribution, distribution_name = "distribution") -> bool:
	if not (distribution is Array) or distribution.is_empty():
		push_error(distribution_name + " je prazdna alebo nie je Array")
		return false
	var total = 0.0
	for entry in distribution:
		if not (entry is Dictionary) or not entry.has("chance"):
			push_error(distribution_name + " obsahuje neplatny zaznam")
			return false
		total += float(entry["chance"])
	if abs(total - 1.0) > 0.001:
		push_error(distribution_name + " sum is not 1.0 but " + str(total))
		return false
	return true


func validate_special_requirements(distribution) -> bool:
	if not (distribution is Array):
		push_error("Špeciálne požiadavky nie sú Array")
		return false
	for rule in distribution:
		if not (rule is Dictionary) or not rule.has("id") or not rule.has("chance"):
			push_error("Špeciálne požiadavky obsahujú neplatné pravidlo")
			return false
		if rule.get("type", "boolean") == "choice" and rule.has("options"):
			if not validate_distribution(rule.get("options", []), "špeciálna požiadavka " + str(rule.get("id", ""))):
				return false
	return true


func validate_room_type_distribution(distribution) -> bool:
	if not (distribution is Dictionary):
		push_error("typ_izby_distribution nie je Dictionary")
		return false
	if not (distribution.get("available_room_offers", []) is Array):
		push_error("typ_izby_distribution nema available_room_offers")
		return false
	for rule in distribution.get("layouts_by_guest_count", []):
		if not validate_distribution(rule.get("options", []), "typ izby " + str(rule.get("guest_count", ""))):
			return false
	return true


func validate_meal_settings(settings) -> bool:
	if not (settings is Dictionary):
		push_error("stravovanie nie je Dictionary")
		return false
	for meal_id in ["breakfast", "dinner"]:
		var meal = settings.get(meal_id, {})
		if not (meal is Dictionary) or not meal.has("chance") or not meal.has("price_per_person_per_night"):
			push_error("stravovanie nema platne nastavenie pre " + meal_id)
			return false
	return true


func weighted_random_entry(distribution):
	if not (distribution is Array) or distribution.is_empty():
		push_error("Weighted random distribution je prazdna")
		return null
	var total = 0.0
	for entry in distribution:
		total += max(float(entry.get("chance", 0.0)), 0.0)
	if total <= 0.0:
		push_error("Weighted random distribution nema ziadnu kladnu sancu")
		return null
	var roll = randf() * total
	var cumulative = 0.0
	for entry in distribution:
		cumulative += max(float(entry.get("chance", 0.0)), 0.0)
		if roll <= cumulative:
			return entry
	return distribution.back()


func random_int_from_entry(entry, exact_key: String, min_key: String, max_key: String, fallback: int) -> int:
	if entry == null:
		return fallback
	if entry.has(exact_key):
		return int(entry[exact_key])
	var min_value = int(entry.get(min_key, fallback))
	var max_value = int(entry.get(max_key, min_value))
	if max_value < min_value:
		max_value = min_value
	return randi_range(min_value, max_value)


func gen_meno():
	if zoznam_mien.is_empty():
		return "Host"
	return zoznam_mien.pick_random()


func gen_priezvisko():
	if zoznam_priezvisk.is_empty():
		return "Neznamy"
	return zoznam_priezvisk.pick_random()


func gen_pocet_osob():
	var entry = weighted_random_entry(pocet_osob_distribution)
	return random_int_from_entry(entry, "count", "min", "max", 2)


func gen_pocet_noci():
	var entry = weighted_random_entry(nights_distribution)
	return random_int_from_entry(entry, "nights", "min", "max", 1)


func gen_stay_plan() -> Dictionary:
	var holiday_plan = {}
	if randf() < holiday_stay_chance:
		holiday_plan = gen_holiday_stay_plan()
		if not holiday_plan.is_empty():
			return holiday_plan
	if randf() < weekend_stay_chance:
		var weekend_plan = gen_weekend_stay_plan()
		if not weekend_plan.is_empty():
			return weekend_plan
	var nights = gen_pocet_noci()
	var arrival = gen_datum_prichodu()
	return {
		"arrival": arrival,
		"arrival_offset": arrival_offset,
		"nights": nights,
		"profile": "default"
	}


func gen_weekend_stay_plan() -> Dictionary:
	var stay_option = weighted_random_entry(weekend_stay_distribution)
	if stay_option == null:
		return {}
	var target_weekday = int(stay_option.get("arrival_weekday", WEEKDAY_FRIDAY))
	var offset = pick_arrival_offset_for_weekday(target_weekday)
	if offset <= 0:
		return {}
	return {
		"arrival": Datum.get_timestamp() + offset * SECONDS_PER_DAY,
		"arrival_offset": offset,
		"nights": max(int(stay_option.get("nights", 1)), 1),
		"profile": "weekend"
	}


func gen_holiday_stay_plan() -> Dictionary:
	var offset = pick_holiday_arrival_offset()
	if offset <= 0:
		return {}
	var plan = build_holiday_stay_plan(offset)
	plan["profile"] = "holiday"
	return plan


func pick_arrival_offset_for_weekday(target_weekday: int) -> int:
	var entry = weighted_random_entry(prichody_distribution)
	if entry == null:
		return find_first_offset_for_weekday(target_weekday, 1, get_max_arrival_range_days())
	var min_days = int(entry.get("range_min", 1))
	var max_days = int(entry.get("range_max", min_days))
	if max_days < min_days:
		max_days = min_days
	var offset = pick_weighted_weekday_offset(target_weekday, min_days, max_days)
	if offset > 0:
		return offset
	return pick_weighted_weekday_offset(target_weekday, 1, get_max_arrival_range_days())


func pick_weighted_weekday_offset(target_weekday: int, min_days: int, max_days: int) -> int:
	var today_timestamp = Datum.get_timestamp()
	var options = []
	for offset in range(min_days, max_days + 1):
		var date = today_timestamp + offset * SECONDS_PER_DAY
		if get_weekday(date) != target_weekday:
			continue
		var weight = 1.0
		if is_holiday(date):
			weight += holiday_bonus + holiday_base_weight
		options.append({"offset": offset, "chance": weight})
	if options.is_empty():
		return 0
	var selected = weighted_random_entry(options)
	if selected == null:
		return 0
	return int(selected["offset"])


func find_first_offset_for_weekday(target_weekday: int, min_days: int, max_days: int) -> int:
	var today_timestamp = Datum.get_timestamp()
	for offset in range(min_days, max_days + 1):
		if get_weekday(today_timestamp + offset * SECONDS_PER_DAY) == target_weekday:
			return offset
	return 0


func pick_holiday_arrival_offset() -> int:
	var entry = weighted_random_entry(prichody_distribution)
	if entry == null:
		return pick_weighted_holiday_offset(1, get_max_arrival_range_days())
	var min_days = int(entry.get("range_min", 1))
	var max_days = int(entry.get("range_max", min_days))
	if max_days < min_days:
		max_days = min_days
	var offset = pick_weighted_holiday_offset(min_days, max_days)
	if offset > 0:
		return offset
	return pick_weighted_holiday_offset(1, get_max_arrival_range_days())


func pick_weighted_holiday_offset(min_days: int, max_days: int) -> int:
	var today_timestamp = Datum.get_timestamp()
	var options = []
	for offset in range(min_days, max_days + 1):
		var date = today_timestamp + offset * SECONDS_PER_DAY
		if not is_holiday(date):
			continue
		options.append({
			"offset": offset,
			"chance": get_holiday_arrival_weight(date)
		})
	if options.is_empty():
		return 0
	var selected = weighted_random_entry(options)
	if selected == null:
		return 0
	return int(selected["offset"])


func build_holiday_stay_plan(holiday_offset: int) -> Dictionary:
	var today_timestamp = Datum.get_timestamp()
	var holiday_date = today_timestamp + holiday_offset * SECONDS_PER_DAY
	var weekday = get_weekday(holiday_date)
	var arrival_day_offset = holiday_offset
	var nights = 1
	if weekday == WEEKDAY_FRIDAY:
		nights = 2
	elif weekday == WEEKDAY_SATURDAY:
		arrival_day_offset = max(holiday_offset - 1, 1)
		nights = 2
	elif weekday == WEEKDAY_SUNDAY:
		arrival_day_offset = max(holiday_offset - 2, 1)
		nights = 2
	else:
		var chain = get_holiday_chain_offsets(holiday_offset)
		arrival_day_offset = int(chain.get("start", holiday_offset))
		nights = max(int(chain.get("end", holiday_offset)) - arrival_day_offset + 1, 1)
		if has_weekend_near_holiday_chain(chain):
			arrival_day_offset = max(arrival_day_offset - 1, 1) if get_weekday(today_timestamp + (arrival_day_offset - 1) * SECONDS_PER_DAY) == WEEKDAY_FRIDAY else arrival_day_offset
			var departure_weekday = get_weekday(today_timestamp + (arrival_day_offset + nights) * SECONDS_PER_DAY)
			if departure_weekday == WEEKDAY_SATURDAY:
				nights += 1
	return {
		"arrival": today_timestamp + arrival_day_offset * SECONDS_PER_DAY,
		"arrival_offset": arrival_day_offset,
		"nights": nights
	}


func get_holiday_arrival_weight(date: int) -> float:
	var weight = 1.0 + holiday_base_weight
	if is_weekend_linked_holiday(date):
		weight += holiday_weekend_link_weight
	weight += float(max(get_holiday_chain_length(date) - 1, 0)) * holiday_chain_weight
	return weight


func is_weekend_linked_holiday(date: int) -> bool:
	for offset in range(-1, 2):
		var weekday = get_weekday(date + offset * SECONDS_PER_DAY)
		if weekday == WEEKDAY_FRIDAY or weekday == WEEKDAY_SATURDAY or weekday == WEEKDAY_SUNDAY:
			return true
	return false


func get_holiday_chain_offsets(holiday_offset: int) -> Dictionary:
	var today_timestamp = Datum.get_timestamp()
	var start_offset = holiday_offset
	var end_offset = holiday_offset
	while start_offset > 1 and is_holiday(today_timestamp + (start_offset - 1) * SECONDS_PER_DAY):
		start_offset -= 1
	while is_holiday(today_timestamp + (end_offset + 1) * SECONDS_PER_DAY):
		end_offset += 1
	return {"start": start_offset, "end": end_offset}


func get_holiday_chain_length(date: int) -> int:
	var length = 1
	var previous_date = date - SECONDS_PER_DAY
	while is_holiday(previous_date):
		length += 1
		previous_date -= SECONDS_PER_DAY
	var next_date = date + SECONDS_PER_DAY
	while is_holiday(next_date):
		length += 1
		next_date += SECONDS_PER_DAY
	return length


func has_weekend_near_holiday_chain(chain: Dictionary) -> bool:
	var today_timestamp = Datum.get_timestamp()
	for offset in range(int(chain.get("start", 1)) - 1, int(chain.get("end", 1)) + 2):
		var weekday = get_weekday(today_timestamp + offset * SECONDS_PER_DAY)
		if weekday == WEEKDAY_FRIDAY or weekday == WEEKDAY_SATURDAY or weekday == WEEKDAY_SUNDAY:
			return true
	return false


func get_max_arrival_range_days() -> int:
	var max_days = 1
	for entry in prichody_distribution:
		max_days = max(max_days, int(entry.get("range_max", max_days)))
	return max_days


func gen_special_requirements() -> Array:
	var requirements = []
	for rule in special_requirements_distribution:
		if should_add_requirement(rule):
			var requirement = build_requirement(rule)
			if not requirement.is_empty():
				requirements.append(requirement)
	return requirements


func should_add_requirement(rule: Dictionary) -> bool:
	if rule.has("min_guest_count") and pocet_osob < int(rule["min_guest_count"]):
		return false
	if rule.has("max_guest_count") and pocet_osob > int(rule["max_guest_count"]):
		return false
	if rule.has("min_unlocked_floors") and unlocked_floor_count < int(rule["min_unlocked_floors"]):
		return false
	if not is_requirement_compatible_with_room_request(rule):
		return false
	return randf() < float(rule.get("chance", 0.0))


func is_requirement_compatible_with_room_request(rule: Dictionary) -> bool:
	match str(rule.get("id", "")):
		"double_bed":
			return room_request_allows_double_bed_requirement()
		_:
			return true


func room_request_allows_double_bed_requirement() -> bool:
	if not bool(room_request.get("specific_request", false)):
		return true
	for requested_room in room_request.get("rooms", []):
		if str(requested_room.get("type", "")) == "double":
			return true
	return false


func build_requirement(rule: Dictionary) -> Dictionary:
	var requirement_id = str(rule.get("id", "requirement"))
	var label = str(rule.get("label", requirement_id))
	var requirement_type = str(rule.get("type", "boolean"))
	if requirement_type == "choice":
		var options = get_requirement_options(rule)
		var option = weighted_random_entry(options)
		if option == null:
			return {}
		var option_label = str(option.get("label", option.get("value", "")))
		var text = option_label if requirement_id == "floor" else label + ": " + option_label
		return {
			"id": requirement_id,
			"label": label,
			"value": option.get("value", option_label),
			"text": text
		}
	return {
		"id": requirement_id,
		"label": label,
		"value": true,
		"text": label
	}


func is_specific_room_number_request(request: Dictionary) -> bool:
	if str(request.get("request_kind", "")) != "room":
		return false
	if not bool(request.get("specific_request", false)):
		return false
	for requested_room in request.get("rooms", []):
		if int(requested_room.get("number", 0)) > 0:
			return true
	return false


func build_specific_room_requirement(request: Dictionary) -> Dictionary:
	for requested_room in request.get("rooms", []):
		var room_number = int(requested_room.get("number", 0))
		if room_number > 0:
			return {
				"id": "specific_room",
				"label": "konkrétna izba",
				"value": room_number,
				"text": "izba " + str(room_number)
			}
	return {}


func build_no_room_type_request(previous_request: Dictionary = {}) -> Dictionary:
	return {
		"rooms": [],
		"nightly_price": float(previous_request.get("nightly_price", 0.0)),
		"total_price": float(previous_request.get("total_price", 0.0)),
		"currency": str(previous_request.get("currency", "EUR")),
		"specific_request": false,
		"request_kind": "none",
		"partial_match": false,
		"text": "nezáleží"
	}


func gen_room_request(guest_count: int, nights: int) -> Dictionary:
	var option = get_room_layout_option(guest_count)
	var rooms = []
	if option != null:
		rooms = expand_room_entries(option.get("rooms", []))
	else:
		rooms = gen_large_group_rooms(guest_count)
	var wants_specific_request = randf() < float(room_type_distribution.get("specific_request_chance", 0.25))
	var request_kind = "none"
	var partial_match = false
	if wants_specific_request:
		request_kind = select_room_request_kind()
		if is_large_group_guest_count(guest_count):
			rooms = [build_large_group_requested_room(request_kind, guest_count)]
			partial_match = true
		else:
			rooms = build_room_request_by_kind(request_kind, rooms, guest_count)
		if request_kind == "room" and (rooms.is_empty() or int(rooms[0].get("number", 0)) <= 0):
			request_kind = "type"
	return {
		"rooms": rooms,
		"nightly_price": 0.0,
		"total_price": 0.0,
		"currency": "EUR",
		"specific_request": wants_specific_request,
		"request_kind": request_kind,
		"partial_match": partial_match,
		"text": format_room_request(rooms, request_kind) if wants_specific_request else "nezáleží"
	}


func is_large_group_guest_count(guest_count: int) -> bool:
	return guest_count >= int(room_type_distribution.get("large_group", {}).get("min_guest_count", 5))


func build_large_group_requested_room(request_kind: String, guest_count: int) -> Dictionary:
	if request_kind == "room":
		var room_offer = select_specific_room_offer_for_guest_count(guest_count)
		if not room_offer.is_empty():
			return build_requested_room_from_offer(room_offer)
	var room_type = select_large_group_request_room_type()
	var offer = select_available_room_offer(room_type)
	return build_type_room_request_from_offer(offer, room_type)


func select_large_group_request_room_type() -> String:
	var used_types = {}
	var options = []
	for offer in room_type_distribution.get("available_room_offers", []):
		if not bool(offer.get("unlocked", true)):
			continue
		var room_type = str(offer.get("type", "double"))
		if room_type == "single" or used_types.has(room_type):
			continue
		used_types[room_type] = true
		options.append({"type": room_type, "chance": 1.0})
	if options.is_empty():
		return str(room_type_distribution.get("large_group", {}).get("room_type", "double"))
	var selected = weighted_random_entry(options)
	return str(selected.get("type", "double")) if selected != null else "double"


func get_requirement_options(rule: Dictionary) -> Array:
	if rule.has("options_by_unlocked_floors"):
		var table = rule.get("options_by_unlocked_floors", {})
		var key = str(clamp(unlocked_floor_count, 1, 13))
		if table.has(key):
			return table[key]
		var best_floor = 0
		for floor_key in table.keys():
			var floor_count = int(floor_key)
			if floor_count <= unlocked_floor_count and floor_count > best_floor:
				best_floor = floor_count
		if best_floor > 0:
			return table[str(best_floor)]
		return []
	return rule.get("options", [])


func select_room_request_kind() -> String:
	var selected = weighted_random_entry(room_type_distribution.get("request_kind_distribution", []))
	if selected == null:
		return "type"
	return str(selected.get("kind", "type"))


func build_room_request_by_kind(request_kind: String, rooms: Array, guest_count: int) -> Array:
	if request_kind == "room":
		var room_offer = select_specific_room_offer_for_guest_count(guest_count)
		if not room_offer.is_empty():
			return [build_requested_room_from_offer(room_offer)]
		request_kind = "type"
	var result = []
	for room in rooms:
		var room_type = str(room.get("type", "double"))
		var offer = select_available_room_offer(room_type)
		result.append(build_type_room_request_from_offer(offer, room_type))
	return result


func select_specific_room_offer_for_guest_count(guest_count: int) -> Dictionary:
	var options = []
	for offer in room_type_distribution.get("available_room_offers", []):
		if not bool(offer.get("unlocked", true)):
			continue
		var room_type = str(offer.get("type", "double"))
		var capacity = int(offer.get("capacity", get_room_type_capacity(room_type)))
		if capacity >= guest_count:
			options.append({"offer": offer, "chance": 1.0})
	if options.is_empty():
		return {}
	var selected = weighted_random_entry(options)
	if selected == null:
		return {}
	return selected["offer"]


func get_room_type_capacity(room_type: String) -> int:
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


func get_room_layout_option(guest_count: int):
	for rule in room_type_distribution.get("layouts_by_guest_count", []):
		if int(rule.get("guest_count", 0)) == guest_count:
			var options = rule.get("options", [])
			if not (options is Array) or options.is_empty():
				return null
			var selected = weighted_random_entry(options)
			if selected != null and room_layout_is_available(selected):
				return selected
			var default_option = options[0]
			if room_layout_is_available(default_option):
				return default_option
			for option in options:
				if room_layout_is_available(option):
					return option
			return null
	return null


func room_layout_is_available(option: Dictionary) -> bool:
	var required_counts = {}
	for entry in option.get("rooms", []):
		var room_type = str(entry.get("type", "double"))
		required_counts[room_type] = int(required_counts.get(room_type, 0)) + int(entry.get("count", 1))
	for room_type in required_counts.keys():
		if get_available_room_offers(str(room_type)).size() < int(required_counts[room_type]):
			return false
	return true


func expand_room_entries(room_entries: Array) -> Array:
	var rooms = []
	for entry in room_entries:
		var count = int(entry.get("count", 1))
		for i in range(count):
			rooms.append(build_requested_room(str(entry.get("type", "double"))))
	return rooms


func gen_large_group_rooms(guest_count: int) -> Array:
	var large_group = room_type_distribution.get("large_group", {})
	var room_type = str(large_group.get("room_type", "double"))
	var capacity = int(large_group.get("capacity", 2))
	var room_count = int(ceil(float(guest_count) / float(capacity)))
	var rooms = []
	for i in range(room_count):
		rooms.append(build_requested_room(room_type))
	return rooms


func build_requested_room(room_type: String) -> Dictionary:
	var offer = select_available_room_offer(room_type)
	return build_requested_room_from_offer(offer)


func build_type_room_request_from_offer(offer: Dictionary, room_type: String) -> Dictionary:
	return {
		"type": str(offer.get("type", room_type)),
		"base_price_per_night": round_money(float(offer.get("base_price_per_night", 0.0))),
		"currency": "EUR"
	}


func build_requested_room_from_offer(offer: Dictionary) -> Dictionary:
	return {
		"type": str(offer.get("type", "double")),
		"category": str(offer.get("category", "standard")),
		"level": int(offer.get("level", 1)),
		"number": int(offer.get("number", 0)),
		"base_price_per_night": round_money(float(offer.get("base_price_per_night", 0.0))),
		"currency": "EUR"
	}


func select_available_room_offer(room_type: String) -> Dictionary:
	var offers = get_available_room_offers(room_type)
	if offers.is_empty():
		push_error("Hotel nema odomknuty typ izby: " + room_type)
		return {
			"type": room_type,
			"category": "standard",
			"level": 1,
			"base_price_per_night": 0.0
		}
	return offers[0]


func get_available_room_offers(room_type: String) -> Array:
	var offers = []
	for offer in room_type_distribution.get("available_room_offers", []):
		if str(offer.get("type", "")) == room_type and bool(offer.get("unlocked", true)):
			offers.append(offer)
	return offers


func has_available_room_offer(room_type: String) -> bool:
	return not get_available_room_offers(room_type).is_empty()


func calculate_room_nightly_price(rooms: Array) -> float:
	var total = 0.0
	for room in rooms:
		total += float(room.get("base_price_per_night", 0.0))
	return round_money(total)


func gen_services(guest_count: int, nights: int) -> Dictionary:
	var breakfast = gen_meal_service("breakfast", guest_count, nights)
	var dinner = gen_meal_service("dinner", guest_count, nights, {"breakfast": breakfast})
	return {
		"breakfast": breakfast,
		"dinner": dinner,
		"extras": {}
	}


func gen_meal_service(meal_id: String, guest_count: int, nights: int, selected_services = {}) -> Dictionary:
	var setting = meal_settings.get(meal_id, {})
	var selected = bool(setting.get("enabled", true)) and service_requirement_is_met(setting, selected_services) and randf() < float(setting.get("chance", 0.0))
	var unit_price = float(setting.get("price_per_person_per_night", 0.0))
	var total_price = 0.0
	if selected:
		total_price = round_money(unit_price * guest_count * nights)
	return {
		"selected": selected,
		"price_per_person_per_night": round_money(unit_price),
		"total_price": total_price,
		"currency": "EUR"
	}


func service_requirement_is_met(setting: Dictionary, selected_services: Dictionary) -> bool:
	if not setting.has("requires"):
		return true
	var required_id = str(setting.get("requires", ""))
	var required_service = selected_services.get(required_id, {})
	return required_service is Dictionary and bool(required_service.get("selected", false))


func gen_datum_prichodu():
	arrival_offset = gen_arrival_offset()
	if arrival_offset == null:
		push_error("Offset is null")
		return null
	arrival_date = Datum.get_timestamp() + arrival_offset * SECONDS_PER_DAY
	return arrival_date


func gen_datum_odchodu(arrival_timestamp = null, nights = null):
	if arrival_timestamp == null:
		arrival_timestamp = datum_prichodu
	if nights == null:
		nights = pocet_noci
	if arrival_timestamp == null or nights == null:
		push_error("Nie je možné vypočítať dátum odchodu")
		return null
	departure_date = arrival_timestamp + int(nights) * SECONDS_PER_DAY
	return departure_date


func gen_arrival_offset():
	var entry = weighted_random_entry(prichody_distribution)
	if entry == null:
		return 1
	var min_days = int(entry.get("range_min", 1))
	var max_days = int(entry.get("range_max", min_days))
	if max_days < min_days:
		max_days = min_days
	var today_timestamp = Datum.get_timestamp()
	var offset_options = []
	for offset in range(min_days, max_days + 1):
		var date = today_timestamp + offset * SECONDS_PER_DAY
		var weight = 1.0
		if is_holiday(date):
			weight += holiday_bonus
		elif is_weekend(date):
			weight += weekend_bonus
		offset_options.append({
			"offset": offset,
			"chance": weight
		})
	var selected = weighted_random_entry(offset_options)
	if selected == null:
		return min_days
	return int(selected["offset"])


func is_weekend(date):
	var weekday = get_weekday(date)
	return weekday == WEEKDAY_FRIDAY or weekday == WEEKDAY_SATURDAY


func get_weekday(date: int) -> int:
	return int(Time.get_datetime_dict_from_unix_time(date)["weekday"])


func is_holiday(date):
	var d = Time.get_datetime_dict_from_unix_time(date)
	var md = "%02d-%02d" % [d.month, d.day]
	return md in holidays or is_easter_peak_day(date)


func is_easter_peak_day(date_unix):
	var d = Time.get_datetime_dict_from_unix_time(date_unix)
	var year = int(d["year"])
	ensure_easter_days_for_year(year)
	if not easter_days_by_year.has(year):
		return false
	var easter_days = easter_days_by_year[year]
	return date_unix in [
		easter_days.get("thursday", null),
		easter_days.get("friday", null),
		easter_days.get("saturday", null)
	]


func preload_easter_days(years_ahead: int):
	var current_year = int(Datum.get_date_dict()["year"])
	for offset in range(0, years_ahead + 1):
		ensure_easter_days_for_year(current_year + offset)


func ensure_easter_days_for_year(year: int):
	if easter_days_by_year.has(year):
		return
	var current_year = int(Datum.get_date_dict()["year"])
	if year == current_year and not Datum.easter_days.is_empty():
		easter_days_by_year[year] = Datum.easter_days.duplicate(true)
	elif Datum.has_method("generate_easter_dates"):
		easter_days_by_year[year] = Datum.generate_easter_dates(year)


func format_date(timestamp):
	if timestamp == null:
		return "NULL DATE"
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d.%02d.%04d" % [d.day, d.month, d.year]


func format_requirements(requirements: Array) -> String:
	if requirements.is_empty():
		return "-"
	var text = ""
	for i in range(requirements.size()):
		if i > 0:
			text += ", "
		text += str(requirements[i].get("text", requirements[i].get("label", "požiadavka")))
	return text


func format_room_request(rooms: Array, request_kind = "type") -> String:
	var counts = {}
	for room in rooms:
		var room_key = get_room_request_label(room, request_kind)
		counts[room_key] = int(counts.get(room_key, 0)) + 1
	var parts = []
	for room_key in counts.keys():
		var count = int(counts[room_key])
		parts.append(room_key if count == 1 else str(count) + "x " + room_key)
	return ", ".join(parts)


func get_room_request_label(room: Dictionary, request_kind: String) -> String:
	if request_kind == "room" and int(room.get("number", 0)) > 0:
		return "izba " + str(int(room["number"]))
	return get_room_type_label(str(room.get("type", "double")))


func get_room_type_label(room_type: String) -> String:
	return str(room_type_distribution.get("room_type_labels", {}).get(room_type, room_type))


func format_services(service_data: Dictionary) -> String:
	var has_breakfast = bool(service_data.get("breakfast", {}).get("selected", false))
	var has_dinner = bool(service_data.get("dinner", {}).get("selected", false))
	if has_breakfast and has_dinner:
		return "polpenzia"
	if has_breakfast:
		return "raňajky"
	if has_dinner:
		return "večere"
	return "žiadne"


func format_price(value: float) -> String:
	return "%.2f €" % round_money(value)


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_reservation_debug(reservation: Dictionary) -> String:
	var guest = reservation["guest"]
	var stay = reservation["stay"]
	var prices = reservation["prices"]
	return "rezervácia #%d: %s %s, počet osôb: %d, počet nocí: %d, termín: %s - %s, izby: %s, strava: %s, ubytovanie: %s, spolu: %s, požiadavky: %s" % [
		int(reservation["id"]),
		str(guest["first_name"]),
		str(guest["last_name"]),
		int(stay["guest_count"]),
		int(stay["nights"]),
		format_date(stay["arrival"]),
		format_date(stay["departure"]),
		str(reservation["room_request"].get("text", "")),
		format_services(reservation["services"]),
		format_price(float(prices["accommodation"])),
		format_price(float(prices["total"])),
		format_requirements(reservation["requirements"])
	]
