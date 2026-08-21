extends Node

const SYSTEM_ID = "Extras"
const HOUSEKEEPING_SECTION = "Housekeeping"
const RECEPTION_SECTION = "Recepcia"
const RESTAURANT_SECTION = "Reštaurácia a bar"
const BAR_POSITION = "barman"
const DEFAULT_BAR_GUESTS_PER_HOUR = 4.0
const DEFAULT_BAR_HOTEL_GUEST_CHANCE = 0.5
const DEFAULT_BAR_DRINK_MIN_PRICE = 0.20
const DEFAULT_BAR_DRINK_MAX_PRICE = 2.00
const DEFAULT_BAR_DRINK_PRICE_STEP = 0.10
const DEFAULT_BAR_EXTERNAL_GUEST_MIN = 0
const DEFAULT_BAR_EXTERNAL_GUEST_MAX = 5
const WELLNESS_SECTION = "Wellness"
const MASSAGE_POSITIONS = ["masér", "brigádnik masér"]
const DEFAULT_MASSAGE_GUEST_CHANCE = 0.05
const DEFAULT_MASSAGE_ROOM_COUNT = 0
const MASSAGE_ROOM_DAILY_HOURS = 12.0
const DEFAULT_MASSAGE_OPTIONS = [
	{"minutes": 30.0, "price": 4.0},
	{"minutes": 60.0, "price": 6.0}
]

var oddelenia = null
var zamestnanci = null
var reservations = []
var enabled_extras = {}
var reservation_extras = {}
var external_revenue_by_day = {}
var processed_housekeeping_room_service_days = {}
var processed_reception_retail_days = {}
var processed_bar_days = {}
var processed_massage_days = {}
var bar_guests_per_hour = DEFAULT_BAR_GUESTS_PER_HOUR
var bar_hotel_guest_chance = DEFAULT_BAR_HOTEL_GUEST_CHANCE
var bar_drink_min_price = DEFAULT_BAR_DRINK_MIN_PRICE
var bar_drink_max_price = DEFAULT_BAR_DRINK_MAX_PRICE
var bar_drink_price_step = DEFAULT_BAR_DRINK_PRICE_STEP
var bar_external_guest_min = DEFAULT_BAR_EXTERNAL_GUEST_MIN
var bar_external_guest_max = DEFAULT_BAR_EXTERNAL_GUEST_MAX
var massage_guest_chance = DEFAULT_MASSAGE_GUEST_CHANCE
var massage_room_count = DEFAULT_MASSAGE_ROOM_COUNT
var massage_options = DEFAULT_MASSAGE_OPTIONS.duplicate(true)


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_system_id() -> String:
	return SYSTEM_ID


func is_department_unlocked(section: String) -> bool:
	if oddelenia != null and oddelenia.has_method("is_department_unlocked"):
		return bool(oddelenia.is_department_unlocked(section))
	return false


func is_department_active_on_date(section: String, timestamp: int) -> bool:
	if oddelenia != null and oddelenia.has_method("is_department_active_on_date"):
		return bool(oddelenia.is_department_active_on_date(section, timestamp))
	return is_department_unlocked(section)


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func unlock_extra(extra_id: String, data = {}):
	enabled_extras[extra_id] = data.duplicate(true) if data is Dictionary else {}
	print("extras debug: odomknuté extra: ", extra_id)


func is_extra_unlocked(extra_id: String) -> bool:
	return enabled_extras.has(extra_id)


func add_reservation_extra(reservation_id: int, extra_id: String, amount: float, label = ""):
	if not reservation_extras.has(reservation_id):
		reservation_extras[reservation_id] = []
	reservation_extras[reservation_id].append({
		"id": extra_id,
		"label": str(label) if str(label) != "" else extra_id,
		"amount": round_money(amount)
	})


func add_reservation_extra_to_reservation(reservation: Dictionary, extra_id: String, amount: float, label = ""):
	var reservation_id = int(reservation.get("id", 0))
	if reservation_id <= 0:
		return
	var rounded_amount = round_money(amount)
	add_reservation_extra(reservation_id, extra_id, rounded_amount, label)
	var prices = reservation.get("prices", {})
	prices["extras"] = round_money(float(prices.get("extras", 0.0)) + rounded_amount)
	prices["total"] = round_money(
		float(prices.get("breakfast", 0.0))
		+ float(prices.get("dinner", 0.0))
		+ float(prices.get("accommodation", 0.0))
		+ float(prices.get("extras", 0.0))
	)
	reservation["prices"] = prices


func get_reservation_extras(reservation_id: int) -> Array:
	return reservation_extras.get(reservation_id, []).duplicate(true)


func get_reservation_extras_total(reservation_id: int) -> float:
	var total = 0.0
	for item in reservation_extras.get(reservation_id, []):
		total += float(item.get("amount", 0.0))
	return round_money(total)


func record_external_revenue(timestamp: int, source_id: String, amount: float, label = ""):
	var day_key = get_day_key(timestamp)
	if not external_revenue_by_day.has(day_key):
		external_revenue_by_day[day_key] = []
	external_revenue_by_day[day_key].append({
		"id": source_id,
		"label": str(label) if str(label) != "" else source_id,
		"amount": round_money(amount)
	})


func get_external_revenue_for_date(timestamp: int) -> float:
	var total = 0.0
	for item in external_revenue_by_day.get(get_day_key(timestamp), []):
		total += float(item.get("amount", 0.0))
	return round_money(total)


func get_external_revenue_items_for_date(timestamp: int) -> Array:
	return external_revenue_by_day.get(get_day_key(timestamp), []).duplicate(true)


func process_daily_extras(timestamp: int) -> Dictionary:
	var housekeeping_room_service = process_housekeeping_room_service_for_hotel_guests(timestamp) if is_department_active_on_date(HOUSEKEEPING_SECTION, timestamp) else get_empty_daily_summary()
	var retail = process_reception_retail_for_hotel_guests(timestamp) if is_department_active_on_date(RECEPTION_SECTION, timestamp) else get_empty_daily_summary()
	var bar = process_bar_for_hotel_guests(timestamp) if is_department_active_on_date(RESTAURANT_SECTION, timestamp) else get_empty_daily_summary()
	var massage = process_massages_for_hotel_guests(timestamp) if is_department_active_on_date(WELLNESS_SECTION, timestamp) else get_empty_daily_summary()
	return {
		"housekeeping_room_service": housekeeping_room_service,
		"reception_retail": retail,
		"bar": bar,
		"massage": massage,
		"hotel_extra_revenue": round_money(float(housekeeping_room_service.get("revenue", 0.0)) + float(retail.get("revenue", 0.0)) + float(bar.get("revenue", 0.0)) + float(massage.get("revenue", 0.0))),
		"external_revenue": get_external_revenue_for_date(timestamp),
		"profit_multiplier": float(bar.get("profit_multiplier", 1.0)),
		"newly_processed": bool(housekeeping_room_service.get("newly_processed", false)) or bool(retail.get("newly_processed", false)) or bool(bar.get("newly_processed", false)) or bool(massage.get("newly_processed", false))
	}


func get_empty_daily_summary() -> Dictionary:
	return {
		"revenue": 0.0,
		"external_revenue": 0.0,
		"profit_multiplier": 1.0,
		"newly_processed": false
	}


func process_housekeeping_room_service_for_hotel_guests(timestamp: int) -> Dictionary:
	var day_key = get_day_key(timestamp)
	if processed_housekeeping_room_service_days.has(day_key):
		var stored = processed_housekeeping_room_service_days[day_key].duplicate(true)
		stored["newly_processed"] = false
		return stored
	var room_service_extras = get_housekeeping_room_service_extras()
	if room_service_extras.is_empty():
		var empty = get_empty_daily_summary()
		processed_housekeeping_room_service_days[day_key] = empty
		return empty.duplicate(true)
	var revenue = 0.0
	var purchases = 0
	var eligible_rooms = 0
	var profit_multiplier = get_operations_profit_multiplier(timestamp)
	for reservation in get_active_hotel_reservations(timestamp):
		if not is_active_hotel_reservation(reservation, timestamp):
			continue
		var assigned_rooms = get_assigned_room_numbers(reservation)
		eligible_rooms += assigned_rooms.size()
		var reservation_revenue = 0.0
		for _room_number in assigned_rooms:
			for service_extra in room_service_extras:
				if randf() > clamp(float(service_extra.get("chance", 0.0)), 0.0, 1.0):
					continue
				purchases += 1
				reservation_revenue += roll_housekeeping_room_service_price(service_extra, timestamp)
		var amount = round_money(reservation_revenue * profit_multiplier)
		if amount > 0.0:
			add_reservation_extra_to_reservation(reservation, "minibar_room_service", amount, "minibar a room service")
			revenue += amount
	var summary = {
		"eligible_rooms": eligible_rooms,
		"purchases": purchases,
		"revenue": round_money(revenue),
		"profit_multiplier": profit_multiplier,
		"newly_processed": true
	}
	processed_housekeeping_room_service_days[day_key] = summary.duplicate(true)
	print("extras debug: minibar a room service ", day_key, " nákupy ", purchases, "/", eligible_rooms, ", tržba ", round_money(revenue))
	return summary


func get_housekeeping_room_service_extras() -> Array:
	var result = []
	for extra_id in enabled_extras.keys():
		var data = enabled_extras[extra_id]
		if data is Dictionary and str(data.get("category", "")) == "minibar_room_service":
			result.append(data.duplicate(true))
	return result


func roll_housekeeping_room_service_price(service_extra: Dictionary, timestamp: int) -> float:
	var safe_step = max(float(service_extra.get("price_step", 0.10)), 0.01)
	var multiplier = get_general_price_multiplier_for_timestamp(timestamp) if bool(service_extra.get("inflation", true)) else 1.0
	var safe_min = min(float(service_extra.get("min_price", 0.0)), float(service_extra.get("max_price", 0.0))) * multiplier
	var safe_max = max(float(service_extra.get("min_price", 0.0)), float(service_extra.get("max_price", 0.0))) * multiplier
	var steps = int(round((safe_max - safe_min) / safe_step))
	return round_money(safe_min + float(randi_range(0, max(steps, 0))) * safe_step)


func get_general_price_multiplier_for_timestamp(timestamp: int) -> float:
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		var date = Time.get_datetime_dict_from_unix_time(timestamp)
		return float(economy.get_general_price_multiplier(int(date.get("year", 2000))))
	return 1.0

func process_reception_retail_for_hotel_guests(timestamp: int) -> Dictionary:
	var day_key = get_day_key(timestamp)
	if processed_reception_retail_days.has(day_key):
		var stored = processed_reception_retail_days[day_key].duplicate(true)
		stored["newly_processed"] = false
		return stored
	var retail_extras = get_reception_retail_extras()
	if retail_extras.is_empty():
		var empty = get_empty_daily_summary()
		processed_reception_retail_days[day_key] = empty
		return empty.duplicate(true)
	var revenue = 0.0
	var purchases = 0
	var eligible_guests = 0
	var profit_multiplier = get_operations_profit_multiplier(timestamp)
	for reservation in get_active_hotel_reservations(timestamp):
		if not is_active_hotel_reservation(reservation, timestamp):
			continue
		var guests = int(reservation.get("stay", {}).get("guest_count", 0))
		eligible_guests += guests
		var reservation_revenue = 0.0
		for _i in range(max(guests, 0)):
			for retail_extra in retail_extras:
				if randf() > clamp(float(retail_extra.get("chance", 0.0)), 0.0, 1.0):
					continue
				purchases += 1
				reservation_revenue += roll_reception_retail_price(retail_extra)
		var amount = round_money(reservation_revenue * profit_multiplier)
		if amount > 0.0:
			add_reservation_extra_to_reservation(reservation, "reception_retail", amount, "recepčný predaj")
			revenue += amount
	var summary = {
		"eligible_guests": eligible_guests,
		"purchases": purchases,
		"revenue": round_money(revenue),
		"profit_multiplier": profit_multiplier,
		"newly_processed": true
	}
	processed_reception_retail_days[day_key] = summary.duplicate(true)
	print("extras debug: recepčný predaj ", day_key, " nákupy ", purchases, "/", eligible_guests, ", tržba ", round_money(revenue))
	return summary


func get_reception_retail_extras() -> Array:
	var result = []
	for extra_id in enabled_extras.keys():
		var data = enabled_extras[extra_id]
		if data is Dictionary and str(data.get("category", "")) == "reception_retail":
			result.append(data.duplicate(true))
	return result


func roll_reception_retail_price(retail_extra: Dictionary) -> float:
	var safe_step = max(float(retail_extra.get("price_step", 0.10)), 0.01)
	var safe_min = min(float(retail_extra.get("min_price", 0.0)), float(retail_extra.get("max_price", 0.0)))
	var safe_max = max(float(retail_extra.get("min_price", 0.0)), float(retail_extra.get("max_price", 0.0)))
	var steps = int(round((safe_max - safe_min) / safe_step))
	return round_money(safe_min + float(randi_range(0, max(steps, 0))) * safe_step)


func process_bar_for_hotel_guests(timestamp: int) -> Dictionary:
	var day_key = get_day_key(timestamp)
	if processed_bar_days.has(day_key):
		var stored = processed_bar_days[day_key].duplicate(true)
		stored["newly_processed"] = false
		return stored
	var status = get_bar_workload_status(timestamp)
	var capacity = int(floor(float(status.get("hotel_guest_capacity", 0.0))))
	var remaining_capacity = max(capacity, 0)
	var hotel_bar_visitors = 0
	var served_guests = 0
	var revenue = 0.0
	var profit_multiplier = get_operations_profit_multiplier(timestamp)
	for reservation in get_active_hotel_reservations(timestamp):
		if not is_active_hotel_reservation(reservation, timestamp):
			continue
		var guests = int(reservation.get("stay", {}).get("guest_count", 0))
		var visitors_for_reservation = roll_bar_hotel_visitors(guests)
		hotel_bar_visitors += visitors_for_reservation
		var served_for_reservation = min(visitors_for_reservation, remaining_capacity)
		if served_for_reservation <= 0:
			continue
		var amount = round_money(roll_bar_revenue_for_guest_count(served_for_reservation) * profit_multiplier)
		if amount > 0.0:
			add_reservation_extra_to_reservation(reservation, "bar", amount, "bar")
		served_guests += served_for_reservation
		revenue += amount
		remaining_capacity -= served_for_reservation
	var external_guests = roll_bar_external_guest_count()
	var served_external_guests = min(external_guests, remaining_capacity)
	var external_revenue = round_money(roll_bar_revenue_for_guest_count(served_external_guests) * profit_multiplier)
	if external_revenue > 0.0:
		record_external_revenue(timestamp, "bar", external_revenue, "bar")
	var summary = {
		"hotel_guests": int(status.get("hotel_guests", 0)),
		"hotel_bar_visitors": hotel_bar_visitors,
		"served_hotel_guests": served_guests,
		"unserved_hotel_guests": max(hotel_bar_visitors - served_guests, 0),
		"external_guests": external_guests,
		"served_external_guests": served_external_guests,
		"scheduled_hours": float(status.get("scheduled", 0.0)),
		"needed_hours": float(status.get("needed", 0.0)),
		"remaining_hours": float(status.get("remaining", 0.0)),
		"free_hours": max(-float(status.get("remaining", 0.0)), 0.0),
		"profit_multiplier": profit_multiplier,
		"revenue": round_money(revenue),
		"external_revenue": round_money(external_revenue),
		"newly_processed": true
	}
	processed_bar_days[day_key] = summary
	print("extras debug: bar ", day_key, " hoteloví hostia ", served_guests, "/", hotel_bar_visitors, " z ", int(status.get("hotel_guests", 0)), ", externí ", served_external_guests, "/", external_guests, ", tržba hotel ", round_money(revenue), ", externí ", round_money(external_revenue))
	return summary.duplicate(true)


func roll_bar_hotel_visitors(guest_count: int) -> int:
	var visitors = 0
	for _i in range(max(guest_count, 0)):
		if randf() <= bar_hotel_guest_chance:
			visitors += 1
	return visitors


func roll_bar_revenue_for_guest_count(guest_count: int) -> float:
	var total = 0.0
	for _i in range(max(guest_count, 0)):
		total += roll_bar_drink_price()
	return round_money(total)


func roll_bar_drink_price() -> float:
	var safe_step = max(bar_drink_price_step, 0.01)
	var safe_min = min(bar_drink_min_price, bar_drink_max_price)
	var safe_max = max(bar_drink_min_price, bar_drink_max_price)
	var steps = int(round((safe_max - safe_min) / safe_step))
	return round_money(safe_min + float(randi_range(0, max(steps, 0))) * safe_step)


func roll_bar_external_guest_count() -> int:
	var safe_min = min(bar_external_guest_min, bar_external_guest_max)
	var safe_max = max(bar_external_guest_min, bar_external_guest_max)
	return randi_range(safe_min, safe_max)


func process_massages_for_hotel_guests(timestamp: int) -> Dictionary:
	var day_key = get_day_key(timestamp)
	if processed_massage_days.has(day_key):
		var stored = processed_massage_days[day_key].duplicate(true)
		stored["newly_processed"] = false
		return stored
	var available_hours = get_available_massage_hours(timestamp)
	var remaining_hours = available_hours
	var wanted = 0
	var served = 0
	var revenue = 0.0
	var profit_multiplier = get_operations_profit_multiplier(timestamp)
	for reservation in get_active_hotel_reservations(timestamp):
		if not is_active_hotel_reservation(reservation, timestamp):
			continue
		var guests = int(reservation.get("stay", {}).get("guest_count", 0))
		var reservation_revenue = 0.0
		for _i in range(max(guests, 0)):
			if randf() > massage_guest_chance:
				continue
			wanted += 1
			var massage = roll_massage_option()
			var massage_hours = float(massage.get("minutes", 0.0)) / 60.0
			if massage_hours <= 0.0 or remaining_hours < massage_hours:
				continue
			remaining_hours -= massage_hours
			served += 1
			reservation_revenue += float(massage.get("price", 0.0))
		var amount = round_money(reservation_revenue * profit_multiplier)
		if amount > 0.0:
			add_reservation_extra_to_reservation(reservation, "massage", amount, "masáž")
			revenue += amount
	var summary = {
		"massage_rooms": massage_room_count,
		"scheduled_hours": get_scheduled_masseur_hours(timestamp),
		"available_hours": available_hours,
		"used_hours": available_hours - remaining_hours,
		"free_hours": remaining_hours,
		"wanted_hotel_guests": wanted,
		"served_hotel_guests": served,
		"unserved_hotel_guests": max(wanted - served, 0),
		"revenue": round_money(revenue),
		"profit_multiplier": profit_multiplier,
		"newly_processed": true
	}
	processed_massage_days[day_key] = summary.duplicate(true)
	print("extras debug: masaze ", day_key, " hotelovi hostia ", served, "/", wanted, ", trzba ", round_money(revenue))
	return summary


func get_available_massage_hours(timestamp: int) -> float:
	if massage_room_count <= 0:
		return 0.0
	return min(get_scheduled_masseur_hours(timestamp), float(massage_room_count) * MASSAGE_ROOM_DAILY_HOURS)


func get_scheduled_masseur_hours(timestamp: int) -> float:
	if zamestnanci == null:
		return 0.0
	var total = 0.0
	for employee in zamestnanci.get_employees(WELLNESS_SECTION):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(WELLNESS_SECTION, employee_id, timestamp)):
			continue
		if not MASSAGE_POSITIONS.has(str(employee.get("position", ""))):
			continue
		total += float(zamestnanci.get_shift_hours(WELLNESS_SECTION, employee_id, timestamp))
	return total


func roll_massage_option() -> Dictionary:
	if massage_options.is_empty():
		return {}
	return massage_options[randi_range(0, massage_options.size() - 1)].duplicate(true)


func get_bar_workload_status(timestamp: int) -> Dictionary:
	var hotel_guests = get_active_hotel_guest_count(timestamp)
	var scheduled = get_scheduled_barman_hours(timestamp)
	var needed = float(hotel_guests) / max(bar_guests_per_hour, 0.01)
	var remaining = needed - scheduled
	return {
		"text": format_hours(remaining),
		"remaining": remaining,
		"covered": true,
		"needed": needed,
		"scheduled": scheduled,
		"hotel_guests": hotel_guests,
		"hotel_guest_capacity": scheduled * bar_guests_per_hour,
		"guests_per_hour": bar_guests_per_hour,
		"tooltip": "bar: hostia " + str(hotel_guests) + ", potreba " + format_hours(needed) + ", barmani " + format_hours(scheduled)
	}


func get_operations_profit_multiplier(timestamp: int) -> float:
	if oddelenia != null and oddelenia.has_method("get_operations_profit_multiplier"):
		return max(float(oddelenia.get_operations_profit_multiplier(timestamp)), 0.0)
	return 1.0


func get_daily_aggregate(timestamp: int) -> Dictionary:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_daily_reservation_aggregate"):
		return source.get_daily_reservation_aggregate(timestamp)
	return {}


func get_active_hotel_reservations(timestamp: int) -> Array:
	var source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	if source != null and source.has_method("get_reservations_active_on"):
		return source.get_reservations_active_on(timestamp)
	return reservations


func get_active_hotel_guest_count(timestamp: int) -> int:
	var aggregate = get_daily_aggregate(timestamp)
	if aggregate.has("active_hotel_guests"):
		return int(aggregate.get("active_hotel_guests", 0))
	var total = 0
	for reservation in get_active_hotel_reservations(timestamp):
		if is_active_hotel_reservation(reservation, timestamp):
			total += int(reservation.get("stay", {}).get("guest_count", 0))
	return total


func is_active_hotel_reservation(reservation: Dictionary, timestamp: int) -> bool:
	var status = str(reservation.get("status", ""))
	if status in ["new", "partial", "rejected_today", "checked_out"]:
		return false
	if get_assigned_room_numbers(reservation).is_empty():
		return false
	var stay = reservation.get("stay", {})
	return timestamp >= int(stay.get("arrival", 0)) and timestamp < int(stay.get("departure", 0))


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		if room is Dictionary:
			result.append(int(room.get("number", 0)))
		else:
			result.append(int(room))
	return result


func get_scheduled_barman_hours(timestamp: int) -> float:
	if zamestnanci == null:
		return 0.0
	var total = 0.0
	for employee in zamestnanci.get_employees(RESTAURANT_SECTION):
		var employee_id = str(employee.get("id", ""))
		if zamestnanci.has_method("is_employee_active_on_date") and not bool(zamestnanci.is_employee_active_on_date(RESTAURANT_SECTION, employee_id, timestamp)):
			continue
		if str(employee.get("position", "")) != BAR_POSITION:
			continue
		total += float(zamestnanci.get_shift_hours(RESTAURANT_SECTION, employee_id, timestamp))
	return total


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	match effect_type:
		"unlock_reception_retail_extra":
			unlock_reception_retail_extra(effect)
		"unlock_housekeeping_room_service_extra":
			unlock_housekeeping_room_service_extra(effect)
		"unlock_extra":
			unlock_extra(str(effect.get("extra_id", "")), effect)
			if str(effect.get("extra_id", "")) == "massage_room":
				massage_room_count = max(massage_room_count + int(effect.get("count", 1)), 0)
		"bar_guests_per_hour_set":
			bar_guests_per_hour = max(float(effect.get("value", 0.0)), 0.01)
		"bar_guests_per_hour_delta":
			bar_guests_per_hour = max(bar_guests_per_hour + float(effect.get("value", 0.0)), 0.01)
		"bar_guests_per_hour_multiplier":
			bar_guests_per_hour = max(bar_guests_per_hour * float(effect.get("value", 1.0)), 0.01)
		"bar_hotel_guest_chance_set":
			bar_hotel_guest_chance = clamp(float(effect.get("value", 0.0)), 0.0, 1.0)
		"bar_hotel_guest_chance_delta":
			bar_hotel_guest_chance = clamp(bar_hotel_guest_chance + float(effect.get("value", 0.0)), 0.0, 1.0)
		"bar_drink_min_price_set":
			bar_drink_min_price = max(float(effect.get("value", 0.0)), 0.0)
		"bar_drink_max_price_set":
			bar_drink_max_price = max(float(effect.get("value", 0.0)), 0.0)
		"bar_drink_price_step_set":
			bar_drink_price_step = max(float(effect.get("value", 0.01)), 0.01)
		"bar_external_guest_min_set":
			bar_external_guest_min = max(int(effect.get("value", 0)), 0)
		"bar_external_guest_max_set":
			bar_external_guest_max = max(int(effect.get("value", 0)), 0)
		"bar_external_guest_min_delta":
			bar_external_guest_min = max(bar_external_guest_min + int(effect.get("value", 0)), 0)
		"bar_external_guest_max_delta":
			bar_external_guest_max = max(bar_external_guest_max + int(effect.get("value", 0)), 0)
		"massage_room_count_set":
			massage_room_count = max(int(effect.get("value", 0)), 0)
		"massage_room_count_delta":
			massage_room_count = max(massage_room_count + int(effect.get("value", 0)), 0)
		"massage_guest_chance_set":
			massage_guest_chance = clamp(float(effect.get("value", 0.0)), 0.0, 1.0)
		"massage_guest_chance_delta":
			massage_guest_chance = clamp(massage_guest_chance + float(effect.get("value", 0.0)), 0.0, 1.0)
		"massage_price_30_set":
			set_massage_price(30.0, float(effect.get("value", 4.0)))
		"massage_price_60_set":
			set_massage_price(60.0, float(effect.get("value", 6.0)))
		_:
			print("extras debug: efekt vylepšenia pripravený: ", effect)


func unlock_housekeeping_room_service_extra(effect: Dictionary):
	var extra_id = str(effect.get("extra_id", ""))
	if extra_id == "":
		return
	var data = effect.duplicate(true)
	data["category"] = "minibar_room_service"
	unlock_extra(extra_id, data)

func unlock_reception_retail_extra(effect: Dictionary):
	var extra_id = str(effect.get("extra_id", ""))
	if extra_id == "":
		return
	var data = effect.duplicate(true)
	data["category"] = "reception_retail"
	unlock_extra(extra_id, data)


func set_massage_price(minutes: float, price: float):
	for option in massage_options:
		if is_equal_approx(float(option.get("minutes", 0.0)), minutes):
			option["price"] = max(price, 0.0)
			return
	massage_options.append({"minutes": minutes, "price": max(price, 0.0)})

func get_day_key(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(date["year"]), int(date["month"]), int(date["day"])]


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_hours(hours: float) -> String:
	var rounded = round(hours * 10.0) / 10.0
	if hours > 0.0 and rounded <= 0.0:
		rounded = 0.1
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded
