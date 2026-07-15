extends Node

var ui


func setup(owner):
	ui = owner
	setup_next_day_button()
	setup_bottom_nav_buttons()
	connect_buttons()


func setup_next_day_button():
	var button: Button = ui.next_day_button
	var row = button.get_parent()
	ui.next_day_overlay = row
	var stack = row.get_node_or_null("NextDayStack")
	if stack == null:
		stack = VBoxContainer.new()
		stack.name = "NextDayStack"
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", 3)
		row.remove_child(button)
		row.add_child(stack)
		stack.add_child(button)
	elif button.get_parent() != stack:
		button.get_parent().remove_child(button)
		stack.add_child(button)

	var week_button = stack.get_node_or_null("NextWeekButton")
	if week_button == null:
		week_button = Button.new()
		week_button.name = "NextWeekButton"
		stack.add_child(week_button)
	ui.next_week_button = week_button

	button.text = "ĎALŠÍ DEŇ"
	week_button.text = "ĎALŠÍ TÝŽDEŇ"
	for styled_button in [button, week_button]:
		styled_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		styled_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		styled_button.add_theme_color_override("font_color", Color.WHITE)
		styled_button.add_theme_color_override("font_hover_color", Color.WHITE)
		styled_button.add_theme_color_override("font_focus_color", Color.WHITE)
		styled_button.add_theme_color_override("font_pressed_color", Color.WHITE)
		ui.apply_button_style(styled_button, Color(0.22, 0.10, 0.04), 12)
	update_next_week_button_state()
	ui.position_next_day_button_overlay()


func update_next_week_button_state():
	if ui == null or ui.next_day_button == null:
		return
	var week_button: Button = ui.next_week_button
	var day_button: Button = ui.next_day_button
	var unlocked = false
	var available_message = ""
	if ui.hotel_manager != null:
		if ui.hotel_manager.has_method("is_next_week_button_unlocked"):
			unlocked = bool(ui.hotel_manager.is_next_week_button_unlocked())
		if unlocked and ui.hotel_manager.has_method("get_next_week_availability_message"):
			available_message = str(ui.hotel_manager.get_next_week_availability_message())
	if week_button != null:
		week_button.visible = unlocked
		week_button.disabled = not unlocked
		week_button.tooltip_text = available_message
		week_button.custom_minimum_size = Vector2(ui.GLOBAL_STATUS_WIDTH, 34)
		week_button.add_theme_font_size_override("font_size", 15)
	var day_height = ui.NEXT_DAY_BUTTON_HEIGHT
	if unlocked:
		day_height = 41
		day_button.add_theme_font_size_override("font_size", 19)
	else:
		day_button.add_theme_font_size_override("font_size", 24)
	day_button.custom_minimum_size = Vector2(ui.GLOBAL_STATUS_WIDTH, day_height)


func setup_bottom_nav_buttons():
	ui.bottom_nav.add_theme_constant_override("separation", 2)
	ui.bottom_nav.custom_minimum_size = Vector2(0, 76)
	style_nav_button(ui.calendar_button, "📅\nKALENDÁR")
	style_nav_button(ui.reservations_button, "🛏️\nREZERVÁCIE")
	style_nav_button(ui.employees_button, "👥\nODDELENIA")
	style_nav_button(ui.finance_button, "📈\nFINANCIE")
	style_nav_button(ui.settings_button, "⚙️", true)


func style_nav_button(button: Button, text: String, is_settings = false):
	button.text = text
	button.custom_minimum_size = ui.NAV_SETTINGS_BUTTON_SIZE if is_settings else ui.NAV_BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", 13 if not is_settings else 28)
	button.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	ui.apply_nav_button_style(button, false)


func connect_buttons():
	connect_pressed(ui.calendar_button, Callable(self, "_on_calendar_pressed"))
	connect_pressed(ui.reservations_button, Callable(self, "_on_reservations_pressed"))
	connect_pressed(ui.employees_button, Callable(self, "_on_employees_pressed"))
	connect_pressed(ui.finance_button, Callable(self, "_on_finance_pressed"))
	connect_pressed(ui.settings_button, Callable(self, "_on_settings_pressed"))
	connect_pressed(ui.next_day_button, Callable(self, "_on_next_day_pressed"))
	if ui.next_week_button != null:
		connect_pressed(ui.next_week_button, Callable(self, "_on_next_week_pressed"))


func connect_pressed(button: Button, callable: Callable):
	if not button.pressed.is_connected(callable):
		button.pressed.connect(callable)


func _on_calendar_pressed():
	if not can_run_global_button_action():
		return
	ui.show_screen("calendar")


func _on_reservations_pressed():
	if not can_run_global_button_action():
		return
	ui.show_screen("reservations")


func _on_employees_pressed():
	if not can_run_global_button_action():
		return
	ui.show_screen("employees")


func _on_finance_pressed():
	if not can_run_global_button_action():
		return
	ui.show_screen("finance")


func _on_settings_pressed():
	if not can_run_global_button_action():
		return
	ui.show_screen("settings")


func can_run_global_button_action() -> bool:
	if ui != null and ui.has_method("has_blocking_popup_open") and bool(ui.has_blocking_popup_open()):
		print("ui debug: akcia zablokovaná, najprv zatvor otvorené okno")
		return false
	return true


func _on_next_day_pressed():
	if not can_run_global_button_action():
		return
	if ui.hotel_manager != null and ui.hotel_manager.has_method("process_next_day"):
		ui.hotel_manager.process_next_day(ui)
	else:
		push_error("ui debug: HotelManagement manager sa nenašiel, ďalší deň sa nevykonal")

func _on_next_week_pressed():
	if not can_run_global_button_action():
		return
	if ui.hotel_manager != null and ui.hotel_manager.has_method("process_next_week"):
		ui.hotel_manager.process_next_week(ui)
	else:
		push_error("ui debug: HotelManagement manager sa nenašiel, ďalší týždeň sa nevykonal")
