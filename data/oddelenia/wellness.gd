extends Node

const SECTION_ID = "Wellness"

var oddelenia = null
var zamestnanci = null


func setup(owner, employee_manager):
	oddelenia = owner
	zamestnanci = employee_manager


func get_section_id() -> String:
	return SECTION_ID


func get_workload_status(_timestamp: int) -> Dictionary:
	return {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}


func apply_upgrade_effect(effect: Dictionary):
	print("oddelenia wellness debug: efekt vylepšenia pripravený: ", effect)
