extends Node

const SECTION_ID = "Prevádzka a údržba"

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
	print("oddelenia prevádzka a údržba debug: efekt vylepšenia pripravený: ", effect)
