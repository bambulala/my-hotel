extends Node

signal advertisement_changed

const ADVERTISEMENT_OPTIONS = [
	{"name": "Malá reklama", "price": 2000.0, "multiplier": 1.2, "days": 30},
	{"name": "Stredná reklama", "price": 5000.0, "multiplier": 1.5, "days": 30},
	{"name": "Veľká reklama", "price": 10000.0, "multiplier": 2.0, "days": 30}
]

var active_advertisement = {}


func get_options() -> Array:
	return ADVERTISEMENT_OPTIONS.duplicate(true)


func is_advertisement_active() -> bool:
	return not active_advertisement.is_empty() and int(active_advertisement.get("days_remaining", 0)) > 0


func get_active_advertisement() -> Dictionary:
	return active_advertisement.duplicate(true)


func get_daily_reservation_multiplier() -> float:
	if is_advertisement_active():
		return float(active_advertisement.get("multiplier", 1.0))
	return 1.0


func start_advertisement(option: Dictionary) -> bool:
	if is_advertisement_active():
		return false
	active_advertisement = {
		"name": str(option.get("name", "Reklama")),
		"price": float(option.get("price", 0.0)),
		"multiplier": float(option.get("multiplier", 1.0)),
		"days_remaining": int(option.get("days", 30))
	}
	print("reklama debug: spustená ", active_advertisement["name"], ", dní: ", active_advertisement["days_remaining"], ", multiplikátor: ", active_advertisement["multiplier"])
	advertisement_changed.emit()
	return true


func consume_day():
	if not is_advertisement_active():
		active_advertisement = {}
		return
	active_advertisement["days_remaining"] = int(active_advertisement.get("days_remaining", 0)) - 1
	if int(active_advertisement.get("days_remaining", 0)) <= 0:
		print("reklama debug: reklama skončila")
		active_advertisement = {}
	advertisement_changed.emit()
