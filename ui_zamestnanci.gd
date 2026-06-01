extends Node

var ui
var active_section = "Housekeeping"


func setup(owner):
	ui = owner


func setup_layout():
	if ui.employees_info != null:
		ui.employees_info.visible = false
	if ui.employees_grid != null:
		ui.employees_grid.visible = false

	ui.employees_sections_row = ui.employees_screen.get_node_or_null("EmployeeSections")
	if ui.employees_sections_row == null:
		ui.employees_sections_row = HBoxContainer.new()
		ui.employees_sections_row.name = "EmployeeSections"
		ui.employees_sections_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui.employees_screen.add_child(ui.employees_sections_row)
		ui.employees_screen.move_child(ui.employees_sections_row, 1)

	var legacy_scroll = ui.employees_screen.get_node_or_null("EmployeesScheduleScroll")
	if legacy_scroll != null:
		legacy_scroll.queue_free()

	ui.employees_schedule_split = ui.employees_screen.get_node_or_null("EmployeesScheduleSplit")
	if ui.employees_schedule_split == null:
		ui.employees_schedule_split = HBoxContainer.new()
		ui.employees_schedule_split.name = "EmployeesScheduleSplit"
		ui.employees_schedule_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui.employees_schedule_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui.employees_screen.add_child(ui.employees_schedule_split)

	ui.employees_fixed_scroll = ui.employees_schedule_split.get_node_or_null("EmployeesFixedScroll")
	if ui.employees_fixed_scroll == null:
		ui.employees_fixed_scroll = ScrollContainer.new()
		ui.employees_fixed_scroll.name = "EmployeesFixedScroll"
		ui.employees_fixed_scroll.custom_minimum_size = Vector2(get_fixed_width(), 0)
		ui.employees_fixed_scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ui.employees_fixed_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui.employees_fixed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ui.employees_fixed_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		ui.employees_schedule_split.add_child(ui.employees_fixed_scroll)

	ui.employees_fixed_grid = ui.employees_fixed_scroll.get_node_or_null("EmployeesFixedGrid")
	if ui.employees_fixed_grid == null:
		ui.employees_fixed_grid = GridContainer.new()
		ui.employees_fixed_grid.name = "EmployeesFixedGrid"
		ui.employees_fixed_scroll.add_child(ui.employees_fixed_grid)

	ui.employees_days_scroll = ui.employees_schedule_split.get_node_or_null("EmployeesDaysScroll")
	if ui.employees_days_scroll == null:
		ui.employees_days_scroll = ScrollContainer.new()
		ui.employees_days_scroll.name = "EmployeesDaysScroll"
		ui.employees_days_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui.employees_days_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ui.employees_days_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		ui.employees_days_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		ui.employees_schedule_split.add_child(ui.employees_days_scroll)

	ui.employees_days_grid = ui.employees_days_scroll.get_node_or_null("EmployeesDaysGrid")
	if ui.employees_days_grid == null:
		ui.employees_days_grid = GridContainer.new()
		ui.employees_days_grid.name = "EmployeesDaysGrid"
		ui.employees_days_scroll.add_child(ui.employees_days_grid)

	ui.employees_schedule_scroll = ui.employees_days_scroll
	ui.employees_schedule_grid = ui.employees_days_grid
	connect_scroll_sync()
	populate_section_buttons()


func populate_section_buttons():
	if ui.employees_sections_row == null:
		return
	ui.clear_container(ui.employees_sections_row)
	var sections = ui.employees_manager.get_sections() if ui.employees_manager != null and ui.employees_manager.has_method("get_sections") else ["Housekeeping"]
	for section in sections:
		var button = Button.new()
		button.text = str(section)
		button.custom_minimum_size = Vector2(130, 30)
		ui.apply_button_style(button, Color(0.78, 0.88, 1.0) if str(section) == active_section else Color(0.9, 0.9, 0.9), 6)
		button.pressed.connect(Callable(self, "_on_section_selected").bind(str(section)))
		ui.employees_sections_row.add_child(button)


func get_fixed_width() -> float:
	var total = 0.0
	for width in ui.EMPLOYEE_FIXED_WIDTHS:
		total += float(width)
	return total


func connect_scroll_sync():
	if ui.employees_days_scroll == null:
		return
	var v_scroll = ui.employees_days_scroll.get_v_scroll_bar()
	var sync_callable = Callable(self, "_sync_fixed_scroll")
	if not v_scroll.value_changed.is_connected(sync_callable):
		v_scroll.value_changed.connect(sync_callable)


func _sync_fixed_scroll(value: float):
	if ui.employees_fixed_scroll != null:
		ui.employees_fixed_scroll.scroll_vertical = int(value)


func _on_section_selected(section: String):
	active_section = section
	ui.active_employee_section = section
	call_deferred("_refresh_section")


func _refresh_section():
	populate_section_buttons()
	populate_view()


func populate_view():
	if ui.employees_fixed_grid == null or ui.employees_days_grid == null:
		return
	ui.clear_container(ui.employees_fixed_grid)
	ui.clear_container(ui.employees_days_grid)
	if ui.employees_manager == null:
		ui.employees_fixed_grid.columns = 1
		ui.employees_days_grid.columns = 1
		ui.add_grid_label(ui.employees_fixed_grid, "Zamestnanci manager nenájdený.", Vector2(get_fixed_width(), ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
		return
	if ui.employees_manager.has_method("set_reservations"):
		ui.employees_manager.set_reservations(ui.reservations)
	var days = ui.employees_manager.get_schedule_days()
	ui.employees_fixed_grid.columns = ui.EMPLOYEE_FIXED_COLUMNS
	ui.employees_days_grid.columns = max(days.size(), 1)
	if active_section != "Housekeeping":
		populate_empty_section(days)
	else:
		populate_housekeeping_table(days)


func populate_empty_section(days: Array):
	add_table_header(days)
	add_workload_row(days, "")
	ui.add_grid_label(ui.employees_fixed_grid, "Pripravené.", Vector2(ui.EMPLOYEE_FIXED_WIDTHS[0], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	for i in range(1, ui.EMPLOYEE_FIXED_COLUMNS):
		ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(ui.EMPLOYEE_FIXED_WIDTHS[i], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, "", Vector2(ui.EMPLOYEE_DAY_WIDTH, ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE, is_month_start(day))


func populate_housekeeping_table(days: Array):
	add_table_header(days)
	add_workload_row(days, "")
	for employee in ui.employees_manager.get_employees("Housekeeping"):
		add_housekeeping_employee_row(employee, days)
	print("ui debug: zamestnanci housekeeping tabuľka naplnená, dni: ", days.size())


func add_table_header(days: Array):
	var headers = ["Pozícia", "Meno", "Mzda", "Fond", "☺"]
	var header_color = Color(0.92, 0.92, 0.92)
	for i in range(headers.size()):
		ui.add_grid_label(ui.employees_fixed_grid, headers[i], Vector2(ui.EMPLOYEE_FIXED_WIDTHS[i], ui.EMPLOYEE_ROW_HEIGHT), header_color, false, false, "", false, 12)
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, get_day_header(day), Vector2(ui.EMPLOYEE_DAY_WIDTH, ui.EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day), false, "", false, 10)


func add_workload_row(days: Array, label_text: String):
	for i in range(ui.EMPLOYEE_FIXED_COLUMNS):
		var text = label_text if i == 0 else ""
		if i == 3:
			text = ui.format_hours(ui.employees_manager.get_current_month_work_fund_hours())
		ui.add_grid_label(ui.employees_fixed_grid, text, Vector2(ui.EMPLOYEE_FIXED_WIDTHS[i], ui.EMPLOYEE_ROW_HEIGHT), Color(0.96, 0.96, 0.96), i == 3)
	for day in days:
		var status = ui.employees_manager.get_section_workload_status(active_section, int(day["timestamp"]))
		var text = str(status.get("text", ""))
		var color = status.get("color", Color.WHITE)
		ui.add_grid_label(ui.employees_days_grid, text, Vector2(ui.EMPLOYEE_DAY_WIDTH, ui.EMPLOYEE_ROW_HEIGHT), color, is_month_start(day), false, "", false, 11)


func add_housekeeping_employee_row(employee: Dictionary, days: Array):
	ui.add_grid_label(ui.employees_fixed_grid, str(employee.get("position", "")), Vector2(ui.EMPLOYEE_FIXED_WIDTHS[0], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	ui.add_grid_label(ui.employees_fixed_grid, str(employee.get("name", "")), Vector2(ui.EMPLOYEE_FIXED_WIDTHS[1], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	ui.add_grid_label(ui.employees_fixed_grid, ui.format_table_price(float(employee.get("wage", 0.0))) + "/h", Vector2(ui.EMPLOYEE_FIXED_WIDTHS[2], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	var balance = ui.employees_manager.get_employee_fund_balance("Housekeeping", str(employee.get("id", "")))
	ui.add_grid_label(ui.employees_fixed_grid, ui.format_signed_hours(balance), Vector2(ui.EMPLOYEE_FIXED_WIDTHS[3], ui.EMPLOYEE_ROW_HEIGHT), Color.WHITE, true)
	var satisfaction = ui.employees_manager.get_employee_satisfaction_display(employee)
	ui.add_grid_label(ui.employees_fixed_grid, str(satisfaction.get("text", "")), Vector2(ui.EMPLOYEE_FIXED_WIDTHS[4], ui.EMPLOYEE_ROW_HEIGHT), satisfaction.get("color", Color.WHITE), false, false, str(satisfaction.get("tooltip", "")), false, 15)
	for day in days:
		add_shift_button(employee, day)


func add_shift_button(employee: Dictionary, day: Dictionary):
	var timestamp = int(day["timestamp"])
	var button = Button.new()
	button.custom_minimum_size = Vector2(ui.EMPLOYEE_DAY_WIDTH, ui.EMPLOYEE_ROW_HEIGHT)
	button.text = get_shift_text(active_section, str(employee.get("id", "")), timestamp)
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_focus_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	ui.apply_button_style(button, Color.WHITE, 0, is_month_start(day))
	button.pressed.connect(Callable(self, "_on_shift_pressed").bind(str(employee.get("id", "")), timestamp))
	ui.employees_days_grid.add_child(button)


func _on_shift_pressed(employee_id: String, timestamp: int):
	if ui.employees_manager != null and ui.employees_manager.has_method("toggle_shift"):
		ui.employees_manager.toggle_shift(active_section, employee_id, timestamp)
	call_deferred("populate_view")


func get_shift_text(section: String, employee_id: String, timestamp: int) -> String:
	var hours = ui.employees_manager.get_shift_hours(section, employee_id, timestamp)
	return "" if hours <= 0.0 else ui.format_hours(hours)


func get_day_header(day: Dictionary) -> String:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return "%02d.%02d." % [int(date["day"]), int(date["month"])]


func get_day_color(day: Dictionary) -> Color:
	if bool(day.get("holiday", false)):
		return Color(0.9, 0.82, 1.0)
	if int(day.get("weekday", 0)) == Time.WEEKDAY_SUNDAY:
		return Color(1.0, 0.88, 0.88)
	return Color(0.94, 0.94, 0.94)


func is_month_start(day: Dictionary) -> bool:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return int(date["day"]) == 1
