extends Node

var ui


func setup(owner):
	ui = owner
	setup_next_day_button()
	setup_bottom_nav_buttons()
	connect_buttons()


func setup_next_day_button():
	var button: Button = ui.next_day_button
	button.text = "ĎALŠÍ DEŇ"
	button.custom_minimum_size = Vector2(ui.GLOBAL_STATUS_WIDTH, ui.NEXT_DAY_BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	ui.apply_button_style(button, Color(0.28, 0.14, 0.06), 12)
	ui.position_next_day_button_overlay()


func setup_bottom_nav_buttons():
	ui.bottom_nav.add_theme_constant_override("separation", 2)
	ui.bottom_nav.custom_minimum_size = Vector2(0, 76)
	style_nav_button(ui.calendar_button, "▦\nKALENDÁR")
	style_nav_button(ui.reservations_button, "▰\nREZERVÁCIE")
	style_nav_button(ui.employees_button, "●\nZAMESTNANCI")
	style_nav_button(ui.finance_button, "◔\nFINANCIE")
	style_nav_button(ui.settings_button, "⚙", true)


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


func connect_pressed(button: Button, callable: Callable):
	if not button.pressed.is_connected(callable):
		button.pressed.connect(callable)


func _on_calendar_pressed():
	ui.show_screen("calendar")


func _on_reservations_pressed():
	ui.show_screen("reservations")


func _on_employees_pressed():
	ui.show_screen("employees")


func _on_finance_pressed():
	ui.show_screen("finance")


func _on_settings_pressed():
	ui.show_screen("settings")


func _on_next_day_pressed():
	if ui.hotel_manager != null and ui.hotel_manager.has_method("process_next_day"):
		ui.hotel_manager.process_next_day(ui)
	else:
		push_error("ui debug: HotelManagement manager sa nenašiel, ďalší deň sa nevykonal")
