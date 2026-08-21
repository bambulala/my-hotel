extends Node

const SECTION_ID = "Housekeeping"
const BASE_FIX_HOURS = 5.5
const FIX_HOURS_PER_EXTRA_FLOOR = 1.0
const FIX_HOURS_PER_UNLOCKED_DEPARTMENT = 1.0
const DEPARTURE_HOURS = 1.0
const STAY_HOURS = 20.0 / 60.0
const MIN_DEPARTURE_HOURS = 10.0 / 60.0
const MIN_STAY_HOURS = 3.0 / 60.0
const MIN_FIX_HOURS = 1.0
const TUTORIAL_UPGRADE_ID = "daily_room_cleaning"
const COMPLIMENTARY_WATER_ID = "complimentary_water"
const COMPLIMENTARY_SWEET_WELCOME_ID = "complimentary_sweet_welcome"
const COMPLIMENTARY_PREMIUM_WATER_FRUIT_ID = "complimentary_premium_water_fruit"
const TOWEL_SWAN_COURSE_ID = "towel_swan_course"
const ROMANTIC_DECORATION_ID = "romantic_decoration"
const PREMIUM_ARRIVAL_DECORATION_ID = "premium_arrival_decoration"
const HOUSEKEEPING_UPGRADES = [
	{
		"id": TUTORIAL_UPGRADE_ID,
		"title": "Denné upratovanie izieb",
		"price": 100.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.05}
		],
		"description": "Zavedie denné upratovanie izieb a zvýši cenu ubytovania o 5 %. Odomkne začiatky ďalších housekeeping vetiev."
	},
	{
		"id": COMPLIMENTARY_WATER_ID,
		"branch": "complimentaries",
		"requires": TUTORIAL_UPGRADE_ID,
		"title": "Complimentary fľaša vody na izbe",
		"price": 100.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.01},
			{"target": "ratings", "type": "review_rating_shift_delta", "value": 0.005},
			{"target": "finance", "type": "room_night_fixed_cost_delta", "value": 0.35}
		],
		"description": "Zvýši cenu ubytovania o 1 %, pridá +0,005 k budúcim hodnoteniam a zvýši fixnú časť výdajov na izbonoc o 0,35 €."
	},
	{
		"id": COMPLIMENTARY_SWEET_WELCOME_ID,
		"branch": "complimentaries",
		"requires": COMPLIMENTARY_WATER_ID,
		"requirements": {"superior_rooms": 5},
		"title": "Sladké privítanie pre hostí na izbe",
		"price": 350.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.02},
			{"target": "ratings", "type": "review_rating_shift_delta", "value": 0.01},
			{"target": "finance", "type": "room_night_fixed_cost_delta", "value": 0.50}
		],
		"description": "Zvýši cenu ubytovania o 2 %, pridá +0,01 k budúcim hodnoteniam a zvýši fixnú časť výdajov na izbonoc o 0,50 €."
	},
	{
		"id": COMPLIMENTARY_PREMIUM_WATER_FRUIT_ID,
		"branch": "complimentaries",
		"requires": COMPLIMENTARY_SWEET_WELCOME_ID,
		"requirements": {"superior_rooms": 30},
		"title": "Prémiová minerálna voda a ovocná misa na izbe",
		"price": 600.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.03},
			{"target": "ratings", "type": "review_rating_shift_delta", "value": 0.015},
			{"target": "finance", "type": "room_night_fixed_cost_delta", "value": 4.0}
		],
		"description": "Zvýši cenu ubytovania o 3 %, pridá +0,015 k budúcim hodnoteniam a zvýši fixnú časť výdajov na izbonoc o 4,00 €."
	},
	{
		"id": TOWEL_SWAN_COURSE_ID,
		"branch": "room_decoration",
		"requires": TUTORIAL_UPGRADE_ID,
		"title": "Kurz pre chyžné ako robiť labute z uterákov",
		"price": 50.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.01}
		],
		"description": "Zvýši cenu ubytovania o 1 %."
	},
	{
		"id": ROMANTIC_DECORATION_ID,
		"branch": "room_decoration",
		"requires": TOWEL_SWAN_COURSE_ID,
		"title": "Romantická výzdoba na požiadanie",
		"price": 300.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.015},
			{"target": "ratings", "type": "review_rating_shift_delta", "value": 0.01},
			{"target": "housekeeping", "section": SECTION_ID, "type": "housekeeping_departure_hours_delta", "value": 0.0333333333}
		],
		"description": "Zvýši cenu ubytovania o 1,5 %, pridá +0,01 k budúcim hodnoteniam a zvýši workload pri odchode o 2 minúty na izbu."
	},
	{
		"id": PREMIUM_ARRIVAL_DECORATION_ID,
		"branch": "room_decoration",
		"requires": ROMANTIC_DECORATION_ID,
		"requirements": {"superior_rooms": 1},
		"title": "Prémiová dekorácia izby pri príchode",
		"price": 500.0,
		"effects": [
			{"target": "rooms", "type": "price_bonus_percent", "value": 0.025},
			{"target": "ratings", "type": "review_rating_shift_delta", "value": 0.01},
			{"target": "finance", "type": "room_night_fixed_cost_delta", "value": 0.20}
		],
		"description": "Zvýši cenu ubytovania o 2,5 %, pridá +0,01 k budúcim hodnoteniam a zvýši fixnú časť výdajov na izbonoc o 0,20 €."
	}
]

var oddelenia = null
var zamestnanci = null
var reservations = []
var dirty_rooms = {}
var upgrade_fix_hours_bonus = 0.0
var upgrade_departure_hours_bonus = 0.0
var upgrade_stay_hours_bonus = 0.0
var room_detailing_unlocked = false
var room_detailing_rating_bonus = 0.0
var purchased_upgrades = []


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_section_id() -> String:
	return SECTION_ID


func get_upgrade_options() -> Array:
	var options = []
	if not purchased_upgrades.has(TUTORIAL_UPGRADE_ID):
		var tutorial_upgrade = get_upgrade_definition(TUTORIAL_UPGRADE_ID)
		if not tutorial_upgrade.is_empty():
			options.append(build_upgrade_option(tutorial_upgrade))
		return options
	var shown_branches = []
	for upgrade in HOUSEKEEPING_UPGRADES:
		var upgrade_id = str(upgrade.get("id", ""))
		if upgrade_id == TUTORIAL_UPGRADE_ID:
			continue
		if purchased_upgrades.has(upgrade_id):
			continue
		var branch = str(upgrade.get("branch", upgrade_id))
		if shown_branches.has(branch):
			continue
		var required_id = str(upgrade.get("requires", ""))
		if required_id != "" and not purchased_upgrades.has(required_id):
			continue
		options.append(build_upgrade_option(upgrade))
		shown_branches.append(branch)
	return options


func build_upgrade_option(upgrade: Dictionary) -> Dictionary:
	var option = upgrade.duplicate(true)
	option["price"] = get_upgrade_cost(upgrade)
	option["type"] = "housekeeping_upgrade"
	var lock_reason = get_upgrade_lock_reason(upgrade)
	if lock_reason != "":
		option["disabled"] = true
		option["lock_reason"] = lock_reason
	return option


func buy_upgrade(upgrade_id: String, finance_manager) -> Dictionary:
	var upgrade = get_upgrade_definition(upgrade_id)
	if upgrade.is_empty():
		return {"ok": false, "message": "Vylepšenie housekeepingu sa nenašlo."}
	if purchased_upgrades.has(upgrade_id):
		return {"ok": false, "message": "Vylepšenie už je zakúpené."}
	var required_id = str(upgrade.get("requires", ""))
	if required_id != "" and not purchased_upgrades.has(required_id):
		return {"ok": false, "message": "Najprv treba zakúpiť predchádzajúce vylepšenie vetvy."}
	var lock_reason = get_upgrade_lock_reason(upgrade)
	if lock_reason != "":
		return {"ok": false, "message": lock_reason}
	if finance_manager == null or not finance_manager.has_method("pay_investment"):
		return {"ok": false, "message": "Financie nie sú dostupné."}
	var price = get_upgrade_cost(upgrade)
	if not bool(finance_manager.pay_investment(price, "Vylepšenie Housekeeping: " + str(upgrade.get("title", upgrade_id)))):
		return {"ok": false, "message": "Nedostatok peňazí."}
	purchased_upgrades.append(upgrade_id)
	apply_housekeeping_upgrade_effects(upgrade)
	print("oddelenia housekeeping debug: zakúpené vylepšenie ", upgrade_id, ", cena ", price)
	return {"ok": true, "message": "Vylepšenie housekeepingu zakúpené."}


func get_upgrade_definition(upgrade_id: String) -> Dictionary:
	for upgrade in HOUSEKEEPING_UPGRADES:
		if str(upgrade.get("id", "")) == upgrade_id:
			return upgrade.duplicate(true)
	return {}


func get_upgrade_cost(upgrade: Dictionary) -> float:
	return round_money(float(upgrade.get("price", 0.0)) * get_general_price_multiplier())


func get_upgrade_lock_reason(upgrade: Dictionary) -> String:
	var requirements = upgrade.get("requirements", {})
	if not (requirements is Dictionary):
		return ""
	var required_superior_rooms = int(requirements.get("superior_rooms", 0))
	if required_superior_rooms > 0:
		var current_superior_rooms = count_unlocked_rooms_by_category("superior")
		if current_superior_rooms < required_superior_rooms:
			return "Vyžaduje min. %d superior izieb. Aktuálne máš %d." % [required_superior_rooms, current_superior_rooms]
	return ""


func count_unlocked_rooms_by_category(category: String) -> int:
	var rooms = get_node_or_null("/root/HotelManagement/Izby")
	if rooms != null and rooms.has_method("count_unlocked_rooms_by_category"):
		return int(rooms.count_unlocked_rooms_by_category(category))
	return 0


func apply_housekeeping_upgrade_effects(upgrade: Dictionary):
	var effects = upgrade.get("effects", [])
	if not (effects is Array):
		return
	for effect in effects:
		if effect is Dictionary and oddelenia != null and oddelenia.has_method("apply_upgrade_effect"):
			oddelenia.apply_upgrade_effect(effect)


func has_required_tutorial_upgrade() -> bool:
	return purchased_upgrades.has(TUTORIAL_UPGRADE_ID)


func get_general_price_multiplier() -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier())
	return 1.0


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func get_workload_status(timestamp: int) -> Dictionary:
	var details = get_workload_details(timestamp)
	var needed = float(details.get("total_needed", 0.0))
	var minimum_needed = float(details.get("minimum_needed", needed))
	var scheduled = get_scheduled_hours(timestamp)
	var remaining = needed - scheduled
	var minimum_remaining = minimum_needed - scheduled
	var deferrable_hours = float(details.get("deferrable_hours", 0.0))
	var carried_hours = float(details.get("carried_hours", 0.0))
	var carried_remaining_after_visible_workload = get_carried_remaining_after_visible_workload(details, scheduled)
	if remaining <= 0.0 and carried_remaining_after_visible_workload > 0.0:
		return {
			"text": format_remaining_workload_hours(carried_remaining_after_visible_workload),
			"remaining": carried_remaining_after_visible_workload,
			"covered": true,
			"warning": true,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": 0,
			"deferred_hours": carried_remaining_after_visible_workload,
			"carried_hours": carried_hours,
			"tooltip": "ostava " + format_remaining_workload_hours(carried_remaining_after_visible_workload) + " prenesenych hodin upratovania",
			"color": Color(0.48, 0.78, 0.42),
			"deferred_ok": true
		}
	if remaining <= 0.0:
		return {
			"text": "ok",
			"remaining": remaining,
			"covered": true,
			"warning": false,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": 0,
			"deferred_hours": 0.0,
			"carried_hours": carried_hours,
			"tooltip": ""
		}
	if minimum_remaining <= 0.0 and deferrable_hours > 0.0:
		var deferred_work = calculate_deferred_work(details, scheduled)
		var deferred_rooms = int(deferred_work.get("count", 0))
		var deferred_hours = float(deferred_work.get("hours", 0.0))
		if deferred_hours <= 0.0:
			return {
				"text": "ok",
				"remaining": remaining,
				"covered": true,
				"warning": false,
				"needed": needed,
				"minimum_needed": minimum_needed,
				"scheduled": scheduled,
				"deferred_rooms": 0,
				"deferred_hours": 0.0,
				"carried_hours": carried_hours,
				"tooltip": ""
			}
		return {
			"text": format_remaining_workload_hours(deferred_hours),
			"remaining": remaining,
			"covered": true,
			"warning": true,
			"needed": needed,
			"minimum_needed": minimum_needed,
			"scheduled": scheduled,
			"deferred_rooms": deferred_rooms,
			"deferred_hours": deferred_hours,
			"carried_hours": carried_hours,
			"tooltip": "ostava " + format_remaining_workload_hours(deferred_hours) + " hodin upratovania do dalsieho dna",
			"color": Color(0.48, 0.78, 0.42),
			"deferred_ok": true
		}
	var text = format_remaining_workload_hours(remaining)
	if carried_hours > 0.0:
		text += " (" + format_hours(carried_hours) + ")"
	return {
		"text": text,
		"remaining": remaining,
		"covered": false,
		"warning": false,
		"needed": needed,
		"minimum_needed": minimum_needed,
		"scheduled": scheduled,
		"deferred_rooms": 0,
		"deferred_hours": 0.0,
		"carried_hours": carried_hours,
		"tooltip": ""
	}

func get_needed_hours(timestamp: int) -> float:
	return float(get_workload_details(timestamp).get("total_needed", 0.0))


func get_workload_details(timestamp: int) -> Dictionary:
	sanitize_dirty_rooms()
	var stayover_count = get_stayover_room_count(timestamp)
	var departing_rooms = get_departing_room_numbers(timestamp)
	var arriving_rooms = get_arriving_room_numbers(timestamp)
	var carried_rooms = get_carried_room_numbers_for_timestamp(timestamp)
	var carried_hours_by_room = get_carried_room_hours_by_room_for_timestamp(timestamp)
	var room_work = merge_room_numbers(departing_rooms, carried_rooms)
	var has_hotel_guest_activity = stayover_count > 0 or not departing_rooms.is_empty() or not arriving_rooms.is_empty()
	var deferrable_rooms = []
	var nondeferrable_rooms = []
	var deferrable_hours_by_room = {}
	var nondeferrable_hours_by_room = {}
	var deferrable_hours = 0.0
	var nondeferrable_hours = 0.0
	var carried_hours = 0.0
	for room_number in room_work:
		var room_hours = get_room_work_hours(int(room_number), departing_rooms, carried_hours_by_room)
		if carried_hours_by_room.has(str(room_number)):
			carried_hours += float(carried_hours_by_room[str(room_number)])
		if arriving_rooms.has(room_number):
			nondeferrable_rooms.append(room_number)
			nondeferrable_hours_by_room[str(room_number)] = room_hours
			nondeferrable_hours += room_hours
		else:
			deferrable_rooms.append(room_number)
			deferrable_hours_by_room[str(room_number)] = room_hours
			deferrable_hours += room_hours
	var fix_hours = get_fix_hours()
	var base_hours = fix_hours + stayover_count * get_stay_room_hours() if has_hotel_guest_activity else 0.0
	var total_needed = base_hours + deferrable_hours + nondeferrable_hours
	var minimum_needed = base_hours + nondeferrable_hours
	return {
		"base_hours": base_hours,
		"fix_hours": fix_hours,
		"has_hotel_guest_activity": has_hotel_guest_activity,
		"stayover_count": stayover_count,
		"departing_rooms": departing_rooms,
		"arriving_rooms": arriving_rooms,
		"carried_rooms": carried_rooms,
		"carried_hours": carried_hours,
		"room_work": room_work,
		"deferrable_rooms": deferrable_rooms,
		"nondeferrable_rooms": nondeferrable_rooms,
		"deferrable_hours_by_room": deferrable_hours_by_room,
		"nondeferrable_hours_by_room": nondeferrable_hours_by_room,
		"deferrable_count": deferrable_rooms.size(),
		"nondeferrable_count": nondeferrable_rooms.size(),
		"deferrable_hours": deferrable_hours,
		"nondeferrable_hours": nondeferrable_hours,
		"total_needed": total_needed,
		"minimum_needed": minimum_needed
	}

func get_carried_room_numbers_for_timestamp(timestamp: int) -> Array:
	if not should_include_carried_rooms(timestamp):
		return []
	return get_dirty_room_numbers()


func get_carried_room_hours_by_room_for_timestamp(timestamp: int) -> Dictionary:
	var result = {}
	if not should_include_carried_rooms(timestamp):
		return result
	for key in dirty_rooms.keys():
		var room_number = int(dirty_rooms[key].get("room", int(key)))
		result[str(room_number)] = float(dirty_rooms[key].get("hours", get_departure_room_hours()))
	return result


func should_include_carried_rooms(timestamp: int) -> bool:
	var today = Datum.get_timestamp()
	return timestamp == today or timestamp == today + 86400


func get_room_work_hours(room_number: int, departing_rooms: Array, carried_hours_by_room: Dictionary) -> float:
	if carried_hours_by_room.has(str(room_number)):
		return float(carried_hours_by_room[str(room_number)])
	if departing_rooms.has(room_number):
		return get_departure_room_hours()
	return get_departure_room_hours()


func get_departure_room_hours() -> float:
	return max(DEPARTURE_HOURS + upgrade_departure_hours_bonus, MIN_DEPARTURE_HOURS)

func get_stay_room_hours() -> float:
	return max(STAY_HOURS + upgrade_stay_hours_bonus, MIN_STAY_HOURS)


func get_fix_hours() -> float:
	return max(BASE_FIX_HOURS + get_extra_floor_fix_hours() + get_unlocked_department_fix_hours() + upgrade_fix_hours_bonus, MIN_FIX_HOURS)


func get_extra_floor_fix_hours() -> float:
	var rooms = get_node_or_null("/root/HotelManagement/Izby")
	var floor_count = 1
	if rooms != null and rooms.has_method("get_unlocked_floor_count"):
		floor_count = int(rooms.get_unlocked_floor_count())
	return max(floor_count - 1, 0) * FIX_HOURS_PER_EXTRA_FLOOR


func get_unlocked_department_fix_hours() -> float:
	if oddelenia == null or not oddelenia.has_method("is_department_unlocked"):
		return 0.0
	var bonus = 0.0
	for section in ["Recepcia"]:
		if bool(oddelenia.is_department_unlocked(section)):
			bonus += FIX_HOURS_PER_UNLOCKED_DEPARTMENT
	return bonus


func calculate_deferred_room_count(details: Dictionary, scheduled: float) -> int:
	return int(calculate_deferred_work(details, scheduled).get("count", 0))


func calculate_deferred_work(details: Dictionary, scheduled: float) -> Dictionary:
	var carried_remaining_after_visible_workload = get_carried_remaining_after_visible_workload(details, scheduled)
	if carried_remaining_after_visible_workload > 0.0 and scheduled + 0.001 >= float(details.get("total_needed", 0.0)):
		return build_carried_deferred_work(details, carried_remaining_after_visible_workload)
	var deferrable_rooms = details.get("deferrable_rooms", [])
	if not (deferrable_rooms is Array) or deferrable_rooms.is_empty():
		return {"count": 0, "hours": 0.0, "rooms": [], "hours_by_room": {}}
	var base_hours = float(details.get("base_hours", 0.0))
	var nondeferrable_hours = float(details.get("nondeferrable_hours", 0.0))
	var hours_after_mandatory = max(0.0, scheduled - base_hours - nondeferrable_hours)
	var hours_by_room = details.get("deferrable_hours_by_room", {})
	var carried_rooms = details.get("carried_rooms", [])
	var deferred_rooms = []
	var deferred_hours = 0.0
	var prioritized_rooms = sort_deferrable_rooms_for_cleaning(deferrable_rooms, carried_rooms)
	for room_number in prioritized_rooms:
		var room_key = str(int(room_number))
		var room_hours = float(hours_by_room.get(room_key, get_departure_room_hours())) if hours_by_room is Dictionary else get_departure_room_hours()
		if hours_after_mandatory >= room_hours:
			hours_after_mandatory -= room_hours
		else:
			deferred_rooms.append(int(room_number))
			deferred_hours += room_hours
	return {"count": deferred_rooms.size(), "hours": deferred_hours, "rooms": deferred_rooms, "hours_by_room": get_deferred_hours_by_room(deferred_rooms, hours_by_room)}


func get_carried_remaining_after_visible_workload(details: Dictionary, scheduled: float) -> float:
	var carried_hours = float(details.get("carried_hours", 0.0))
	if carried_hours <= 0.0:
		return 0.0
	var visible_remaining = float(details.get("total_needed", 0.0)) - scheduled
	if visible_remaining > 0.0:
		return carried_hours
	return max(carried_hours + visible_remaining, 0.0)


func build_carried_deferred_work(details: Dictionary, carried_remaining_hours: float) -> Dictionary:
	var carried_rooms = details.get("carried_rooms", [])
	if not (carried_rooms is Array) or carried_rooms.is_empty():
		return {"count": 0, "hours": 0.0, "rooms": [], "hours_by_room": {}}
	var hours_by_room = details.get("deferrable_hours_by_room", {})
	var carried_total = float(details.get("carried_hours", 0.0))
	var carried_cleaned = max(carried_total - carried_remaining_hours, 0.0)
	var deferred_rooms = []
	var deferred_hours_by_room = {}
	var deferred_hours = 0.0
	for raw_room_number in carried_rooms:
		var room_number = int(raw_room_number)
		var room_key = str(room_number)
		var room_hours = float(hours_by_room.get(room_key, get_departure_room_hours())) if hours_by_room is Dictionary else get_departure_room_hours()
		if carried_cleaned >= room_hours:
			carried_cleaned -= room_hours
			continue
		var remaining_room_hours = room_hours - carried_cleaned
		carried_cleaned = 0.0
		if remaining_room_hours <= 0.0:
			continue
		deferred_rooms.append(room_number)
		deferred_hours_by_room[room_key] = remaining_room_hours
		deferred_hours += remaining_room_hours
	return {"count": deferred_rooms.size(), "hours": deferred_hours, "rooms": deferred_rooms, "hours_by_room": deferred_hours_by_room}


func get_deferred_hours_by_room(deferred_rooms: Array, source_hours_by_room) -> Dictionary:
	var result = {}
	for raw_room_number in deferred_rooms:
		var room_number = int(raw_room_number)
		var room_key = str(room_number)
		result[room_key] = float(source_hours_by_room.get(room_key, get_departure_room_hours())) if source_hours_by_room is Dictionary else get_departure_room_hours()
	return result


func sort_deferrable_rooms_for_cleaning(deferrable_rooms: Array, carried_rooms: Array) -> Array:
	var carried_lookup = {}
	for room_number in carried_rooms:
		carried_lookup[str(int(room_number))] = true
	var carried_first = []
	var new_departures = []
	for room_number in deferrable_rooms:
		var clean_number = int(room_number)
		if carried_lookup.has(str(clean_number)):
			carried_first.append(clean_number)
		else:
			new_departures.append(clean_number)
	carried_first.sort()
	new_departures.sort()
	carried_first.append_array(new_departures)
	return carried_first


func process_day(timestamp: int) -> Dictionary:
	sanitize_dirty_rooms()
	var details = get_workload_details(timestamp)
	var scheduled = get_scheduled_hours(timestamp, true)
	var minimum_needed = float(details.get("minimum_needed", details.get("total_needed", 0.0)))
	if scheduled + 0.001 < minimum_needed:
		return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}
	var deferred_work = calculate_deferred_work(details, scheduled)
	var deferred_count = int(deferred_work.get("count", 0))
	var deferred_hours = float(deferred_work.get("hours", 0.0))
	var deferred_rooms = deferred_work.get("rooms", [])
	var deferred_hours_by_room = deferred_work.get("hours_by_room", {})
	var hours_by_room = deferred_hours_by_room if deferred_hours_by_room is Dictionary and not deferred_hours_by_room.is_empty() else details.get("deferrable_hours_by_room", {})
	var next_dirty = {}
	for room_number in deferred_rooms:
		var room_key = str(int(room_number))
		next_dirty[str(room_number)] = {
			"room": int(room_number),
			"hours": float(hours_by_room.get(room_key, get_departure_room_hours())) if hours_by_room is Dictionary else get_departure_room_hours(),
			"since": timestamp
		}
	dirty_rooms = next_dirty
	if deferred_count > 0:
		print("oddelenia housekeeping debug: neupratane izby prenesene: ", deferred_count, ", hodiny: ", deferred_hours)
	var spare_hours = max(scheduled - float(details.get("total_needed", 0.0)), 0.0) if deferred_count == 0 else 0.0
	var detailing_result = process_room_detailing(timestamp, spare_hours)
	return {
		"deferred_rooms": deferred_count,
		"deferred_hours": deferred_hours,
		"rooms": deferred_rooms,
		"detailed_rooms": detailing_result.get("rooms", []),
		"detailing_hours_used": detailing_result.get("hours_used", 0.0),
		"detailing_spare_hours": detailing_result.get("spare_hours", spare_hours)
	}

func process_room_detailing(timestamp: int, spare_hours: float) -> Dictionary:
	var result = {"rooms": [], "hours_used": 0.0, "spare_hours": max(spare_hours, 0.0)}
	if not room_detailing_unlocked:
		return result
	var detail_slots = int(floor(max(spare_hours, 0.0)))
	if detail_slots <= 0:
		return result
	var rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	if rooms_manager == null or not rooms_manager.has_method("detail_random_available_rooms"):
		return result
	var candidates = get_room_detailing_candidates(timestamp)
	if candidates.is_empty():
		return result
	var detailed_rooms = rooms_manager.detail_random_available_rooms(candidates, detail_slots, room_detailing_rating_bonus)
	result["rooms"] = detailed_rooms
	result["hours_used"] = float(detailed_rooms.size())
	if not detailed_rooms.is_empty():
		print("oddelenia housekeeping debug: doladené izby: ", detailed_rooms)
	return result


func get_room_detailing_candidates(timestamp: int) -> Array:
	var rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	if rooms_manager == null or not rooms_manager.has_method("get_all_rooms"):
		return []
	var blocked = {}
	for room_number in merge_room_numbers(get_arriving_room_numbers(timestamp), get_departing_room_numbers(timestamp)):
		blocked[str(int(room_number))] = true
	for room_number in get_stayover_room_numbers(timestamp):
		blocked[str(int(room_number))] = true
	for room_number in get_dirty_room_numbers():
		blocked[str(int(room_number))] = true
	var candidates = []
	for room in rooms_manager.get_all_rooms():
		var room_number = int(room.get("number", 0))
		if room_number <= 0 or blocked.has(str(room_number)):
			continue
		if not bool(room.get("unlocked", false)):
			continue
		if rooms_manager.has_method("is_room_closed") and bool(rooms_manager.is_room_closed(room)):
			continue
		if bool(room.get("detailed", false)):
			continue
		candidates.append(room_number)
	candidates.sort()
	return candidates


func get_stayover_room_numbers(timestamp: int) -> Array:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("stayover_room_numbers"):
		return aggregate.get("stayover_room_numbers", []).duplicate()
	var result = []
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival < timestamp and departure > timestamp:
			result = merge_room_numbers(result, get_assigned_room_numbers(reservation))
	return result


func get_daily_aggregate(timestamp: int) -> Dictionary:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_daily_reservation_aggregate"):
		return source.get_daily_reservation_aggregate(timestamp)
	return {}


func get_departing_room_numbers(timestamp: int) -> Array:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("departing_rooms"):
		return aggregate.get("departing_rooms", []).duplicate()
	var result = []
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("departure", 0)) == timestamp:
			result = merge_room_numbers(result, get_assigned_room_numbers(reservation))
	return result


func get_arriving_room_numbers(timestamp: int) -> Array:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("arriving_rooms"):
		return aggregate.get("arriving_rooms", []).duplicate()
	var result = []
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		if int(reservation.get("stay", {}).get("arrival", 0)) == timestamp:
			result = merge_room_numbers(result, get_assigned_room_numbers(reservation))
	return result


func get_stayover_room_count(timestamp: int) -> int:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("stayover_rooms"):
		return int(aggregate.get("stayover_rooms", 0))
	var total = 0
	for reservation in reservations:
		if is_rejected_reservation(reservation):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival < timestamp and departure > timestamp:
			total += get_assigned_room_numbers(reservation).size()
	return total

func get_scheduled_hours(timestamp: int, include_support: bool = false) -> float:
	var total = 0.0
	if zamestnanci != null and zamestnanci.has_method("get_section_scheduled_hours_for_day"):
		total += float(zamestnanci.get_section_scheduled_hours_for_day(SECTION_ID, timestamp))
	if include_support and oddelenia != null and oddelenia.has_method("get_support_hours_for_section"):
		total += float(oddelenia.get_support_hours_for_section(SECTION_ID, timestamp))
	return total

func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room))
	return result


func get_dirty_room_numbers() -> Array:
	sanitize_dirty_rooms()
	var result = []
	for key in dirty_rooms.keys():
		result.append(int(dirty_rooms[key].get("room", int(key))))
	result.sort()
	return result


func sanitize_dirty_rooms():
	if dirty_rooms.is_empty():
		return
	for key in dirty_rooms.keys().duplicate():
		var room_number = int(dirty_rooms[key].get("room", int(key)))
		if not is_unlocked_room_number(room_number):
			dirty_rooms.erase(key)
			continue
		if str(key) != str(room_number):
			var data = dirty_rooms[key]
			dirty_rooms.erase(key)
			dirty_rooms[str(room_number)] = data
			key = str(room_number)
		var current_data = dirty_rooms.get(str(room_number), {})
		if current_data is Dictionary:
			current_data["hours"] = clamp(float(current_data.get("hours", get_departure_room_hours())), 0.0, get_departure_room_hours())
			dirty_rooms[str(room_number)] = current_data


func is_unlocked_room_number(room_number: int) -> bool:
	var rooms = get_node_or_null("/root/HotelManagement/Izby")
	if rooms == null or not rooms.has_method("get_room_by_number"):
		return true
	var room = rooms.get_room_by_number(room_number)
	return not room.is_empty() and bool(room.get("unlocked", false))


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


func is_rejected_reservation(reservation: Dictionary) -> bool:
	return str(reservation.get("status", "")) == "rejected_today"


func format_hours(hours: float) -> String:
	if zamestnanci != null and zamestnanci.has_method("format_workload_hours"):
		return str(zamestnanci.format_workload_hours(hours))
	if zamestnanci != null and zamestnanci.has_method("format_hours"):
		return str(zamestnanci.format_hours(hours))
	var rounded = round(hours * 10.0) / 10.0
	if hours > 0.0 and rounded <= 0.0:
		rounded = 0.1
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func format_remaining_workload_hours(hours: float) -> String:
	if hours > 0.0 and round(hours * 10.0) / 10.0 <= 0.0:
		return "0.1"
	return format_hours(hours)


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"housekeeping_fix_hours_set":
			upgrade_fix_hours_bonus = value
		"housekeeping_fix_hours_delta":
			upgrade_fix_hours_bonus += value
		"housekeeping_departure_hours_delta":
			upgrade_departure_hours_bonus += value
		"housekeeping_stay_hours_delta":
			upgrade_stay_hours_bonus += value
		"housekeeping_room_detailing_unlock", "room_detailing_unlock":
			room_detailing_unlocked = bool(effect.get("value", true))
		"housekeeping_room_detailing_rating_bonus_set", "room_detailing_rating_bonus_set":
			room_detailing_rating_bonus = max(value, 0.0)
		"housekeeping_room_detailing_rating_bonus_delta", "room_detailing_rating_bonus_delta":
			room_detailing_rating_bonus = max(room_detailing_rating_bonus + value, 0.0)
		_:
			print("oddelenia housekeeping debug: efekt vylepšenia pripravený: ", effect)
