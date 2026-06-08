extends Node

var ui
var active_section = "Housekeeping"
var brigadier_hours_popup: PopupPanel
var pending_brigadier_shift = {}
var variable_shift_popup: PopupPanel
var pending_variable_shift = {}
var employee_detail_popup: PopupPanel
var employee_bonus_popup: PopupPanel
var hire_employee_popup: PopupPanel
var department_upgrade_popup: PopupPanel
var department_actions_row: HBoxContainer
var department_buy_button: Button
var department_hire_button: Button

const SECONDS_PER_DAY = 86400
const EMPLOYEE_DETAIL_POPUP_SIZE = Vector2i(388, 238)
const EMPLOYEE_FIXED_COLUMNS = 3
const EMPLOYEE_FIXED_WIDTHS = [150, 34, 58]
const EMPLOYEE_DAY_WIDTH = 38
const EMPLOYEE_ROW_HEIGHT = 30

const SECTION_BUTTON_SIZE = Vector2(126, 78)
const SECTION_BUTTON_UNLOCKED = Color(0.02, 0.12, 0.08)
const SECTION_BUTTON_ACTIVE = Color(0.04, 0.20, 0.12)
const SECTION_BUTTON_LOCKED = Color(0.07, 0.08, 0.08)
const SECTION_BUTTON_BORDER = Color(0.10, 0.78, 0.42)
const SECTION_BUTTON_ACTIVE_BORDER = Color(0.25, 1.0, 0.58)
const SECTION_BUTTON_LOCKED_BORDER = Color(0.35, 0.35, 0.35)
const WORKLOAD_OK_COLOR = Color(0.78, 1.0, 0.72)
const CENTER_POPUP_MIN_SIZE = Vector2i(520, 320)
const CENTER_POPUP_MAX_SIZE = Vector2i(720, 520)
const HALF_DAY_SECTIONS = ["Recepcia", "Reštaurácia a bar"]
const HALF_DAY_SLOTS = ["am", "pm"]
const NIGHT_SHIFT_SLOT = "night"
const HALF_DAY_WIDTH = 24

const SECTION_ICONS = {
	"Housekeeping": "res://assets/ui/employee_sections/housekeeping.png",
	"Recepcia": "res://assets/ui/employee_sections/reception.png",
	"Kuchyňa": "res://assets/ui/employee_sections/kitchen.png",
	"Reštaurácia a bar": "res://assets/ui/employee_sections/restaurant_bar.png",
	"Wellness": "res://assets/ui/employee_sections/wellness.png",
	"Prevádzka a údržba": "res://assets/ui/employee_sections/maintenance.png",
	"Iné": "res://assets/ui/employee_sections/other.png"
}

func setup(owner):
	ui = owner


func setup_layout():
	if ui.employees_info != null:
		ui.employees_info.visible = false
	if ui.employees_grid != null:
		ui.employees_grid.visible = false

	var section_scroll = ui.employees_screen.get_node_or_null("EmployeeSectionsScroll")
	if section_scroll == null:
		section_scroll = ScrollContainer.new()
		section_scroll.name = "EmployeeSectionsScroll"
		section_scroll.custom_minimum_size = Vector2(0, 92)
		section_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section_scroll.size_flags_vertical = Control.SIZE_SHRINK_END
		section_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		section_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ui.employees_screen.add_child(section_scroll)

	ui.employees_sections_row = section_scroll.get_node_or_null("EmployeeSections")
	if ui.employees_sections_row == null:
		ui.employees_sections_row = HBoxContainer.new()
		ui.employees_sections_row.name = "EmployeeSections"
		ui.employees_sections_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ui.employees_sections_row.add_theme_constant_override("separation", 8)
		section_scroll.add_child(ui.employees_sections_row)
	else:
		ui.employees_sections_row.add_theme_constant_override("separation", 8)

	var legacy_top_sections = ui.employees_screen.get_node_or_null("EmployeeSections")
	if legacy_top_sections != null and legacy_top_sections.get_parent() == ui.employees_screen:
		ui.employees_screen.remove_child(legacy_top_sections)
		section_scroll.add_child(legacy_top_sections)
		ui.employees_sections_row = legacy_top_sections

	setup_department_buy_button()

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
	ui.employees_schedule_split.add_theme_constant_override("separation", 0)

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
	ui.employees_fixed_grid.add_theme_constant_override("h_separation", 0)
	ui.employees_fixed_grid.add_theme_constant_override("v_separation", 0)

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
	ui.employees_days_grid.add_theme_constant_override("h_separation", 0)
	ui.employees_days_grid.add_theme_constant_override("v_separation", 0)

	ui.employees_schedule_scroll = ui.employees_days_scroll
	ui.employees_schedule_grid = ui.employees_days_grid
	ui.employees_screen.move_child(section_scroll, ui.employees_screen.get_child_count() - 1)
	if department_actions_row != null:
		ui.employees_screen.move_child(department_actions_row, max(section_scroll.get_index() - 1, 0))
	connect_scroll_sync()
	populate_section_buttons()
	refresh_department_buy_button()


func populate_section_buttons():
	if ui.employees_sections_row == null:
		return
	ui.clear_container(ui.employees_sections_row)
	var sections = ["Housekeeping"]
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_sections"):
		sections = ui.departments_manager.get_sections()
	for section in sections:
		var section_name = str(section)
		var button = Button.new()
		button.text = ""
		button.custom_minimum_size = SECTION_BUTTON_SIZE
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = section_name
		apply_section_button_style(button, section_name)
		button.disabled = not is_section_unlocked(section_name)
		button.pressed.connect(Callable(self, "_on_section_selected").bind(section_name))
		button.add_child(create_section_button_content(section_name))
		ui.employees_sections_row.add_child(button)


func create_section_button_content(section: String) -> Control:
	var content = VBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 4
	content.offset_top = 4
	content.offset_right = -4
	content.offset_bottom = -4
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 2)

	var icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_path = str(SECTION_ICONS.get(section, ""))
	if icon_path != "":
		icon.texture = load_section_icon(icon_path)
	content.add_child(icon)

	var title = Label.new()
	title.text = get_section_title(section)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color.WHITE if is_section_unlocked(section) else Color(0.72, 0.72, 0.72))
	content.add_child(title)

	return content


func load_section_icon(path: String):
	var bytes = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var image = Image.new()
	var result = image.load_png_from_buffer(bytes)
	if result != OK:
		return null
	return ImageTexture.create_from_image(image)


func get_section_title(section: String) -> String:
	if section == "Reštaurácia a bar":
		return "REŠTAURÁCIA\nA BAR"
	if section == "Prevádzka a údržba":
		return "PREVÁDZKA\nA ÚDRŽBA"
	return section.to_upper()


func is_section_unlocked(section: String) -> bool:
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("is_department_unlocked"):
		return bool(ui.departments_manager.is_department_unlocked(section))
	return section in ["Housekeeping", "Prevádzka a údržba"]


func apply_section_button_style(button: Button, section: String):
	var unlocked = is_section_unlocked(section)
	var active = section == active_section
	var bg = SECTION_BUTTON_ACTIVE if active else SECTION_BUTTON_UNLOCKED
	var border = SECTION_BUTTON_ACTIVE_BORDER if active else SECTION_BUTTON_BORDER
	if not unlocked:
		bg = SECTION_BUTTON_LOCKED
		border = SECTION_BUTTON_LOCKED_BORDER
	var normal = make_section_button_style(bg, border, 1 if not active else 2)
	var hover = make_section_button_style(bg.lightened(0.10), SECTION_BUTTON_ACTIVE_BORDER, 2)
	var pressed = make_section_button_style(bg.darkened(0.08), SECTION_BUTTON_ACTIVE_BORDER, 2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", make_section_button_style(SECTION_BUTTON_LOCKED, SECTION_BUTTON_LOCKED_BORDER, 1))


func make_section_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 4
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


func make_section_buy_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func setup_department_buy_button():
	department_actions_row = ui.employees_screen.get_node_or_null("DepartmentActionsRow")
	if department_actions_row == null:
		department_actions_row = HBoxContainer.new()
		department_actions_row.name = "DepartmentActionsRow"
		department_actions_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		department_actions_row.size_flags_vertical = Control.SIZE_SHRINK_END
		department_actions_row.add_theme_constant_override("separation", 8)
		ui.employees_screen.add_child(department_actions_row)

	department_buy_button = department_actions_row.get_node_or_null("DepartmentBuyButton")
	if department_buy_button == null:
		department_buy_button = Button.new()
		department_buy_button.name = "DepartmentBuyButton"
		var legacy_buy = ui.employees_screen.get_node_or_null("DepartmentBuyButton")
		if legacy_buy != null:
			ui.employees_screen.remove_child(legacy_buy)
			department_buy_button = legacy_buy
		department_actions_row.add_child(department_buy_button)
	department_buy_button.custom_minimum_size = Vector2(210, 34)
	department_buy_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	department_buy_button.size_flags_vertical = Control.SIZE_SHRINK_END
	department_buy_button.add_theme_font_size_override("font_size", 13)
	department_buy_button.add_theme_color_override("font_color", Color.WHITE)
	department_buy_button.add_theme_stylebox_override("normal", make_section_buy_style(Color(0.10, 0.34, 0.18), SECTION_BUTTON_BORDER))
	department_buy_button.add_theme_stylebox_override("hover", make_section_buy_style(Color(0.14, 0.45, 0.24), SECTION_BUTTON_ACTIVE_BORDER))
	department_buy_button.add_theme_stylebox_override("pressed", make_section_buy_style(Color(0.07, 0.26, 0.14), SECTION_BUTTON_ACTIVE_BORDER))
	department_buy_button.add_theme_stylebox_override("disabled", make_section_buy_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER))
	var buy_callable = Callable(self, "_on_department_buy_pressed")
	if not department_buy_button.pressed.is_connected(buy_callable):
		department_buy_button.pressed.connect(buy_callable)

	department_hire_button = department_actions_row.get_node_or_null("DepartmentHireButton")
	if department_hire_button == null:
		department_hire_button = Button.new()
		department_hire_button.name = "DepartmentHireButton"
		department_actions_row.add_child(department_hire_button)
	department_hire_button.custom_minimum_size = Vector2(180, 34)
	department_hire_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	department_hire_button.size_flags_vertical = Control.SIZE_SHRINK_END
	department_hire_button.add_theme_font_size_override("font_size", 13)
	department_hire_button.add_theme_color_override("font_color", Color.WHITE)
	department_hire_button.add_theme_stylebox_override("normal", make_section_buy_style(Color(0.12, 0.26, 0.32), Color(0.24, 0.70, 0.78)))
	department_hire_button.add_theme_stylebox_override("hover", make_section_buy_style(Color(0.16, 0.34, 0.42), Color(0.35, 0.88, 0.92)))
	department_hire_button.add_theme_stylebox_override("pressed", make_section_buy_style(Color(0.08, 0.20, 0.26), Color(0.35, 0.88, 0.92)))
	department_hire_button.add_theme_stylebox_override("disabled", make_section_buy_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER))
	var hire_callable = Callable(self, "_on_department_hire_pressed")
	if not department_hire_button.pressed.is_connected(hire_callable):
		department_hire_button.pressed.connect(hire_callable)
	refresh_department_buy_button()


func refresh_department_buy_button():
	if department_buy_button == null:
		return
	department_buy_button.text = "KÚPIŤ VYLEPŠENIA"
	department_buy_button.tooltip_text = "Vylepšenia oddelenia: " + active_section
	department_buy_button.disabled = not is_section_unlocked(active_section)
	if department_hire_button != null:
		department_hire_button.text = "NOVÝ ZAMESTNANEC"
		department_hire_button.tooltip_text = "Prijať zamestnanca do oddelenia: " + active_section
		department_hire_button.disabled = not is_section_unlocked(active_section)


func _on_department_buy_pressed():
	show_department_upgrade_popup()


func show_department_upgrade_popup():
	hide_department_upgrade_popup()
	department_upgrade_popup = PopupPanel.new()
	department_upgrade_popup.name = "DepartmentUpgradePopup"
	department_upgrade_popup.unresizable = true
	department_upgrade_popup.add_theme_stylebox_override("panel", make_center_popup_style(SECTION_BUTTON_BORDER))
	ui.employees_screen.add_child(department_upgrade_popup)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	department_upgrade_popup.add_child(content)

	var title = Label.new()
	title.text = "Vylepšenia: " + active_section
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)

	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var options = get_department_upgrade_options(active_section)
	if options.is_empty():
		var empty = Label.new()
		empty.text = "Žiadne dostupné vylepšenia."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86))
		list.add_child(empty)
	else:
		for option in options:
			list.add_child(create_department_upgrade_button(option))

	content.add_child(create_center_popup_ok_button(Callable(self, "hide_department_upgrade_popup")))
	department_upgrade_popup.popup_centered(get_center_popup_size())


func hide_department_upgrade_popup():
	if department_upgrade_popup != null:
		department_upgrade_popup.queue_free()
		department_upgrade_popup = null


func get_department_upgrade_options(section: String) -> Array:
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_department_upgrade_options"):
		return ui.departments_manager.get_department_upgrade_options(section)
	return []


func create_department_upgrade_button(option: Dictionary) -> Button:
	var button = Button.new()
	var price = float(option.get("price", 0.0))
	button.text = str(option.get("title", "")).to_upper()
	if price > 0.0 and "finance_content" in ui and ui.finance_content != null and ui.finance_content.has_method("format_money"):
		button.text += " - " + ui.finance_content.format_money(price)
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12)
	ui.apply_button_style(button, Color(0.18, 0.18, 0.18), 4)
	button.disabled = bool(option.get("maxed", false)) or not can_afford_department_upgrade(price)
	button.pressed.connect(Callable(self, "_on_department_upgrade_selected").bind(str(option.get("id", ""))))
	return button


func can_afford_department_upgrade(price: float) -> bool:
	if price <= 0.0:
		return true
	if not ("finance_content" in ui) or ui.finance_content == null:
		return false
	if "current_balance" in ui.finance_content:
		return float(ui.finance_content.current_balance) >= price
	return true


func _on_department_upgrade_selected(upgrade_id: String):
	if not ("departments_manager" in ui) or ui.departments_manager == null or not ui.departments_manager.has_method("buy_department_upgrade"):
		return
	var finance = ui.finance_content if "finance_content" in ui else null
	var result = ui.departments_manager.buy_department_upgrade(active_section, upgrade_id, finance)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Vylepšenie sa nepodarilo kúpiť.")))
		return
	hide_department_upgrade_popup()
	if "hotel_manager" in ui and ui.hotel_manager != null and ui.hotel_manager.has_method("sync_generator_context"):
		ui.hotel_manager.sync_generator_context()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()
	show_department_upgrade_popup()


func _on_department_hire_pressed():
	show_hire_employee_popup()


func show_hire_employee_popup():
	hide_hire_employee_popup()
	hire_employee_popup = PopupPanel.new()
	hire_employee_popup.name = "HireEmployeePopup"
	hire_employee_popup.unresizable = true
	hire_employee_popup.add_theme_stylebox_override("panel", make_center_popup_style(SECTION_BUTTON_BORDER))
	ui.employees_screen.add_child(hire_employee_popup)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	hire_employee_popup.add_child(content)

	var title = Label.new()
	title.text = "Nový zamestnanec: " + active_section
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)

	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var positions = get_hireable_positions(active_section)
	if positions.is_empty():
		var empty = Label.new()
		empty.text = "Žiadne dostupné pozície."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86))
		list.add_child(empty)
	else:
		for position in positions:
			var button = Button.new()
			var hire_cost = get_employee_hire_cost(str(position))
			button.text = "%s - %s" % [get_position_display_name(str(position)).to_upper(), format_finance_money(hire_cost)]
			button.custom_minimum_size = Vector2(0, 34)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", 12)
			ui.apply_button_style(button, Color(0.18, 0.18, 0.18), 4)
			button.disabled = not can_afford(hire_cost)
			button.pressed.connect(Callable(self, "_on_hire_position_selected").bind(str(position)))
			list.add_child(button)

	content.add_child(create_center_popup_ok_button(Callable(self, "hide_hire_employee_popup")))
	hire_employee_popup.popup_centered(get_center_popup_size())


func hide_hire_employee_popup():
	if hire_employee_popup != null:
		hire_employee_popup.queue_free()
		hire_employee_popup = null


func _on_hire_position_selected(position: String):
	if ui.employees_manager == null or not ui.employees_manager.has_method("hire_employee"):
		return
	var finance = ui.finance_content if "finance_content" in ui else null
	var result = ui.employees_manager.hire_employee(active_section, position, finance)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Zamestnanca sa nepodarilo prijať.")))
		return
	hide_hire_employee_popup()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()
	call_deferred("_refresh_section")


func get_hireable_positions(section: String) -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_hireable_positions"):
		return ui.employees_manager.get_hireable_positions(section)
	return []


func get_employee_hire_cost(position: String) -> float:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_hire_cost"):
		return float(ui.employees_manager.get_employee_hire_cost(position, -1, active_section))
	return 10.0


func format_finance_money(value: float) -> String:
	if "finance_content" in ui and ui.finance_content != null and ui.finance_content.has_method("format_money"):
		return ui.finance_content.format_money(value)
	return "%.2f €" % value


func can_afford(price: float) -> bool:
	if price <= 0.0:
		return true
	if not ("finance_content" in ui) or ui.finance_content == null:
		return false
	if "current_balance" in ui.finance_content:
		return float(ui.finance_content.current_balance) >= price
	return true


func get_fixed_width() -> float:
	var total = 0.0
	for width in EMPLOYEE_FIXED_WIDTHS:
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
	hide_department_upgrade_popup()
	hide_hire_employee_popup()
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
		ui.add_grid_label(ui.employees_fixed_grid, "Manažér zamestnancov nenájdený.", Vector2(get_fixed_width(), EMPLOYEE_ROW_HEIGHT), Color.WHITE)
		return
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("set_reservations"):
		ui.departments_manager.set_reservations(ui.reservations)
	var days = ui.employees_manager.get_schedule_days()
	ui.employees_fixed_grid.columns = EMPLOYEE_FIXED_COLUMNS
	ui.employees_days_grid.columns = max(days.size(), 1)
	if active_section == "Housekeeping":
		populate_section_table(days)
	elif get_section_employees(active_section).size() > 0:
		populate_section_table(days)
	else:
		populate_empty_section(days)


func populate_empty_section(days: Array):
	add_month_fund_row(days)
	add_table_header(days, "Pripravené")
	add_workload_row(days, "")
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	for i in range(1, EMPLOYEE_FIXED_COLUMNS):
		ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[i], EMPLOYEE_ROW_HEIGHT), Color.WHITE)
	add_empty_day_cells(days)


func populate_section_table(days: Array):
	add_month_fund_row(days)
	var tables = get_position_tables(active_section)
	for table_index in range(tables.size()):
		var table = tables[table_index]
		if table_index > 0:
			add_table_separator(days)
		var mode = str(table.get("mode", "day"))
		var show_dates = bool(table.get("show_dates", table_index == 0))
		add_table_header(days, str(table.get("title", "")), mode, show_dates)
		if bool(table.get("meal_row", false)):
			add_meal_count_row(days, mode)
		for row_config in get_workload_row_configs(table):
			add_workload_row(days, str(row_config.get("label", "")), mode, str(row_config.get("kind", "default")))
		for employee in get_employees_for_table(table):
			add_employee_row(employee, days, mode)
	print("ui oddelenia debug: ", active_section, " tabuľka naplnená, dni: ", days.size())


func populate_kitchen_table(days: Array):
	add_month_fund_row(days)
	add_table_header(days, "Kuchyňa", "day")
	add_meal_count_row(days, "day")
	add_workload_row(days, "", "day")
	for employee in get_section_employees(active_section):
		add_employee_row(employee, days, "day")
	print("ui oddelenia debug: kuchyňa tabuľka naplnená, dni: ", days.size())


func add_table_header(days: Array, position_title = "", mode = "day", show_dates = true):
	var headers = [position_title, "☺", "Fond"]
	var header_color = Color(0.92, 0.92, 0.92)
	for i in range(headers.size()):
		ui.add_grid_label(ui.employees_fixed_grid, headers[i], Vector2(EMPLOYEE_FIXED_WIDTHS[i], EMPLOYEE_ROW_HEIGHT), header_color, false, false, "", false, 12)
	for day in days:
		if show_dates:
			ui.add_grid_label(ui.employees_days_grid, get_day_header(day), Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day), false, "", false, 10)
		else:
			add_invisible_grid_cell(ui.employees_days_grid, Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT))


func add_meal_count_row(days: Array, mode = "day"):
	add_fixed_merged_label_row("raňajky / večere", Color(0.96, 0.96, 0.96))
	for day in days:
		var counts = {"breakfast": 0, "dinner": 0}
		if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_section_meal_counts"):
			counts = ui.departments_manager.get_section_meal_counts(active_section, int(day["timestamp"]))
		elif "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_meal_counts"):
			counts = ui.departments_manager.get_meal_counts(int(day["timestamp"]))
		var breakfast = int(counts.get("breakfast", 0))
		var dinner = int(counts.get("dinner", 0))
		if mode == "half":
			add_split_meal_count_day_cell(day, breakfast, dinner)
		else:
			ui.add_grid_label(ui.employees_days_grid, "%d/%d" % [breakfast, dinner], Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day), false, "raňajky: %d, večere: %d" % [breakfast, dinner], false, 11)


func add_fixed_merged_label_row(text: String, color: Color):
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT)
	holder.clip_contents = false
	ui.employees_fixed_grid.add_child(holder)

	var label = ui.add_grid_label(holder, text, Vector2(get_fixed_width(), EMPLOYEE_ROW_HEIGHT), color, false, false, "", false, 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in range(1, EMPLOYEE_FIXED_COLUMNS):
		add_invisible_grid_cell(ui.employees_fixed_grid, Vector2(EMPLOYEE_FIXED_WIDTHS[i], EMPLOYEE_ROW_HEIGHT))


func add_split_meal_count_day_cell(day: Dictionary, breakfast: int, dinner: int):
	var cell = HBoxContainer.new()
	cell.custom_minimum_size = Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT)
	cell.add_theme_constant_override("separation", 0)
	ui.employees_days_grid.add_child(cell)
	ui.add_grid_label(cell, str(breakfast), Vector2(HALF_DAY_WIDTH, EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day), false, "raňajky: " + str(breakfast), false, 11)
	ui.add_grid_label(cell, str(dinner), Vector2(HALF_DAY_WIDTH, EMPLOYEE_ROW_HEIGHT), get_day_color(day), false, false, "večere: " + str(dinner), false, 11)


func add_month_fund_row(days: Array):
	for i in range(EMPLOYEE_FIXED_COLUMNS):
		add_invisible_grid_cell(ui.employees_fixed_grid, Vector2(EMPLOYEE_FIXED_WIDTHS[i], EMPLOYEE_ROW_HEIGHT))
	for i in range(days.size()):
		var day = days[i]
		if i == 0 or is_month_start(day):
			var fund_text = get_month_fund_text(day)
			add_fund_badge_cell(day, fund_text)
		else:
			add_invisible_grid_cell(ui.employees_days_grid, Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT))


func add_fund_badge_cell(day: Dictionary, text: String):
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT)
	holder.clip_contents = false
	ui.employees_days_grid.add_child(holder)

	var badge = Label.new()
	badge.text = text
	badge.custom_minimum_size = Vector2(210, EMPLOYEE_ROW_HEIGHT)
	badge.position = Vector2.ZERO
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", Color.BLACK)
	badge.add_theme_font_size_override("font_size", 12)
	var style = StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = Color.BLACK if is_month_start(day) else Color(0.62, 0.62, 0.62)
	style.set_border_width_all(1)
	if is_month_start(day):
		style.border_width_left = 4
	style.content_margin_left = 6
	badge.add_theme_stylebox_override("normal", style)
	holder.add_child(badge)


func add_invisible_grid_cell(parent: Node, min_size: Vector2):
	var cell = Control.new()
	cell.custom_minimum_size = min_size
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)


func get_workload_row_configs(table: Dictionary) -> Array:
	var rows = table.get("workload_rows", 1)
	if rows is Array:
		return rows
	var result = []
	for i in range(int(rows)):
		result.append({
			"label": str(table.get("workload_label", "")) if i == 0 else "",
			"kind": str(table.get("workload_kind", "default"))
		})
	return result


func add_workload_row(days: Array, label_text: String, mode = "day", row_kind = "default"):
	for i in range(EMPLOYEE_FIXED_COLUMNS):
		var text = label_text if i == 0 else ""
		ui.add_grid_label(ui.employees_fixed_grid, text, Vector2(EMPLOYEE_FIXED_WIDTHS[i], EMPLOYEE_ROW_HEIGHT), Color(0.96, 0.96, 0.96), i == EMPLOYEE_FIXED_COLUMNS - 1)
	for day in days:
		var status = {"text": "", "remaining": 0.0, "covered": true, "needed": 0.0, "scheduled": 0.0}
		if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_section_workload_status"):
			status = ui.departments_manager.get_section_workload_status(active_section, int(day["timestamp"]))
		status = get_status_for_workload_row(status, str(row_kind))
		var text = str(status.get("text", ""))
		var color = get_workload_cell_color(day, status, text, str(row_kind))
		var tooltip = str(status.get("tooltip", ""))
		if mode == "half":
			add_split_workload_day_cell(day, status, str(row_kind))
		else:
			var label = ui.add_grid_label(ui.employees_days_grid, text, Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), color, is_month_start(day), false, tooltip, false, 11)
			apply_workload_text_color(label, status, str(row_kind), text)


func get_status_for_workload_row(status: Dictionary, row_kind: String) -> Dictionary:
	var rows = status.get("rows", {})
	if rows is Dictionary and rows.has(row_kind) and rows[row_kind] is Dictionary:
		return rows[row_kind]
	return status


func add_split_workload_day_cell(day: Dictionary, status: Dictionary, row_kind = "default"):
	var cell = HBoxContainer.new()
	cell.custom_minimum_size = Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT)
	cell.add_theme_constant_override("separation", 0)
	ui.employees_days_grid.add_child(cell)
	var slots = status.get("slots", {})
	var am = slots.get("am", {}) if slots is Dictionary else {}
	var pm = slots.get("pm", {}) if slots is Dictionary else {}
	var text_key = "hours_text" if str(row_kind) == "hours" else "flow_text" if str(row_kind) == "flow" else "text"
	var am_text = str(am.get(text_key, am.get("text", str(status.get("text", "")))))
	var pm_text = str(pm.get(text_key, pm.get("text", str(status.get("text", "")))))
	var am_color = get_day_color(day)
	var pm_color = get_day_color(day)
	if str(row_kind) != "flow":
		am_color = get_workload_cell_color(day, am, am_text, str(row_kind))
		pm_color = get_workload_cell_color(day, pm, pm_text, str(row_kind))
	var am_label = ui.add_grid_label(cell, am_text, Vector2(HALF_DAY_WIDTH, EMPLOYEE_ROW_HEIGHT), am_color, is_month_start(day), false, "", false, 11)
	var pm_label = ui.add_grid_label(cell, pm_text, Vector2(HALF_DAY_WIDTH, EMPLOYEE_ROW_HEIGHT), pm_color, false, false, "", false, 11)
	apply_workload_text_color(am_label, am, str(row_kind), am_text)
	apply_workload_text_color(pm_label, pm, str(row_kind), pm_text)


func apply_workload_text_color(_label: Label, _status: Dictionary, _row_kind: String, _text: String):
	pass


func get_workload_cell_color(day: Dictionary, status: Dictionary, text: String, row_kind: String) -> Color:
	if row_kind == "flow":
		return get_day_color(day)
	if text.to_lower() == "ok" and not bool(status.get("warning", false)):
		return WORKLOAD_OK_COLOR
	if text != "":
		return status.get("color", get_day_color(day))
	return get_day_color(day)


func add_employee_row(employee: Dictionary, days: Array, mode = "day"):
	var employee_id = str(employee.get("id", ""))
	add_employee_name_button(employee)
	add_employee_satisfaction_cell(employee)
	var fund_text = get_employee_fund_text(employee_id)
	ui.add_grid_label(ui.employees_fixed_grid, fund_text, Vector2(EMPLOYEE_FIXED_WIDTHS[2], EMPLOYEE_ROW_HEIGHT), get_employee_fixed_color(employee), true)
	for day in days:
		add_shift_day_cell(employee, day, mode)


func add_employee_name_button(employee: Dictionary):
	var employee_id = str(employee.get("id", ""))
	var button = Button.new()
	button.text = str(employee.get("name", ""))
	button.custom_minimum_size = Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT)
	button.clip_text = true
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	apply_employee_name_button_style(button, employee)
	button.pressed.connect(Callable(self, "_on_employee_name_pressed").bind(employee_id, button))
	ui.employees_fixed_grid.add_child(button)


func apply_employee_name_button_style(button: Button, employee: Dictionary):
	var base = Color(0.78, 0.78, 0.78) if is_employee_resigned(str(employee.get("id", ""))) else Color(0.90, 0.90, 0.90)
	var normal = make_employee_name_button_style(base)
	var hover = make_employee_name_button_style(Color.WHITE)
	var pressed = make_employee_name_button_style(base.darkened(0.08))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)


func make_employee_name_button_style(color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.45, 0.45, 0.45)
	style.set_border_width_all(1)
	return style


func add_employee_satisfaction_cell(employee: Dictionary):
	var display = get_employee_satisfaction_display(employee)
	var color = Color(0.78, 0.78, 0.78) if is_employee_resigned(str(employee.get("id", ""))) else display.get("color", Color.WHITE)
	var label = ui.add_grid_label(
		ui.employees_fixed_grid,
		str(display.get("text", "")),
		Vector2(EMPLOYEE_FIXED_WIDTHS[1], EMPLOYEE_ROW_HEIGHT),
		color,
		false,
		false,
		"",
		false,
		14
	)


func get_employee_satisfaction_display(employee: Dictionary) -> Dictionary:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_satisfaction_display"):
		return ui.employees_manager.get_employee_satisfaction_display(employee)
	return {"text": "", "color": Color.WHITE, "tooltip": ""}


func get_employee_fixed_color(employee: Dictionary) -> Color:
	return Color(0.78, 0.78, 0.78) if is_employee_resigned(str(employee.get("id", ""))) else Color.WHITE


func is_employee_resigned(employee_id: String) -> bool:
	return ui.employees_manager != null and ui.employees_manager.has_method("is_employee_resigned") and bool(ui.employees_manager.is_employee_resigned(active_section, employee_id))


func _on_employee_name_pressed(employee_id: String, source_button: Button):
	show_employee_detail_popup(employee_id, source_button)


func show_employee_detail_popup(employee_id: String, source_button: Button):
	hide_employee_detail_popup()
	if ui.employees_manager == null or not ui.employees_manager.has_method("get_employee"):
		return
	var employee = ui.employees_manager.get_employee(active_section, employee_id)
	if employee.is_empty():
		return

	employee_detail_popup = PopupPanel.new()
	employee_detail_popup.name = "EmployeeDetailPopup"
	employee_detail_popup.unresizable = true
	employee_detail_popup.min_size = EMPLOYEE_DETAIL_POPUP_SIZE
	add_child(employee_detail_popup)
	employee_detail_popup.add_theme_stylebox_override("panel", make_employee_detail_style())

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(360, 0)
	content.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	content.add_theme_constant_override("separation", 6)
	employee_detail_popup.add_child(content)

	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)

	var title = Label.new()
	title.text = str(employee.get("name", "")) + " - " + get_position_display_name(str(employee.get("position", "")))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title)

	var fire_button = Button.new()
	fire_button.text = "dať výpoveď"
	fire_button.custom_minimum_size = Vector2(96, 26)
	fire_button.disabled = is_employee_resigned(employee_id)
	fire_button.add_theme_font_size_override("font_size", 11)
	ui.apply_button_style(fire_button, Color(0.55, 0.18, 0.18), 4)
	fire_button.pressed.connect(Callable(self, "_on_fire_employee_pressed").bind(active_section, employee_id))
	header.add_child(fire_button)

	var bonus_button = Button.new()
	bonus_button.text = "dať prémiu"
	bonus_button.custom_minimum_size = Vector2(90, 26)
	bonus_button.add_theme_font_size_override("font_size", 11)
	var bonus_state = get_employee_bonus_action_state(employee_id)
	bonus_button.disabled = not bool(bonus_state.get("enabled", false))
	bonus_button.tooltip_text = str(bonus_state.get("message", ""))
	ui.apply_button_style(bonus_button, Color(0.22, 0.42, 0.20), 4)
	bonus_button.pressed.connect(Callable(self, "show_employee_bonus_popup").bind(active_section, employee_id, bonus_button))
	header.add_child(bonus_button)

	var wage_row = HBoxContainer.new()
	wage_row.add_theme_constant_override("separation", 6)
	content.add_child(wage_row)

	var wage_label = Label.new()
	wage_label.text = "Hodinová mzda"
	wage_label.custom_minimum_size = Vector2(96, 28)
	wage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wage_label.add_theme_color_override("font_color", Color.WHITE)
	wage_row.add_child(wage_label)

	var wage_input = LineEdit.new()
	wage_input.text = "%.2f" % float(employee.get("wage", 0.0))
	wage_input.custom_minimum_size = Vector2(72, 28)
	wage_input.select_all_on_focus = true
	apply_employee_wage_input_style(wage_input)
	wage_input.text_submitted.connect(Callable(self, "_on_employee_wage_text_submitted").bind(active_section, employee_id, wage_input))
	wage_input.focus_exited.connect(Callable(self, "_on_employee_wage_focus_exited").bind(active_section, employee_id, wage_input))
	wage_row.add_child(wage_input)

	var euro_label = Label.new()
	euro_label.text = "€"
	euro_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	euro_label.add_theme_color_override("font_color", Color.WHITE)
	wage_row.add_child(euro_label)

	var recommended = RichTextLabel.new()
	recommended.bbcode_enabled = true
	recommended.fit_content = true
	recommended.scroll_active = false
	recommended.custom_minimum_size = Vector2(142, 24)
	recommended.text = "[i]odporúčaná mzda: " + ui.format_table_price(get_employee_recommended_hourly_wage(employee_id)) + "/h[/i]"
	recommended.add_theme_font_size_override("normal_font_size", 10)
	recommended.add_theme_color_override("default_color", Color(0.95, 0.90, 0.72))
	wage_row.add_child(recommended)

	var info = Label.new()
	info.text = get_employee_detail_text(employee_id)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	content.add_child(info)

	var ok_button = Button.new()
	ok_button.text = "OK"
	ok_button.custom_minimum_size = Vector2(90, 28)
	ui.apply_button_style(ok_button, Color(0.18, 0.18, 0.18), 4)
	ok_button.pressed.connect(Callable(self, "_on_employee_detail_ok_pressed").bind(active_section, employee_id, wage_input))
	content.add_child(ok_button)

	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(source_button.size.x + 6, 0))
	employee_detail_popup.popup(Rect2i(popup_position, EMPLOYEE_DETAIL_POPUP_SIZE))
	employee_detail_popup.size = EMPLOYEE_DETAIL_POPUP_SIZE
	employee_detail_popup.position = popup_position
	employee_detail_popup.call_deferred("set_size", EMPLOYEE_DETAIL_POPUP_SIZE)
	employee_detail_popup.call_deferred("set_position", popup_position)


func make_employee_detail_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.05, 0.98)
	style.border_color = Color(0.62, 0.80, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func make_center_popup_style(border_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.05, 0.99)
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 10
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 12
	return style


func get_center_popup_size() -> Vector2i:
	var viewport_size = get_viewport().get_visible_rect().size
	var max_width = max(viewport_size.x - 40.0, 320.0)
	var max_height = max(viewport_size.y - 90.0, 240.0)
	var width = min(max(viewport_size.x / 3.0, float(CENTER_POPUP_MIN_SIZE.x)), min(float(CENTER_POPUP_MAX_SIZE.x), max_width))
	var height = min(max(viewport_size.y / 3.0, float(CENTER_POPUP_MIN_SIZE.y)), min(float(CENTER_POPUP_MAX_SIZE.y), max_height))
	return Vector2i(int(width), int(height))


func create_center_popup_ok_button(callback: Callable) -> Button:
	var button = Button.new()
	button.text = "OK"
	button.custom_minimum_size = Vector2(120, 34)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ui.apply_button_style(button, Color(0.07, 0.26, 0.14), 6)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.pressed.connect(callback)
	return button


func apply_employee_wage_input_style(input: LineEdit):
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(0.92, 0.92, 0.86)
	normal.border_color = Color(0.55, 0.55, 0.48)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 5
	normal.content_margin_right = 5
	var focus = normal.duplicate()
	focus.bg_color = Color(1.0, 0.98, 0.88)
	focus.border_color = Color(0.95, 0.78, 0.30)
	input.add_theme_stylebox_override("normal", normal)
	input.add_theme_stylebox_override("focus", focus)
	input.add_theme_stylebox_override("read_only", normal)
	input.add_theme_color_override("font_color", Color.BLACK)
	input.add_theme_color_override("font_focus_color", Color.BLACK)


func get_employee_detail_text(employee_id: String) -> String:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_tooltip"):
		var lines = []
		for line in str(ui.employees_manager.get_employee_tooltip(active_section, employee_id)).split("\n"):
			if str(line).begins_with("hodinová mzda:"):
				continue
			if str(line).begins_with("osobný fond:"):
				continue
			lines.append(str(line))
		return "\n".join(lines)
	return ""


func get_employee_recommended_hourly_wage(employee_id: String) -> float:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_recommended_hourly_wage"):
		return float(ui.employees_manager.get_employee_recommended_hourly_wage(active_section, employee_id))
	return 0.0


func _on_employee_wage_text_submitted(new_text: String, section: String, employee_id: String, wage_input: LineEdit):
	apply_employee_wage_input(section, employee_id, wage_input)
	hide_employee_detail_popup()


func _on_employee_wage_focus_exited(section: String, employee_id: String, wage_input: LineEdit):
	apply_employee_wage_input(section, employee_id, wage_input)


func apply_employee_wage_input(section: String, employee_id: String, wage_input: LineEdit):
	if ui.employees_manager == null or not ui.employees_manager.has_method("set_employee_wage"):
		return
	var wage = parse_money_input(wage_input.text)
	var result = ui.employees_manager.set_employee_wage(section, employee_id, wage)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Mzdu sa nepodarilo uložiť.")))
		return
	wage_input.text = "%.2f" % wage
	call_deferred("populate_view")


func _on_employee_detail_ok_pressed(section: String, employee_id: String, wage_input: LineEdit):
	apply_employee_wage_input(section, employee_id, wage_input)
	hide_employee_detail_popup()


func _on_fire_employee_pressed(section: String, employee_id: String):
	if ui.employees_manager == null or not ui.employees_manager.has_method("fire_employee"):
		return
	var result = ui.employees_manager.fire_employee(section, employee_id)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Výpoveď sa nepodarilo uložiť.")))
		return
	hide_employee_detail_popup()
	call_deferred("populate_view")


func get_employee_bonus_action_state(employee_id: String) -> Dictionary:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_bonus_action_state"):
		return ui.employees_manager.get_employee_bonus_action_state(active_section, employee_id)
	return {"enabled": false, "message": "Prémie nie sú dostupné.", "amount": 0.0}


func show_employee_bonus_popup(section: String, employee_id: String, source_button: Button):
	hide_employee_bonus_popup()
	if ui.employees_manager == null or not ui.employees_manager.has_method("grant_employee_bonus"):
		return
	employee_bonus_popup = PopupPanel.new()
	employee_bonus_popup.name = "EmployeeBonusPopup"
	employee_bonus_popup.unresizable = true
	employee_bonus_popup.min_size = Vector2i(250, 112)
	add_child(employee_bonus_popup)
	employee_bonus_popup.add_theme_stylebox_override("panel", make_employee_detail_style())

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(230, 0)
	content.add_theme_constant_override("separation", 7)
	employee_bonus_popup.add_child(content)

	var title = Label.new()
	title.text = "Prémia zamestnanca"
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_font_size_override("font_size", 13)
	content.add_child(title)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)

	var amount_input = LineEdit.new()
	amount_input.custom_minimum_size = Vector2(110, 28)
	amount_input.placeholder_text = "suma"
	amount_input.select_all_on_focus = true
	apply_employee_wage_input_style(amount_input)
	row.add_child(amount_input)

	var euro = Label.new()
	euro.text = "€"
	euro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	euro.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(euro)

	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	content.add_child(buttons)

	var ok_button = Button.new()
	ok_button.text = "OK"
	ok_button.custom_minimum_size = Vector2(92, 28)
	ui.apply_button_style(ok_button, Color(0.22, 0.42, 0.20), 4)
	ok_button.pressed.connect(Callable(self, "_on_employee_bonus_ok_pressed").bind(section, employee_id, amount_input))
	buttons.add_child(ok_button)

	var back_button = Button.new()
	back_button.text = "späť"
	back_button.custom_minimum_size = Vector2(92, 28)
	ui.apply_button_style(back_button, Color(0.18, 0.18, 0.18), 4)
	back_button.pressed.connect(Callable(self, "hide_employee_bonus_popup"))
	buttons.add_child(back_button)

	amount_input.text_submitted.connect(Callable(self, "_on_employee_bonus_text_submitted").bind(section, employee_id, amount_input))
	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y + 4))
	employee_bonus_popup.popup(Rect2i(popup_position, Vector2i(250, 112)))
	amount_input.grab_focus()


func _on_employee_bonus_text_submitted(_new_text: String, section: String, employee_id: String, amount_input: LineEdit):
	_on_employee_bonus_ok_pressed(section, employee_id, amount_input)


func _on_employee_bonus_ok_pressed(section: String, employee_id: String, amount_input: LineEdit):
	if ui.employees_manager == null or not ui.employees_manager.has_method("grant_employee_bonus"):
		return
	var result = ui.employees_manager.grant_employee_bonus(section, employee_id, parse_money_input(amount_input.text))
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Prémiu sa nepodarilo uložiť.")))
		return
	hide_employee_bonus_popup()
	hide_employee_detail_popup()
	call_deferred("populate_view")


func parse_money_input(text: String) -> float:
	var cleaned = str(text).strip_edges().replace(",", ".").replace("€", "")
	return max(cleaned.to_float(), 0.0)


func hide_employee_detail_popup():
	hide_employee_bonus_popup()
	if employee_detail_popup != null:
		employee_detail_popup.queue_free()
		employee_detail_popup = null


func hide_employee_bonus_popup():
	if employee_bonus_popup != null:
		employee_bonus_popup.queue_free()
		employee_bonus_popup = null


func get_employee_tooltip(employee_id: String) -> String:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_tooltip"):
		return str(ui.employees_manager.get_employee_tooltip(active_section, employee_id))
	return ""


func get_employee_fund_text(employee_id: String) -> String:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_employee_fund_text"):
		return str(ui.employees_manager.get_employee_fund_text(active_section, employee_id))
	var balance = ui.employees_manager.get_employee_fund_balance(active_section, employee_id)
	return ui.format_signed_hours(balance)


func add_shift_day_cell(employee: Dictionary, day: Dictionary, mode = "day"):
	if mode == "half":
		var cell = HBoxContainer.new()
		cell.custom_minimum_size = Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT)
		cell.add_theme_constant_override("separation", 0)
		ui.employees_days_grid.add_child(cell)
		add_shift_button(employee, day, "am", HALF_DAY_WIDTH, is_month_start(day), cell)
		add_shift_button(employee, day, "pm", HALF_DAY_WIDTH, false, cell)
	else:
		add_shift_button(employee, day, "day", get_day_width(), is_month_start(day), ui.employees_days_grid)


func add_shift_button(employee: Dictionary, day: Dictionary, slot = "", width = -1.0, month_start = false, parent = null):
	var timestamp = int(day["timestamp"])
	var button = Button.new()
	var cell_width = EMPLOYEE_DAY_WIDTH if width <= 0.0 else width
	button.custom_minimum_size = Vector2(cell_width, EMPLOYEE_ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.size_flags_vertical = Control.SIZE_FILL
	button.text = get_shift_text(active_section, str(employee.get("id", "")), timestamp, str(slot))
	var has_night_shift = str(slot) == NIGHT_SHIFT_SLOT and button.text != ""
	var resigned = is_employee_resigned(str(employee.get("id", "")))
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_focus_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	var has_variable_options = has_regular_shift_options(str(employee.get("id", "")))
	if is_brigadier_employee(str(employee.get("id", ""))):
		button.tooltip_text = "Recepčný brigádnik: 4-7 h, poobede aj ☾ 12 h. Mesačný limit je 100 h." if active_section == "Recepcia" else "Brigádnik: zadaj 4-12 hodín. Mesačný limit je 100 hodín."
	elif has_variable_options:
		button.tooltip_text = "Vyber dĺžku zmeny."
	if has_night_shift:
		ui.apply_button_style(button, Color(0.78, 0.78, 0.78) if resigned else get_day_color(day), 0, month_start)
	else:
		ui.apply_button_style(button, Color(0.78, 0.78, 0.78) if resigned else get_day_color(day), 0, month_start)
	if can_change_shift(timestamp) and not resigned:
		if is_brigadier_employee(str(employee.get("id", ""))):
			button.pressed.connect(Callable(self, "_on_brigadier_shift_pressed").bind(str(employee.get("id", "")), timestamp, str(slot), button))
		elif has_variable_options:
			button.pressed.connect(Callable(self, "_on_variable_shift_pressed").bind(str(employee.get("id", "")), timestamp, str(slot), button))
		else:
			button.pressed.connect(Callable(self, "_on_shift_pressed").bind(str(employee.get("id", "")), timestamp, str(slot)))
	else:
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var target_parent = ui.employees_days_grid if parent == null else parent
	target_parent.add_child(button)


func _on_shift_pressed(employee_id: String, timestamp: int, slot = ""):
	if not can_change_shift(timestamp):
		return
	if (is_half_day_section(active_section) or str(slot) == "day") and ui.employees_manager != null and ui.employees_manager.has_method("toggle_shift_slot"):
		ui.employees_manager.toggle_shift_slot(active_section, employee_id, timestamp, str(slot))
	elif ui.employees_manager != null and ui.employees_manager.has_method("toggle_shift"):
		ui.employees_manager.toggle_shift(active_section, employee_id, timestamp)
	call_deferred("populate_view")


func _on_brigadier_shift_pressed(employee_id: String, timestamp: int, slot = "", source_button: Button = null):
	if not can_change_shift(timestamp):
		return
	var effective_slot = get_brigadier_pressed_slot(employee_id, timestamp, str(slot))
	pending_brigadier_shift = {
		"section": active_section,
		"employee_id": employee_id,
		"timestamp": timestamp,
		"slot": effective_slot
	}
	if get_brigadier_shift_hours(employee_id, timestamp, effective_slot) > 0.0:
		apply_brigadier_shift_hours(0.0)
		return
	show_brigadier_hours_popup(source_button)


func apply_brigadier_shift_hours(hours: float):
	if pending_brigadier_shift.is_empty() or ui.employees_manager == null or not ui.employees_manager.has_method("set_brigadier_shift_hours"):
		return
	var result = ui.employees_manager.set_brigadier_shift_hours(
		str(pending_brigadier_shift.get("section", active_section)),
		str(pending_brigadier_shift.get("employee_id", "")),
		int(pending_brigadier_shift.get("timestamp", 0)),
		str(pending_brigadier_shift.get("slot", "")),
		hours
	)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Hodiny sa nepodarilo uložiť.")))
		return
	hide_brigadier_hours_popup()
	call_deferred("populate_view")


func show_brigadier_hours_popup(source_button: Button):
	hide_brigadier_hours_popup()
	brigadier_hours_popup = PopupPanel.new()
	brigadier_hours_popup.name = "BrigadierHoursPopup"
	add_child(brigadier_hours_popup)
	var menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 0)
	brigadier_hours_popup.add_child(menu)
	var options = get_brigadier_hour_options()
	for hours in options:
		var option = Button.new()
		option.text = get_brigadier_hour_option_text(float(hours))
		option.custom_minimum_size = Vector2(72, 28)
		apply_hour_option_button_style(option)
		var validation = can_set_brigadier_shift_hours(float(hours))
		option.disabled = not bool(validation.get("ok", true))
		if option.disabled:
			option.tooltip_text = str(validation.get("message", "Túto zmenu nie je možné zadať."))
		option.pressed.connect(Callable(self, "_on_brigadier_hours_selected").bind(float(hours)))
		menu.add_child(option)
	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y))
	brigadier_hours_popup.popup(Rect2i(popup_position, Vector2i(88, max(32, options.size() * 28))))


func _on_brigadier_hours_selected(hours: float):
	apply_brigadier_shift_hours(hours)


func _on_variable_shift_pressed(employee_id: String, timestamp: int, slot = "", source_button: Button = null):
	if not can_change_shift(timestamp):
		return
	pending_variable_shift = {
		"section": active_section,
		"employee_id": employee_id,
		"timestamp": timestamp,
		"slot": str(slot)
	}
	if get_regular_shift_hours(employee_id, timestamp, str(slot)) > 0.0:
		apply_regular_shift_hours(0.0)
		return
	show_variable_shift_popup(source_button)


func apply_regular_shift_hours(hours: float):
	if pending_variable_shift.is_empty() or ui.employees_manager == null or not ui.employees_manager.has_method("set_shift_hours"):
		return
	var result = ui.employees_manager.set_shift_hours(
		str(pending_variable_shift.get("section", active_section)),
		str(pending_variable_shift.get("employee_id", "")),
		int(pending_variable_shift.get("timestamp", 0)),
		str(pending_variable_shift.get("slot", "")),
		hours
	)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Hodiny sa nepodarilo uložiť.")))
		return
	hide_variable_shift_popup()
	call_deferred("populate_view")


func show_variable_shift_popup(source_button: Button):
	hide_variable_shift_popup()
	variable_shift_popup = PopupPanel.new()
	variable_shift_popup.name = "VariableShiftPopup"
	add_child(variable_shift_popup)
	var menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 0)
	variable_shift_popup.add_child(menu)
	for hours in get_regular_shift_options(str(pending_variable_shift.get("employee_id", ""))):
		var option = Button.new()
		option.text = str(int(hours))
		option.custom_minimum_size = Vector2(72, 28)
		apply_hour_option_button_style(option)
		option.pressed.connect(Callable(self, "_on_variable_shift_hours_selected").bind(float(hours)))
		menu.add_child(option)
	var popup_position = Vector2i(0, 0)
	if source_button != null:
		popup_position = Vector2i(source_button.global_position + Vector2(0, source_button.size.y))
	variable_shift_popup.popup(Rect2i(popup_position, Vector2i(80, 64)))


func _on_variable_shift_hours_selected(hours: float):
	apply_regular_shift_hours(hours)


func apply_hour_option_button_style(button: Button):
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_focus_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.add_theme_color_override("font_disabled_color", Color(0.35, 0.35, 0.35))
	button.add_theme_stylebox_override("normal", make_hour_option_style(Color(0.92, 0.92, 0.86)))
	button.add_theme_stylebox_override("hover", make_hour_option_style(Color(1.0, 0.98, 0.88)))
	button.add_theme_stylebox_override("pressed", make_hour_option_style(Color(0.84, 0.84, 0.76)))
	button.add_theme_stylebox_override("focus", make_hour_option_style(Color(1.0, 0.98, 0.88)))
	button.add_theme_stylebox_override("disabled", make_hour_option_style(Color(0.76, 0.76, 0.70)))


func make_hour_option_style(bg_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color(0.46, 0.46, 0.40)
	style.set_border_width_all(1)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func hide_variable_shift_popup():
	if variable_shift_popup != null:
		variable_shift_popup.queue_free()
		variable_shift_popup = null


func hide_brigadier_hours_popup():
	if brigadier_hours_popup != null:
		brigadier_hours_popup.queue_free()
		brigadier_hours_popup = null


func get_brigadier_pressed_slot(employee_id: String, timestamp: int, slot: String) -> String:
	if active_section == "Recepcia" and slot == "pm" and get_brigadier_shift_hours(employee_id, timestamp, NIGHT_SHIFT_SLOT) > 0.0:
		return NIGHT_SHIFT_SLOT
	return slot


func get_brigadier_hour_options() -> Array:
	var section = str(pending_brigadier_shift.get("section", active_section))
	var slot = str(pending_brigadier_shift.get("slot", ""))
	if section == "Recepcia":
		if slot == "am":
			return [4, 5, 6, 7]
		if slot == "pm":
			return [4, 5, 6, 7, 12]
		if slot == NIGHT_SHIFT_SLOT:
			return [12]
	return [4, 5, 6, 7, 8, 9, 10, 11, 12]


func get_brigadier_hour_option_text(hours: float) -> String:
	var section = str(pending_brigadier_shift.get("section", active_section))
	var slot = str(pending_brigadier_shift.get("slot", ""))
	if section == "Recepcia" and (slot == "pm" or slot == NIGHT_SHIFT_SLOT) and is_equal_approx(hours, 12.0):
		return "☾ 12"
	return str(int(hours))


func can_set_brigadier_shift_hours(hours: float) -> Dictionary:
	if pending_brigadier_shift.is_empty() or ui.employees_manager == null:
		return {"ok": true, "message": ""}
	if ui.employees_manager.has_method("can_set_brigadier_shift_hours"):
		return ui.employees_manager.can_set_brigadier_shift_hours(
			str(pending_brigadier_shift.get("section", active_section)),
			str(pending_brigadier_shift.get("employee_id", "")),
			int(pending_brigadier_shift.get("timestamp", 0)),
			str(pending_brigadier_shift.get("slot", "")),
			hours
		)
	var available_hours = get_brigadier_available_hours()
	if hours > available_hours:
		return {"ok": false, "message": "Mesačný limit brigádnika je 100 hodín."}
	return {"ok": true, "message": ""}


func get_brigadier_available_hours() -> float:
	if pending_brigadier_shift.is_empty() or ui.employees_manager == null or not ui.employees_manager.has_method("get_brigadier_available_hours_for_shift"):
		return 12.0
	return float(ui.employees_manager.get_brigadier_available_hours_for_shift(
		str(pending_brigadier_shift.get("section", active_section)),
		str(pending_brigadier_shift.get("employee_id", "")),
		int(pending_brigadier_shift.get("timestamp", 0)),
		str(pending_brigadier_shift.get("slot", ""))
	))


func get_brigadier_shift_hours(employee_id: String, timestamp: int, slot = "") -> float:
	if ui.employees_manager == null:
		return 0.0
	if ui.employees_manager.has_method("get_shift_hours_slot"):
		return float(ui.employees_manager.get_shift_hours_slot(active_section, employee_id, timestamp, str(slot)))
	if ui.employees_manager.has_method("get_shift_hours"):
		return float(ui.employees_manager.get_shift_hours(active_section, employee_id, timestamp))
	return 0.0


func has_regular_shift_options(employee_id: String) -> bool:
	return get_regular_shift_options(employee_id).size() > 0


func get_regular_shift_options(employee_id: String) -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_regular_shift_options"):
		return ui.employees_manager.get_regular_shift_options(active_section, employee_id)
	return []


func get_regular_shift_hours(employee_id: String, timestamp: int, slot = "") -> float:
	if ui.employees_manager == null:
		return 0.0
	if ui.employees_manager.has_method("get_shift_hours_slot"):
		return float(ui.employees_manager.get_shift_hours_slot(active_section, employee_id, timestamp, str(slot)))
	if ui.employees_manager.has_method("get_shift_hours"):
		return float(ui.employees_manager.get_shift_hours(active_section, employee_id, timestamp))
	return 0.0


func can_change_shift(timestamp: int) -> bool:
	if ui.employees_manager != null and ui.employees_manager.has_method("can_change_shift"):
		return bool(ui.employees_manager.can_change_shift(timestamp))
	return Datum.get_timestamp() < timestamp


func is_brigadier_employee(employee_id: String) -> bool:
	return ui.employees_manager != null and ui.employees_manager.has_method("is_brigadier_employee") and bool(ui.employees_manager.is_brigadier_employee(active_section, employee_id))


func get_shift_text(section: String, employee_id: String, timestamp: int, slot = "") -> String:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_shift_display_text"):
		return str(ui.employees_manager.get_shift_display_text(section, employee_id, timestamp, str(slot)))
	var hours = 0.0
	if is_half_day_section(section) and ui.employees_manager.has_method("get_shift_hours_slot"):
		hours = ui.employees_manager.get_shift_hours_slot(section, employee_id, timestamp, str(slot))
	else:
		hours = ui.employees_manager.get_shift_hours(section, employee_id, timestamp)
	return "" if hours <= 0.0 else ui.format_hours(hours)


func get_day_header(day: Dictionary) -> String:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return "%02d.%02d." % [int(date["day"]), int(date["month"])]


func get_month_fund_text(day: Dictionary) -> String:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	var year = int(date["year"])
	var month = int(date["month"])
	var fund = ui.employees_manager.get_month_work_fund_hours(year, month)
	return "fond za " + get_month_name(month) + ": " + ui.format_hours(fund)


func get_month_name(month: int) -> String:
	match month:
		1:
			return "január"
		2:
			return "február"
		3:
			return "marec"
		4:
			return "apríl"
		5:
			return "máj"
		6:
			return "jún"
		7:
			return "júl"
		8:
			return "august"
		9:
			return "september"
		10:
			return "október"
		11:
			return "november"
		12:
			return "december"
		_:
			return str(month)


func get_day_width() -> float:
	return HALF_DAY_WIDTH * 2 if is_half_day_section(active_section) else EMPLOYEE_DAY_WIDTH


func add_table_separator(days: Array):
	var height = 8.0
	for i in range(EMPLOYEE_FIXED_COLUMNS):
		ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[i], height), Color(0.22, 0.22, 0.22))
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, "", Vector2(get_day_width(), height), Color(0.22, 0.22, 0.22), is_month_start(day))


func add_empty_day_cells(days: Array):
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, "", Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day))


func get_position_tables(section: String) -> Array:
	if section == "Housekeeping":
		return [
			{"title": "Gazdiné", "positions": ["gazdiná"], "mode": "day", "show_dates": true, "meal_row": false, "workload_rows": 1},
			{"title": "Chyžné", "positions": ["chyžná"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici", "positions": ["brigádnik housekeeping"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0}
		]
	if section == "Reštaurácia a bar":
		return [
			{"title": "Vrchní čašníci", "positions": ["vrchný čašník"], "mode": "half", "show_dates": true, "meal_row": true, "workload_rows": [{"label": "hodiny čašníkov", "kind": "waiters"}]},
			{"title": "Čašníci", "positions": ["čašník"], "mode": "half", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici", "positions": ["brigádnik čašník"], "mode": "half", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Barmani", "positions": ["barman"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": [{"label": "bar", "kind": "bar"}]}
		]
	if section == "Recepcia":
		return [
			{
				"title": "Vedúci recepcie",
				"positions": ["vedúci recepcie"],
				"mode": "half",
				"show_dates": true,
				"meal_row": false,
				"workload_rows": [
					{"label": "odchody / príchody", "kind": "flow"},
					{"label": "hodiny práce", "kind": "hours"}
				]
			},
			{"title": "Denní recepční", "positions": ["denný recepčný", "denná recepčná"], "mode": "half", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici", "positions": ["brigádnik recepcia"], "mode": "half", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Noční recepční", "positions": ["nočný recepčný", "nočná recepčná"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0}
		]
	if section == "Kuchyňa":
		return [
			{"title": "Šéfkuchári", "positions": ["šéfkuchár"], "mode": "day", "show_dates": true, "meal_row": true, "workload_rows": [{"label": "hodiny kuchárov", "kind": "cook"}]},
			{"title": "Kuchári", "positions": ["kuchár"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici - kuchyňa", "positions": ["brigádnik kuchyne"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Pomocná sila", "positions": ["pomocná sila"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": [{"label": "hodiny pomocnej sily", "kind": "helper"}]},
			{"title": "Brigádnici - pomocná sila", "positions": ["brigádnik pomocnej sily"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0}
		]
	if section == "Wellness":
		return [
			{
				"title": "Vedúci wellnessu",
				"positions": ["vedúci wellnessu"],
				"mode": "day",
				"show_dates": true,
				"meal_row": false,
				"workload_rows": [
					{"label": "ubytovaní hostia", "kind": "wellness_guests"},
					{"label": "obsluha / upratovanie", "kind": "wellness_max"}
				]
			},
			{"title": "Pracovníci wellnessu", "positions": ["pracovník wellnessu"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Upratovačky wellnessu", "positions": ["upratovačka wellnessu"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Plavčíci", "positions": ["plavčík"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici", "positions": ["brigádnik wellnessu"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Maséri", "positions": ["masér"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Brigádnici - masér", "positions": ["brigádnik masér"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0}
		]
	if section == "Prevádzka a údržba":
		return [
			{"title": "Riaditelia", "positions": ["riaditeľ"], "mode": "day", "show_dates": true, "meal_row": false, "workload_rows": 0},
			{"title": "Prevádzkári", "positions": ["prevádzkár"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Údržbári", "positions": ["údržbár"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0},
			{"title": "Ekonómky", "positions": ["ekonómka"], "mode": "day", "show_dates": false, "meal_row": false, "workload_rows": 0}
		]
	var employees = get_section_employees(section)
	var positions = []
	for employee in employees:
		var position = str(employee.get("position", ""))
		if position != "" and not positions.has(position):
			positions.append(position)
	if positions.is_empty():
		return [{"title": get_section_table_title(section), "positions": [], "mode": "day", "show_dates": true, "meal_row": false, "workload_rows": 1}]
	var result = []
	for position in positions:
		result.append({"title": get_position_title(position, section), "positions": [position], "mode": "day", "show_dates": result.is_empty(), "meal_row": false, "workload_rows": 1})
	return result


func get_employees_for_table(table: Dictionary) -> Array:
	var positions = table.get("positions", [])
	var employees = get_section_employees(active_section)
	if not (positions is Array) or positions.is_empty():
		return employees
	var result = []
	for employee in employees:
		if positions.has(str(employee.get("position", ""))):
			result.append(employee)
	return result


func get_position_title(position: String, section: String) -> String:
	match position:
		"chyžná":
			return "Chyžné"
		"gazdiná":
			return "Gazdiné"
		"brigádnik housekeeping":
			return "Brigádnici"
		"recepčná", "recepčný":
			return "Recepční"
		"vedúci recepcie":
			return "Vedúci recepcie"
		"denný recepčný", "denná recepčná":
			return "Denní recepční"
		"nočný recepčný", "nočná recepčná":
			return "Noční recepční"
		"brigádnik recepcia":
			return "Brigádnici"
		"vrchný čašník":
			return "Vrchní čašníci"
		"čašník":
			return "Čašníci"
		"brigádnik čašník":
			return "Brigádnici"
		"barman":
			return "Barmani"
		"šéfkuchár":
			return "Šéfkuchári"
		"kuchár":
			return "Kuchári"
		"pomocná sila":
			return "Pomocná sila"
		"brigádnik kuchyne":
			return "Brigádnici - kuchyňa"
		"brigádnik pomocnej sily":
			return "Brigádnici - pomocná sila"
		"vedúci wellnessu":
			return "Vedúci wellnessu"
		"pracovník wellnessu":
			return "Pracovníci wellnessu"
		"upratovačka wellnessu":
			return "Upratovačky wellnessu"
		"brigádnik wellnessu":
			return "Brigádnici"
		"plavčík":
			return "Plavčíci"
		"masér":
			return "Maséri"
		"brigádnik masér":
			return "Brigádnici - masér"
		"riaditeľ":
			return "Riaditelia"
		"prevádzkár":
			return "Prevádzkári"
		"údržbár":
			return "Údržbári"
		"ekonómka":
			return "Ekonómky"
		_:
			return get_section_table_title(section)


func get_position_display_name(position: String) -> String:
	match position:
		"brigádnik housekeeping", "brigádnik recepcia", "brigádnik čašník", "brigádnik wellnessu":
			return "brigádnik"
		"brigádnik kuchyne":
			return "brigádnik - kuchyňa"
		"brigádnik pomocnej sily":
			return "brigádnik - pomocná sila"
		"brigádnik masér":
			return "brigádnik - masér"
		_:
			return position


func get_section_table_title(section: String) -> String:
	match section:
		"Housekeeping":
			return "Chyžné"
		"Recepcia":
			return "Recepční"
		"Kuchyňa":
			return "Kuchyňa"
		"Wellness":
			return "Wellness"
		"Prevádzka a údržba":
			return "Prevádzka"
		"Iné":
			return "Iné"
		_:
			return section


func get_section_employees(section: String) -> Array:
	return ui.employees_manager.get_employees(section) if ui.employees_manager != null else []


func is_half_day_section(section: String) -> bool:
	return section in HALF_DAY_SECTIONS


func get_day_color(day: Dictionary) -> Color:
	var holiday = bool(day.get("is_holiday", day.get("holiday", false)))
	var today = bool(day.get("is_today", false)) or is_today(day)
	if today and holiday:
		return Color(0.66, 0.70, 1.0)
	if today:
		return Color(0.78, 0.90, 1.0)
	if holiday:
		return Color(0.88, 0.80, 1.0)
	if int(day.get("weekday_num", day.get("weekday", 0))) == Time.WEEKDAY_SUNDAY:
		return Color(1.0, 0.88, 0.88)
	return Color(0.94, 0.94, 0.94)


func is_today(day: Dictionary) -> bool:
	var day_date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	var today = Datum.get_date_dict()
	return int(day_date["year"]) == int(today["year"]) and int(day_date["month"]) == int(today["month"]) and int(day_date["day"]) == int(today["day"])


func is_month_start(day: Dictionary) -> bool:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return int(date["day"]) == 1
