extends Node

const SECTION_ID = "Reštaurácia a bar"

var oddelenia = null
var zamestnanci = null
var reservations = []


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func set_reservations(source_reservations: Array):
	reservations = source_reservations


func get_meal_counts(timestamp: int) -> Dictionary:
	var breakfast_count = 0
	var dinner_count = 0
	for reservation in reservations:
		if not is_countable_meal_reservation(reservation):
			continue
		var guest_count = int(reservation.get("stay", {}).get("guest_count", 0))
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		var services = reservation.get("services", {})
		if bool(services.get("breakfast", {}).get("selected", false)) and timestamp > arrival and timestamp <= departure:
			breakfast_count += guest_count
		if bool(services.get("dinner", {}).get("selected", false)) and timestamp >= arrival and timestamp < departure:
			dinner_count += guest_count
	return {"breakfast": breakfast_count, "dinner": dinner_count}


func is_countable_meal_reservation(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	if status in ["new", "partial", "rejected_today"]:
		return false
	return get_assigned_room_numbers(reservation).size() > 0


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room))
	return result


func get_workload_status(_timestamp: int) -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func apply_upgrade_effect(effect: Dictionary):
	print("oddelenia reštaurácia a bar debug: efekt vylepšenia pripravený: ", effect)
