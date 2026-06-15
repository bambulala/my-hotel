extends Node

signal next_day_blocked(message)
signal emergency_substitution_requested(message)
signal external_help_requested(message)
signal day_processed(summary)
signal game_over_requested(message)

var pending_emergency_substitution_date = 0
var pending_external_help_date = 0
var pending_external_help_hours = 0.0
var pending_external_help_cost = 0.0

const DEBUG_MONEY_AMOUNT = 100000.0
const DEBUG_RESERVATION_AMOUNT = 10
const RESERVATION_HISTORY_MONTHS = 3
const EXTERNAL_HELP_HOURLY_BASE_COST = 40.0
const PRICE_DEMAND_MULTIPLIERS = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75]

var debug_panel: PanelContainer
var debug_date_input: LineEdit
var debug_rating_input: LineEdit
var debug_employee_satisfaction_input: LineEdit
var debug_message_label: Label


func _ready():
	print("hotel manager debug: start hry")
	print("hotel manager debug: datum: ", Datum.get_date_string())
	sync_economy_to_current_date()
	setup_events_manager()
	setup_generator_synchronization()
	setup_debug_panel()


func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		toggle_debug_panel()
		get_viewport().set_input_as_handled()


func setup_debug_panel():
	var parent = get_node_or_null("UI/Root")
	if parent == null:
		push_warning("hotel manager debug: UI root nenájdený, debug panel sa nevytvoril")
		return
	debug_panel = PanelContainer.new()
	debug_panel.name = "DebugPanel"
	debug_panel.visible = false
	debug_panel.z_index = 1000
	debug_panel.position = Vector2(24, 24)
	debug_panel.custom_minimum_size = Vector2(280, 0)
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.08, 0.08, 0.92)
	panel_style.border_color = Color(0.8, 0.65, 0.25)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	debug_panel.add_theme_stylebox_override("panel", panel_style)
	parent.add_child(debug_panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	debug_panel.add_child(margin)

	var content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	var title = Label.new()
	title.text = "F12 DEBUG PANEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	content.add_child(create_debug_button("Add Money +100000", Callable(self, "debug_add_money")))
	content.add_child(create_debug_button("Unlock All Rooms", Callable(self, "debug_unlock_all_rooms")))
	content.add_child(create_debug_button("Unlock Next Floor", Callable(self, "debug_unlock_next_floor")))
	content.add_child(create_debug_button("Upgrade All Rooms", Callable(self, "debug_upgrade_all_rooms")))
	content.add_child(create_debug_button("Upgrade All Rooms To Next Level", Callable(self, "debug_upgrade_all_rooms_to_next_level")))
	content.add_child(create_debug_button("Generate 10 Reservations", Callable(self, "debug_generate_reservations")))
	content.add_child(create_debug_button("Auto Assign Reservations", Callable(self, "debug_auto_assign_reservations")))
	content.add_child(create_debug_button("Force Random Event", Callable(self, "debug_force_random_event")))
	content.add_child(create_debug_button("Clear All Reservations", Callable(self, "debug_clear_all_reservations")))
	content.add_child(create_debug_button("Skip 7 Days", Callable(self, "debug_skip_7_days")))
	content.add_child(create_debug_button("Skip 30 Days", Callable(self, "debug_skip_30_days")))

	var date_row = HBoxContainer.new()
	date_row.add_theme_constant_override("separation", 6)
	debug_date_input = LineEdit.new()
	debug_date_input.placeholder_text = "YYYY-MM-DD"
	debug_date_input.text = get_debug_today_iso()
	debug_date_input.custom_minimum_size = Vector2(132, 30)
	date_row.add_child(debug_date_input)
	date_row.add_child(create_debug_button("Set Date", Callable(self, "debug_set_date_from_input"), Vector2(100, 30)))
	content.add_child(date_row)

	var rating_row = HBoxContainer.new()
	rating_row.add_theme_constant_override("separation", 6)
	debug_rating_input = LineEdit.new()
	debug_rating_input.placeholder_text = "1.00-5.00"
	debug_rating_input.text = "5.00"
	debug_rating_input.custom_minimum_size = Vector2(132, 30)
	rating_row.add_child(debug_rating_input)
	rating_row.add_child(create_debug_button("Set Rating", Callable(self, "debug_set_hotel_rating"), Vector2(100, 30)))
	content.add_child(rating_row)

	var satisfaction_row = HBoxContainer.new()
	satisfaction_row.add_theme_constant_override("separation", 6)
	debug_employee_satisfaction_input = LineEdit.new()
	debug_employee_satisfaction_input.placeholder_text = "1-5"
	debug_employee_satisfaction_input.text = "3"
	debug_employee_satisfaction_input.custom_minimum_size = Vector2(132, 30)
	satisfaction_row.add_child(debug_employee_satisfaction_input)
	satisfaction_row.add_child(create_debug_button("Set Staff ☺", Callable(self, "debug_set_employee_satisfaction"), Vector2(100, 30)))
	content.add_child(satisfaction_row)

	debug_message_label = Label.new()
	debug_message_label.text = "F12 zavrie panel."
	debug_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debug_message_label.add_theme_font_size_override("font_size", 11)
	debug_message_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.72))
	content.add_child(debug_message_label)


func create_debug_button(text: String, callback: Callable, min_size = Vector2(240, 32)) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.pressed.connect(callback)
	return button


func toggle_debug_panel():
	if debug_panel == null:
		setup_debug_panel()
	if debug_panel == null:
		return
	debug_panel.visible = not debug_panel.visible
	if debug_panel.visible and debug_date_input != null:
		debug_date_input.text = get_debug_today_iso()
		debug_message("Debug panel otvorený.")


func debug_add_money():
	var finance = get_finance_manager()
	if finance != null and finance.has_method("debug_add_money"):
		finance.debug_add_money(DEBUG_MONEY_AMOUNT)
		refresh_ui_after_debug_action()
		debug_message("Pridané peniaze: +100000 €")
	else:
		debug_message("Financie debug funkcia nenájdená.")


func debug_unlock_all_rooms():
	var rooms = get_node_or_null("Izby")
	if rooms != null and rooms.has_method("debug_unlock_all_rooms"):
		var count = int(rooms.debug_unlock_all_rooms())
		refresh_ui_after_debug_action()
		debug_message("Odomknuté izby: " + str(count))
	else:
		debug_message("Izby node nenájdený.")


func debug_unlock_next_floor():
	var rooms = get_node_or_null("Izby")
	if rooms != null and rooms.has_method("debug_unlock_next_floor"):
		var count = int(rooms.debug_unlock_next_floor())
		refresh_ui_after_debug_action()
		debug_message("Odomknuté poschodie, izby: " + str(count))
	else:
		debug_message("Izby debug funkcia nenájdená.")


func debug_upgrade_all_rooms():
	var rooms = get_node_or_null("Izby")
	if rooms != null and rooms.has_method("debug_upgrade_all_unlocked_rooms_to_max_level"):
		var count = int(rooms.debug_upgrade_all_unlocked_rooms_to_max_level())
		refresh_ui_after_debug_action()
		debug_message("Upgrade všetkých odomknutých izieb, kroky: " + str(count))
	else:
		debug_message("Izby debug funkcia nenájdená.")


func debug_upgrade_all_rooms_to_next_level():
	var rooms = get_node_or_null("Izby")
	if rooms != null and rooms.has_method("debug_upgrade_all_unlocked_rooms_to_next_level"):
		var count = int(rooms.debug_upgrade_all_unlocked_rooms_to_next_level())
		refresh_ui_after_debug_action()
		debug_message("Upgrade odomknutých izieb o 1 level: " + str(count))
	else:
		debug_message("Izby debug funkcia nenájdená.")


func debug_generate_reservations():
	var reservation_source = get_node_or_null("Rezervacie/Zoznam rezervacii")
	if reservation_source != null and reservation_source.has_method("debug_generate_reservations"):
		reservation_source.debug_generate_reservations(DEBUG_RESERVATION_AMOUNT)
		refresh_ui_after_debug_action()
		debug_message("Vygenerované rezervácie: " + str(DEBUG_RESERVATION_AMOUNT))
	else:
		debug_message("Zoznam rezervácií debug funkcia nenájdená.")


func debug_auto_assign_reservations():
	var employees = get_node_or_null("Zamestnanci")
	var reservation_source = get_node_or_null("Rezervacie/Zoznam rezervacii")
	var assignment_manager = get_assignment_manager()
	if assignment_manager != null and assignment_manager.has_method("auto_assign_reservations"):
		var result = assignment_manager.auto_assign_reservations(reservation_source, employees, true)
		refresh_ui_after_debug_action()
		debug_message("Auto assign: " + str(int(result.get("assigned", 0))) + " hotové, " + str(int(result.get("partial", 0))) + " čiastočné, " + str(int(result.get("failed", 0))) + " bez izby.")
	else:
		debug_message("Priraďovanie rezervácií auto assign nenájdený.")


func debug_force_random_event():
	var events = get_events_manager()
	if events != null and events.has_method("force_debug_random_expense"):
		events.force_debug_random_expense(100.0)
		debug_message("Test event pripravený na najbližší ďalší deň.")
	else:
		debug_message("Eventy debug funkcia nenájdená.")


func debug_clear_all_reservations():
	var reservation_source = get_node_or_null("Rezervacie/Zoznam rezervacii")
	if reservation_source != null and reservation_source.has_method("debug_clear_all_reservations"):
		var removed = int(reservation_source.debug_clear_all_reservations())
		refresh_ui_after_debug_action()
		debug_message("Vymazané rezervácie: " + str(removed))
	else:
		debug_message("Zoznam rezervácií clear funkcia nenájdená.")


func debug_skip_7_days():
	debug_skip_days(7)


func debug_skip_30_days():
	debug_skip_days(30)


func debug_skip_days(days: int):
	var ui = get_ui_manager()
	if ui == null:
		debug_message("UI nenájdené.")
		return
	var processed = 0
	for i in range(max(days, 0)):
		debug_auto_assign_reservations()
		var before = Datum.get_timestamp()
		process_next_day(ui)
		if Datum.get_timestamp() == before:
			break
		processed += 1
	refresh_ui_after_debug_action()
	debug_message("Preskočené dni: " + str(processed) + "/" + str(days))


func debug_set_date_from_input():
	if debug_date_input == null:
		return
	var parsed = parse_debug_date(debug_date_input.text)
	if parsed.is_empty():
		debug_message("Neplatný dátum. Použi formát YYYY-MM-DD.")
		return
	Datum.datum = Datum.create_date(int(parsed["year"]), int(parsed["month"]), int(parsed["day"]))
	Datum.update_year_special_days()
	sync_economy_to_current_date()
	refresh_ui_after_debug_action()
	debug_message("Dátum nastavený: " + get_debug_today_iso())


func debug_set_hotel_rating():
	if debug_rating_input == null:
		return
	var value = parse_debug_float(debug_rating_input.text, 5.0)
	var ratings = get_node_or_null("Hodnotenia")
	if ratings != null and ratings.has_method("debug_set_hotel_rating"):
		ratings.debug_set_hotel_rating(value)
		recalculate_average_hotel_rating()
		refresh_ui_after_debug_action()
		debug_message("Hodnotenie hotela nastavené: " + str(clamp(value, 1.0, 5.0)))
	else:
		debug_message("Hodnotenia debug funkcia nenájdená.")


func debug_set_employee_satisfaction():
	if debug_employee_satisfaction_input == null:
		return
	var level = int(round(parse_debug_float(debug_employee_satisfaction_input.text, 3.0)))
	var employees = get_node_or_null("Zamestnanci")
	if employees != null and employees.has_method("debug_set_all_employee_satisfaction"):
		employees.debug_set_all_employee_satisfaction(level)
		refresh_ui_after_debug_action()
		debug_message("Spokojnosť zamestnancov nastavená: " + str(clamp(level, 1, 5)) + "/5")
	else:
		debug_message("Zamestnanci debug funkcia nenájdená.")


func parse_debug_float(value: String, fallback: float) -> float:
	var normalized = value.strip_edges().replace(",", ".")
	if not normalized.is_valid_float():
		return fallback
	return float(normalized)


func parse_debug_date(value: String) -> Dictionary:
	var parts = value.strip_edges().split("-")
	if parts.size() != 3:
		return {}
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return {}
	var year = int(parts[0])
	var month = int(parts[1])
	var day = int(parts[2])
	if year < 1900 or month < 1 or month > 12:
		return {}
	var days_in_month = get_days_in_month(year, month)
	if day < 1 or day > days_in_month:
		return {}
	return {"year": year, "month": month, "day": day}


func get_days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			return 29 if is_leap_year(year) else 28
	return 30


func is_leap_year(year: int) -> bool:
	return year % 400 == 0 or (year % 4 == 0 and year % 100 != 0)


func get_debug_today_iso() -> String:
	var d = Datum.get_date_dict()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


func refresh_ui_after_debug_action():
	var start = Time.get_ticks_msec()
	var ui = get_ui_manager()
	if ui == null:
		return
	var previous_perf_debug = false
	if "performance_debug_enabled" in ui:
		previous_perf_debug = bool(ui.performance_debug_enabled)
		ui.performance_debug_enabled = true
	var reservation_source = get_node_or_null("Rezervacie/Zoznam rezervacii")
	if reservation_source != null and "all_reservations" in reservation_source:
		ui.reservations = reservation_source.all_reservations
	var step = Time.get_ticks_msec()
	sync_generator_context()
	print("hotel manager perf: sync generator ", Time.get_ticks_msec() - step, " ms")
	step = Time.get_ticks_msec()
	if ui.has_method("build_calendar_model"):
		ui.build_calendar_model()
	print("hotel manager perf: build calendar model ", Time.get_ticks_msec() - step, " ms")
	step = Time.get_ticks_msec()
	if ui.has_method("refresh_finances_after_day_change"):
		ui.refresh_finances_after_day_change()
	print("hotel manager perf: refresh finances ", Time.get_ticks_msec() - step, " ms")
	step = Time.get_ticks_msec()
	if ui.has_method("refresh_all_views"):
		ui.refresh_all_views()
	print("hotel manager perf: refresh all views ", Time.get_ticks_msec() - step, " ms")
	if "performance_debug_enabled" in ui:
		ui.performance_debug_enabled = previous_perf_debug
	print("hotel manager perf: debug action total ", Time.get_ticks_msec() - start, " ms")


func get_ui_manager():
	return get_node_or_null("UI")


func get_finance_manager():
	var finance = get_node_or_null("Financie")
	if finance != null:
		return finance
	var ui = get_ui_manager()
	if ui != null and "finance_content" in ui:
		return ui.finance_content
	return null


func get_reservation_source():
	return get_node_or_null("Rezervacie/Zoznam rezervacii")


func get_generator():
	return get_node_or_null("Rezervacie/Generovanie")


func get_rooms_manager():
	return get_node_or_null("Izby")


func get_assignment_manager():
	var ui = get_ui_manager()
	if ui != null and "assignment_manager" in ui:
		return ui.assignment_manager
	return get_node_or_null("UI/PriradovanieRezervacii")


func get_ratings_manager():
	return get_node_or_null("Hodnotenia")


func get_advertisement_manager():
	return get_node_or_null("Reklama")


func get_events_manager():
	return get_node_or_null("Eventy")


func get_economy_manager():
	return get_node_or_null("Ekonomika")


func get_employees_manager():
	return get_node_or_null("Zamestnanci")


func get_departments_manager():
	return get_node_or_null("Oddelenia")


func sync_department_reservations():
	var departments = get_departments_manager()
	var reservation_source = get_reservation_source()
	if departments != null and departments.has_method("set_reservations") and reservation_source != null and "all_reservations" in reservation_source:
		departments.set_reservations(reservation_source.all_reservations)


func setup_generator_synchronization():
	var rooms = get_rooms_manager()
	if rooms != null and rooms.has_signal("rooms_changed"):
		var rooms_callable = Callable(self, "_on_generator_source_changed")
		if not rooms.rooms_changed.is_connected(rooms_callable):
			rooms.rooms_changed.connect(rooms_callable)
	var advertisement = get_advertisement_manager()
	if advertisement != null and advertisement.has_signal("advertisement_changed"):
		var advertisement_callable = Callable(self, "_on_generator_source_changed")
		if not advertisement.advertisement_changed.is_connected(advertisement_callable):
			advertisement.advertisement_changed.connect(advertisement_callable)
	var finance = get_finance_manager()
	if finance != null and finance.has_signal("rooms_changed"):
		var finance_callable = Callable(self, "_on_generator_source_changed")
		if not finance.rooms_changed.is_connected(finance_callable):
			finance.rooms_changed.connect(finance_callable)
	if finance != null and finance.has_signal("meal_settings_changed"):
		var meal_callable = Callable(self, "_on_generator_source_changed")
		if not finance.meal_settings_changed.is_connected(meal_callable):
			finance.meal_settings_changed.connect(meal_callable)
	var departments = get_departments_manager()
	if departments != null and departments.has_signal("department_upgrades_changed"):
		var departments_callable = Callable(self, "_on_generator_source_changed")
		if not departments.department_upgrades_changed.is_connected(departments_callable):
			departments.department_upgrades_changed.connect(departments_callable)
	sync_generator_context()


func _on_generator_source_changed():
	sync_generator_context()
	refresh_today_new_reservation_prices()


func refresh_today_new_reservation_prices() -> int:
	var reservation_source = get_reservation_source()
	var assignment_manager = get_assignment_manager()
	if assignment_manager != null and assignment_manager.has_method("refresh_today_new_reservation_prices"):
		return int(assignment_manager.refresh_today_new_reservation_prices(reservation_source))
	return 0


func sync_generator_context():
	sync_generator_room_offers()
	sync_generator_daily_reservation_modifiers()
	sync_generator_meal_settings()


func sync_economy_to_current_date():
	var economy = get_economy_manager()
	if economy != null and economy.has_method("sync_to_current_year"):
		economy.sync_to_current_year()


func process_economy_date_change(date: Dictionary):
	var economy = get_economy_manager()
	if economy != null and economy.has_method("process_date_change"):
		economy.process_date_change(date)


func debug_message(text: String):
	print("hotel manager debug panel: ", text)
	if debug_message_label != null:
		debug_message_label.text = text


func setup_events_manager():
	var events = get_events_manager()
	if events == null:
		push_warning("hotel manager debug: Eventy node sa nenašiel")
		return
	if events.has_method("setup"):
		events.setup({
			"hotel": self,
			"finance": get_finance_manager(),
			"employees": get_employees_manager(),
			"ratings": get_ratings_manager(),
			"rooms": get_rooms_manager(),
			"departments": get_departments_manager(),
			"reservations": get_reservation_source(),
			"advertisement": get_advertisement_manager()
		})


func process_next_day_from_ui(ui):
	process_next_day(ui)


func has_unresolved_reservations() -> bool:
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("has_unresolved_reservations"):
		return bool(reservation_source.has_unresolved_reservations(Callable(self, "is_assignment_complete")))
	return false


func get_next_day_blocking_messages() -> Array:
	sync_department_reservations()
	var messages = []
	if has_unresolved_reservations():
		messages.append("Niektoré nové rezervácie ešte nemajú priradenú izbu alebo nie sú odmietnuté.")
	var departments = get_departments_manager()
	if departments != null and departments.has_method("get_tutorial_blocking_messages"):
		var tutorial_messages = departments.get_tutorial_blocking_messages()
		if tutorial_messages is Array:
			for tutorial_message in tutorial_messages:
				messages.append(str(tutorial_message))
	if departments != null and departments.has_method("get_uncovered_workload_messages_for_date"):
		var target_date = Datum.get_timestamp() + 86400
		var employee_messages = departments.get_uncovered_workload_messages_for_date(target_date)
		if employee_messages is Array and not employee_messages.is_empty():
			messages.append("Nie sú pokryté zmeny na ďalší deň:")
			for message in employee_messages:
				messages.append("- " + str(message))
	return messages


func get_next_day_workload_blocking_messages() -> Array:
	sync_department_reservations()
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("get_uncovered_workload_messages_for_date"):
		return []
	var target_date = Datum.get_timestamp() + 86400
	return departments.get_uncovered_workload_messages_for_date(target_date)


func get_emergency_substitution_offer_for_next_day() -> Dictionary:
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("get_emergency_substitution_offer"):
		return {"can_use": false, "has_candidates": false, "missing_hours": 0.0, "available_hours": 0.0, "candidates": []}
	return departments.get_emergency_substitution_offer(Datum.get_timestamp() + 86400)


func get_external_help_hourly_cost(timestamp: int = -1) -> float:
	var target_timestamp = timestamp
	if target_timestamp < 0:
		target_timestamp = Datum.get_timestamp()
	var target_date = Time.get_datetime_dict_from_unix_time(target_timestamp)
	var target_year = int(target_date.get("year", int(Datum.get_date_dict()["year"])))
	var finance = get_finance_manager()
	var multiplier = 1.0
	if finance != null and finance.has_method("get_general_price_multiplier"):
		multiplier = float(finance.get_general_price_multiplier(target_year))
	return round_money(EXTERNAL_HELP_HOURLY_BASE_COST * multiplier)


func get_external_help_offer_for_next_day() -> Dictionary:
	var departments = get_departments_manager()
	var target_date = Datum.get_timestamp() + 86400
	if departments == null or not departments.has_method("get_uncovered_workload_details_for_date"):
		return {"can_use": false, "missing_hours": 0.0, "cost": 0.0, "hourly_cost": get_external_help_hourly_cost(target_date)}
	var details = departments.get_uncovered_workload_details_for_date(target_date)
	var missing_hours = max(float(details.get("missing_hours", 0.0)), 0.0)
	var hourly_cost = get_external_help_hourly_cost(target_date)
	return {
		"can_use": missing_hours > 0.001,
		"missing_hours": missing_hours,
		"cost": round_money(missing_hours * hourly_cost),
		"hourly_cost": hourly_cost
	}


func apply_pending_emergency_substitution() -> Dictionary:
	var target_date = pending_emergency_substitution_date
	pending_emergency_substitution_date = 0
	if target_date <= 0:
		target_date = Datum.get_timestamp() + 86400
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("apply_emergency_substitution"):
		return {"ok": false, "message": "Oddelenia nie sú dostupné."}
	return departments.apply_emergency_substitution(target_date)


func process_next_day_with_emergency_substitution(ui):
	var result = apply_pending_emergency_substitution()
	if not bool(result.get("ok", false)):
		next_day_blocked.emit(str(result.get("message", "Núdzový záskok sa nepodarilo použiť.")))
		return
	process_next_day(ui)


func apply_pending_external_help() -> Dictionary:
	var target_date = pending_external_help_date
	var hours = pending_external_help_hours
	var cost = pending_external_help_cost
	pending_external_help_date = 0
	pending_external_help_hours = 0.0
	pending_external_help_cost = 0.0
	if target_date <= 0:
		target_date = Datum.get_timestamp() + 86400
	if hours <= 0.001:
		var offer = get_external_help_offer_for_next_day()
		hours = float(offer.get("missing_hours", 0.0))
		cost = float(offer.get("cost", 0.0))
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("apply_external_help"):
		return {"ok": false, "message": "Oddelenia nie sú dostupné."}
	var result = departments.apply_external_help(target_date, hours, cost)
	if not bool(result.get("ok", false)):
		return result
	var finance = get_finance_manager()
	if finance != null and finance.has_method("add_random_expense"):
		finance.add_random_expense(cost)
	return result


func process_next_day_with_external_help(ui):
	var result = apply_pending_external_help()
	if not bool(result.get("ok", false)):
		next_day_blocked.emit(str(result.get("message", "Externú výpomoc sa nepodarilo použiť.")))
		return
	process_next_day(ui)


func is_assignment_complete(reservation: Dictionary) -> bool:
	var assignment_manager = get_assignment_manager()
	if assignment_manager != null and assignment_manager.has_method("is_assignment_complete"):
		return bool(assignment_manager.is_assignment_complete(reservation))
	return reservation.get("assigned_rooms", []).size() > 0
func remove_rejected_reservations() -> int:
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("remove_rejected_reservations"):
		return reservation_source.remove_rejected_reservations().size()
	return 0


func process_confirmed_rejections_for_date(date: int) -> Dictionary:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not reservation_source.has_method("process_confirmed_rejections_for_date"):
		return {"count": 0, "reviews": 0, "reservations": []}
	var summary = reservation_source.process_confirmed_rejections_for_date(date)
	if int(summary.get("reviews", 0)) > 0:
		recalculate_average_hotel_rating()
	return summary


func seal_today_new_reservation_prices() -> int:
	var reservation_source = get_reservation_source()
	var assignment_manager = get_assignment_manager()
	if assignment_manager != null and assignment_manager.has_method("seal_today_new_reservation_prices"):
		return int(assignment_manager.seal_today_new_reservation_prices(reservation_source))
	return 0


func remove_old_checked_out_reservations(current_date: int) -> int:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not reservation_source.has_method("remove_old_checked_out_reservations"):
		return 0
	var removed_reservations = reservation_source.remove_old_checked_out_reservations(current_date, RESERVATION_HISTORY_MONTHS)
	if removed_reservations.is_empty():
		return 0
	var ratings = get_ratings_manager()
	if ratings != null and ratings.has_method("deactivate_initial_rating"):
		ratings.deactivate_initial_rating()
	var finance = get_finance_manager()
	if finance != null and finance.has_method("archive_departed_reservations_for_finances"):
		finance.archive_departed_reservations_for_finances(removed_reservations)
	recalculate_average_hotel_rating()
	return removed_reservations.size()


func process_arrivals_for_date(date: int) -> int:
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("process_arrivals_for_date"):
		return int(reservation_source.process_arrivals_for_date(date, Callable(self, "is_assignment_complete")))
	return 0


func process_housekeeping_for_date(date: int) -> Dictionary:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("process_housekeeping_day"):
		return departments.process_housekeeping_day(date)
	return {"deferred_rooms": 0, "deferred_hours": 0.0, "rooms": []}


func process_room_technical_wear_for_night(night_date: int, current_date: int) -> Dictionary:
	var rooms = get_rooms_manager()
	if rooms == null or not rooms.has_method("apply_nightly_wear"):
		return {"worn": [], "low_rooms": [], "newly_closed_rooms": [], "assignment_cleanup": {}}
	var occupied_rooms = get_occupied_room_numbers_for_night(night_date)
	var summary = rooms.apply_nightly_wear(occupied_rooms)
	var closed_rooms = summary.get("newly_closed_rooms", [])
	if closed_rooms is Array and not closed_rooms.is_empty():
		var assignment_manager = get_assignment_manager()
		if assignment_manager != null and assignment_manager.has_method("clear_assignments_for_closed_rooms"):
			summary["assignment_cleanup"] = assignment_manager.clear_assignments_for_closed_rooms(closed_rooms, current_date)
		else:
			summary["assignment_cleanup"] = {}
	else:
		summary["assignment_cleanup"] = {}
	return summary


func process_maintenance_for_date(date: int) -> Dictionary:
	var departments = get_departments_manager()
	var rooms = get_rooms_manager()
	if departments != null and departments.has_method("process_maintenance_day"):
		return departments.process_maintenance_day(date, rooms)
	return {"maintenance_hours": 0.0, "repair_capacity": 0.0, "repair_used": 0.0, "rooms": []}


func get_room_repair_warnings_for_date(date: int) -> Array:
	var rooms = get_rooms_manager()
	if rooms != null and rooms.has_method("get_room_repair_warnings"):
		var d = Time.get_datetime_dict_from_unix_time(date)
		return rooms.get_room_repair_warnings(int(d["year"]))
	return []


func get_occupied_room_numbers_for_night(night_date: int) -> Array:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not ("all_reservations" in reservation_source):
		return []
	var occupied_rooms = []
	for reservation in reservation_source.all_reservations:
		if not (reservation is Dictionary):
			continue
		if reservation_source.has_method("is_rejected_reservation") and bool(reservation_source.is_rejected_reservation(reservation)):
			continue
		var stay = reservation.get("stay", {})
		var arrival = int(stay.get("arrival", 0))
		var departure = int(stay.get("departure", 0))
		if arrival <= night_date and night_date < departure:
			for room_number in get_reservation_assigned_room_numbers(reservation):
				if not occupied_rooms.has(int(room_number)):
					occupied_rooms.append(int(room_number))
	return occupied_rooms


func get_reservation_assigned_room_numbers(reservation: Dictionary) -> Array:
	var assignment_manager = get_assignment_manager()
	if assignment_manager != null and assignment_manager.has_method("get_assigned_room_numbers"):
		return assignment_manager.get_assigned_room_numbers(reservation)
	var result = []
	for room in reservation.get("assigned_rooms", []):
		result.append(int(room.get("number", 0)) if room is Dictionary else int(room))
	return result


func process_departures_for_date(date: int) -> Dictionary:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not reservation_source.has_method("process_departures_for_date"):
		return {"count": 0, "earned": 0.0, "reviews": 0}
	var summary = reservation_source.process_departures_for_date(date, Callable(self, "get_total_reservation_price"), Callable(self, "maybe_create_guest_review"))
	var finance = get_finance_manager()
	if finance != null and finance.has_method("record_departed_reservations"):
		finance.record_departed_reservations(summary.get("reservations", []))
	recalculate_average_hotel_rating()
	print("hotel manager debug: odubytovane dnes: ", int(summary.get("count", 0)), ", recenzie: ", int(summary.get("reviews", 0)), ", zarobene: ", float(summary.get("earned", 0.0)))
	return summary


func record_kitchen_expense_for_date(date: int) -> float:
	var finance = get_finance_manager()
	var reservation_source = get_reservation_source()
	if finance == null or reservation_source == null:
		return 0.0
	if not finance.has_method("record_kitchen_expense_for_date") or not ("all_reservations" in reservation_source):
		return 0.0
	return float(finance.record_kitchen_expense_for_date(date, reservation_source.all_reservations))


func process_daily_extras_for_date(date: int) -> Dictionary:
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("process_daily_extras"):
		return {}
	var summary = departments.process_daily_extras(date)
	var external_revenue = float(summary.get("external_revenue", 0.0))
	var finance = get_finance_manager()
	if bool(summary.get("newly_processed", false)) and external_revenue > 0.0 and finance != null and finance.has_method("add_external_revenue"):
		finance.add_external_revenue(external_revenue)
	return summary


func process_daily_events_for_date(date: int, day_context: Dictionary) -> Array:
	var events = get_events_manager()
	if events == null or not events.has_method("process_daily_events"):
		return []
	setup_events_manager()
	var generated_events = events.process_daily_events(date, day_context)
	if generated_events is Array and not generated_events.is_empty():
		print("hotel manager debug: udalosti dnes: ", generated_events.size())
	return generated_events


func process_wellness_for_date(date: int) -> Dictionary:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("process_wellness_day"):
		return departments.process_wellness_day(date)
	return {}


func get_operations_daily_effect(date: int) -> Dictionary:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("get_operations_daily_effect"):
		return departments.get_operations_daily_effect(date)
	return {
		"operations_managers": 0,
		"satisfied_operations_managers": 0,
		"profit_multiplier": 1.0,
		"review_rating_bonus": 0.0,
		"resignation_chance_multiplier": 1.0,
		"prevent_resignations": false
	}


func get_operations_review_rating_bonus(date: int) -> float:
	return float(get_operations_daily_effect(date).get("review_rating_bonus", 0.0))


func update_reservation_day_statuses(today: int):
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("update_day_statuses"):
		reservation_source.update_day_statuses(today, Callable(self, "is_assignment_complete"))


func get_total_reservation_price(reservation: Dictionary) -> float:
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("get_total_table_price"):
		return float(reservation_source.get_total_table_price(reservation))
	var prices = reservation.get("prices", {})
	var breakfast = float(prices.get("breakfast", 0.0))
	var dinner = float(prices.get("dinner", 0.0))
	var accommodation = float(prices.get("accommodation", 0.0))
	var extras = float(prices.get("extras", 0.0))
	return round_money(breakfast + dinner + accommodation + extras)


func maybe_create_guest_review(reservation: Dictionary) -> bool:
	var ratings = get_ratings_manager()
	if ratings == null or not ratings.has_method("maybe_create_guest_review"):
		return false
	var assignment_manager = get_assignment_manager()
	var has_requirements = reservation.get("requirements", []).size() > 0
	if assignment_manager != null and assignment_manager.has_method("has_specific_room_type_request"):
		has_requirements = has_requirements or bool(assignment_manager.has_specific_room_type_request(reservation))
	var requirements_fulfilled = true
	if has_requirements and assignment_manager != null and assignment_manager.has_method("reservation_requirements_fulfilled"):
		requirements_fulfilled = bool(assignment_manager.reservation_requirements_fulfilled(reservation))
	var departure_date = int(reservation.get("stay", {}).get("departure", Datum.get_timestamp()))
	var operations_bonus = get_operations_review_rating_bonus(departure_date)
	var stay_penalty = float(reservation.get("rating_penalty", 0.0))
	return bool(ratings.maybe_create_guest_review(reservation, has_requirements, requirements_fulfilled, operations_bonus - stay_penalty))
func recalculate_average_hotel_rating() -> float:
	var ratings = get_ratings_manager()
	var reservation_source = get_reservation_source()
	var reservations = reservation_source.all_reservations if reservation_source != null and "all_reservations" in reservation_source else []
	if ratings != null and ratings.has_method("recalculate_from_reservations"):
		var old_rating = float(ratings.get_average_hotel_rating()) if ratings.has_method("get_average_hotel_rating") else 1.0
		var new_rating = float(ratings.recalculate_from_reservations(reservations))
		apply_director_hotel_rating_change(old_rating, new_rating)
		return new_rating
	return 1.0


func apply_director_hotel_rating_change(old_rating: float, new_rating: float):
	var employees = get_employees_manager()
	if employees != null and employees.has_method("apply_director_hotel_rating_change"):
		employees.apply_director_hotel_rating_change(old_rating, new_rating)


func apply_director_month_profit_satisfaction(finance_month_data: Dictionary):
	var employees = get_employees_manager()
	if employees != null and employees.has_method("apply_director_month_profit_satisfaction"):
		employees.apply_director_month_profit_satisfaction(finance_month_data)


func get_average_hotel_rating() -> float:
	var ratings = get_ratings_manager()
	if ratings != null and ratings.has_method("get_average_hotel_rating"):
		return float(ratings.get_average_hotel_rating())
	return 1.0


func sync_generator_room_offers():
	var generator = get_generator()
	var rooms = get_rooms_manager()
	if generator == null or rooms == null:
		return
	if not generator.has_method("set_room_type_distribution") or not ("room_type_distribution" in generator):
		return
	var distribution = generator.room_type_distribution.duplicate(true)
	if rooms.has_method("get_generation_room_offers"):
		distribution["available_room_offers"] = rooms.get_generation_room_offers()
	if rooms.has_method("get_generation_category_distribution"):
		distribution["category_distribution"] = rooms.get_generation_category_distribution()
	generator.set_room_type_distribution(distribution)
	if generator.has_method("set_unlocked_floor_count"):
		generator.set_unlocked_floor_count(get_unlocked_floor_count())
	print("hotel manager debug: generator izby synchronizovane, ponuky: ", distribution.get("available_room_offers", []).size())


func get_unlocked_floor_count() -> int:
	var rooms = get_rooms_manager()
	var highest = 1
	if rooms != null and rooms.has_method("get_all_rooms"):
		for room in rooms.get_all_rooms():
			if bool(room.get("unlocked", false)):
				highest = max(highest, int(room.get("floor", 1)))
	return highest


func sync_generator_daily_reservation_modifiers():
	var generator = get_generator()
	if generator == null or not generator.has_method("set_daily_reservation_modifiers"):
		return
	var advertisement = get_advertisement_manager()
	var finance = get_finance_manager()
	var rooms = get_rooms_manager()
	var range_multiplier = 1.0
	if advertisement != null and advertisement.has_method("get_daily_reservation_multiplier"):
		range_multiplier = float(advertisement.get_daily_reservation_multiplier())
	elif finance != null and finance.has_method("get_daily_reservation_multiplier"):
		range_multiplier = float(finance.get_daily_reservation_multiplier())
	var price_multiplier = 1.0
	if rooms != null and rooms.has_method("get_room_price_multiplier"):
		price_multiplier = float(rooms.get_room_price_multiplier())
	var rating = get_average_hotel_rating()
	var demand_percent = calculate_reservation_demand_percent(price_multiplier, rating)
	var upgrade_bonus_percent = get_daily_reservation_upgrade_bonus_percent()
	var season_bonus_percent = get_daily_reservation_season_bonus_percent()
	generator.set_daily_reservation_modifiers(range_multiplier, demand_percent, upgrade_bonus_percent, season_bonus_percent)
	print("hotel manager debug: denný dopyt rezervácií synchronizovaný, bonus +", upgrade_bonus_percent + season_bonus_percent, ", reklama x", range_multiplier, ", cena x", price_multiplier, ", hodnotenie ", rating, ", percento ", demand_percent)


func get_daily_reservation_upgrade_bonus_percent() -> float:
	return 0.0


func get_daily_reservation_season_bonus_percent() -> float:
	var date = Datum.get_date_dict()
	var month = int(date.get("month", 1))
	if [1, 7, 8, 12].has(month):
		return 0.30
	return 0.0


func sync_generator_meal_settings():
	var generator = get_generator()
	var finance = get_finance_manager()
	if generator == null or finance == null:
		return
	if not generator.has_method("set_meal_settings") or not finance.has_method("get_meal_generation_settings"):
		return
	var settings = finance.get_meal_generation_settings()
	var departments = get_departments_manager()
	var meals_active = true
	if departments != null and departments.has_method("are_meal_departments_active"):
		meals_active = bool(departments.are_meal_departments_active())
	if not meals_active:
		for meal_id in ["breakfast", "dinner"]:
			if settings.has(meal_id) and settings[meal_id] is Dictionary:
				settings[meal_id]["enabled"] = false
	generator.set_meal_settings(settings)


func calculate_reservation_demand_percent(price_multiplier: float, rating: float) -> float:
	var value = price_multiplier * float(get_rating_demand_index(rating))
	if value <= 3.0:
		return 1.0
	if value <= 6.0:
		return 0.93
	if value <= 9.0:
		return 0.86
	if value <= 12.0:
		return 0.79
	if value <= 15.0:
		return 0.72
	if value <= 18.0:
		return 0.65
	if value <= 21.0:
		return 0.58
	if value <= 24.0:
		return 0.51
	if value <= 27.0:
		return 0.44
	if value <= 30.0:
		return 0.37
	if value <= 33.0:
		return 0.30
	if value <= 36.0:
		return 0.23
	if value <= 40.0:
		return 0.16
	if value <= 60.0:
		return 0.05
	return 0.0


func get_rating_demand_index(rating: float) -> int:
	var clamped_rating = clamp(rating, 1.0, 5.0)
	return int(round((5.0 - clamped_rating) * 10.0)) + 1


func generate_reservations_for_new_day() -> int:
	sync_generator_context()
	var reservation_source = get_reservation_source()
	var before = reservation_source.all_reservations.size() if reservation_source != null and "all_reservations" in reservation_source else 0
	if reservation_source != null and reservation_source.has_method("generate_reservations_for_today"):
		reservation_source.generate_reservations_for_today()
	var after = reservation_source.all_reservations.size() if reservation_source != null and "all_reservations" in reservation_source else before
	consume_advertisement_day_after_generation()
	return max(after - before, 0)


func consume_advertisement_day_after_generation():
	var advertisement = get_advertisement_manager()
	if advertisement != null and advertisement.has_method("consume_day"):
		advertisement.consume_day()
		return
	var finance = get_finance_manager()
	if finance != null and finance.has_method("consume_advertisement_day"):
		finance.consume_advertisement_day()


func refresh_finances_after_day_change():
	var finance = get_finance_manager()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func format_hours(value: float) -> String:
	var employees = get_employees_manager()
	if employees != null and employees.has_method("format_hours"):
		return str(employees.format_hours(value))
	var rounded = round(float(value) * 10.0) / 10.0
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func process_next_day(ui):
	var finance = get_finance_manager()
	if finance != null and finance.has_method("should_game_over_before_next_day") and bool(finance.should_game_over_before_next_day()):
		game_over_requested.emit("Hotel je v minuse a dalsi den uz nevie pokracovat.")
		return
	var blocking_messages = get_next_day_blocking_messages()
	if not blocking_messages.is_empty():
		if not has_unresolved_reservations():
			var workload_messages = get_next_day_workload_blocking_messages()
			var offer = get_emergency_substitution_offer_for_next_day()
			if not workload_messages.is_empty() and bool(offer.get("can_use", false)):
				pending_emergency_substitution_date = Datum.get_timestamp() + 86400
				var text = "\n".join(blocking_messages)
				text += "\n\nChceš použiť riaditeľa / prevádzkara na doplnenie chýbajúcich zmien?"
				text += "\nChýba: " + format_hours(float(offer.get("missing_hours", 0.0))) + " h, dostupné: " + format_hours(float(offer.get("available_hours", 0.0))) + " h."
				emergency_substitution_requested.emit(text)
				return
			if not workload_messages.is_empty():
				var external_offer = get_external_help_offer_for_next_day()
				if bool(external_offer.get("can_use", false)):
					pending_external_help_date = Datum.get_timestamp() + 86400
					pending_external_help_hours = float(external_offer.get("missing_hours", 0.0))
					pending_external_help_cost = float(external_offer.get("cost", 0.0))
					var text = "\n".join(blocking_messages)
					if not bool(offer.get("has_candidates", false)):
						text += "\n\nRiaditeľ / prevádzkar nie je k dispozícii."
					else:
						text += "\n\nRiaditeľ / prevádzkar sú k dispozícii len na " + format_hours(float(offer.get("available_hours", 0.0))) + " h, čo nestačí na všetky chýbajúce zmeny."
					text += "\nChceš zavolať na výpomoc externú firmu?"
					text += "\nCena: " + "%.2f" % pending_external_help_cost + " € (" + format_hours(pending_external_help_hours) + " h × " + "%.2f" % float(external_offer.get("hourly_cost", 0.0)) + " €/h)."
					external_help_requested.emit(text)
					return
		next_day_blocked.emit("\n".join(blocking_messages))
		return

	var sealed_reservation_prices = seal_today_new_reservation_prices()
	if sealed_reservation_prices > 0:
		print("hotel manager debug: zapečatené ceny rezervácií: ", sealed_reservation_prices)

	var removed_count = remove_rejected_reservations()
	if removed_count > 0:
		print("hotel manager debug: zmazane odmietnute rezervacie: ", removed_count)

	var old_date = Datum.get_timestamp()
	Datum.next_day()
	var new_date = Datum.get_timestamp()
	var confirmed_rejection_summary = process_confirmed_rejections_for_date(new_date)
	process_economy_date_change(Datum.get_date_dict())
	print("hotel manager debug: dalsi den ", old_date, " -> ", new_date)

	var technical_summary = process_room_technical_wear_for_night(old_date, new_date)
	sync_department_reservations()
	var operations_effect = get_operations_daily_effect(new_date)
	var employee_daily_summary = {}
	var employees_for_day = get_employees_manager()
	if employees_for_day != null and employees_for_day.has_method("evaluate_all_employee_daily_satisfaction_for_day"):
		employee_daily_summary = employees_for_day.evaluate_all_employee_daily_satisfaction_for_day(
			new_date,
			float(operations_effect.get("resignation_chance_multiplier", 1.0)),
			bool(operations_effect.get("prevent_resignations", false))
		)
	var hiring_candidates = process_hiring_searches_for_date(new_date)
	var maintenance_summary = process_maintenance_for_date(new_date)
	var room_repair_warnings = get_room_repair_warnings_for_date(new_date)
	var housekeeping_summary = process_housekeeping_for_date(new_date)
	var departure_summary = process_departures_for_date(new_date)
	var arrivals = process_arrivals_for_date(new_date)
	update_reservation_day_statuses(new_date)
	var wellness_summary = process_wellness_for_date(new_date)
	var extras_summary = process_daily_extras_for_date(new_date)
	var kitchen_expense = record_kitchen_expense_for_date(new_date)
	if arrivals > 0:
		print("hotel manager debug: ubytovane rezervacie dnes: ", arrivals)
	var old_removed_count = 0
	var month_closed = false
	if is_first_day_timestamp(new_date):
		month_closed = true
		var employees = get_employees_manager()
		if employees != null and employees.has_method("close_previous_month"):
			employees.close_previous_month(new_date)
		var sealed_finance_month = {}
		if finance != null and finance.has_method("seal_previous_month"):
			sealed_finance_month = finance.seal_previous_month(new_date)
		if not sealed_finance_month.is_empty():
			apply_director_month_profit_satisfaction(sealed_finance_month)
		if employees != null and employees.has_method("purge_employees_after_month_close"):
			employees.purge_employees_after_month_close(new_date)
		old_removed_count = remove_old_checked_out_reservations(new_date)
	if old_removed_count > 0:
		print("hotel manager debug: zmazane stare odidene rezervacie: ", old_removed_count)

	var generated_count = generate_reservations_for_new_day()
	var auto_assign_summary = auto_assign_reservations_if_reception_on_duty(new_date)
	var day_event_context = {
		"old_date": old_date,
		"new_date": new_date,
		"earned": float(departure_summary.get("earned", 0.0)),
		"departures": int(departure_summary.get("count", 0)),
		"arrivals": arrivals,
		"reviews": int(departure_summary.get("reviews", 0)),
		"confirmed_rejections": int(confirmed_rejection_summary.get("count", 0)),
		"confirmed_rejection_reviews": int(confirmed_rejection_summary.get("reviews", 0)),
		"new_reservations": generated_count,
		"auto_assigned": int(auto_assign_summary.get("assigned", 0)),
		"rejected_removed": removed_count,
		"old_removed": old_removed_count,
		"month_closed": month_closed,
		"kitchen_expense": kitchen_expense,
		"wellness": wellness_summary,
		"extras": extras_summary,
		"operations": operations_effect,
		"employee_daily": employee_daily_summary,
		"hiring_candidates": hiring_candidates,
		"room_technical": technical_summary,
		"maintenance": maintenance_summary,
		"room_repair_warnings": room_repair_warnings,
		"housekeeping_deferred_rooms": int(housekeeping_summary.get("deferred_rooms", 0)),
		"housekeeping_deferred_hours": float(housekeeping_summary.get("deferred_hours", 0.0))
	}
	var daily_events = process_daily_events_for_date(new_date, day_event_context)
	var employees_for_snapshot = get_employees_manager()
	if employees_for_snapshot != null and employees_for_snapshot.has_method("snapshot_current_month_salary_estimate"):
		employees_for_snapshot.snapshot_current_month_salary_estimate()
	refresh_finances_after_day_change()
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("print_reservation_list"):
		reservation_source.print_reservation_list()
	if ui != null:
		if reservation_source != null and "all_reservations" in reservation_source:
			ui.reservations = reservation_source.all_reservations
		if ui.has_method("build_calendar_model"):
			ui.build_calendar_model()
		if ui.has_method("refresh_all_views"):
			ui.refresh_all_views()

	var summary = {
		"old_date": old_date,
		"new_date": new_date,
		"earned": float(departure_summary.get("earned", 0.0)),
		"departures": int(departure_summary.get("count", 0)),
		"arrivals": arrivals,
		"reviews": int(departure_summary.get("reviews", 0)),
		"confirmed_rejections": int(confirmed_rejection_summary.get("count", 0)),
		"confirmed_rejection_reviews": int(confirmed_rejection_summary.get("reviews", 0)),
		"new_reservations": generated_count,
		"auto_assigned": int(auto_assign_summary.get("assigned", 0)),
		"rejected_removed": removed_count,
		"old_removed": old_removed_count,
		"month_closed": month_closed,
		"kitchen_expense": kitchen_expense,
		"wellness": wellness_summary,
		"extras": extras_summary,
		"operations": operations_effect,
		"employee_daily": employee_daily_summary,
		"hiring_candidates": hiring_candidates,
		"room_technical": technical_summary,
		"maintenance": maintenance_summary,
		"room_repair_warnings": room_repair_warnings,
		"housekeeping_deferred_rooms": int(housekeeping_summary.get("deferred_rooms", 0)),
		"housekeeping_deferred_hours": float(housekeeping_summary.get("deferred_hours", 0.0)),
		"events": daily_events
	}
	if finance != null and finance.has_method("check_bankruptcy_after_day"):
		summary["finance_notification"] = finance.check_bankruptcy_after_day()
	day_processed.emit(summary)


func process_hiring_searches_for_date(date: int) -> Array:
	var employees = get_employees_manager()
	if employees == null or not employees.has_method("process_hiring_searches_for_day"):
		return []
	return employees.process_hiring_searches_for_day(date)


func auto_assign_reservations_if_reception_on_duty(timestamp: int) -> Dictionary:
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("has_receptionist_on_duty"):
		return {"assigned": 0, "partial": 0, "failed": 0, "enabled": false}
	if not bool(departments.has_receptionist_on_duty(timestamp)):
		return {"assigned": 0, "partial": 0, "failed": 0, "enabled": false}
	var assignment_manager = get_assignment_manager()
	var reservation_source = get_reservation_source()
	var employees = get_employees_manager()
	if assignment_manager == null or not assignment_manager.has_method("auto_assign_reservations"):
		return {"assigned": 0, "partial": 0, "failed": 0, "enabled": false}
	var result = assignment_manager.auto_assign_reservations(reservation_source, employees, true)
	sync_department_reservations()
	print("hotel manager debug: recepcia auto assign, priradene: ", int(result.get("assigned", 0)))
	return result


func is_first_day_timestamp(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return int(d["day"]) == 1
