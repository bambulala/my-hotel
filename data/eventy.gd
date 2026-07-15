extends Node

signal event_generated(event)
signal event_resolved(event_id, choice_id, result)

const EVENT_TYPE_EFFECT = "effect"
const EVENT_TYPE_CHOICE = "choice"
const STATUS_PENDING = "pending"
const STATUS_RESOLVED = "resolved"

var automatic_events_enabled = false
var daily_event_chance = 0.0
var forced_events = []
var pending_events = []
var event_history = []
var context_nodes = {}


func setup(nodes: Dictionary):
	context_nodes = nodes.duplicate()


func process_daily_events(date: int, day_summary: Dictionary = {}) -> Array:
	var generated = []
	while not forced_events.is_empty():
		generated.append(prepare_event_for_date(forced_events.pop_front(), date, day_summary))
	if automatic_events_enabled and randf() < daily_event_chance:
		generated.append(create_placeholder_effect_event(date))
	for event in generated:
		register_generated_event(event)
	return generated


func register_generated_event(event: Dictionary):
	if event.is_empty():
		return
	if str(event.get("type", EVENT_TYPE_EFFECT)) == EVENT_TYPE_EFFECT:
		event["status"] = STATUS_RESOLVED
		event["results"] = apply_event_effects(event.get("effects", []))
	else:
		event["status"] = STATUS_PENDING
		pending_events.append(event)
	event_history.append(event.duplicate(true))
	event_generated.emit(event)


func prepare_event_for_date(event: Dictionary, date: int, day_summary: Dictionary) -> Dictionary:
	var prepared = event.duplicate(true)
	if not prepared.has("id") or str(prepared.get("id", "")) == "":
		prepared["id"] = "event_" + str(Time.get_ticks_usec())
	prepared["date"] = date
	prepared["day_summary"] = day_summary.duplicate(true)
	return prepared


func create_effect_event(event_id: String, title: String, description: String, effects: Array = []) -> Dictionary:
	return {
		"id": event_id,
		"type": EVENT_TYPE_EFFECT,
		"title": title,
		"description": description,
		"effects": effects,
		"choices": []
	}


func create_choice_event(event_id: String, title: String, description: String, choices: Array) -> Dictionary:
	return {
		"id": event_id,
		"type": EVENT_TYPE_CHOICE,
		"title": title,
		"description": description,
		"effects": [],
		"choices": choices
	}


func create_placeholder_effect_event(date: int) -> Dictionary:
	return create_effect_event(
		"placeholder_" + str(date),
		"Náhodná udalosť",
		"Udalosť je pripravená, konkrétne typy doplníme neskôr.",
		[]
	)


func force_debug_random_expense(amount: float = 100.0):
	var rounded = round_money(max(amount, 0.0))
	forced_events.append(create_effect_event(
		"debug_random_expense_" + str(Time.get_ticks_usec()),
		"Náhodná udalosť",
		"Nečakaný výdaj " + format_money(rounded) + ".",
		[{"target": "finance", "operation": "random_expense", "amount": rounded, "label": "Debug event"}]
	))


func resolve_event(event_id: String, choice_id: String = "") -> Dictionary:
	var index = find_pending_event_index(event_id)
	if index < 0:
		return {"ok": false, "message": "Udalosť sa nenašla."}
	var event = pending_events[index]
	var effects = event.get("effects", [])
	if str(event.get("type", "")) == EVENT_TYPE_CHOICE:
		var choice = find_event_choice(event, choice_id)
		if choice.is_empty():
			return {"ok": false, "message": "Voľba udalosti sa nenašla."}
		effects = choice.get("effects", [])
	var results = apply_event_effects(effects)
	event["status"] = STATUS_RESOLVED
	event["resolved_choice"] = choice_id
	event["results"] = results
	pending_events.remove_at(index)
	event_history.append(event.duplicate(true))
	event_resolved.emit(event_id, choice_id, {"ok": true, "event": event, "results": results})
	return {"ok": true, "event": event, "results": results}


func find_pending_event_index(event_id: String) -> int:
	for i in range(pending_events.size()):
		if str(pending_events[i].get("id", "")) == event_id:
			return i
	return -1


func find_event_choice(event: Dictionary, choice_id: String) -> Dictionary:
	for choice in event.get("choices", []):
		if choice is Dictionary and str(choice.get("id", "")) == choice_id:
			return choice
	return {}


func apply_event_effects(effects: Array) -> Array:
	var results = []
	for effect in effects:
		if not (effect is Dictionary):
			continue
		results.append(apply_event_effect(effect))
	return results


func apply_event_effect(effect: Dictionary) -> Dictionary:
	var target = str(effect.get("target", ""))
	var operation = str(effect.get("operation", ""))
	match target:
		"finance", "financie":
			return apply_finance_effect(operation, effect)
		"employees", "zamestnanci":
			return apply_employee_effect(operation, effect)
		"ratings", "hodnotenia":
			return apply_rating_effect(operation, effect)
		_:
			return {"ok": false, "message": "Nepodporovaný cieľ eventu: " + target, "effect": effect}


func apply_finance_effect(operation: String, effect: Dictionary) -> Dictionary:
	var finance = get_context_node("finance")
	if finance == null:
		return {"ok": false, "message": "Financie nie sú dostupné.", "effect": effect}
	match operation:
		"random_expense":
			if finance.has_method("add_random_expense"):
				var amount = round_money(float(effect.get("amount", effect.get("value", 0.0))))
				var label = str(effect.get("label", effect.get("source", "Event")))
				finance.add_random_expense(amount, label)
				return {"ok": true, "message": "Náhodný výdaj " + format_money(amount), "amount": amount}
		"external_revenue":
			if finance.has_method("add_external_revenue"):
				var amount = round_money(float(effect.get("amount", effect.get("value", 0.0))))
				finance.add_external_revenue(amount)
				return {"ok": true, "message": "Externá tržba " + format_money(amount), "amount": amount}
	return {"ok": false, "message": "Nepodporovaný finančný efekt: " + operation, "effect": effect}


func apply_employee_effect(operation: String, effect: Dictionary) -> Dictionary:
	var employees = get_context_node("employees")
	if employees == null:
		return {"ok": false, "message": "Zamestnanci nie sú dostupní.", "effect": effect}
	match operation:
		"satisfaction_delta":
			var section = str(effect.get("section", ""))
			var employee_id = str(effect.get("employee_id", ""))
			var delta = float(effect.get("delta", 0.0))
			if employees.has_method("apply_employee_satisfaction_delta") and section != "" and employee_id != "":
				return employees.apply_employee_satisfaction_delta(section, employee_id, delta, "event")
	return {"ok": false, "message": "Nepodporovaný zamestnanecký efekt: " + operation, "effect": effect}


func apply_rating_effect(operation: String, effect: Dictionary) -> Dictionary:
	var ratings = get_context_node("ratings")
	if ratings == null:
		return {"ok": false, "message": "Hodnotenia nie sú dostupné.", "effect": effect}
	match operation:
		"debug_set_rating":
			if ratings.has_method("debug_set_hotel_rating"):
				var value = clamp(float(effect.get("value", 1.0)), 1.0, 5.0)
				ratings.debug_set_hotel_rating(value)
				return {"ok": true, "message": "Hodnotenie nastavené na " + ("%.2f" % value), "value": value}
	return {"ok": false, "message": "Nepodporovaný efekt hodnotenia: " + operation, "effect": effect}


func get_context_node(key: String):
	return context_nodes.get(key, null)


func get_pending_events() -> Array:
	return pending_events.duplicate(true)


func get_event_history() -> Array:
	return event_history.duplicate(true)


func apply_upgrade_effect(effect: Dictionary):
	var key = str(effect.get("key", effect.get("stat", "")))
	match key:
		"daily_event_chance":
			daily_event_chance = clamp(float(effect.get("value", daily_event_chance)), 0.0, 1.0)
			automatic_events_enabled = daily_event_chance > 0.0
		"automatic_events_enabled":
			automatic_events_enabled = bool(effect.get("value", automatic_events_enabled))
		_:
			print("eventy debug: neznámy efekt vylepšenia: ", effect)


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_money(value: float) -> String:
	return "%.2f €" % round_money(value)
