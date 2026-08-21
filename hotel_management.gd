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
var debug_autoplay_active = false
var debug_auto_assign_enabled = false
var reservation_auto_assign_mode = AUTO_ASSIGN_MODE_OFF
var reservation_auto_assign_available_previous = false
var reservation_auto_assign_ever_unlocked = false

const DEBUG_MONEY_AMOUNT = 100000.0
const DEBUG_RESERVATION_AMOUNT = 10
const DEBUG_SIMULATION_DAYS = 30
const RESERVATION_HISTORY_MONTHS = 3
const AUTO_ASSIGN_MODE_OFF = "off"
const AUTO_ASSIGN_MODE_STRICT = "strict"
const AUTO_ASSIGN_MODE_MANUAL = "manual"
const AUTO_ASSIGN_MODE_MAXIMIZE = "maximize"
const EXTERNAL_HELP_HOURLY_BASE_COST = 40.0
const PRICE_DEMAND_MULTIPLIERS = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75]
const AUTOPLAY_SHIFT_SECTIONS = ["Housekeeping", "Recepcia", "Kuchyňa", "Reštaurácia a bar", "Wellness"]
const AUTOPLAY_HALF_DAY_SECTIONS = ["Recepcia", "Reštaurácia a bar"]
const AUTOPLAY_PRIMARY_POSITIONS = {
	"Housekeeping": ["chyžná", "gazdiná"],
	"Recepcia": ["denný recepčný", "vedúci recepcie", "nočný recepčný"],
	"Kuchyňa": ["kuchár", "pomocná sila", "šéfkuchár"],
	"Reštaurácia a bar": ["čašník", "vrchný čašník", "barman"],
	"Wellness": ["pracovník wellnessu", "upratovačka wellnessu", "plavčík"]
}
const AUTOPLAY_HIRE_POSITION_BY_SECTION = {
	"Housekeeping": "chyžná",
	"Recepcia": "denný recepčný",
	"Kuchyňa": "kuchár",
	"Reštaurácia a bar": "čašník",
	"Wellness": "pracovník wellnessu"
}

var debug_panel: PanelContainer
var debug_date_input: LineEdit
var debug_rating_input: LineEdit
var debug_employee_satisfaction_input: LineEdit
var debug_auto_assign_toggle_button: Button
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
	debug_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	debug_panel.offset_left = -470
	debug_panel.offset_top = 24
	debug_panel.offset_right = -24
	debug_panel.offset_bottom = 24
	debug_panel.custom_minimum_size = Vector2(446, 0)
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
	debug_auto_assign_toggle_button = create_debug_button("Auto Assign Auto: OFF", Callable(self, "debug_toggle_auto_assign_reservations"))
	content.add_child(debug_auto_assign_toggle_button)
	content.add_child(create_debug_button("Stats", Callable(self, "debug_show_stats")))
	content.add_child(create_debug_button("Force Random Event", Callable(self, "debug_force_random_event")))
	content.add_child(create_debug_button("Clear All Reservations", Callable(self, "debug_clear_all_reservations")))
	content.add_child(create_debug_button("Simulate 1 Month", Callable(self, "debug_simulate_one_month_autoplay")))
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

	var debug_message_scroll = ScrollContainer.new()
	debug_message_scroll.custom_minimum_size = Vector2(410, 220)
	debug_message_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	debug_message_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	debug_message_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(debug_message_scroll)

	debug_message_label = Label.new()
	debug_message_label.text = "F12 zavrie panel."
	debug_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debug_message_label.custom_minimum_size = Vector2(390, 0)
	debug_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	debug_message_label.add_theme_font_size_override("font_size", 11)
	debug_message_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.72))
	debug_message_scroll.add_child(debug_message_label)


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
		refresh_reservation_auto_assign_availability(Datum.get_timestamp())
		var mode = AUTO_ASSIGN_MODE_STRICT if reservation_auto_assign_mode == AUTO_ASSIGN_MODE_OFF else reservation_auto_assign_mode
		var result = assignment_manager.auto_assign_reservations(reservation_source, employees, true, mode)
		refresh_ui_after_debug_action()
		debug_message("Auto assign: " + str(int(result.get("assigned", 0))) + " hotové, " + str(int(result.get("partial", 0))) + " čiastočné, " + str(int(result.get("failed", 0))) + " bez izby, " + str(int(result.get("rejected", 0))) + " odmietnuté.")
	else:
		debug_message("Priraďovanie rezervácií auto assign nenájdený.")


func debug_toggle_auto_assign_reservations():
	debug_auto_assign_enabled = not debug_auto_assign_enabled
	refresh_reservation_auto_assign_availability(Datum.get_timestamp())
	update_debug_auto_assign_toggle_button()
	if debug_auto_assign_enabled:
		debug_message("Auto assign rezervácií: ON")
		debug_auto_assign_reservations()
	else:
		debug_message("Auto assign rezervácií: OFF")
	if not debug_auto_assign_enabled:
		refresh_ui_after_debug_action()


func update_debug_auto_assign_toggle_button():
	if debug_auto_assign_toggle_button == null:
		return
	debug_auto_assign_toggle_button.text = "Auto Assign Auto: ON" if debug_auto_assign_enabled else "Auto Assign Auto: OFF"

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


func debug_simulate_one_month_autoplay():
	var ui = get_ui_manager()
	if ui == null:
		debug_message("UI nenájdené.")
		return
	var stats = {
		"days": 0,
		"shifts": 0,
		"hires_started": 0,
		"hires_accepted": 0,
		"rooms_unlocked": 0,
		"auto_assigned": 0,
		"auto_rejected": 0,
		"emergency_days": 0,
		"external_days": 0,
		"hire_ids": [],
		"room_unlock_skipped_low_balance": 0,
		"stopped_reason": ""
	}
	debug_message("Simulácia beží...")
	debug_autoplay_active = true
	for _day_index in range(DEBUG_SIMULATION_DAYS):
		debug_autoplay_plan_month_ahead(stats)
		debug_autoplay_accept_ready_hires(stats)
		debug_autoplay_resolve_reservations(stats)
		var progressed = debug_autoplay_process_one_day(ui, stats)
		debug_autoplay_close_ui_dialogs(ui)
		if not progressed:
			if str(stats.get("stopped_reason", "")) == "":
				stats["stopped_reason"] = "dátum sa neposunul"
			break
		stats["days"] = int(stats.get("days", 0)) + 1
		await get_tree().process_frame
	if str(stats.get("stopped_reason", "")) == "":
		debug_autoplay_plan_month_ahead(stats)
		debug_autoplay_accept_ready_hires(stats)
		debug_autoplay_resolve_reservations(stats)
	debug_autoplay_active = false
	debug_autoplay_close_ui_dialogs(ui)
	refresh_ui_after_debug_action()
	var message = "Simulácia: " + str(int(stats.get("days", 0))) + "/" + str(DEBUG_SIMULATION_DAYS) + " dní"
	message += ", zmeny +" + str(int(stats.get("shifts", 0)))
	if int(stats.get("brigadier_shifts", 0)) > 0:
		message += " (brigĂˇdnici +" + str(int(stats.get("brigadier_shifts", 0))) + ")"
	message += ", izby +" + str(int(stats.get("rooms_unlocked", 0)))
	message += ", autoassign +" + str(int(stats.get("auto_assigned", 0)))
	message += ", nábor +" + str(int(stats.get("hires_started", 0))) + "/" + str(int(stats.get("hires_accepted", 0)))
	if int(stats.get("room_unlock_skipped_low_balance", 0)) > 0:
		message += ", izby nekúpené pre zostatok " + str(int(stats.get("room_unlock_skipped_low_balance", 0)))
	if int(stats.get("emergency_days", 0)) > 0 or int(stats.get("external_days", 0)) > 0:
		message += ", záskok " + str(int(stats.get("emergency_days", 0))) + ", externá pomoc " + str(int(stats.get("external_days", 0)))
	if str(stats.get("stopped_reason", "")) != "":
		message += ". Stop: " + str(stats.get("stopped_reason", ""))
	debug_message(message)


func debug_autoplay_close_ui_dialogs(ui):
	if ui != null and ui.has_method("close_debug_autoplay_dialogs"):
		ui.close_debug_autoplay_dialogs()


func debug_autoplay_process_one_day(ui, stats: Dictionary) -> bool:
	var before = Datum.get_timestamp()
	process_next_day(ui)
	if Datum.get_timestamp() != before:
		debug_autoplay_accept_ready_hires(stats)
		return true
	var workload_messages = get_next_day_workload_blocking_messages()
	if not workload_messages.is_empty():
		var offer = get_emergency_substitution_offer_for_next_day()
		if bool(offer.get("can_use", false)):
			process_next_day_with_emergency_substitution(ui)
			if Datum.get_timestamp() != before:
				stats["emergency_days"] = int(stats.get("emergency_days", 0)) + 1
				debug_autoplay_accept_ready_hires(stats)
				return true
		var external_offer = get_external_help_offer_for_next_day()
		if bool(external_offer.get("can_use", false)):
			pending_external_help_date = before + 86400
			pending_external_help_hours = float(external_offer.get("missing_hours", 0.0))
			pending_external_help_cost = float(external_offer.get("cost", 0.0))
			process_next_day_with_external_help(ui)
			if Datum.get_timestamp() != before:
				stats["external_days"] = int(stats.get("external_days", 0)) + 1
				debug_autoplay_accept_ready_hires(stats)
				return true
	var messages = get_next_day_blocking_messages()
	stats["stopped_reason"] = "; ".join(messages) if not messages.is_empty() else "neznámy blok ďalšieho dňa"
	return false


func debug_autoplay_resolve_reservations(stats: Dictionary):
	var assignment_manager = get_assignment_manager()
	var reservation_source = get_reservation_source()
	var employees_manager = get_employees_manager()
	if assignment_manager == null or reservation_source == null or not assignment_manager.has_method("auto_assign_reservations"):
		return
	for _attempt in range(12):
		var result = assignment_manager.auto_assign_reservations(reservation_source, employees_manager, true)
		stats["auto_assigned"] = int(stats.get("auto_assigned", 0)) + int(result.get("assigned", 0))
		stats["auto_rejected"] = int(stats.get("auto_rejected", 0)) + int(result.get("rejected", 0))
		if not has_unresolved_reservations() and int(result.get("rejected", 0)) <= 0:
			break
		if int(result.get("rejected", 0)) > 0 or has_unresolved_reservations():
			if debug_autoplay_unlock_next_room(stats):
				debug_autoplay_restore_temporary_rejections()
				continue
		break
	sync_department_reservations()


func debug_autoplay_restore_temporary_rejections() -> int:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not ("all_reservations" in reservation_source):
		return 0
	var restored = 0
	for reservation in reservation_source.all_reservations:
		if not (reservation is Dictionary):
			continue
		if str(reservation.get("status", "")) != "rejected_today":
			continue
		reservation["status"] = "new"
		reservation["assigned_rooms"] = []
		restored += 1
	return restored


func debug_autoplay_unlock_next_room(stats: Dictionary) -> bool:
	var rooms_manager = get_rooms_manager()
	var finance_manager = get_finance_manager()
	if rooms_manager == null or finance_manager == null:
		return false
	if not rooms_manager.has_method("get_next_unlockable_room_number") or not finance_manager.has_method("buy_room_unlock"):
		return false
	var room_number = int(rooms_manager.get_next_unlockable_room_number())
	if room_number <= 0:
		return false
	var room_cost = float(finance_manager.get_room_unlock_cost(room_number)) if finance_manager.has_method("get_room_unlock_cost") else 0.0
	var current_balance = float(finance_manager.current_balance) if "current_balance" in finance_manager else 0.0
	if room_cost > 0.0 and current_balance <= room_cost * 5.0:
		stats["room_unlock_skipped_low_balance"] = int(stats.get("room_unlock_skipped_low_balance", 0)) + 1
		return false
	var room = {}
	if rooms_manager.has_method("get_room_by_number"):
		room = rooms_manager.get_room_by_number(room_number)
	var room_type = str(room.get("type", "double")) if room is Dictionary else "double"
	var bathroom = "bathtub" if room_number % 2 == 0 else "shower"
	var double_bed = room_type == "double" and room_number % 2 == 0
	var ok = bool(finance_manager.buy_room_unlock(room_number, bathroom, double_bed))
	if ok:
		stats["rooms_unlocked"] = int(stats.get("rooms_unlocked", 0)) + 1
	return ok


func debug_autoplay_plan_month_ahead(stats: Dictionary):
	var start = Datum.get_timestamp() + 86400
	var shift_assignment = get_shift_assignment_manager()
	if shift_assignment != null and shift_assignment.has_method("auto_assign_range"):
		var result = shift_assignment.auto_assign_range(start, DEBUG_SIMULATION_DAYS, get_finance_manager())
		stats["shifts"] = int(stats.get("shifts", 0)) + int(result.get("shifts", 0))
		stats["hires_started"] = int(stats.get("hires_started", 0)) + int(result.get("hires_started", 0))
		stats["brigadier_shifts"] = int(stats.get("brigadier_shifts", 0)) + int(result.get("brigadier_shifts", 0))
		return


func debug_autoplay_cover_workloads_for_date(timestamp: int, stats: Dictionary):
	var departments = get_departments_manager()
	if departments == null or not departments.has_method("get_uncovered_workload_details_for_date"):
		return
	var stalled_keys = []
	for _guard in range(240):
		var details = departments.get_uncovered_workload_details_for_date(timestamp)
		if float(details.get("remaining_after_substitution", 0.0)) <= 0.001:
			return
		var candidate = debug_autoplay_pick_shift_candidate(timestamp, stalled_keys)
		if candidate.is_empty():
			debug_autoplay_open_hiring_for_missing_staff(stats, timestamp)
			return
		var result = debug_autoplay_apply_shift_candidate(candidate)
		var candidate_key = str(candidate.get("key", ""))
		if bool(result.get("ok", false)):
			stats["shifts"] = int(stats.get("shifts", 0)) + 1
		else:
			stalled_keys.append(candidate_key)
			continue
		var after = departments.get_uncovered_workload_details_for_date(timestamp)
		if float(after.get("remaining_after_substitution", 0.0)) >= float(details.get("remaining_after_substitution", 0.0)) - 0.001:
			stalled_keys.append(candidate_key)


func debug_autoplay_pick_shift_candidate(timestamp: int, blocked_keys: Array) -> Dictionary:
	var employees_manager = get_employees_manager()
	var departments = get_departments_manager()
	if employees_manager == null or departments == null:
		return {}
	var best = {}
	var best_score = INF
	for section in AUTOPLAY_SHIFT_SECTIONS:
		if departments.has_method("is_department_active_on_date") and not bool(departments.is_department_active_on_date(section, timestamp)):
			continue
		for employee in employees_manager.get_employees(section):
			if not (employee is Dictionary):
				continue
			var employee_id = str(employee.get("id", ""))
			var position = str(employee.get("position", ""))
			if not AUTOPLAY_PRIMARY_POSITIONS.get(section, []).has(position):
				continue
			if employees_manager.has_method("is_brigadier_employee") and bool(employees_manager.is_brigadier_employee(section, employee_id)):
				continue
			if employees_manager.has_method("is_employee_active_on_date") and not bool(employees_manager.is_employee_active_on_date(section, employee_id, timestamp)):
				continue
			for slot in debug_autoplay_get_candidate_slots(section, position):
				var key = section + "|" + employee_id + "|" + str(timestamp) + "|" + slot
				if blocked_keys.has(key):
					continue
				if debug_autoplay_has_shift(employees_manager, section, employee_id, timestamp, slot):
					continue
				var hours = debug_autoplay_get_default_shift_hours(employees_manager, section, employee_id, slot)
				var score = debug_autoplay_get_shift_candidate_score(employees_manager, section, employee_id, timestamp, hours)
				if score < best_score:
					best_score = score
					best = {
						"section": section,
						"employee_id": employee_id,
						"position": position,
						"slot": slot,
						"hours": hours,
						"timestamp": timestamp,
						"key": key
					}
	return best


func debug_autoplay_get_candidate_slots(section: String, position: String) -> Array:
	if section == "Recepcia":
		if position == "nočný recepčný":
			var departments = get_departments_manager()
			if departments != null and departments.has_method("is_reception_night_shift_unlocked") and bool(departments.is_reception_night_shift_unlocked()):
				return ["day"]
			return []
		return ["am", "pm"]
	if section == "Reštaurácia a bar":
		return ["day"] if position == "barman" else ["am", "pm"]
	return ["day"]


func debug_autoplay_has_shift(employees_manager, section: String, employee_id: String, timestamp: int, slot: String) -> bool:
	if AUTOPLAY_HALF_DAY_SECTIONS.has(section) and employees_manager.has_method("get_shift_hours_slot"):
		return float(employees_manager.get_shift_hours_slot(section, employee_id, timestamp, slot)) > 0.0
	if employees_manager.has_method("get_shift_hours"):
		return float(employees_manager.get_shift_hours(section, employee_id, timestamp)) > 0.0
	return false


func debug_autoplay_get_default_shift_hours(employees_manager, section: String, employee_id: String, slot: String) -> float:
	if employees_manager != null and employees_manager.has_method("get_employee_default_shift_hours"):
		return float(employees_manager.get_employee_default_shift_hours(section, employee_id, slot))
	return 8.0


func debug_autoplay_get_shift_candidate_score(employees_manager, section: String, employee_id: String, timestamp: int, hours: float) -> float:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var month_hours = 0.0
	var fund = 160.0
	if employees_manager.has_method("get_employee_month_hours"):
		month_hours = float(employees_manager.get_employee_month_hours(section, employee_id, int(d["year"]), int(d["month"])))
	if employees_manager.has_method("get_employee_personal_month_fund_hours"):
		fund = max(float(employees_manager.get_employee_personal_month_fund_hours(section, employee_id, int(d["year"]), int(d["month"]))), 1.0)
	var score = month_hours - fund
	if debug_autoplay_would_trigger_overwork(employees_manager, section, employee_id, timestamp, hours):
		score += 10000.0
	return score


func debug_autoplay_would_trigger_overwork(employees_manager, section: String, employee_id: String, timestamp: int, hours: float) -> bool:
	var last_14 = hours
	var last_4 = hours
	for index in range(1, 14):
		var day_hours = float(employees_manager.get_shift_hours(section, employee_id, timestamp - index * 86400)) if employees_manager.has_method("get_shift_hours") else 0.0
		last_14 += day_hours
		if index < 4:
			last_4 += day_hours
	var consecutive = 1
	for index in range(1, 12):
		var previous_hours = float(employees_manager.get_shift_hours(section, employee_id, timestamp - index * 86400)) if employees_manager.has_method("get_shift_hours") else 0.0
		if previous_hours <= 0.0:
			break
		consecutive += 1
	return last_14 > 96.0 or last_4 > 44.0 or consecutive > 8


func debug_autoplay_apply_shift_candidate(candidate: Dictionary) -> Dictionary:
	var employees_manager = get_employees_manager()
	if employees_manager == null or not employees_manager.has_method("set_shift_hours"):
		return {"ok": false, "message": "zamestnanci nedostupní"}
	return employees_manager.set_shift_hours(
		str(candidate.get("section", "")),
		str(candidate.get("employee_id", "")),
		int(candidate.get("timestamp", 0)),
		str(candidate.get("slot", "day")),
		float(candidate.get("hours", 8.0))
	)


func debug_autoplay_open_hiring_for_missing_staff(stats: Dictionary, timestamp: int):
	var employees_manager = get_employees_manager()
	var departments = get_departments_manager()
	var finance_manager = get_finance_manager()
	if employees_manager == null or departments == null or finance_manager == null:
		return
	for section in AUTOPLAY_SHIFT_SECTIONS:
		if departments.has_method("is_department_unlocked") and not bool(departments.is_department_unlocked(section)):
			continue
		var position = str(AUTOPLAY_HIRE_POSITION_BY_SECTION.get(section, ""))
		if position == "":
			continue
		if not debug_autoplay_should_start_hiring(employees_manager, section, position, timestamp):
			continue
		if employees_manager.has_method("is_position_unlocked") and not bool(employees_manager.is_position_unlocked(section, position)):
			continue
		if employees_manager.has_method("can_hire_position") and not bool(employees_manager.can_hire_position(section, position)):
			continue
		var result = employees_manager.hire_employee(section, position, finance_manager)
		if bool(result.get("ok", false)):
			var job = result.get("job", {})
			if job is Dictionary:
				var hire_ids = stats.get("hire_ids", [])
				hire_ids.append(str(job.get("id", "")))
				stats["hire_ids"] = hire_ids
			stats["hires_started"] = int(stats.get("hires_started", 0)) + 1


func debug_autoplay_should_start_hiring(employees_manager, section: String, position: String, timestamp: int) -> bool:
	if employees_manager == null:
		return false
	if employees_manager.has_method("has_pending_hiring_search_in_position") and bool(employees_manager.has_pending_hiring_search_in_position(section, position)):
		return false
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var year = int(d["year"])
	var month = int(d["month"])
	for employee in employees_manager.get_employees(section):
		if not (employee is Dictionary):
			continue
		if str(employee.get("position", "")) != position:
			continue
		var employee_id = str(employee.get("id", ""))
		if employees_manager.has_method("is_employee_active_on_date") and not bool(employees_manager.is_employee_active_on_date(section, employee_id, timestamp)):
			continue
		var month_hours = 0.0
		var month_fund = 0.0
		if employees_manager.has_method("get_employee_month_hours"):
			month_hours = float(employees_manager.get_employee_month_hours(section, employee_id, year, month))
		if employees_manager.has_method("get_employee_personal_month_fund_hours"):
			month_fund = float(employees_manager.get_employee_personal_month_fund_hours(section, employee_id, year, month))
		if month_hours - month_fund > 20.0:
			return true
	return false


func debug_autoplay_accept_ready_hires(stats: Dictionary):
	var employees_manager = get_employees_manager()
	if employees_manager == null or not employees_manager.has_method("get_hiring_searches"):
		return
	var sections = AUTOPLAY_SHIFT_SECTIONS
	if employees_manager.has_method("get_sections"):
		sections = employees_manager.get_sections()
	for section in sections:
		for job in employees_manager.get_hiring_searches(section):
			if not (job is Dictionary):
				continue
			var job_id = str(job.get("id", ""))
			if not bool(job.get("candidate_ready", false)):
				continue
			if not employees_manager.has_method("accept_hiring_candidate"):
				continue
			var result = employees_manager.accept_hiring_candidate(job_id)
			if bool(result.get("ok", false)):
				stats["hires_accepted"] = int(stats.get("hires_accepted", 0)) + 1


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


func get_shift_assignment_manager():
	return get_node_or_null("PriradovanieZmien")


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


func debug_show_stats():
	sync_generator_daily_reservation_modifiers()
	debug_message(build_debug_stats_text())


func build_debug_stats_text() -> String:
	var lines = PackedStringArray()
	lines.append("ŠTATISTIKY HRY")
	lines.append("Dátum: " + Datum.get_date_string())
	lines.append("")
	append_debug_room_price_stats(lines)
	lines.append("")
	append_debug_reservation_pool_stats(lines)
	lines.append("")
	append_debug_room_night_stats(lines)
	lines.append("")
	append_debug_workload_stats(lines, Datum.get_timestamp())
	return "\n".join(lines)


func append_debug_room_price_stats(lines: PackedStringArray):
	var rooms = get_rooms_manager()
	lines.append("CENY IZIEB")
	if rooms == null or not rooms.has_method("get_all_rooms"):
		lines.append("- Izby node nenájdený.")
		return
	if rooms.has_method("update_room_prices"):
		rooms.update_room_prices()
	var slider_multiplier = 1.0
	if rooms.has_method("get_room_price_multiplier"):
		slider_multiplier = float(rooms.get_room_price_multiplier())
	var price_bonus_multiplier = 1.0
	var raw_bonus = rooms.get("price_bonus_multiplier")
	if raw_bonus != null:
		price_bonus_multiplier = float(raw_bonus)
	var price_bonus_flat = 0.0
	var raw_flat_bonus = rooms.get("price_bonus_flat")
	if raw_flat_bonus != null:
		price_bonus_flat = float(raw_flat_bonus)
	lines.append("slider: x" + format_debug_number(slider_multiplier, 2) + " | bonus vylepšení: +" + format_debug_number(max(price_bonus_multiplier - 1.0, 0.0) * 100.0, 2) + " % | flat: +" + format_debug_money(price_bonus_flat))
	var grouped = {}
	for room in rooms.get_all_rooms():
		if not bool(room.get("unlocked", false)):
			continue
		if rooms.has_method("is_room_closed") and bool(rooms.is_room_closed(room)):
			continue
		var room_type = str(room.get("type", "double"))
		var price = float(room.get("price_per_night", room.get("base_price_per_night", 0.0)))
		if rooms.has_method("calculate_room_price_per_night"):
			price = float(rooms.calculate_room_price_per_night(room))
		var data = grouped.get(room_type, {"min": price, "max": price, "count": 0})
		data["min"] = min(float(data.get("min", price)), price)
		data["max"] = max(float(data.get("max", price)), price)
		data["count"] = int(data.get("count", 0)) + 1
		grouped[room_type] = data
	var order = ["single", "double", "triple", "suite", "apartment"]
	for room_type in order:
		if not grouped.has(room_type):
			continue
		var data = grouped[room_type]
		var price_text = format_debug_money(float(data.get("min", 0.0)))
		if not is_equal_approx(float(data.get("min", 0.0)), float(data.get("max", 0.0))):
			price_text += " - " + format_debug_money(float(data.get("max", 0.0)))
		lines.append("- " + get_debug_room_type_label(room_type) + ": " + price_text + " (" + str(int(data.get("count", 0))) + " izieb)")
	if grouped.is_empty():
		lines.append("- Žiadne odomknuté použiteľné izby.")


func append_debug_reservation_pool_stats(lines: PackedStringArray):
	var generator = get_generator()
	lines.append("POOL REZERVÁCIÍ")
	if generator == null:
		lines.append("- Generátor nenájdený.")
		return
	var base_min = 0
	var base_max = 0
	var settings = generator.get("generation_settings")
	if settings is Dictionary:
		var daily_settings = settings.get("daily_reservations", {})
		if daily_settings is Dictionary:
			base_min = int(daily_settings.get("min", base_min))
			base_max = int(daily_settings.get("max", base_max))
	var upgrade_bonus = float(generator.get("daily_reservation_upgrade_bonus_percent")) if generator.get("daily_reservation_upgrade_bonus_percent") != null else 0.0
	var season_bonus = float(generator.get("daily_reservation_season_bonus_percent")) if generator.get("daily_reservation_season_bonus_percent") != null else 0.0
	var demand_percent = float(generator.get("daily_reservation_demand_percent")) if generator.get("daily_reservation_demand_percent") != null else 1.0
	var advertisement_multiplier = float(generator.get("daily_reservation_advertisement_multiplier")) if generator.get("daily_reservation_advertisement_multiplier") != null else 1.0
	var final_range = {}
	if generator.has_method("get_effective_daily_reservation_range"):
		final_range = generator.get_effective_daily_reservation_range()
	lines.append("base: " + str(base_min) + "-" + str(base_max))
	lines.append("bonus: +" + format_debug_number((upgrade_bonus + season_bonus) * 100.0, 2) + " % (vylepšenia +" + format_debug_number(upgrade_bonus * 100.0, 2) + " %, sezóna +" + format_debug_number(season_bonus * 100.0, 2) + " %)")
	lines.append("dopyt podľa ceny/hodnotenia: " + format_debug_number(demand_percent * 100.0, 2) + " % | reklama: x" + format_debug_number(advertisement_multiplier, 2))
	lines.append("finálny rozsah pred pickom: " + str(int(final_range.get("min", 0))) + "-" + str(int(final_range.get("max", 0))))


func append_debug_room_night_stats(lines: PackedStringArray):
	var finance = get_finance_manager()
	lines.append("VÝDAJE ZA IZBONOC")
	if finance == null:
		lines.append("- Financie node nenájdený.")
		return
	var year = int(Datum.get_date_dict().get("year", 2000))
	var variable_cost = float(finance.get_room_night_variable_cost_for_year(year)) if finance.has_method("get_room_night_variable_cost_for_year") else 0.0
	var fixed_cost = float(finance.get_room_night_fixed_cost_for_year(year)) if finance.has_method("get_room_night_fixed_cost_for_year") else 0.0
	lines.append("var: " + format_debug_money(variable_cost) + " | fix: " + format_debug_money(fixed_cost))
	lines.append("vzorec / izba: max(noci - 1, 0) × var + fix")
	lines.append("rezervácia s viacerými izbami: výsledok × počet izieb")


func append_debug_workload_stats(lines: PackedStringArray, timestamp: int):
	var departments = get_departments_manager()
	lines.append("PARAMETRE WORKLOADOV")
	if departments == null:
		lines.append("- Oddelenia node nenájdený.")
		return
	append_debug_housekeeping_workload_params(lines, departments)
	append_debug_reception_workload_params(lines, departments)
	append_debug_kitchen_workload_params(lines, departments)
	append_debug_restaurant_workload_params(lines, departments)
	append_debug_wellness_workload_params(lines, departments)
	append_debug_extras_workload_params(lines, departments)
	append_debug_operations_workload_params(lines, departments, timestamp)


func append_debug_housekeeping_workload_params(lines: PackedStringArray, departments):
	var housekeeping = departments.get_department("Housekeeping") if departments.has_method("get_department") else null
	if housekeeping == null:
		lines.append("Housekeeping: nedostupné")
		return
	var fix_hours = float(housekeeping.get_fix_hours()) if housekeeping.has_method("get_fix_hours") else get_debug_node_number(housekeeping, "BASE_FIX_HOURS", 0.0)
	var stay_hours = float(housekeeping.get_stay_room_hours()) if housekeeping.has_method("get_stay_room_hours") else get_debug_node_number(housekeeping, "STAY_HOURS", 0.0)
	var departure_hours = float(housekeeping.get_departure_room_hours()) if housekeeping.has_method("get_departure_room_hours") else get_debug_node_number(housekeeping, "DEPARTURE_HOURS", 0.0)
	var extra_floor_fix = float(housekeeping.get_extra_floor_fix_hours()) if housekeeping.has_method("get_extra_floor_fix_hours") else 0.0
	var department_fix = float(housekeeping.get_unlocked_department_fix_hours()) if housekeeping.has_method("get_unlocked_department_fix_hours") else 0.0
	var upgrade_fix = get_debug_node_number(housekeeping, "upgrade_fix_hours_bonus", 0.0)
	var base_fix = max(fix_hours - extra_floor_fix - department_fix - upgrade_fix, 0.0)
	lines.append("Housekeeping:")
	lines.append("  fix spoločné priestory: " + format_debug_hours(fix_hours))
	lines.append("  pobyt 1 izby: " + format_debug_hours(stay_hours) + " | odchod 1 izby: " + format_debug_hours(departure_hours))
	lines.append("  zložky fixu: base " + format_debug_hours(base_fix) + " + poschodia " + format_debug_hours(extra_floor_fix) + " + oddelenia " + format_debug_hours(department_fix) + " + upgrady " + format_debug_hours(upgrade_fix))


func append_debug_reception_workload_params(lines: PackedStringArray, departments):
	var reception = departments.get_department("Recepcia") if departments.has_method("get_department") else null
	if reception == null:
		lines.append("Recepcia: nedostupné")
		return
	lines.append("Recepcia:")
	lines.append("  spracovanie 1 rezervácie: " + format_debug_minutes(get_debug_node_number(reception, "reservation_admin_minutes", 0.0)))
	lines.append("  check-in 1 osoby: " + format_debug_minutes(get_debug_node_number(reception, "checkin_person_minutes", 0.0)) + " | check-out 1 osoby: " + format_debug_minutes(get_debug_node_number(reception, "checkout_person_minutes", 0.0)))
	lines.append("  denná povinná zmena pri nonstop recepcii: 6 h + 6 h | nočná: 12 h")


func append_debug_kitchen_workload_params(lines: PackedStringArray, departments):
	var kitchen = departments.get_department("Kuchyňa") if departments.has_method("get_department") else null
	if kitchen == null:
		lines.append("Kuchyňa: nedostupné")
		return
	lines.append("Kuchyňa:")
	lines.append("  kuchári: raňajky " + format_debug_minutes(get_debug_node_number(kitchen, "cook_breakfast_minutes", 0.0)) + " × R^0.9 / rýchlosť " + format_debug_number(get_debug_node_number(kitchen, "cook_breakfast_speed_coefficient", 1.0), 2))
	lines.append("  kuchári: večere " + format_debug_minutes(get_debug_node_number(kitchen, "cook_dinner_minutes", 0.0)) + " × V^0.9 / rýchlosť " + format_debug_number(get_debug_node_number(kitchen, "cook_dinner_speed_coefficient", 1.0), 2))
	lines.append("  pomocná sila: raňajky " + format_debug_minutes(get_debug_node_number(kitchen, "helper_breakfast_minutes", 0.0)) + " × R^0.9 / rýchlosť " + format_debug_number(get_debug_node_number(kitchen, "helper_breakfast_speed_coefficient", 1.0), 2))
	lines.append("  pomocná sila: večere " + format_debug_minutes(get_debug_node_number(kitchen, "helper_dinner_minutes", 0.0)) + " × V^0.9 / rýchlosť " + format_debug_number(get_debug_node_number(kitchen, "helper_dinner_speed_coefficient", 1.0), 2))


func append_debug_restaurant_workload_params(lines: PackedStringArray, departments):
	var restaurant = departments.get_department("Reštaurácia a bar") if departments.has_method("get_department") else null
	if restaurant == null:
		lines.append("Reštaurácia a bar: nedostupné")
		return
	lines.append("Reštaurácia a bar:")
	lines.append("  čašníci: raňajky " + format_debug_minutes(get_debug_node_number(restaurant, "waiter_breakfast_minutes", 0.0)) + " / porcia")
	lines.append("  čašníci: večere " + format_debug_minutes(get_debug_node_number(restaurant, "waiter_dinner_minutes", 0.0)) + " / porcia")


func append_debug_wellness_workload_params(lines: PackedStringArray, departments):
	var wellness = departments.get_department("Wellness") if departments.has_method("get_department") else null
	if wellness == null:
		lines.append("Wellness: nedostupné")
		return
	lines.append("Wellness:")
	lines.append("  šanca návštevy ubytovaného hosťa: " + format_debug_number(get_debug_node_number(wellness, "hotel_guest_chance", 0.0) * 100.0, 2) + " %")
	lines.append("  obsluha 1 hosťa: " + format_debug_minutes(get_debug_node_number(wellness, "service_minutes_per_guest", 0.0)))
	lines.append("  upratovanie: fix " + format_debug_hours(get_debug_node_number(wellness, "cleaning_fix_hours", 0.0)) + " + " + format_debug_minutes(get_debug_node_number(wellness, "cleaning_minutes_per_guest", 0.0)) + " / hosť")
	lines.append("  externí hostia pool: " + str(int(get_debug_node_number(wellness, "external_guest_min", 0.0))) + "-" + str(int(get_debug_node_number(wellness, "external_guest_max", 0.0))))


func append_debug_extras_workload_params(lines: PackedStringArray, departments):
	var extras = departments.get_extras_manager() if departments.has_method("get_extras_manager") else null
	if extras == null:
		lines.append("Extras/bar/masáže: nedostupné")
		return
	lines.append("Extras:")
	lines.append("  bar kapacita: " + format_debug_number(get_debug_node_number(extras, "bar_guests_per_hour", 0.0), 2) + " hostí / h | šanca hotelového hosťa: " + format_debug_number(get_debug_node_number(extras, "bar_hotel_guest_chance", 0.0) * 100.0, 2) + " %")
	lines.append("  drink: " + format_debug_money(get_debug_node_number(extras, "bar_drink_min_price", 0.0)) + "-" + format_debug_money(get_debug_node_number(extras, "bar_drink_max_price", 0.0)) + " | krok " + format_debug_money(get_debug_node_number(extras, "bar_drink_price_step", 0.0)))
	lines.append("  externí bar hostia pool: " + str(int(get_debug_node_number(extras, "bar_external_guest_min", 0.0))) + "-" + str(int(get_debug_node_number(extras, "bar_external_guest_max", 0.0))))
	lines.append("  masáže: šanca " + format_debug_number(get_debug_node_number(extras, "massage_guest_chance", 0.0) * 100.0, 2) + " % | masérne " + str(int(get_debug_node_number(extras, "massage_room_count", 0.0))))


func append_debug_operations_workload_params(lines: PackedStringArray, departments, timestamp: int):
	var operations = departments.get_department("Prevádzka a údržba") if departments.has_method("get_department") else null
	if operations == null:
		lines.append("Prevádzka a údržba: nedostupné")
		return
	if operations.has_method("get_maintenance_effect"):
		var maintenance = operations.get_maintenance_effect(timestamp)
		lines.append("Prevádzka a údržba:")
		lines.append("  údržbár: " + format_debug_number(float(maintenance.get("repair_points_per_hour", 0.0)), 2) + " technických bodov / h")
		lines.append("  energia multiplier pri údržbárovi: x" + format_debug_number(float(maintenance.get("energy_multiplier", 1.0)), 2))


func format_debug_money(value: float) -> String:
	return format_debug_number(round(value * 100.0) / 100.0, 2) + " €"


func format_debug_hours(value: float) -> String:
	return format_debug_number(round(value * 10.0) / 10.0, 1) + " h"


func format_debug_minutes(value: float) -> String:
	return format_debug_number(round(value * 10.0) / 10.0, 1) + " min"


func format_debug_number(value: float, decimals: int = 2) -> String:
	if decimals <= 0:
		return str(int(round(value)))
	if decimals == 1:
		return "%.1f" % value
	return "%.2f" % value


func get_debug_node_number(source, key: String, fallback: float = 0.0) -> float:
	if source == null:
		return fallback
	var value = source.get(key)
	if value == null:
		return fallback
	return float(value)


func get_debug_room_type_label(room_type: String) -> String:
	match room_type:
		"single":
			return "1L"
		"double":
			return "2L"
		"triple":
			return "3L"
		"suite":
			return "Suite"
		"apartment":
			return "Apartmán"
	return room_type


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


func is_next_week_button_unlocked() -> bool:
	var departments = get_departments_manager()
	return departments != null and departments.has_method("is_department_unlocked") and bool(departments.is_department_unlocked("Recepcia"))


func get_next_week_availability_message() -> String:
	if not is_next_week_button_unlocked():
		return ""
	return get_next_week_blocking_message()


func get_next_week_blocking_message() -> String:
	if not is_next_week_button_unlocked():
		return "Dalsi tyzden sa odomkne po zakupeni recepcie."
	var technical_arrival_messages = get_technical_arrival_blocking_messages_for_range(Datum.get_timestamp() + 86400, 7)
	if not technical_arrival_messages.is_empty():
		return "Neda sa preskocit 7 dni, niektore prichody su na izbe s technickym stavom 0/100:\n" + "\n".join(PackedStringArray(technical_arrival_messages))
	if not is_next_week_button_unlocked():
		return "Ďalší týždeň sa odomkne po zakúpení recepcie."
	if has_unresolved_reservations():
		return "Najprv vyrieš dnešné nepriradené rezervácie."
	var departments = get_departments_manager()
	if departments == null:
		return "Oddelenia nie sú dostupné."
	var lines = []
	var start = Datum.get_timestamp() + 86400
	for index in range(7):
		var timestamp = start + index * 86400
		var day_messages = []
		if departments.has_method("get_uncovered_workload_messages_for_date"):
			var workload_messages = departments.get_uncovered_workload_messages_for_date(timestamp)
			if workload_messages is Array:
				for workload_message in workload_messages:
					var message_text = str(workload_message)
					if debug_auto_assign_enabled and message_text.begins_with("Recepcia"):
						continue
					day_messages.append(message_text)
		if not day_messages.is_empty():
			lines.append(format_short_date(timestamp) + ": " + "; ".join(PackedStringArray(day_messages)))
	if lines.is_empty():
		return ""
	return "Nedá sa preskočiť 7 dní, niektoré zmeny nie sú pokryté:\n" + "\n".join(PackedStringArray(lines))


func process_next_week(ui):
	var blocking_message = get_next_week_blocking_message()
	if blocking_message != "":
		next_day_blocked.emit(blocking_message)
		return
	var summaries = []
	var processed = 0
	var stopped_on_problem = false
	var stop_message = ""
	var deferred_reservation_count = 0
	for index in range(7):
		var before = Datum.get_timestamp()
		var summary = process_next_day(ui, false, true, true)
		if Datum.get_timestamp() == before:
			stopped_on_problem = true
			stop_message = get_current_next_day_blocking_message()
			break
		if summary is Dictionary and not summary.is_empty():
			deferred_reservation_count += int(summary.get("deferred_new_reservations", 0))
			summaries.append(summary)
		processed += 1

	if processed > 0:
		var generated_count = generate_deferred_reservations_for_current_day(deferred_reservation_count)
		var auto_assign_summary = auto_assign_reservations_if_reception_on_duty(Datum.get_timestamp())
		if not summaries.is_empty():
			var last_summary = summaries[summaries.size() - 1]
			last_summary["new_reservations"] = generated_count
			last_summary["auto_assigned"] = int(last_summary.get("auto_assigned", 0)) + int(auto_assign_summary.get("assigned", 0))
			last_summary["auto_assign_rejected"] = int(last_summary.get("auto_assign_rejected", 0)) + int(auto_assign_summary.get("rejected", 0))
			summaries[summaries.size() - 1] = last_summary
		refresh_ui_after_deferred_week_generation(ui)
		var week_summary = build_week_summary(summaries)
		week_summary["week_processed_days"] = processed
		if stopped_on_problem and stop_message != "":
			week_summary["week_stop_message"] = stop_message
		if not debug_autoplay_active:
			day_processed.emit(week_summary)
	elif stopped_on_problem and stop_message != "":
		next_day_blocked.emit(stop_message)


func refresh_ui_after_deferred_week_generation(ui):
	sync_department_reservations()
	var reservation_source = get_reservation_source()
	if ui != null:
		if reservation_source != null and "all_reservations" in reservation_source:
			ui.reservations = reservation_source.all_reservations
		if ui.has_method("build_calendar_model"):
			ui.build_calendar_model()
		if ui.has_method("refresh_active_view"):
			ui.refresh_active_view()
		elif ui.has_method("refresh_all_views"):
			ui.refresh_all_views()


func get_current_next_day_blocking_message() -> String:
	var messages = get_next_day_blocking_messages(true)
	if messages.is_empty():
		return "Ďalší týždeň sa zastavil, ďalší deň neprešiel."
	return "\n".join(PackedStringArray(messages))

func build_week_summary(summaries: Array) -> Dictionary:
	if summaries.is_empty():
		return {}
	var first = summaries[0]
	var last = summaries[summaries.size() - 1]
	var result = {
		"old_date": int(first.get("old_date", Datum.get_timestamp())),
		"new_date": int(last.get("new_date", Datum.get_timestamp())),
		"earned": 0.0,
		"departures": 0,
		"arrivals": 0,
		"reviews": 0,
		"confirmed_rejections": 0,
		"confirmed_rejection_reviews": 0,
		"new_reservations": 0,
		"auto_assigned": 0,
		"rejected_removed": 0,
		"old_removed": 0,
		"month_closed": false,
		"kitchen_expense": 0.0,
		"hiring_candidates": [],
		"events": [],
		"room_repair_warnings": [],
		"housekeeping_deferred_rooms": int(last.get("housekeeping_deferred_rooms", 0)),
		"housekeeping_deferred_hours": float(last.get("housekeeping_deferred_hours", 0.0))
	}
	var finance_notification = {}
	var repair_warning_rooms = []
	for summary in summaries:
		result["earned"] = float(result["earned"]) + float(summary.get("earned", 0.0))
		for key in ["departures", "arrivals", "reviews", "confirmed_rejections", "confirmed_rejection_reviews", "new_reservations", "auto_assigned", "rejected_removed", "old_removed"]:
			result[key] = int(result[key]) + int(summary.get(key, 0))
		result["month_closed"] = bool(result["month_closed"]) or bool(summary.get("month_closed", false))
		result["kitchen_expense"] = float(result["kitchen_expense"]) + float(summary.get("kitchen_expense", 0.0))
		var candidates = summary.get("hiring_candidates", [])
		if candidates is Array:
			for candidate in candidates:
				result["hiring_candidates"].append(candidate)
		var day_events = summary.get("events", [])
		if day_events is Array:
			for event in day_events:
				result["events"].append(event)
		var repair_warnings = summary.get("room_repair_warnings", [])
		if repair_warnings is Array:
			for warning in repair_warnings:
				if not (warning is Dictionary):
					continue
				var room_number = int(warning.get("room", 0))
				if room_number <= 0 or repair_warning_rooms.has(room_number):
					continue
				repair_warning_rooms.append(room_number)
				result["room_repair_warnings"].append(warning)
		if summary.has("finance_notification") and summary["finance_notification"] is Dictionary and not summary["finance_notification"].is_empty():
			finance_notification = summary["finance_notification"]
	if not finance_notification.is_empty():
		result["finance_notification"] = finance_notification
	return result


func format_short_date(timestamp: int) -> String:
	var date = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%02d.%02d.%04d" % [int(date.get("day", 1)), int(date.get("month", 1)), int(date.get("year", 2000))]

func has_unresolved_reservations() -> bool:
	var reservation_source = get_reservation_source()
	if reservation_source != null and reservation_source.has_method("has_unresolved_reservations"):
		return bool(reservation_source.has_unresolved_reservations(Callable(self, "is_assignment_complete")))
	return false


func get_next_day_blocking_messages(ignore_unresolved_reservations := false) -> Array:
	sync_department_reservations()
	var messages = []
	for technical_message in get_technical_arrival_blocking_messages_for_date(Datum.get_timestamp() + 86400):
		messages.append(technical_message)
	if not ignore_unresolved_reservations and has_unresolved_reservations():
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


func get_technical_arrival_blocking_messages_for_range(start_date: int, day_count: int) -> Array:
	var messages = []
	for index in range(max(day_count, 0)):
		var timestamp = start_date + index * 86400
		for message in get_technical_arrival_blocking_messages_for_date(timestamp):
			messages.append(format_short_date(timestamp) + ": " + str(message))
	return messages


func get_technical_arrival_blocking_messages_for_date(timestamp: int) -> Array:
	var reservation_source = get_reservation_source()
	if reservation_source == null or not ("all_reservations" in reservation_source):
		return []
	var rooms = get_rooms_manager()
	if rooms == null or not rooms.has_method("get_room_technical_condition"):
		return []
	var messages = []
	for reservation in reservation_source.all_reservations:
		if not (reservation is Dictionary):
			continue
		if reservation_source.has_method("is_rejected_reservation") and bool(reservation_source.is_rejected_reservation(reservation)):
			continue
		var stay = reservation.get("stay", {})
		if int(stay.get("arrival", 0)) != timestamp:
			continue
		var broken_rooms = []
		for room_number in get_reservation_assigned_room_numbers(reservation):
			if is_room_unusable_for_arrival_on_date(int(room_number), timestamp):
				broken_rooms.append(int(room_number))
		if broken_rooms.is_empty():
			continue
		messages.append("Rezervacia #" + str(int(reservation.get("id", -1))) + " (" + get_reservation_guest_name(reservation) + ") ma prichod na izbu s technickym stavom 0/100: " + join_ints(broken_rooms) + ". Presun izbu, zrus rezervaciu alebo izbu oprav.")
	return messages


func is_room_unusable_for_arrival_on_date(room_number: int, arrival_date: int) -> bool:
	var rooms = get_rooms_manager()
	if rooms == null or not rooms.has_method("get_room_technical_condition"):
		return false
	var condition = float(rooms.get_room_technical_condition(room_number))
	if condition <= 0.0:
		return true
	var tomorrow = Datum.get_timestamp() + 86400
	if arrival_date != tomorrow:
		return false
	if condition > 1.0:
		return false
	return get_occupied_room_numbers_for_night(Datum.get_timestamp()).has(room_number)


func get_reservation_guest_name(reservation: Dictionary) -> String:
	var guest = reservation.get("guest", {})
	if guest is Dictionary:
		var first_name = str(guest.get("first_name", "")).strip_edges()
		var last_name = str(guest.get("last_name", "")).strip_edges()
		var full_name = (first_name + " " + last_name).strip_edges()
		if full_name != "":
			return full_name
	return "host"


func join_ints(values: Array) -> String:
	var parts = PackedStringArray()
	for value in values:
		parts.append(str(int(value)))
	return ", ".join(parts)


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
		finance.add_random_expense(cost, "Externá výpomoc")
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


func is_assignment_complete_and_clean_for_current_stay(reservation: Dictionary) -> bool:
	if not is_assignment_complete(reservation):
		return false
	var today = Datum.get_timestamp()
	var stay = reservation.get("stay", {})
	var arrival = int(stay.get("arrival", 0))
	var departure = int(stay.get("departure", 0))
	if not (arrival <= today and today < departure):
		return true
	var dirty_rooms = get_dirty_room_numbers()
	if dirty_rooms.is_empty():
		return true
	for room_number in get_reservation_assigned_room_numbers(reservation):
		if dirty_rooms.has(int(room_number)):
			return false
	return true


func get_dirty_room_numbers() -> Array:
	var departments = get_departments_manager()
	if departments != null and departments.has_method("get_dirty_room_numbers"):
		return departments.get_dirty_room_numbers()
	return []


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
		return int(reservation_source.process_arrivals_for_date(date, Callable(self, "is_assignment_complete_and_clean_for_current_stay")))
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
	if not finance.has_method("record_kitchen_expense_for_date"):
		return 0.0
	var source_reservations = []
	if reservation_source.has_method("get_meal_candidate_reservations_for_date"):
		source_reservations = reservation_source.get_meal_candidate_reservations_for_date(date)
	elif "all_reservations" in reservation_source:
		source_reservations = reservation_source.all_reservations
	else:
		return 0.0
	return float(finance.record_kitchen_expense_for_date(date, source_reservations))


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
		reservation_source.update_day_statuses(today, Callable(self, "is_assignment_complete_and_clean_for_current_stay"))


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
	var room_detailing_bonus = float(reservation.get("room_detailing_rating_bonus", 0.0))
	var room_detailing_chance_bonus = float(reservation.get("room_detailing_review_chance_bonus", 0.0))
	return bool(ratings.maybe_create_guest_review(reservation, has_requirements, requirements_fulfilled, operations_bonus - stay_penalty + room_detailing_bonus, room_detailing_chance_bonus))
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
	generator.set_room_type_distribution(distribution, true)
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
	var departments = get_departments_manager()
	if departments != null and departments.has_method("get_daily_reservation_bonus_percent"):
		return float(departments.get_daily_reservation_bonus_percent())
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


func defer_reservation_generation_for_new_day() -> int:
	sync_generator_context()
	var reservation_source = get_reservation_source()
	var count = 0
	if reservation_source != null and reservation_source.has_method("calculate_daily_reservation_count_for_today"):
		count = int(reservation_source.calculate_daily_reservation_count_for_today())
	consume_advertisement_day_after_generation()
	return max(count, 0)


func generate_deferred_reservations_for_current_day(amount: int) -> int:
	if amount <= 0:
		var reservation_source = get_reservation_source()
		if reservation_source != null and "today_new_reservations" in reservation_source:
			reservation_source.today_new_reservations.clear()
		return 0
	sync_generator_context()
	var reservation_source = get_reservation_source()
	if reservation_source == null or not reservation_source.has_method("generate_reservations_for_today_amount"):
		return 0
	return int(reservation_source.generate_reservations_for_today_amount(amount))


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


func process_next_day(ui, emit_summary := true, ignore_unresolved_reservations := false, defer_reservation_generation := false):
	var finance = get_finance_manager()
	if finance != null and finance.has_method("should_game_over_before_next_day") and bool(finance.should_game_over_before_next_day()):
		if emit_summary and not debug_autoplay_active:
			game_over_requested.emit("Hotel je v minuse a dalsi den uz nevie pokracovat.")
		return {}
	var blocking_messages = get_next_day_blocking_messages(ignore_unresolved_reservations)
	if not blocking_messages.is_empty():
		if ignore_unresolved_reservations or not has_unresolved_reservations():
			var workload_messages = get_next_day_workload_blocking_messages()
			var offer = get_emergency_substitution_offer_for_next_day()
			if not workload_messages.is_empty() and bool(offer.get("can_use", false)):
				pending_emergency_substitution_date = Datum.get_timestamp() + 86400
				var text = "\n".join(blocking_messages)
				text += "\n\nChceš použiť riaditeľa / prevádzkara na doplnenie chýbajúcich zmien?"
				text += "\nChýba: " + format_hours(float(offer.get("missing_hours", 0.0))) + " h, dostupné: " + format_hours(float(offer.get("available_hours", 0.0))) + " h."
				if emit_summary and not debug_autoplay_active:
					emergency_substitution_requested.emit(text)
				return {}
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
					if emit_summary and not debug_autoplay_active:
						external_help_requested.emit(text)
					return {}
		if emit_summary and not debug_autoplay_active:
			next_day_blocked.emit("\n".join(blocking_messages))
		return {}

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

	sync_generator_daily_reservation_modifiers()
	var generated_count = 0
	var deferred_generated_count = 0
	if defer_reservation_generation:
		deferred_generated_count = defer_reservation_generation_for_new_day()
	else:
		generated_count = generate_reservations_for_new_day()
	var auto_assign_summary = {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": false}
	if not defer_reservation_generation:
		auto_assign_summary = auto_assign_reservations_if_reception_on_duty(new_date)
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
		"deferred_new_reservations": deferred_generated_count,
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
	if reservation_source != null and reservation_source.has_method("print_reservation_list") and not debug_autoplay_active:
		reservation_source.print_reservation_list()
	if ui != null:
		if reservation_source != null and "all_reservations" in reservation_source:
			ui.reservations = reservation_source.all_reservations
		if ui.has_method("build_calendar_model"):
			ui.build_calendar_model()
		if ui.has_method("refresh_active_view"):
			ui.refresh_active_view()
		elif ui.has_method("refresh_all_views"):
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
		"deferred_new_reservations": deferred_generated_count,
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
	if emit_summary and not debug_autoplay_active:
		day_processed.emit(summary)
	return summary


func process_hiring_searches_for_date(date: int) -> Array:
	var employees = get_employees_manager()
	if employees == null or not employees.has_method("process_hiring_searches_for_day"):
		return []
	return employees.process_hiring_searches_for_day(date)


func get_reservation_auto_assign_state(timestamp: int = -1) -> Dictionary:
	var target_timestamp = Datum.get_timestamp() if timestamp < 0 else timestamp
	var available = refresh_reservation_auto_assign_availability(target_timestamp)
	var unlocked = has_reservation_auto_assign_been_unlocked()
	return {
		"available": available,
		"unlocked": unlocked,
		"mode": reservation_auto_assign_mode,
		"debug_enabled": debug_auto_assign_enabled
	}


func set_reservation_auto_assign_mode(mode: String) -> Dictionary:
	var available = refresh_reservation_auto_assign_availability(Datum.get_timestamp())
	if not available:
		reservation_auto_assign_mode = AUTO_ASSIGN_MODE_OFF
	else:
		reservation_auto_assign_mode = normalize_reservation_auto_assign_mode(mode)
	return get_reservation_auto_assign_state(Datum.get_timestamp())


func refresh_reservation_auto_assign_availability(timestamp: int) -> bool:
	var available = is_reservation_auto_assign_available(timestamp)
	if available:
		reservation_auto_assign_ever_unlocked = true
	if available and not reservation_auto_assign_available_previous and reservation_auto_assign_mode == AUTO_ASSIGN_MODE_OFF:
		reservation_auto_assign_mode = AUTO_ASSIGN_MODE_STRICT
	elif not available:
		reservation_auto_assign_mode = AUTO_ASSIGN_MODE_OFF
	reservation_auto_assign_available_previous = available
	return available


func has_reservation_auto_assign_been_unlocked() -> bool:
	if reservation_auto_assign_ever_unlocked or debug_auto_assign_enabled:
		reservation_auto_assign_ever_unlocked = true
		return true
	var employees = get_employees_manager()
	if employees != null:
		if employees.has_method("can_auto_assign_reservations") and bool(employees.can_auto_assign_reservations()):
			reservation_auto_assign_ever_unlocked = true
			return true
		if employees.has_method("get_employees"):
			for employee in employees.get_employees("Recepcia"):
				if not (employee is Dictionary):
					continue
				if bool(employee.get("hiring_pending", false)):
					continue
				var employee_id = str(employee.get("id", ""))
				if employee_id != "" and employees.has_method("is_employee_active_on_date") and not bool(employees.is_employee_active_on_date("Recepcia", employee_id, Datum.get_timestamp())):
					continue
				if not bool(employee.get("resigned", false)):
					reservation_auto_assign_ever_unlocked = true
					return true
	return false


func is_reservation_auto_assign_available(timestamp: int) -> bool:
	if debug_auto_assign_enabled:
		return true
	var departments = get_departments_manager()
	if departments != null and departments.has_method("has_receptionist_on_duty"):
		return bool(departments.has_receptionist_on_duty(timestamp))
	return false


func normalize_reservation_auto_assign_mode(mode: String) -> String:
	if [AUTO_ASSIGN_MODE_OFF, AUTO_ASSIGN_MODE_STRICT, AUTO_ASSIGN_MODE_MANUAL, AUTO_ASSIGN_MODE_MAXIMIZE].has(mode):
		return mode
	return AUTO_ASSIGN_MODE_STRICT


func auto_assign_reservations_if_reception_on_duty(timestamp: int) -> Dictionary:
	var departments = get_departments_manager()
	var receptionist_on_duty = false
	if departments != null and departments.has_method("has_receptionist_on_duty"):
		receptionist_on_duty = bool(departments.has_receptionist_on_duty(timestamp))
	var available = refresh_reservation_auto_assign_availability(timestamp)
	if not available or reservation_auto_assign_mode == AUTO_ASSIGN_MODE_OFF:
		return {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": false}
	var assignment_manager = get_assignment_manager()
	var reservation_source = get_reservation_source()
	var employees = get_employees_manager()
	if assignment_manager == null or not assignment_manager.has_method("auto_assign_reservations"):
		return {"assigned": 0, "partial": 0, "failed": 0, "rejected": 0, "enabled": false}
	var result = assignment_manager.auto_assign_reservations(reservation_source, employees, true, reservation_auto_assign_mode)
	sync_department_reservations()
	var source = "debug auto assign" if debug_auto_assign_enabled and not receptionist_on_duty else "recepcia auto assign"
	print("hotel manager debug: ", source, ", rezim: ", reservation_auto_assign_mode, ", priradene: ", int(result.get("assigned", 0)), ", odmietnute: ", int(result.get("rejected", 0)))
	return result

func is_first_day_timestamp(timestamp: int) -> bool:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return int(d["day"]) == 1
