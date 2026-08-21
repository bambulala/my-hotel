extends Node

var ui
var active_section = "Iné"
var brigadier_hours_popup: PopupPanel
var pending_brigadier_shift = {}
var variable_shift_popup: PopupPanel
var pending_variable_shift = {}
var employee_detail_popup: Control
var employee_detail_modal_layer: Control
var employee_bonus_popup: PopupPanel
var hire_employee_popup: PopupPanel
var promotion_popup: PopupPanel
var safety_training_popup: PopupPanel
var department_upgrade_popup: PopupPanel
var department_upgrade_confirm_popup: PopupPanel
var instant_hiring_confirm_popup: PopupPanel
var pending_department_upgrade_option = {}
var pending_instant_hiring_job_id = ""
var department_upgrade_popup_position = Vector2i.ZERO
var department_upgrade_scroll: ScrollContainer
var department_upgrade_list: VBoxContainer
var department_upgrade_title_label: Label
var department_upgrade_sort_button: OptionButton
var closing_department_upgrade_popup = false
var closing_department_upgrade_confirm_popup = false
var department_actions_row: HBoxContainer
var department_mode_badge: Label
var department_buy_button: Button
var department_hire_button: Button
var department_safety_training_button: Button
var pending_hire_position_after_promotion = ""
var pending_hire_paid_cost = -1.0
var selected_promotion_candidate = {}
var promotion_candidate_buttons = {}
var safety_training_selected = {}
var safety_training_total_label: Label
var department_panel_mode = "employees"
var employee_section_background: TextureRect
var employee_section_background_overlay: ColorRect

const SECONDS_PER_DAY = 86400
const EMPLOYEE_DETAIL_POPUP_SIZE = Vector2i(388, 238)
const EMPLOYEE_FIXED_COLUMNS = 3
const EMPLOYEE_FIXED_WIDTHS = [150, 34, 58]
const EMPLOYEE_DAY_WIDTH = 38
const EMPLOYEE_ROW_HEIGHT = 30

const SECTION_BUTTON_SIZE = Vector2(126, 78)
const SECTION_BUTTON_ACTIVE_SIZE = Vector2(138, 86)
const SECTION_BUTTON_UNLOCKED = Color(0.02, 0.12, 0.08)
const SECTION_BUTTON_ACTIVE = Color(0.07, 0.34, 0.18)
const SECTION_BUTTON_LOCKED = Color(0.07, 0.08, 0.08)
const SECTION_BUTTON_BORDER = Color(0.10, 0.78, 0.42)
const SECTION_BUTTON_ACTIVE_BORDER = Color(0.58, 1.0, 0.72)
const SECTION_BUTTON_LOCKED_BORDER = Color(0.35, 0.35, 0.35)
const HIRE_BUTTON_DARK = Color(0.05, 0.14, 0.24)
const HIRE_BUTTON_MID = Color(0.08, 0.24, 0.38)
const HIRE_BUTTON_ACTIVE = Color(0.18, 0.52, 0.78)
const GREEN_BUTTON_ACTIVE = Color(0.16, 0.50, 0.24)
const HIRE_BUTTON_BORDER = Color(0.35, 0.74, 1.0)
const HIRE_BUTTON_BORDER_SOFT = Color(0.56, 0.84, 1.0)
const WORKLOAD_OK_COLOR = Color(0.78, 1.0, 0.72)
const WORKLOAD_DEFERRED_OK_COLOR = Color(0.48, 0.78, 0.42)
const NIGHT_SHIFT_CELL_COLOR = Color(0.04, 0.10, 0.28)
const CENTER_POPUP_MIN_SIZE = Vector2i(520, 320)
const CENTER_POPUP_MAX_SIZE = Vector2i(720, 520)
const DEPARTMENT_UPGRADE_POPUP_SIZE = Vector2i(820, 580)
const UPGRADE_CONFIRM_POPUP_SIZE = Vector2i(500, 230)
const INSTANT_HIRING_CONFIRM_POPUP_SIZE = Vector2i(500, 210)
const HALF_DAY_SECTIONS = ["Recepcia", "Reštaurácia a bar"]
const HALF_DAY_SLOTS = ["am", "pm"]
const NIGHT_SHIFT_SLOT = "night"
const HALF_DAY_WIDTH = 24
const DEPARTMENT_MODE_EMPLOYEES = "employees"
const DEPARTMENT_MODE_UPGRADES = "upgrades"
const DEPARTMENT_MODE_HIRING = "hiring"
const UPGRADE_SORT_BRANCHES = "branches"
const UPGRADE_SORT_PRICE = "price"
const UPGRADE_SORT_ROOM_PRICE_PERCENT = "room_price_percent"
const UPGRADE_SORT_RATING = "rating"
const UPGRADE_SORT_SATISFACTION = "satisfaction"
const EMPLOYEE_SECTION_BACKGROUND_OVERLAY = Color(0.0, 0.0, 0.0, 0.24)
const EMPLOYEE_SCHEDULE_BUTTON_ALPHA = 0.68

const SECTION_ICONS = {
	"Housekeeping": "res://assets/ui/employee_sections/housekeeping.png",
	"Recepcia": "res://assets/ui/employee_sections/reception.png",
	"Kuchyňa": "res://assets/ui/employee_sections/kitchen.png",
	"Reštaurácia a bar": "res://assets/ui/employee_sections/restaurant_bar.png",
	"Wellness": "res://assets/ui/employee_sections/wellness.png",
	"Prevádzka a údržba": "res://assets/ui/employee_sections/maintenance.png",
	"Iné": "res://assets/ui/employee_sections/other.png"
}

const SECTION_BACKGROUNDS = {
	"Housekeeping": "res://assets/ui/employee_sections/backgrounds/background housekeeping.png",
	"Recepcia": "res://assets/ui/employee_sections/backgrounds/background recepcia.png",
	"Kuchyňa": "res://assets/ui/employee_sections/backgrounds/background kuchyna.png",
	"Reštaurácia a bar": "res://assets/ui/employee_sections/backgrounds/background restauracia_bar.png",
	"Wellness": "res://assets/ui/employee_sections/backgrounds/background wellness.png",
	"Prevádzka a údržba": "res://assets/ui/employee_sections/backgrounds/background prevadzka_udrzba.png",
	"Iné": "res://assets/ui/employee_sections/backgrounds/background ine.png"
}

var department_upgrade_sort_mode = UPGRADE_SORT_BRANCHES

func setup(owner):
	ui = owner


func setup_layout():
	if ui.employees_info != null:
		ui.employees_info.visible = false
	if ui.employees_grid != null:
		ui.employees_grid.visible = false
	setup_employee_section_background()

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
	update_employee_section_background()


func setup_employee_section_background():
	if ui == null or ui.employees_screen == null:
		return
	var background_host = ui.get_node_or_null("Root")
	if background_host == null:
		return
	employee_section_background = background_host.get_node_or_null("EmployeeSectionBackground")
	if employee_section_background == null:
		employee_section_background = TextureRect.new()
		employee_section_background.name = "EmployeeSectionBackground"
		employee_section_background.set_anchors_preset(Control.PRESET_FULL_RECT)
		employee_section_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		employee_section_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		employee_section_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(employee_section_background)
	employee_section_background_overlay = background_host.get_node_or_null("EmployeeSectionBackgroundOverlay")
	if employee_section_background_overlay == null:
		employee_section_background_overlay = ColorRect.new()
		employee_section_background_overlay.name = "EmployeeSectionBackgroundOverlay"
		employee_section_background_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		employee_section_background_overlay.color = EMPLOYEE_SECTION_BACKGROUND_OVERLAY
		employee_section_background_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(employee_section_background_overlay)
	if employee_section_background.get_parent() == background_host:
		background_host.move_child(employee_section_background, 0)
	if employee_section_background_overlay.get_parent() == background_host:
		background_host.move_child(employee_section_background_overlay, min(1, background_host.get_child_count() - 1))
	employee_section_background.visible = false
	employee_section_background_overlay.visible = false


func update_employee_section_background():
	if employee_section_background == null or employee_section_background_overlay == null:
		return
	var texture = load_section_background(str(SECTION_BACKGROUNDS.get(active_section, "")))
	var should_show = texture != null and ui != null and "active_screen" in ui and str(ui.active_screen) == "employees"
	employee_section_background.texture = texture
	employee_section_background.visible = should_show
	employee_section_background_overlay.visible = should_show


func set_employee_section_background_visible(visible: bool):
	update_employee_section_background()
	if employee_section_background != null:
		employee_section_background.visible = visible and employee_section_background.texture != null
	if employee_section_background_overlay != null:
		employee_section_background_overlay.visible = visible and employee_section_background != null and employee_section_background.texture != null


func has_active_employee_section_background() -> bool:
	return employee_section_background != null and employee_section_background.texture != null


func load_section_background(path: String):
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var texture = load(path)
		if texture is Texture2D:
			return texture
	if not FileAccess.file_exists(path):
		return null
	var image = Image.new()
	var result = image.load(path)
	if result != OK:
		push_warning("ui oddelenia debug: pozadie oddelenia sa nepodarilo nacitat: " + path)
		return null
	return ImageTexture.create_from_image(image)


func populate_section_buttons():
	if ui.employees_sections_row == null:
		return
	ui.clear_container(ui.employees_sections_row)
	var sections = ["Iné"]
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_unlocked_sections"):
		sections = ui.departments_manager.get_unlocked_sections()
	elif "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_sections"):
		sections = ui.departments_manager.get_sections()
	if not sections.has(active_section) and not sections.is_empty():
		active_section = str(sections[0])
	for section in sections:
		var section_name = str(section)
		var button = Button.new()
		button.text = ""
		button.custom_minimum_size = SECTION_BUTTON_ACTIVE_SIZE if section_name == active_section else SECTION_BUTTON_SIZE
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = section_name
		apply_section_button_style(button, section_name)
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
	department_upgrade_title_label = title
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
		return "REŠTAURÁCIA
A BAR"
	if section == "Prevádzka a údržba":
		return "PREVÁDZKA
A ÚDRŽBA"
	return section.to_upper()


func is_section_unlocked(section: String) -> bool:
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("is_department_unlocked"):
		return bool(ui.departments_manager.is_department_unlocked(section))
	return section in ["Housekeeping", "Prevádzka a údržba", "Iné"]


func is_operations_section(section: String) -> bool:
	return section == "Prevádzka a údržba"


func apply_section_button_style(button: Button, section: String):
	var unlocked = is_section_unlocked(section)
	var active = section == active_section
	var bg = SECTION_BUTTON_ACTIVE if active else SECTION_BUTTON_UNLOCKED
	var border = SECTION_BUTTON_ACTIVE_BORDER if active else SECTION_BUTTON_BORDER
	if not unlocked:
		bg = SECTION_BUTTON_LOCKED
		border = SECTION_BUTTON_LOCKED_BORDER
	var normal = make_section_button_style(bg, border, 3 if active else 1)
	var hover = make_section_button_style(bg.lightened(0.12), SECTION_BUTTON_ACTIVE_BORDER, 3 if active else 2)
	var pressed = make_section_button_style(bg.darkened(0.08), SECTION_BUTTON_ACTIVE_BORDER, 3 if active else 2)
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


func make_soft_action_style(bg: Color, border: Color, border_width: int = 1) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	style.shadow_size = 4
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func apply_green_action_button_style(button: Button, primary: bool = true):
	var base = GREEN_BUTTON_ACTIVE if primary else Color(0.06, 0.14, 0.09)
	var border = SECTION_BUTTON_ACTIVE_BORDER if primary else SECTION_BUTTON_BORDER
	var width = 3 if primary else 1
	button.add_theme_stylebox_override("normal", make_soft_action_style(base, border, width))
	button.add_theme_stylebox_override("hover", make_soft_action_style(base.lightened(0.12), SECTION_BUTTON_ACTIVE_BORDER, 3 if primary else 2))
	button.add_theme_stylebox_override("pressed", make_soft_action_style(base.darkened(0.08), SECTION_BUTTON_ACTIVE_BORDER, 3 if primary else 2))
	button.add_theme_stylebox_override("focus", make_soft_action_style(base, SECTION_BUTTON_ACTIVE_BORDER, 3 if primary else 2))
	button.add_theme_stylebox_override("disabled", make_soft_action_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER, 1))
	apply_action_button_text_style(button)


func apply_department_upgrade_button_style(button: Button):
	var normal_bg = Color(0.05, 0.28, 0.13)
	var hover_bg = GREEN_BUTTON_ACTIVE
	var pressed_bg = normal_bg.darkened(0.08)
	button.add_theme_stylebox_override("normal", make_soft_action_style(normal_bg, SECTION_BUTTON_BORDER, 1))
	button.add_theme_stylebox_override("hover", make_soft_action_style(hover_bg, SECTION_BUTTON_ACTIVE_BORDER, 2))
	button.add_theme_stylebox_override("pressed", make_soft_action_style(pressed_bg, SECTION_BUTTON_ACTIVE_BORDER, 2))
	button.add_theme_stylebox_override("focus", make_soft_action_style(normal_bg, SECTION_BUTTON_ACTIVE_BORDER, 2))
	button.add_theme_stylebox_override("disabled", make_soft_action_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER, 1))
	apply_action_button_text_style(button)


func apply_blue_action_button_style(button: Button, primary: bool = true):
	var base = HIRE_BUTTON_ACTIVE if primary else HIRE_BUTTON_DARK
	var border = HIRE_BUTTON_BORDER_SOFT if primary else HIRE_BUTTON_BORDER
	var width = 3 if primary else 1
	button.add_theme_stylebox_override("normal", make_soft_action_style(base, border, width))
	button.add_theme_stylebox_override("hover", make_soft_action_style(base.lightened(0.12), HIRE_BUTTON_BORDER_SOFT, 3 if primary else 2))
	button.add_theme_stylebox_override("pressed", make_soft_action_style(base.darkened(0.08), HIRE_BUTTON_BORDER, 3 if primary else 2))
	button.add_theme_stylebox_override("focus", make_soft_action_style(base, HIRE_BUTTON_BORDER_SOFT, 3 if primary else 2))
	button.add_theme_stylebox_override("disabled", make_soft_action_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER, 1))
	apply_action_button_text_style(button)


func apply_hire_position_button_style(button: Button):
	var normal_bg = HIRE_BUTTON_MID
	var hover_bg = HIRE_BUTTON_ACTIVE
	var pressed_bg = normal_bg.darkened(0.08)
	button.add_theme_stylebox_override("normal", make_soft_action_style(normal_bg, HIRE_BUTTON_BORDER, 1))
	button.add_theme_stylebox_override("hover", make_soft_action_style(hover_bg, HIRE_BUTTON_BORDER_SOFT, 2))
	button.add_theme_stylebox_override("pressed", make_soft_action_style(pressed_bg, HIRE_BUTTON_BORDER_SOFT, 2))
	button.add_theme_stylebox_override("focus", make_soft_action_style(normal_bg, HIRE_BUTTON_BORDER_SOFT, 2))
	button.add_theme_stylebox_override("disabled", make_soft_action_style(Color(0.12, 0.12, 0.12), SECTION_BUTTON_LOCKED_BORDER, 1))
	apply_action_button_text_style(button)


func apply_neutral_action_button_style(button: Button):
	button.add_theme_stylebox_override("normal", make_soft_action_style(Color(0.14, 0.15, 0.15), Color(0.46, 0.52, 0.50), 1))
	button.add_theme_stylebox_override("hover", make_soft_action_style(Color(0.19, 0.20, 0.20), Color(0.62, 0.70, 0.66), 1))
	button.add_theme_stylebox_override("pressed", make_soft_action_style(Color(0.10, 0.11, 0.11), Color(0.46, 0.52, 0.50), 1))
	button.add_theme_stylebox_override("focus", make_soft_action_style(Color(0.14, 0.15, 0.15), Color(0.62, 0.70, 0.66), 1))
	apply_action_button_text_style(button)


func apply_action_button_text_style(button: Button):
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.58))


func set_department_panel_mode(mode: String):
	department_panel_mode = mode
	refresh_department_mode_badge()
	refresh_department_action_styles()


func refresh_department_mode_badge():
	if department_mode_badge != null:
		department_mode_badge.visible = false
		department_mode_badge.custom_minimum_size = Vector2.ZERO

func refresh_department_action_styles():
	if department_buy_button != null:
		apply_green_action_button_style(department_buy_button, department_panel_mode == DEPARTMENT_MODE_UPGRADES)
	if department_hire_button != null:
		apply_blue_action_button_style(department_hire_button, department_panel_mode == DEPARTMENT_MODE_HIRING)
	if department_safety_training_button != null:
		apply_green_action_button_style(department_safety_training_button, false)


func setup_department_buy_button():
	department_actions_row = ui.employees_screen.get_node_or_null("DepartmentActionsRow")
	if department_actions_row == null:
		department_actions_row = HBoxContainer.new()
		department_actions_row.name = "DepartmentActionsRow"
		department_actions_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		department_actions_row.size_flags_vertical = Control.SIZE_SHRINK_END
		department_actions_row.add_theme_constant_override("separation", 8)
		ui.employees_screen.add_child(department_actions_row)

	department_mode_badge = department_actions_row.get_node_or_null("DepartmentModeBadge")
	if department_mode_badge == null:
		department_mode_badge = Label.new()
		department_mode_badge.name = "DepartmentModeBadge"
		department_actions_row.add_child(department_mode_badge)
	department_actions_row.move_child(department_mode_badge, 0)
	department_mode_badge.custom_minimum_size = Vector2(210, 34)
	department_mode_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	department_mode_badge.size_flags_vertical = Control.SIZE_SHRINK_END
	department_mode_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	department_mode_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	department_mode_badge.add_theme_font_size_override("font_size", 13)
	refresh_department_mode_badge()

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
	apply_green_action_button_style(department_buy_button)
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
	apply_blue_action_button_style(department_hire_button)
	var hire_callable = Callable(self, "_on_department_hire_pressed")
	if not department_hire_button.pressed.is_connected(hire_callable):
		department_hire_button.pressed.connect(hire_callable)

	department_safety_training_button = department_actions_row.get_node_or_null("DepartmentSafetyTrainingButton")
	if department_safety_training_button == null:
		department_safety_training_button = Button.new()
		department_safety_training_button.name = "DepartmentSafetyTrainingButton"
		department_actions_row.add_child(department_safety_training_button)
	department_safety_training_button.custom_minimum_size = Vector2(170, 34)
	department_safety_training_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	department_safety_training_button.size_flags_vertical = Control.SIZE_SHRINK_END
	department_safety_training_button.add_theme_font_size_override("font_size", 13)
	apply_green_action_button_style(department_safety_training_button, false)
	var training_callable = Callable(self, "_on_safety_training_pressed")
	if not department_safety_training_button.pressed.is_connected(training_callable):
		department_safety_training_button.pressed.connect(training_callable)
	refresh_department_buy_button()


func refresh_department_buy_button():
	if department_buy_button == null:
		return
	department_buy_button.text = "Kúpiť vylepšenia"
	department_buy_button.tooltip_text = "Vylepšenia oddelenia: " + active_section
	department_buy_button.disabled = not is_section_unlocked(active_section)
	if department_hire_button != null:
		department_hire_button.text = "Nový zamestnanec"
		department_hire_button.tooltip_text = "Prijať zamestnanca do oddelenia: " + active_section
		department_hire_button.disabled = not is_section_unlocked(active_section)
	if department_safety_training_button != null:
		var operations_unlocked = is_section_unlocked("Prevádzka a údržba")
		department_safety_training_button.visible = is_operations_section(active_section)
		department_safety_training_button.text = "Školenie BOZP"
		department_safety_training_button.tooltip_text = "Vybrať zamestnancov na pravidelné školenie bezpečnosti pri práci."
		department_safety_training_button.disabled = not operations_unlocked
	refresh_department_mode_badge()
	refresh_department_action_styles()


func _on_department_buy_pressed():
	show_department_upgrade_popup()


func show_department_upgrade_popup():
	hide_department_upgrade_popup()
	set_department_panel_mode(DEPARTMENT_MODE_UPGRADES)
	closing_department_upgrade_popup = false
	department_upgrade_popup = PopupPanel.new()
	department_upgrade_popup.name = "DepartmentUpgradePopup"
	department_upgrade_popup.unresizable = true
	department_upgrade_popup.exclusive = true
	department_upgrade_popup.min_size = DEPARTMENT_UPGRADE_POPUP_SIZE
	department_upgrade_popup.add_theme_stylebox_override("panel", make_center_popup_style(SECTION_BUTTON_BORDER))
	department_upgrade_popup.popup_hide.connect(Callable(self, "_on_department_upgrade_popup_hide"))
	ui.employees_screen.add_child(department_upgrade_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(DEPARTMENT_UPGRADE_POPUP_SIZE.x - 38, DEPARTMENT_UPGRADE_POPUP_SIZE.y - 42)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	department_upgrade_popup.add_child(content)

	var title = Label.new()
	department_upgrade_title_label = title
	title.text = "Vylepšenia: " + active_section
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	content.add_child(create_department_upgrade_sort_row())

	var scroll = ScrollContainer.new()
	department_upgrade_scroll = scroll
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.gui_input.connect(Callable(self, "_on_department_upgrade_wheel"))
	content.add_child(scroll)

	var list = VBoxContainer.new()
	department_upgrade_list = list
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	list.gui_input.connect(Callable(self, "_on_department_upgrade_wheel"))
	scroll.add_child(list)

	var options = sort_department_upgrade_options(get_department_upgrade_options(active_section))
	if options.is_empty():
		var empty = Label.new()
		empty.text = "Žiadne dostupné vylepšenia."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86))
		list.add_child(empty)
	else:
		var last_section_title = ""
		for option in options:
			var section_title = get_department_upgrade_section_title(option)
			if section_title != last_section_title:
				list.add_child(create_department_upgrade_section_label(section_title))
				last_section_title = section_title
			list.add_child(create_department_upgrade_button(option))

	content.add_child(create_center_popup_ok_button(Callable(self, "hide_department_upgrade_popup")))
	department_upgrade_popup.popup_centered(DEPARTMENT_UPGRADE_POPUP_SIZE)
	department_upgrade_popup_position = department_upgrade_popup.position
	lock_department_upgrade_popup_bounds()


func hide_department_upgrade_popup():
	closing_department_upgrade_popup = true
	hide_department_upgrade_confirm_popup()
	if department_upgrade_popup != null:
		department_upgrade_popup.queue_free()
		department_upgrade_popup = null
	department_upgrade_scroll = null
	department_upgrade_list = null
	department_upgrade_title_label = null
	department_upgrade_sort_button = null
	department_upgrade_popup_position = Vector2i.ZERO
	if department_panel_mode == DEPARTMENT_MODE_UPGRADES:
		set_department_panel_mode(DEPARTMENT_MODE_EMPLOYEES)


func _on_department_upgrade_popup_hide():
	if closing_department_upgrade_popup or department_upgrade_popup == null:
		return
	call_deferred("_restore_department_upgrade_popup")


func _restore_department_upgrade_popup():
	if closing_department_upgrade_popup or department_upgrade_popup == null:
		return
	if department_upgrade_popup.visible:
		return
	var restore_position = department_upgrade_popup_position if department_upgrade_popup_position != Vector2i.ZERO else department_upgrade_popup.position
	department_upgrade_popup.popup(Rect2i(restore_position, DEPARTMENT_UPGRADE_POPUP_SIZE))
	lock_department_upgrade_popup_bounds()


func lock_department_upgrade_popup_bounds():
	if department_upgrade_popup == null:
		return
	if department_upgrade_popup_position == Vector2i.ZERO:
		department_upgrade_popup_position = department_upgrade_popup.position
	department_upgrade_popup.min_size = DEPARTMENT_UPGRADE_POPUP_SIZE
	department_upgrade_popup.size = DEPARTMENT_UPGRADE_POPUP_SIZE
	department_upgrade_popup.call_deferred("set_size", DEPARTMENT_UPGRADE_POPUP_SIZE)
	department_upgrade_popup.call_deferred("set_position", department_upgrade_popup_position)


func create_department_upgrade_sort_row() -> HBoxContainer:
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)

	var label = Label.new()
	label.text = "Zoradiť"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.84, 0.95, 0.88))
	label.add_theme_font_size_override("font_size", 13)
	row.add_child(label)

	department_upgrade_sort_button = OptionButton.new()
	department_upgrade_sort_button.custom_minimum_size = Vector2(250, 30)
	department_upgrade_sort_button.add_item("podľa vetiev")
	department_upgrade_sort_button.set_item_metadata(0, UPGRADE_SORT_BRANCHES)
	department_upgrade_sort_button.add_item("od najlacnejšieho")
	department_upgrade_sort_button.set_item_metadata(1, UPGRADE_SORT_PRICE)
	department_upgrade_sort_button.add_item("podľa % zvýšenia ceny ubytovania")
	department_upgrade_sort_button.set_item_metadata(2, UPGRADE_SORT_ROOM_PRICE_PERCENT)
	department_upgrade_sort_button.add_item("podľa zvýšenia hodnotenia")
	department_upgrade_sort_button.set_item_metadata(3, UPGRADE_SORT_RATING)
	department_upgrade_sort_button.add_item("podľa zvýšenia spokojnosti")
	department_upgrade_sort_button.set_item_metadata(4, UPGRADE_SORT_SATISFACTION)
	department_upgrade_sort_button.selected = get_department_upgrade_sort_index(department_upgrade_sort_mode)
	department_upgrade_sort_button.item_selected.connect(Callable(self, "_on_department_upgrade_sort_selected"))
	apply_department_upgrade_sort_button_style(department_upgrade_sort_button)
	row.add_child(department_upgrade_sort_button)
	return row


func get_department_upgrade_sort_index(sort_mode: String) -> int:
	match sort_mode:
		UPGRADE_SORT_PRICE:
			return 1
		UPGRADE_SORT_ROOM_PRICE_PERCENT:
			return 2
		UPGRADE_SORT_RATING:
			return 3
		UPGRADE_SORT_SATISFACTION:
			return 4
		_:
			return 0


func _on_department_upgrade_sort_selected(index: int):
	if department_upgrade_sort_button == null:
		return
	var metadata = department_upgrade_sort_button.get_item_metadata(index)
	department_upgrade_sort_mode = str(metadata) if metadata != null else UPGRADE_SORT_BRANCHES
	refresh_department_upgrade_list()


func apply_department_upgrade_sort_button_style(button: OptionButton):
	var normal = make_soft_action_style(Color(0.04, 0.13, 0.09), SECTION_BUTTON_BORDER, 1)
	var hover = make_soft_action_style(Color(0.07, 0.22, 0.14), SECTION_BUTTON_ACTIVE_BORDER, 1)
	var pressed = make_soft_action_style(Color(0.03, 0.10, 0.07), SECTION_BUTTON_BORDER, 1)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 12)


func refresh_department_upgrade_list():
	if department_upgrade_list == null:
		return
	ui.clear_container(department_upgrade_list)
	if department_upgrade_title_label != null:
		department_upgrade_title_label.text = "Vylepšenia: " + active_section
	if department_upgrade_sort_button != null:
		department_upgrade_sort_button.selected = get_department_upgrade_sort_index(department_upgrade_sort_mode)
	var options = sort_department_upgrade_options(get_department_upgrade_options(active_section))
	if options.is_empty():
		var empty = Label.new()
		empty.text = "Žiadne dostupné vylepšenia."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86))
		department_upgrade_list.add_child(empty)
		lock_department_upgrade_popup_bounds()
		return
	var last_section_title = ""
	for option in options:
		var section_title = get_department_upgrade_section_title(option)
		if section_title != last_section_title:
			department_upgrade_list.add_child(create_department_upgrade_section_label(section_title))
			last_section_title = section_title
		department_upgrade_list.add_child(create_department_upgrade_button(option))
	lock_department_upgrade_popup_bounds()


func get_department_upgrade_options(section: String) -> Array:
	if "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("get_department_upgrade_options"):
		return ui.departments_manager.get_department_upgrade_options(section)
	return []


func sort_department_upgrade_options(options: Array) -> Array:
	var sorted = options.duplicate(true)
	sorted.sort_custom(Callable(self, "compare_department_upgrade_options"))
	return sorted


func compare_department_upgrade_options(a: Dictionary, b: Dictionary) -> bool:
	match department_upgrade_sort_mode:
		UPGRADE_SORT_PRICE:
			return compare_department_upgrade_by_price(a, b)
		UPGRADE_SORT_ROOM_PRICE_PERCENT, UPGRADE_SORT_RATING, UPGRADE_SORT_SATISFACTION:
			return compare_department_upgrade_by_effect(a, b, department_upgrade_sort_mode)
		_:
			return compare_department_upgrade_by_branch(a, b)


func compare_department_upgrade_by_price(a: Dictionary, b: Dictionary) -> bool:
	var price_a = float(a.get("price", 0.0))
	var price_b = float(b.get("price", 0.0))
	if not is_equal_approx(price_a, price_b):
		return price_a < price_b
	return compare_department_upgrade_by_branch(a, b)


func compare_department_upgrade_by_effect(a: Dictionary, b: Dictionary, sort_mode: String) -> bool:
	var value_a = get_department_upgrade_effect_sort_value(a, sort_mode)
	var value_b = get_department_upgrade_effect_sort_value(b, sort_mode)
	var has_a = abs(value_a) > 0.000001
	var has_b = abs(value_b) > 0.000001
	if has_a != has_b:
		return has_a
	if has_a and not is_equal_approx(value_a, value_b):
		return value_a > value_b
	return compare_department_upgrade_by_branch(a, b)


func compare_department_upgrade_by_branch(a: Dictionary, b: Dictionary) -> bool:
	var priority_a = get_department_upgrade_branch_priority(a)
	var priority_b = get_department_upgrade_branch_priority(b)
	if priority_a != priority_b:
		return priority_a < priority_b
	var id_compare = compare_upgrade_ids(get_upgrade_sort_id(a), get_upgrade_sort_id(b))
	if id_compare != 0:
		return id_compare < 0
	return str(a.get("title", "")) < str(b.get("title", ""))


func get_department_upgrade_branch_priority(option: Dictionary) -> int:
	var option_type = str(option.get("type", ""))
	var upgrade_id = str(option.get("id", ""))
	if option_type == "json_upgrade":
		return 0
	if option_type == "department_unlock" or upgrade_id.begins_with("department_unlock:"):
		return 10
	if option_type == "housekeeping_upgrade" or upgrade_id == "daily_room_cleaning":
		return 15
	if option_type == "position_unlock" or upgrade_id.begins_with("position_unlock:"):
		return 20
	if str(upgrade_id) in ["breakfast", "dinner"]:
		return 30
	return 40


func get_upgrade_sort_id(option: Dictionary) -> String:
	var upgrade_id = str(option.get("sequence", option.get("id", "")))
	if upgrade_id.begins_with("department_unlock:"):
		return "900." + upgrade_id.replace("department_unlock:", "")
	if upgrade_id.begins_with("position_unlock:"):
		return "920." + upgrade_id.replace("position_unlock:", "")
	if upgrade_id in ["breakfast", "dinner"]:
		return "930." + upgrade_id
	return upgrade_id


func compare_upgrade_ids(a: String, b: String) -> int:
	var parts_a = a.split(".", false)
	var parts_b = b.split(".", false)
	var max_count = max(parts_a.size(), parts_b.size())
	for i in range(max_count):
		if i >= parts_a.size():
			return -1
		if i >= parts_b.size():
			return 1
		var part_a = str(parts_a[i])
		var part_b = str(parts_b[i])
		var numeric_a = part_a.is_valid_int()
		var numeric_b = part_b.is_valid_int()
		if numeric_a and numeric_b:
			var number_a = int(part_a)
			var number_b = int(part_b)
			if number_a != number_b:
				return -1 if number_a < number_b else 1
		elif part_a != part_b:
			return -1 if part_a < part_b else 1
	return 0


func get_department_upgrade_effect_sort_value(option: Dictionary, sort_mode: String) -> float:
	var total = 0.0
	var effects = option.get("effects", [])
	if not (effects is Array):
		return 0.0
	for effect in effects:
		if not (effect is Dictionary):
			continue
		total += get_department_upgrade_single_effect_sort_value(effect, sort_mode)
	return total


func get_department_upgrade_single_effect_sort_value(effect: Dictionary, sort_mode: String) -> float:
	var effect_type = str(effect.get("type", effect.get("key", effect.get("id", ""))))
	var value = float(effect.get("value", 0.0))
	match sort_mode:
		UPGRADE_SORT_ROOM_PRICE_PERCENT:
			return value if effect_type == "price_bonus_percent" else 0.0
		UPGRADE_SORT_RATING:
			if effect_type == "review_rating_shift_delta" or effect_type.find("rating") >= 0:
				return value
		UPGRADE_SORT_SATISFACTION:
			if effect_type.find("satisfaction") >= 0:
				return value
	return 0.0


func create_department_upgrade_button(option: Dictionary) -> Button:
	var button = Button.new()
	var price = float(option.get("price", 0.0))
	button.text = get_department_upgrade_icon(option) + " " + capitalize_first_letter(str(option.get("title", "")))
	var price_label = str(option.get("price_label", ""))
	if price_label != "":
		button.text += " - " + price_label
	if price > 0.0 and "finance_content" in ui and ui.finance_content != null and ui.finance_content.has_method("format_money"):
		button.text += " - " + ui.finance_content.format_money(price)
	var lock_reason = str(option.get("lock_reason", "")).strip_edges()
	if lock_reason != "":
		button.text += " - " + lock_reason
	button.tooltip_text = get_department_upgrade_tooltip(option)
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12)
	apply_department_upgrade_button_style(button)
	button.disabled = bool(option.get("disabled", false)) or bool(option.get("maxed", false)) or not can_afford_department_upgrade(price)
	var option_data = option.duplicate(true)
	button.pressed.connect(Callable(self, "_on_department_upgrade_pressed").bind(option_data))
	button.gui_input.connect(Callable(self, "_on_department_upgrade_wheel"))
	return button


func capitalize_first_letter(text: String) -> String:
	var cleaned = text.strip_edges()
	if cleaned.is_empty():
		return cleaned
	return cleaned.substr(0, 1).to_upper() + cleaned.substr(1)


func get_department_upgrade_icon(option: Dictionary) -> String:
	var option_type = str(option.get("type", ""))
	var upgrade_id = str(option.get("id", "")).to_lower()
	var title = str(option.get("title", "")).to_lower()
	if option_type == "department_unlock" or upgrade_id.begins_with("department_unlock:"):
		return "🔓"
	if option_type == "position_unlock" or upgrade_id.begins_with("position_unlock:"):
		return "👤"
	if upgrade_id == "breakfast" or title.find("raňaj") >= 0:
		return "🍳"
	if upgrade_id == "dinner" or title.find("večer") >= 0:
		return "🍽️"
	if title.find("housekeeping") >= 0 or title.find("uprat") >= 0 or title.find("chyž") >= 0:
		return "🧹"
	if title.find("recep") >= 0:
		return "🛎️"
	if title.find("kuch") >= 0:
		return "🍳"
	if title.find("reštaur") >= 0 or title.find("bar") >= 0:
		return "🍸"
	if title.find("wellness") >= 0:
		return "💆"
	if title.find("prevádz") >= 0 or title.find("údrž") >= 0:
		return "🛠️"
	if title.find("voda") >= 0 or title.find("minerál") >= 0:
		return "💧"
	if title.find("slad") >= 0:
		return "🍬"
	if title.find("ovoc") >= 0:
		return "🍎"
	if title.find("uter") >= 0 or title.find("dekor") >= 0 or title.find("výzd") >= 0:
		return "🎀"
	return "✨"


func create_department_upgrade_section_label(text: String) -> Label:
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(0, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color(0.72, 1.0, 0.78))
	label.add_theme_stylebox_override("normal", make_upgrade_section_label_style())
	label.gui_input.connect(Callable(self, "_on_department_upgrade_wheel"))
	return label


func _on_department_upgrade_wheel(event):
	if department_upgrade_scroll == null:
		return
	if not (event is InputEventMouseButton):
		return
	if not event.pressed:
		return
	var direction = 0
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = 1
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = -1
	if direction == 0:
		return
	var scrollbar = department_upgrade_scroll.get_v_scroll_bar()
	var max_scroll = 0.0
	if scrollbar != null:
		max_scroll = max(scrollbar.max_value - scrollbar.page, 0.0)
	var step = 46.0
	department_upgrade_scroll.scroll_vertical = int(clamp(float(department_upgrade_scroll.scroll_vertical) + direction * step, 0.0, max_scroll))
	get_viewport().set_input_as_handled()


func make_upgrade_section_label_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.13, 0.07, 0.95)
	style.border_color = SECTION_BUTTON_BORDER
	style.set_border_width_all(0)
	style.border_width_bottom = 2
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


func get_department_upgrade_section_title(option: Dictionary) -> String:
	var option_type = str(option.get("type", ""))
	var upgrade_id = str(option.get("id", ""))
	if option_type == "department_unlock" or upgrade_id.begins_with("department_unlock:"):
		return "Oddelenia"
	if option_type == "position_unlock" or upgrade_id.begins_with("position_unlock:"):
		return "Pozície"
	if upgrade_id in ["breakfast", "dinner"]:
		return "Strava"
	return "Vylepšenia"


func get_department_upgrade_tooltip(option: Dictionary) -> String:
	var lock_reason = str(option.get("lock_reason", "")).strip_edges()
	var description = str(option.get("description", "")).strip_edges()
	if description != "":
		return append_lock_reason(get_first_sentence(description), lock_reason)
	var option_type = str(option.get("type", ""))
	var upgrade_id = str(option.get("id", ""))
	if option_type == "position_unlock" or upgrade_id.begins_with("position_unlock:"):
		var position = str(option.get("position", upgrade_id.replace("position_unlock:", "")))
		return append_lock_reason("Odomkne pozíciu: " + get_position_display_name(position) + ".", lock_reason)
	if option_type == "department_unlock" or upgrade_id.begins_with("department_unlock:"):
		var section = upgrade_id.replace("department_unlock:", "")
		return append_lock_reason("Odomkne oddelenie: " + section + ".", lock_reason)
	if upgrade_id == "breakfast":
		return append_lock_reason("Zvýši dopyt po raňajkách pri nastavenej cene.", lock_reason)
	if upgrade_id == "dinner":
		return append_lock_reason("Zvýši dopyt po večeriach pri nastavenej cene.", lock_reason)
	var effects = option.get("effects", [])
	if effects is Array and not effects.is_empty():
		return append_lock_reason(summarize_upgrade_effects(effects), lock_reason)
	return append_lock_reason("Upraví parametre oddelenia.", lock_reason)


func append_lock_reason(text: String, lock_reason: String) -> String:
	if lock_reason.strip_edges() == "":
		return text
	return text + "
" + lock_reason.strip_edges()


func summarize_upgrade_effects(effects: Array) -> String:
	var summaries = PackedStringArray()
	for effect in effects:
		if not (effect is Dictionary):
			continue
		var target = str(effect.get("target", ""))
		var key = str(effect.get("key", effect.get("id", "")))
		match target:
			"extras":
				summaries.append("Pridá extras.")
			"external":
				summaries.append("Zvýši externé tržby.")
			"employees":
				summaries.append("Ovplyvní zamestnancov.")
			"ratings":
				summaries.append("Zlepší hodnotenie hostí.")
			"rooms":
				summaries.append("Ovplyvní izby alebo cenu ubytovania.")
			_:
				if key != "":
					summaries.append("Efekt: " + key + ".")
	if summaries.is_empty():
		return "Upraví parametre oddelenia."
	return " ".join(summaries)


func get_first_sentence(text: String) -> String:
	var cleaned = text.strip_edges().replace("
", " ")
	var dot_index = cleaned.find(".")
	if dot_index >= 0:
		return cleaned.substr(0, dot_index + 1)
	return cleaned


func can_afford_department_upgrade(price: float) -> bool:
	if price <= 0.0:
		return true
	if not ("finance_content" in ui) or ui.finance_content == null:
		return false
	if "current_balance" in ui.finance_content:
		return float(ui.finance_content.current_balance) >= price
	return true


func _on_department_upgrade_pressed(option: Dictionary):
	if bool(option.get("disabled", false)) or bool(option.get("maxed", false)):
		return
	show_department_upgrade_confirm_popup(option)


func show_department_upgrade_confirm_popup(option: Dictionary):
	hide_department_upgrade_confirm_popup()
	closing_department_upgrade_confirm_popup = false
	pending_department_upgrade_option = option.duplicate(true)
	department_upgrade_confirm_popup = PopupPanel.new()
	department_upgrade_confirm_popup.name = "DepartmentUpgradeConfirmPopup"
	department_upgrade_confirm_popup.unresizable = true
	department_upgrade_confirm_popup.exclusive = false
	department_upgrade_confirm_popup.add_theme_stylebox_override("panel", make_center_popup_style(SECTION_BUTTON_BORDER))
	ui.employees_screen.add_child(department_upgrade_confirm_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(440, 0)
	content.add_theme_constant_override("separation", 10)
	department_upgrade_confirm_popup.add_child(content)

	var title = Label.new()
	title.text = "Zakúpiť vylepšenie"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var price = float(option.get("price", 0.0))
	var price_text = ui.finance_content.format_money(price) if "finance_content" in ui and ui.finance_content != null and ui.finance_content.has_method("format_money") else str(price) + " €"
	var question = Label.new()
	question.text = "Naozaj chceš zakúpiť „%s“ za %s?" % [capitalize_first_letter(str(option.get("title", "vylepšenie"))), price_text]
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_color_override("font_color", Color.WHITE)
	question.add_theme_font_size_override("font_size", 14)
	content.add_child(question)

	var description = Label.new()
	description.text = get_department_upgrade_description(option)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", Color(0.90, 0.96, 0.88))
	description.add_theme_font_size_override("font_size", 13)
	content.add_child(description)

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var yes_button = Button.new()
	yes_button.text = "Áno"
	yes_button.custom_minimum_size = Vector2(120, 32)
	apply_green_action_button_style(yes_button, true)
	yes_button.pressed.connect(Callable(self, "_on_department_upgrade_confirmed"))
	buttons.add_child(yes_button)

	var no_button = Button.new()
	no_button.text = "Nie"
	no_button.custom_minimum_size = Vector2(120, 32)
	apply_neutral_action_button_style(no_button)
	no_button.pressed.connect(Callable(self, "hide_department_upgrade_confirm_popup"))
	buttons.add_child(no_button)

	department_upgrade_confirm_popup.popup_centered(UPGRADE_CONFIRM_POPUP_SIZE)
	department_upgrade_confirm_popup.size = UPGRADE_CONFIRM_POPUP_SIZE
	department_upgrade_confirm_popup.call_deferred("set_size", UPGRADE_CONFIRM_POPUP_SIZE)
	department_upgrade_confirm_popup.call_deferred("set_position", get_department_upgrade_confirm_position())


func hide_department_upgrade_confirm_popup():
	closing_department_upgrade_confirm_popup = true
	if department_upgrade_confirm_popup != null:
		department_upgrade_confirm_popup.queue_free()
		department_upgrade_confirm_popup = null
	pending_department_upgrade_option = {}


func _on_department_upgrade_confirm_popup_hide():
	return


func get_department_upgrade_confirm_position() -> Vector2i:
	var base_position = Vector2i.ZERO
	var base_size = Vector2i(ui.employees_screen.size)
	if department_upgrade_popup != null:
		base_position = department_upgrade_popup.position
		base_size = department_upgrade_popup.size
	var target = base_position + Vector2i(
		max(0, int((base_size.x - UPGRADE_CONFIRM_POPUP_SIZE.x) / 2)),
		max(0, int((base_size.y - UPGRADE_CONFIRM_POPUP_SIZE.y) / 2))
	)
	return target


func _on_department_upgrade_confirmed():
	var upgrade_id = str(pending_department_upgrade_option.get("id", ""))
	hide_department_upgrade_confirm_popup()
	_on_department_upgrade_selected(upgrade_id)


func get_department_upgrade_description(option: Dictionary) -> String:
	var lines = get_department_upgrade_effect_lines(option)
	var cost_lines = get_department_upgrade_cost_lines(option)
	for cost_line in cost_lines:
		lines.append(cost_line)
	if not lines.is_empty():
		return "
".join(lines)
	var title = str(option.get("title", "vylepšenie"))
	return "bez číselného efektu: " + title


func get_department_upgrade_cost_detail(option: Dictionary) -> String:
	var lines = get_department_upgrade_cost_lines(option)
	return "
".join(lines)


func get_department_upgrade_effect_lines(option: Dictionary) -> PackedStringArray:
	var lines = PackedStringArray()
	var option_type = str(option.get("type", ""))
	var upgrade_id = str(option.get("id", ""))
	if option_type == "position_unlock" or upgrade_id.begins_with("position_unlock:"):
		var position = str(option.get("position", upgrade_id.replace("position_unlock:", "")))
		lines.append("odomkne pozíciu: " + get_position_display_name(position))
	if option_type == "department_unlock" or upgrade_id.begins_with("department_unlock:"):
		var section = str(option.get("section", upgrade_id.replace("department_unlock:", "")))
		lines.append("odomkne oddelenie: " + section)
	if upgrade_id == "breakfast":
		lines.append("+1 úroveň raňajok")
	elif upgrade_id == "dinner":
		lines.append("+1 úroveň večerí")
	var effects = option.get("effects", [])
	if effects is Array:
		for effect in effects:
			if not (effect is Dictionary):
				continue
			var line = format_department_upgrade_effect(effect)
			if line != "":
				lines.append(line)
	return lines


func get_department_upgrade_cost_lines(option: Dictionary) -> PackedStringArray:
	var lines = PackedStringArray()
	var cost = option.get("cost_breakdown", option.get("cost", {}))
	if not (cost is Dictionary):
		return lines
	var per_room = float(cost.get("per_room", 0.0))
	var per_employee = float(cost.get("per_employee", 0.0))
	if per_room > 0.0:
		lines.append("+" + format_upgrade_money(per_room) + " cena novej izby")
	if per_employee > 0.0:
		lines.append("+" + format_upgrade_money(per_employee) + " cena nového zamestnanca")
	return lines


func format_department_upgrade_effect(effect: Dictionary) -> String:
	var target = str(effect.get("target", ""))
	var effect_type = str(effect.get("type", effect.get("key", effect.get("id", ""))))
	var value = float(effect.get("value", 0.0))
	match effect_type:
		"price_bonus_percent":
			return format_signed_upgrade_percent(value) + " cena ubytovania"
		"price_bonus_flat", "price_bonus_amount":
			return format_signed_upgrade_money(value) + " cena ubytovania"
		"review_rating_shift_delta":
			return format_signed_upgrade_value(value, 3) + " hodnotenie"
		"room_night_fixed_cost_delta":
			return format_signed_upgrade_money(value) + " fix izbonoc"
		"room_night_variable_cost_delta":
			return format_signed_upgrade_money(value) + " var izbonoc"
		"housekeeping_departure_hours_delta":
			return format_signed_upgrade_minutes(value) + " odchod chyžné"
		"housekeeping_stay_hours_delta":
			return format_signed_upgrade_minutes(value) + " pobyt chyžné"
		"housekeeping_fix_hours_delta":
			return format_signed_upgrade_minutes(value) + " fix chyžné"
		"daily_reservation_bonus_percent", "daily_reservation_bonus_percent_set":
			return format_signed_upgrade_percent(value) + " denné rezervácie"
		"unlock_department":
			return "odomkne oddelenie: " + str(effect.get("section", ""))
	if target == "extras" or target == "external":
		return format_extras_upgrade_effect(effect)
	if target == "employees" or target == "zamestnanci":
		return format_employee_upgrade_effect(effect)
	return ""


func format_extras_upgrade_effect(effect: Dictionary) -> String:
	var category = str(effect.get("category", effect.get("type", "extras"))).replace("_", " ")
	var chance = get_first_float_from_keys(effect, ["chance", "chance_per_room", "roll_chance", "probability"], 0.0)
	var min_value = get_first_float_from_keys(effect, ["min", "min_value", "amount_min", "value_min"], 0.0)
	var max_value = get_first_float_from_keys(effect, ["max", "max_value", "amount_max", "value_max"], 0.0)
	var parts = PackedStringArray()
	if chance > 0.0:
		parts.append(format_unsigned_upgrade_percent(chance))
	if min_value > 0.0 or max_value > 0.0:
		parts.append(format_upgrade_money(min_value) + "-" + format_upgrade_money(max_value))
	if parts.is_empty():
		return "+" + category
	return "+" + " ".join(parts) + " " + category


func format_employee_upgrade_effect(effect: Dictionary) -> String:
	var effect_type = str(effect.get("type", effect.get("key", effect.get("id", ""))))
	var value = float(effect.get("value", 0.0))
	if effect_type.find("satisfaction") >= 0:
		return format_signed_upgrade_value(value, 2) + " spokojnosť zamestnancov"
	if effect_type.find("wage") >= 0:
		return format_signed_upgrade_percent(value) + " mzdy"
	return ""


func get_first_float_from_keys(source: Dictionary, keys: Array, default_value: float) -> float:
	for key in keys:
		if source.has(key):
			return float(source.get(key, default_value))
	return default_value


func format_signed_upgrade_percent(value: float) -> String:
	return format_signed_upgrade_value(value * 100.0, 3) + "%"


func format_unsigned_upgrade_percent(value: float) -> String:
	return format_upgrade_number(value * 100.0, 3) + "%"


func format_signed_upgrade_minutes(value: float) -> String:
	return format_signed_upgrade_value(value * 60.0, 1) + " min"


func format_signed_upgrade_hours(value: float) -> String:
	return format_signed_upgrade_value(value, 2) + " h"


func format_signed_upgrade_money(value: float) -> String:
	return format_signed_upgrade_value(value, 2) + " €"


func format_upgrade_money(value: float) -> String:
	return format_upgrade_number(value, 2) + " €"


func format_signed_upgrade_value(value: float, decimals: int = 2) -> String:
	var prefix = "+" if value >= 0.0 else ""
	return prefix + format_upgrade_number(value, decimals)


func format_upgrade_number(value: float, decimals: int = 2) -> String:
	var pattern = "%0." + str(decimals) + "f"
	var text_value = pattern % value
	while text_value.find(".") >= 0 and text_value.ends_with("0"):
		text_value = text_value.substr(0, text_value.length() - 1)
	if text_value.ends_with("."):
		text_value = text_value.substr(0, text_value.length() - 1)
	return text_value.replace(".", ",")

func _on_department_upgrade_selected(upgrade_id: String):
	if not ("departments_manager" in ui) or ui.departments_manager == null or not ui.departments_manager.has_method("buy_department_upgrade"):
		return
	var finance = ui.finance_content if "finance_content" in ui else null
	var result = ui.departments_manager.buy_department_upgrade(active_section, upgrade_id, finance)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Vylepšenie sa nepodarilo kúpiť.")))
		return
	if "hotel_manager" in ui and ui.hotel_manager != null and ui.hotel_manager.has_method("sync_generator_context"):
		ui.hotel_manager.sync_generator_context()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()
	call_deferred("_refresh_section")
	refresh_department_upgrade_list()


func _on_department_hire_pressed():
	show_hire_employee_popup()


func show_hire_employee_popup():
	hide_hire_employee_popup()
	set_department_panel_mode(DEPARTMENT_MODE_HIRING)
	hire_employee_popup = PopupPanel.new()
	hire_employee_popup.name = "HireEmployeePopup"
	hire_employee_popup.unresizable = true
	hire_employee_popup.exclusive = true
	hire_employee_popup.add_theme_stylebox_override("panel", make_hire_center_popup_style())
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
			button.text = "%s - %s" % [capitalize_first_letter(get_position_display_name(str(position))), format_finance_money(hire_cost)]
			button.custom_minimum_size = Vector2(0, 34)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", 12)
			apply_hire_position_button_style(button)
			button.disabled = not can_afford(hire_cost)
			button.pressed.connect(Callable(self, "_on_hire_position_selected").bind(str(position)))
			list.add_child(button)

	content.add_child(create_center_popup_ok_button(Callable(self, "hide_hire_employee_popup"), "blue"))
	hire_employee_popup.popup_centered(get_center_popup_size())
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(hire_employee_popup)


func hide_hire_employee_popup():
	hide_promotion_popup()
	if hire_employee_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(hire_employee_popup)
		hire_employee_popup.queue_free()
		hire_employee_popup = null
	if department_panel_mode == DEPARTMENT_MODE_HIRING:
		set_department_panel_mode(DEPARTMENT_MODE_EMPLOYEES)


func show_promotion_popup(position: String, candidates: Array):
	hide_promotion_popup()
	pending_hire_position_after_promotion = position
	promotion_candidate_buttons = {}
	selected_promotion_candidate = candidates[0].duplicate(true) if not candidates.is_empty() else {}
	promotion_popup = PopupPanel.new()
	promotion_popup.name = "PromotionPopup"
	promotion_popup.unresizable = true
	promotion_popup.exclusive = true
	promotion_popup.add_theme_stylebox_override("panel", make_hire_center_popup_style())
	ui.employees_screen.add_child(promotion_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(460, 0)
	content.add_theme_constant_override("separation", 10)
	promotion_popup.add_child(content)

	var title = Label.new()
	title.text = "Interné povýšenie"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var question = Label.new()
	question.text = "Na pozíciu „%s“ môžeš povýšiť niektorého z hotelových zamestnancov." % capitalize_first_letter(get_position_display_name(position))
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(question)

	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	content.add_child(list)

	for candidate in candidates:
		var button = Button.new()
		button.text = "%s - %s" % [str(candidate.get("name", "")), capitalize_first_letter(get_position_display_name(str(candidate.get("current_position", ""))))]
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		var key = get_promotion_candidate_key(candidate)
		promotion_candidate_buttons[key] = button
		button.pressed.connect(Callable(self, "_on_promotion_candidate_selected").bind(candidate.duplicate(true)))
		list.add_child(button)
	refresh_promotion_candidate_buttons()

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var promote_button = Button.new()
	promote_button.text = "Povýšiť"
	promote_button.custom_minimum_size = Vector2(130, 34)
	apply_blue_action_button_style(promote_button, true)
	promote_button.pressed.connect(Callable(self, "_on_promotion_confirmed"))
	buttons.add_child(promote_button)

	var reject_button = Button.new()
	reject_button.text = "Odmietnuť"
	reject_button.custom_minimum_size = Vector2(130, 34)
	apply_neutral_action_button_style(reject_button)
	reject_button.pressed.connect(Callable(self, "_on_promotion_rejected"))
	buttons.add_child(reject_button)

	promotion_popup.popup_centered(Vector2i(500, 245))
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(promotion_popup)


func _on_promotion_candidate_selected(candidate: Dictionary):
	selected_promotion_candidate = candidate.duplicate(true)
	refresh_promotion_candidate_buttons()


func refresh_promotion_candidate_buttons():
	var selected_key = get_promotion_candidate_key(selected_promotion_candidate)
	for key in promotion_candidate_buttons.keys():
		var button = promotion_candidate_buttons[key]
		if key == selected_key:
			apply_blue_action_button_style(button, true)
		else:
			apply_blue_action_button_style(button, false)


func _on_promotion_confirmed():
	if selected_promotion_candidate.is_empty() or ui.employees_manager == null or not ui.employees_manager.has_method("promote_employee"):
		return
	var result = ui.employees_manager.promote_employee(
		str(selected_promotion_candidate.get("section", "")),
		str(selected_promotion_candidate.get("employee_id", "")),
		str(selected_promotion_candidate.get("target_section", active_section)),
		str(selected_promotion_candidate.get("target_position", pending_hire_position_after_promotion))
	)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Zamestnanca sa nepodarilo povýšiť.")))
		return
	hide_promotion_popup()
	hide_hire_employee_popup()
	call_deferred("_refresh_section")


func _on_promotion_rejected():
	var position = pending_hire_position_after_promotion
	var prepaid_cost = pending_hire_paid_cost
	hide_promotion_popup()
	start_hiring_position_search(position, prepaid_cost)


func hide_promotion_popup():
	if promotion_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(promotion_popup)
		promotion_popup.queue_free()
		promotion_popup = null
	pending_hire_position_after_promotion = ""
	pending_hire_paid_cost = -1.0
	selected_promotion_candidate = {}
	promotion_candidate_buttons = {}


func get_promotion_candidate_key(candidate: Dictionary) -> String:
	return str(candidate.get("section", "")) + "|" + str(candidate.get("employee_id", ""))


func get_promotion_candidates(position: String) -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_promotion_candidates"):
		return ui.employees_manager.get_promotion_candidates(active_section, position)
	return []


func _on_safety_training_pressed():
	show_safety_training_popup()


func show_safety_training_popup():
	hide_safety_training_popup()
	safety_training_selected = {}
	safety_training_popup = PopupPanel.new()
	safety_training_popup.name = "SafetyTrainingPopup"
	safety_training_popup.unresizable = true
	safety_training_popup.exclusive = true
	safety_training_popup.add_theme_stylebox_override("panel", make_center_popup_style(SECTION_BUTTON_BORDER))
	ui.employees_screen.add_child(safety_training_popup)

	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	safety_training_popup.add_child(content)

	var title = Label.new()
	title.text = "Školenie BOZP"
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
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)

	var candidates = get_safety_training_candidates()
	if candidates.is_empty():
		var empty = Label.new()
		empty.text = "Nie sú dostupní žiadni zamestnanci."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86))
		list.add_child(empty)
	else:
		add_safety_training_header(list)
		for candidate in candidates:
			list.add_child(create_safety_training_row(candidate))

	safety_training_total_label = Label.new()
	safety_training_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	safety_training_total_label.add_theme_color_override("font_color", Color.WHITE)
	safety_training_total_label.add_theme_font_size_override("font_size", 14)
	content.add_child(safety_training_total_label)
	update_safety_training_total()

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var confirm_button = Button.new()
	confirm_button.text = "Potvrdiť"
	confirm_button.custom_minimum_size = Vector2(130, 34)
	apply_green_action_button_style(confirm_button, true)
	confirm_button.pressed.connect(Callable(self, "_on_safety_training_confirmed"))
	buttons.add_child(confirm_button)

	var close_button = Button.new()
	close_button.text = "OK"
	close_button.custom_minimum_size = Vector2(130, 34)
	apply_neutral_action_button_style(close_button)
	close_button.pressed.connect(Callable(self, "hide_safety_training_popup"))
	buttons.add_child(close_button)

	safety_training_popup.popup_centered(get_center_popup_size())
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(safety_training_popup)


func add_safety_training_header(list: VBoxContainer):
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	add_safety_training_label(row, "", 32, Color(0.78, 0.95, 0.80))
	add_safety_training_label(row, "Pozícia", 165, Color(0.78, 0.95, 0.80))
	add_safety_training_label(row, "Meno", 160, Color(0.78, 0.95, 0.80))
	add_safety_training_label(row, "Posledné školenie", 150, Color(0.78, 0.95, 0.80))


func create_safety_training_row(candidate: Dictionary) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var checkbox = CheckBox.new()
	checkbox.custom_minimum_size = Vector2(32, 26)
	var key = get_safety_training_candidate_key(candidate)
	checkbox.toggled.connect(Callable(self, "_on_safety_training_toggled").bind(key, candidate.duplicate(true)))
	row.add_child(checkbox)
	add_safety_training_label(row, get_position_display_name(str(candidate.get("position", ""))), 165, Color.WHITE)
	add_safety_training_label(row, str(candidate.get("name", "")), 160, Color.WHITE)
	add_safety_training_label(row, str(candidate.get("last_training", "-")), 150, Color.WHITE)
	return row


func add_safety_training_label(row: HBoxContainer, text: String, width: float, font_color: Color):
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, 24)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", font_color)
	row.add_child(label)


func _on_safety_training_toggled(pressed: bool, key: String, candidate: Dictionary):
	if pressed:
		safety_training_selected[key] = candidate
	else:
		safety_training_selected.erase(key)
	update_safety_training_total()


func update_safety_training_total():
	if safety_training_total_label == null:
		return
	var total = get_safety_training_cost(safety_training_selected.size())
	safety_training_total_label.text = "Cena školenia: " + format_finance_money(total)


func _on_safety_training_confirmed():
	if ui.employees_manager == null or not ui.employees_manager.has_method("schedule_safety_training"):
		return
	var selected = []
	for item in safety_training_selected.values():
		selected.append({
			"section": str(item.get("section", "")),
			"employee_id": str(item.get("employee_id", ""))
		})
	var result = ui.employees_manager.schedule_safety_training(selected)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Školenie BOZP sa nepodarilo zapísať.")))
		return
	hide_safety_training_popup()
	if "finance_content" in ui and ui.finance_content != null and ui.finance_content.has_method("refresh_finances"):
		ui.finance_content.refresh_finances()
	call_deferred("_refresh_section")


func hide_safety_training_popup():
	if safety_training_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(safety_training_popup)
		safety_training_popup.queue_free()
		safety_training_popup = null
	safety_training_selected = {}
	safety_training_total_label = null


func has_blocking_popup_open() -> bool:
	for popup in [
		brigadier_hours_popup,
		variable_shift_popup,
		employee_detail_popup,
		employee_bonus_popup,
		hire_employee_popup,
		promotion_popup,
		safety_training_popup,
		department_upgrade_popup,
		department_upgrade_confirm_popup,
		instant_hiring_confirm_popup
	]:
		if is_popup_open(popup):
			return true
	return false


func is_popup_open(popup) -> bool:
	return popup != null and is_instance_valid(popup) and bool(popup.visible)


func get_safety_training_candidates() -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_safety_training_candidates"):
		return ui.employees_manager.get_safety_training_candidates()
	return []


func get_safety_training_cost(employee_count: int) -> float:
	if ui.employees_manager != null and ui.employees_manager.has_method("calculate_safety_training_cost"):
		return float(ui.employees_manager.calculate_safety_training_cost(employee_count))
	return 0.0


func get_safety_training_candidate_key(candidate: Dictionary) -> String:
	return str(candidate.get("section", "")) + "|" + str(candidate.get("employee_id", ""))


func _on_hire_position_selected(position: String):
	var promotion_candidates = get_promotion_candidates(position)
	if not promotion_candidates.is_empty():
		var finance = ui.finance_content if "finance_content" in ui else null
		if ui.employees_manager == null or not ui.employees_manager.has_method("pay_hire_opening_cost"):
			return
		var payment = ui.employees_manager.pay_hire_opening_cost(active_section, position, finance)
		if not bool(payment.get("ok", false)):
			push_warning(str(payment.get("message", "Pracovné miesto sa nepodarilo otvoriť.")))
			return
		pending_hire_paid_cost = float(payment.get("hire_cost", 0.0))
		if finance != null and finance.has_method("refresh_finances"):
			finance.refresh_finances()
		show_promotion_popup(position, promotion_candidates)
		return
	start_hiring_position_search(position)


func start_hiring_position_search(position: String, prepaid_hire_cost = -1.0):
	if ui.employees_manager == null or not ui.employees_manager.has_method("hire_employee"):
		return
	var finance = ui.finance_content if "finance_content" in ui else null
	var result = ui.employees_manager.hire_employee(active_section, position, finance, prepaid_hire_cost)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Zamestnanca sa nepodarilo prijať.")))
		return
	hide_hire_employee_popup()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()
	call_deferred("_refresh_section")
	if bool(result.get("candidate_ready", false)) and ui != null and ui.has_method("show_hiring_candidate"):
		ui.show_hiring_candidate(result.get("candidate", {}))


func get_hireable_positions(section: String) -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_hireable_positions"):
		return ui.employees_manager.get_hireable_positions(section)
	return []


func get_unlocked_positions(section: String) -> Array:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_unlocked_positions"):
		return ui.employees_manager.get_unlocked_positions(section)
	return get_hireable_positions(section)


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


func get_instant_hiring_cost(job_id: String) -> float:
	if ui.employees_manager != null and ui.employees_manager.has_method("get_hiring_search_instant_cost"):
		return float(ui.employees_manager.get_hiring_search_instant_cost(job_id))
	return 0.0


func _on_instant_hiring_pressed(job_id: String):
	show_instant_hiring_confirm_popup(job_id)


func show_instant_hiring_confirm_popup(job_id: String):
	hide_instant_hiring_confirm_popup()
	var cost = get_instant_hiring_cost(job_id)
	pending_instant_hiring_job_id = job_id
	instant_hiring_confirm_popup = PopupPanel.new()
	instant_hiring_confirm_popup.name = "InstantHiringConfirmPopup"
	instant_hiring_confirm_popup.unresizable = true
	instant_hiring_confirm_popup.exclusive = false
	instant_hiring_confirm_popup.add_theme_stylebox_override("panel", make_center_popup_style(HIRE_BUTTON_BORDER))
	ui.employees_screen.add_child(instant_hiring_confirm_popup)

	var content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(440, 0)
	content.add_theme_constant_override("separation", 12)
	instant_hiring_confirm_popup.add_child(content)

	var title = Label.new()
	title.text = "Inzerovať ponuku"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	content.add_child(title)

	var question = Label.new()
	question.text = "Chceš na túto pozíciu nájsť zamestnanca okamžite za %s?" % format_finance_money(cost)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_color_override("font_color", Color.WHITE)
	question.add_theme_font_size_override("font_size", 14)
	content.add_child(question)

	var buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)

	var yes_button = Button.new()
	yes_button.text = "Áno"
	yes_button.custom_minimum_size = Vector2(120, 32)
	yes_button.disabled = cost > 0.0 and not can_afford(cost)
	apply_blue_action_button_style(yes_button, true)
	yes_button.pressed.connect(Callable(self, "_on_instant_hiring_confirmed"))
	buttons.add_child(yes_button)

	var no_button = Button.new()
	no_button.text = "Nie"
	no_button.custom_minimum_size = Vector2(120, 32)
	apply_neutral_action_button_style(no_button)
	no_button.pressed.connect(Callable(self, "hide_instant_hiring_confirm_popup"))
	buttons.add_child(no_button)

	instant_hiring_confirm_popup.popup_centered(INSTANT_HIRING_CONFIRM_POPUP_SIZE)
	instant_hiring_confirm_popup.size = INSTANT_HIRING_CONFIRM_POPUP_SIZE
	instant_hiring_confirm_popup.call_deferred("set_size", INSTANT_HIRING_CONFIRM_POPUP_SIZE)
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(instant_hiring_confirm_popup)


func hide_instant_hiring_confirm_popup():
	if instant_hiring_confirm_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(instant_hiring_confirm_popup)
		instant_hiring_confirm_popup.queue_free()
		instant_hiring_confirm_popup = null
	pending_instant_hiring_job_id = ""


func _on_instant_hiring_confirmed():
	var job_id = pending_instant_hiring_job_id
	if job_id == "" or ui.employees_manager == null or not ui.employees_manager.has_method("complete_hiring_search_immediately"):
		return
	var finance = ui.finance_content if "finance_content" in ui else null
	var result = ui.employees_manager.complete_hiring_search_immediately(job_id, finance)
	if not bool(result.get("ok", false)):
		push_warning(str(result.get("message", "Zamestnanca sa nepodarilo nájsť.")))
		return
	hide_instant_hiring_confirm_popup()
	if finance != null and finance.has_method("refresh_finances"):
		finance.refresh_finances()
	call_deferred("_refresh_section")
	if ui != null and ui.has_method("show_hiring_candidate"):
		ui.show_hiring_candidate(result.get("candidate", {}))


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
	hide_safety_training_popup()
	active_section = section
	ui.active_employee_section = section
	update_employee_section_background()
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
	if get_unlocked_positions(active_section).size() > 0:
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
	var tables = filter_position_tables_for_unlocked(active_section, get_position_tables(active_section))
	if tables.is_empty():
		populate_empty_section(days)
		return
	add_month_fund_row(days)
	for table_index in range(tables.size()):
		var table = tables[table_index]
		if table_index > 0:
			add_table_separator(days)
		var mode = str(table.get("mode", "day"))
		var show_dates = bool(table.get("show_dates", table_index == 0))
		if show_dates:
			add_table_header(days, "", mode, true)
		if bool(table.get("meal_row", false)):
			add_meal_count_row(days, mode)
		var workload_rows = get_workload_row_configs(table)
		for row_config in workload_rows:
			add_workload_row(days, str(row_config.get("label", "")), mode, str(row_config.get("kind", "default")))
		if show_dates or bool(table.get("meal_row", false)) or not workload_rows.is_empty():
			add_table_separator(days)
		add_table_header(days, str(table.get("title", "")), mode, false)
		var employees = get_employees_for_table(table)
		if employees.is_empty():
			add_unstaffed_position_row(table, days)
		for employee in employees:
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
	var title_text = "" if show_dates else position_title
	var headers = [title_text, "☺", "Fond"]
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


func add_fixed_merged_label_row(text: String, row_color: Color):
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT)
	holder.clip_contents = false
	ui.employees_fixed_grid.add_child(holder)

	var label = ui.add_grid_label(holder, text, Vector2(get_fixed_width(), EMPLOYEE_ROW_HEIGHT), row_color, false, false, "", false, 12)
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
	style.bg_color = get_employee_schedule_cell_style_color(Color.WHITE)
	style.border_color = Color.BLACK if is_month_start(day) else Color(0.62, 0.62, 0.62)
	style.set_border_width_all(1)
	if is_month_start(day):
		style.border_width_left = 4
	style.content_margin_left = 6
	badge.add_theme_stylebox_override("normal", style)
	holder.add_child(badge)


func get_employee_schedule_cell_style_color(color: Color) -> Color:
	if not has_active_employee_section_background():
		return color
	var result = color
	result.a = min(result.a, 0.64)
	return result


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
		var cell_color = get_workload_cell_color(day, status, text, str(row_kind))
		var tooltip = str(status.get("tooltip", ""))
		if mode == "half":
			add_split_workload_day_cell(day, status, str(row_kind))
		else:
			var label = ui.add_grid_label(ui.employees_days_grid, text, Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), cell_color, is_month_start(day), false, tooltip, false, 11)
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
	if bool(status.get("deferred_ok", false)):
		return status.get("color", WORKLOAD_DEFERRED_OK_COLOR)
	if text.to_lower() == "ok" and not bool(status.get("warning", false)):
		return WORKLOAD_OK_COLOR
	if text != "":
		return status.get("color", get_day_color(day))
	return get_day_color(day)


func add_employee_row(employee: Dictionary, days: Array, mode = "day"):
	if is_hiring_pending_row(employee):
		add_hiring_pending_row(employee, days)
		return
	if is_promotion_ghost_row(employee):
		add_promotion_ghost_row(employee, days, mode)
		return
	var employee_id = str(employee.get("id", ""))
	add_employee_name_button(employee)
	add_employee_satisfaction_cell(employee)
	var fund_text = get_employee_fund_text(employee_id)
	ui.add_grid_label(ui.employees_fixed_grid, fund_text, Vector2(EMPLOYEE_FIXED_WIDTHS[2], EMPLOYEE_ROW_HEIGHT), get_employee_fixed_color(employee), true)
	for day in days:
		add_shift_day_cell(employee, day, mode)


func add_hiring_pending_row(employee: Dictionary, days: Array):
	var name = "hľadá sa"
	if bool(employee.get("candidate_ready", false)):
		name = "čaká na potvrdenie"
	add_hiring_pending_name_cell(employee, name)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[1], EMPLOYEE_ROW_HEIGHT), get_hiring_pending_row_color(), false)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[2], EMPLOYEE_ROW_HEIGHT), get_hiring_pending_row_color(), true)
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, "", Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), get_hiring_pending_day_color(day), is_month_start(day))


func add_hiring_pending_name_cell(employee: Dictionary, name: String):
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT)
	panel.tooltip_text = get_hiring_pending_tooltip(employee)
	panel.add_theme_stylebox_override("panel", make_hiring_pending_cell_style(false))
	ui.employees_fixed_grid.add_child(panel)

	var row = HBoxContainer.new()
	row.custom_minimum_size = Vector2(EMPLOYEE_FIXED_WIDTHS[0] - 10, EMPLOYEE_ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	panel.add_child(row)

	var label = Label.new()
	label.text = name
	label.custom_minimum_size = Vector2(0, EMPLOYEE_ROW_HEIGHT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)

	if bool(employee.get("candidate_ready", false)):
		return
	var job_id = str(employee.get("id", ""))
	if job_id == "":
		return
	var button = Button.new()
	button.text = "📢"
	button.custom_minimum_size = Vector2(26, 24)
	button.tooltip_text = "nájsť zamestnanca za poplatok"
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	apply_instant_hiring_button_style(button)
	var cost = get_instant_hiring_cost(job_id)
	button.disabled = cost > 0.0 and not can_afford(cost)
	button.pressed.connect(Callable(self, "_on_instant_hiring_pressed").bind(job_id))
	row.add_child(button)


func get_hiring_pending_row_color() -> Color:
	return Color(0.72, 0.72, 0.68)


func get_hiring_pending_day_color(day: Dictionary) -> Color:
	return get_day_color(day).darkened(0.18)


func make_hiring_pending_cell_style(thick_left: bool) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = get_employee_schedule_button_color(get_hiring_pending_row_color())
	style.border_color = Color(0.45, 0.45, 0.42)
	style.set_border_width_all(1)
	if thick_left:
		style.border_width_left = 3
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func apply_instant_hiring_button_style(button: Button):
	var normal = make_instant_hiring_button_style(Color(0.17, 0.29, 0.42), Color(0.58, 0.82, 1.0))
	var hover = make_instant_hiring_button_style(Color(0.22, 0.39, 0.56), Color(0.76, 0.92, 1.0))
	var pressed = make_instant_hiring_button_style(Color(0.11, 0.20, 0.30), Color(0.42, 0.66, 0.90))
	var disabled = make_instant_hiring_button_style(Color(0.22, 0.22, 0.22), Color(0.42, 0.42, 0.42))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.70, 0.70, 0.70))


func make_instant_hiring_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 2
	style.content_margin_right = 2
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style


func is_hiring_pending_row(employee: Dictionary) -> bool:
	return bool(employee.get("hiring_pending", false))


func is_promotion_ghost_row(employee: Dictionary) -> bool:
	return bool(employee.get("promotion_ghost", false))


func add_promotion_ghost_row(employee: Dictionary, days: Array, mode = "day"):
	ui.add_grid_label(ui.employees_fixed_grid, str(employee.get("name", "")), Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT), Color(0.74, 0.74, 0.74), false, false, "Zamestnanec bol v tomto mesiaci povýšený z tejto pozície.", false, 12)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[1], EMPLOYEE_ROW_HEIGHT), Color(0.74, 0.74, 0.74), false)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[2], EMPLOYEE_ROW_HEIGHT), Color(0.74, 0.74, 0.74), true)
	for day in days:
		add_shift_day_cell(employee, day, mode)


func get_hiring_pending_tooltip(employee: Dictionary) -> String:
	if bool(employee.get("candidate_ready", false)):
		return "Kandidát je nájdený a čaká na potvrdenie."
	var today = Datum.get_timestamp()
	var ready = int(employee.get("search_ready_timestamp", today))
	var days_left = max(0, int(ceil(float(ready - today) / float(SECONDS_PER_DAY))))
	return "Hľadá sa zamestnanec. Ostáva približne " + str(days_left) + " dní."


func add_unstaffed_position_row(table: Dictionary, days: Array):
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[0], EMPLOYEE_ROW_HEIGHT), Color(0.86, 0.86, 0.86), false, false, "", false, 12)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[1], EMPLOYEE_ROW_HEIGHT), Color(0.86, 0.86, 0.86), false)
	ui.add_grid_label(ui.employees_fixed_grid, "", Vector2(EMPLOYEE_FIXED_WIDTHS[2], EMPLOYEE_ROW_HEIGHT), Color(0.86, 0.86, 0.86), true)
	for day in days:
		ui.add_grid_label(ui.employees_days_grid, "", Vector2(get_day_width(), EMPLOYEE_ROW_HEIGHT), get_day_color(day), is_month_start(day))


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


func make_employee_name_button_style(style_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = get_employee_schedule_button_color(style_color)
	style.border_color = Color(0.45, 0.45, 0.45)
	style.set_border_width_all(1)
	return style


func get_employee_schedule_button_color(color: Color) -> Color:
	if not has_active_employee_section_background():
		return color
	var result = color
	result.a = min(result.a, EMPLOYEE_SCHEDULE_BUTTON_ALPHA)
	return result


func add_employee_satisfaction_cell(employee: Dictionary):
	var display = get_employee_satisfaction_display(employee)
	var cell_color = Color(0.78, 0.78, 0.78) if is_employee_resigned(str(employee.get("id", ""))) else display.get("color", Color.WHITE)
	var label = ui.add_grid_label(
		ui.employees_fixed_grid,
		str(display.get("text", "")),
		Vector2(EMPLOYEE_FIXED_WIDTHS[1], EMPLOYEE_ROW_HEIGHT),
		cell_color,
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

	employee_detail_modal_layer = Control.new()
	employee_detail_modal_layer.name = "EmployeeDetailModalLayer"
	employee_detail_modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	employee_detail_modal_layer.z_index = 200
	ui.employees_screen.add_child(employee_detail_modal_layer)
	employee_detail_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	employee_detail_popup = PanelContainer.new()
	employee_detail_popup.name = "EmployeeDetailPopup"
	employee_detail_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	employee_detail_popup.custom_minimum_size = EMPLOYEE_DETAIL_POPUP_SIZE
	employee_detail_popup.size = EMPLOYEE_DETAIL_POPUP_SIZE
	employee_detail_popup.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	employee_detail_popup.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	employee_detail_modal_layer.add_child(employee_detail_popup)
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
	employee_detail_popup.size = EMPLOYEE_DETAIL_POPUP_SIZE
	employee_detail_popup.global_position = popup_position
	employee_detail_popup.call_deferred("set_size", EMPLOYEE_DETAIL_POPUP_SIZE)
	employee_detail_popup.call_deferred("set", "global_position", Vector2(popup_position))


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


func make_hire_center_popup_style() -> StyleBoxFlat:
	var style = make_center_popup_style(HIRE_BUTTON_BORDER)
	style.bg_color = Color(0.035, 0.055, 0.085, 0.99)
	style.border_color = HIRE_BUTTON_BORDER
	return style


func get_center_popup_size() -> Vector2i:
	var viewport_size = get_viewport().get_visible_rect().size
	var max_width = max(viewport_size.x - 40.0, 320.0)
	var max_height = max(viewport_size.y - 90.0, 240.0)
	var width = min(max(viewport_size.x / 3.0, float(CENTER_POPUP_MIN_SIZE.x)), min(float(CENTER_POPUP_MAX_SIZE.x), max_width))
	var height = min(max(viewport_size.y / 3.0, float(CENTER_POPUP_MIN_SIZE.y)), min(float(CENTER_POPUP_MAX_SIZE.y), max_height))
	return Vector2i(int(width), int(height))


func create_center_popup_ok_button(callback: Callable, style_kind: String = "green") -> Button:
	var button = Button.new()
	button.text = "OK"
	button.custom_minimum_size = Vector2(120, 34)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if style_kind == "blue":
		apply_blue_action_button_style(button, false)
	else:
		apply_green_action_button_style(button, false)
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
	wage_input.text = "%.2f" % float(result.get("wage", wage))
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
	employee_bonus_popup.exclusive = true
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
	employee_bonus_popup.size = Vector2i(250, 112)
	employee_bonus_popup.position = popup_position
	if ui != null and ui.has_method("guard_modal_popup"):
		ui.guard_modal_popup(employee_bonus_popup)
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
		employee_detail_popup = null
	if employee_detail_modal_layer != null:
		employee_detail_modal_layer.queue_free()
		employee_detail_modal_layer = null


func hide_employee_bonus_popup():
	if employee_bonus_popup != null:
		if ui != null and ui.has_method("allow_modal_popup_close"):
			ui.allow_modal_popup_close(employee_bonus_popup)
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
	var schedule_section = get_employee_schedule_section(employee)
	var shift_text = get_shift_text(schedule_section, str(employee.get("id", "")), timestamp, str(slot))
	var night_shift_cell = is_reception_night_shift_cell(employee, shift_text)
	button.text = get_clean_night_shift_text(shift_text) if night_shift_cell else shift_text
	var resigned = is_employee_resigned(str(employee.get("id", ""))) or is_promotion_ghost_row(employee)
	button.add_theme_color_override("font_color", Color.BLACK)
	button.add_theme_color_override("font_hover_color", Color.BLACK)
	button.add_theme_color_override("font_focus_color", Color.BLACK)
	button.add_theme_color_override("font_pressed_color", Color.BLACK)
	button.add_theme_color_override("font_disabled_color", Color(0.25, 0.25, 0.25))
	var has_variable_options = has_regular_shift_options(str(employee.get("id", "")))
	if is_brigadier_employee(str(employee.get("id", ""))):
		if active_section == "Recepcia":
			button.tooltip_text = "Recepčný brigádnik: 4-7 h. Nočné 12 h zmeny odomkne nonstop recepcia." if not is_reception_night_shift_unlocked() else "Recepčný brigádnik: 4-7 h, poobede aj 12 h nočná zmena. Mesačný limit je 100 h."
		else:
			button.tooltip_text = "Brigádnik: zadaj 4-12 hodín. Mesačný limit je 100 hodín."
	elif has_variable_options:
		button.tooltip_text = "Vyber dĺžku zmeny."
	ui.apply_button_style(button, get_employee_schedule_button_color(get_shift_button_color(str(employee.get("id", "")), day, resigned, night_shift_cell)), 0, month_start)
	if night_shift_cell:
		apply_night_shift_button_text_style(button)
	if can_change_shift(timestamp) and not resigned and not is_employee_sick_leave(str(employee.get("id", "")), timestamp):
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


func get_shift_button_color(employee_id: String, day: Dictionary, resigned: bool, night_shift_cell := false) -> Color:
	if resigned:
		return Color(0.78, 0.78, 0.78)
	if night_shift_cell:
		return NIGHT_SHIFT_CELL_COLOR
	var timestamp = int(day["timestamp"])
	if ui.employees_manager != null and ui.employees_manager.has_method("is_paid_vacation_overridden"):
		if bool(ui.employees_manager.is_paid_vacation_overridden(active_section, employee_id, timestamp)):
			return Color(0.92, 0.48, 0.48)
	return get_day_color(day)


func apply_night_shift_button_text_style(button: Button):
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.82, 0.88, 1.0))
	button.add_theme_font_size_override("font_size", 12)


func is_reception_night_shift_cell(employee: Dictionary, text: String) -> bool:
	if active_section != "Recepcia":
		return false
	if text.find("☾") >= 0:
		return true
	var position = str(employee.get("position", ""))
	return ["nočný recepčný", "nočná recepčná", "noÄŤnĂ˝ recepÄŤnĂ˝", "noÄŤnĂˇ recepÄŤnĂˇ"].has(position) and text.strip_edges() != ""


func get_clean_night_shift_text(text: String) -> String:
	return text.replace("☾", "").strip_edges()


func get_employee_schedule_section(employee: Dictionary) -> String:
	return str(employee.get("schedule_section", active_section))


func is_employee_sick_leave(employee_id: String, timestamp: int) -> bool:
	return ui.employees_manager != null and ui.employees_manager.has_method("is_sick_leave_request") and bool(ui.employees_manager.is_sick_leave_request(active_section, employee_id, timestamp))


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
	brigadier_hours_popup.exclusive = true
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
	variable_shift_popup.exclusive = true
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
			return [4, 5, 6, 7, 12] if is_reception_night_shift_unlocked() else [4, 5, 6, 7]
		if slot == NIGHT_SHIFT_SLOT:
			return [12] if is_reception_night_shift_unlocked() else []
	return [4, 5, 6, 7, 8, 9, 10, 11, 12]


func is_reception_night_shift_unlocked() -> bool:
	if ui != null and "departments_manager" in ui and ui.departments_manager != null and ui.departments_manager.has_method("is_reception_night_shift_unlocked"):
		return bool(ui.departments_manager.is_reception_night_shift_unlocked())
	return false


func get_brigadier_hour_option_text(hours: float) -> String:
	var section = str(pending_brigadier_shift.get("section", active_section))
	var slot = str(pending_brigadier_shift.get("slot", ""))
	if section == "Recepcia" and (slot == "pm" or slot == NIGHT_SHIFT_SLOT) and is_equal_approx(hours, 12.0):
		return "12"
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


func filter_position_tables_for_unlocked(section: String, tables: Array) -> Array:
	var unlocked = get_unlocked_positions(section)
	if unlocked.is_empty():
		return []
	var filtered = []
	var filtered_source_indices = []
	var first_context_index = -1
	for index in range(tables.size()):
		var table = tables[index]
		if not (table is Dictionary):
			continue
		if first_context_index == -1:
			var has_context = bool(table.get("show_dates", false)) or bool(table.get("meal_row", false)) or not get_workload_row_configs(table).is_empty()
			if has_context:
				first_context_index = index
		var positions = table.get("positions", [])
		if not (positions is Array) or positions.is_empty():
			continue
		var visible = false
		for position in positions:
			if unlocked.has(str(position)):
				visible = true
				break
		if visible:
			filtered.append(table.duplicate(true))
			filtered_source_indices.append(index)
	if filtered.is_empty():
		return []
	var first_table = filtered[0]
	first_table["show_dates"] = true
	if first_context_index != -1 and first_context_index != int(filtered_source_indices[0]):
		var context_table = tables[first_context_index]
		if bool(context_table.get("meal_row", false)):
			first_table["meal_row"] = true
		var context_rows = get_workload_row_configs(context_table)
		if not context_rows.is_empty():
			var merged_rows = []
			merged_rows.append_array(context_rows)
			merged_rows.append_array(get_workload_row_configs(first_table))
			first_table["workload_rows"] = merged_rows
	filtered[0] = first_table
	return filtered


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
	if ui.employees_manager == null:
		return []
	var employees = ui.employees_manager.get_employees(section).duplicate(true)
	if ui.employees_manager.has_method("get_promotion_ghosts"):
		for ghost in ui.employees_manager.get_promotion_ghosts(section):
			if ghost is Dictionary:
				employees.append(ghost)
	if ui.employees_manager.has_method("get_hiring_searches"):
		for job in ui.employees_manager.get_hiring_searches(section):
			if job is Dictionary:
				employees.append(job)
	return employees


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
