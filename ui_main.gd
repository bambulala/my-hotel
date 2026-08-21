extends Node


class CalendarCanvas:
	extends Control

	var ui
	var canvas_type = ""

	func _draw():
		if ui == null:
			return
		if ui.calendar_ui == null:
			return
		match canvas_type:
			"header":
				ui.calendar_ui.draw_header(self)
			"rooms":
				ui.calendar_ui.draw_rooms(self)
			"body":
				ui.calendar_ui.draw_body(self)

const SECONDS_PER_DAY = 86400
const ROOM_COLUMN_WIDTH = 72
const DAY_WIDTH = 72
const DAY_HALF_WIDTH = DAY_WIDTH / 2
const HEADER_HEIGHT = 36
const ROOM_ROW_HEIGHT = 32
const RESERVATION_VERTICAL_PADDING = 4
const CALENDAR_FUTURE_DAYS = 270
const INITIAL_RATING_VALUE = 1.0
const RESERVATION_COLUMNS = 15
const RESERVATION_COLUMN_WIDTHS = [42, 122, 150, 50, 50, 110, 110, 82, 86, 92, 86, 86, 90, 170, 86]
const GLOBAL_STATUS_WIDTH = 274
const GLOBAL_STATUS_RIGHT_MARGIN = 2
const GLOBAL_STATUS_HEIGHT = 78
const GLOBAL_STATUS_BOTTOM_OFFSET = 2
const GLOBAL_CONTROL_GAP = 4
const NEXT_DAY_BUTTON_HEIGHT = GLOBAL_STATUS_HEIGHT
const NAV_BUTTON_SIZE = Vector2(132, 72)
const NAV_SETTINGS_BUTTON_SIZE = Vector2(72, 72)
const REPORT_DIALOG_BORDER = Color(0.45, 0.76, 1.0)
const BLOCKING_DIALOG_BORDER = Color(0.95, 0.24, 0.24)
const HIRING_DIALOG_BORDER = Color(0.20, 0.86, 0.46)
const DIALOG_DARK_BG = Color(0.025, 0.035, 0.04, 0.97)
const EMPLOYEE_SCHEDULE_CELL_ALPHA = 0.64
const CALENDAR_BACKGROUND_PATH = "res://assets/ui/employee_sections/backgrounds/background kalendar.png"
const FINANCE_BACKGROUND_PATH = "res://assets/ui/employee_sections/backgrounds/background financie.png"
const FINANCE_BACKGROUND_OVERLAY = Color(0.0, 0.0, 0.0, 0.22)
const RESERVATIONS_BACKGROUND_PATH = "res://assets/ui/employee_sections/backgrounds/background rezervacie.png"
const RESERVATIONS_BACKGROUND_OVERLAY = Color(0.0, 0.0, 0.0, 0.22)
var generator
var reservation_source
var calendar_manager
var hotel_manager
var ratings_manager
var rooms_manager
var reservations = []
var calendar_days = []
var calendar_rooms = []
var calendar_cells = {}
var refresh_deferred = false
var calendar_header_grid: Control
var calendar_room_grid: Control
var calendar_body_grid: Control
var reservations_header_scroll: ScrollContainer
var reservations_header_grid: GridContainer
var calendar_header_scroll: ScrollContainer
var calendar_room_scroll: ScrollContainer
var calendar_body_scroll: ScrollContainer
var calendar_horizontal_scrollbar: HScrollBar
var finance_content
var global_date_label: Label
var global_balance_label: Label
var hotel_rating_label: Label
var average_hotel_rating = 1.0
var initial_rating_review_active = true
var active_screen = "calendar"
var next_day_error_dialog: AcceptDialog
var emergency_substitution_dialog: ConfirmationDialog
var external_help_dialog: ConfirmationDialog
var next_day_earnings_dialog: AcceptDialog
var loan_warning_dialog: ConfirmationDialog
var game_over_dialog: AcceptDialog
var hiring_candidate_dialog: ConfirmationDialog
var pending_finance_notification_after_summary = false
var pending_finance_notification = {}
var pending_week_stop_message_after_summary = ""
var pending_hiring_candidates = []
var active_hiring_candidate = {}
var game_over_active = false
var active_employee_section = "Housekeeping"
var employees_sections_row: HBoxContainer
var employees_schedule_split: HBoxContainer
var employees_schedule_scroll: ScrollContainer
var employees_fixed_scroll: ScrollContainer
var employees_days_scroll: ScrollContainer
var employees_fixed_grid: GridContainer
var employees_days_grid: GridContainer
var employees_schedule_grid: GridContainer
var employees_manager
var departments_manager
var performance_debug_enabled = false
var button_signals
var assignment_manager
var reservations_ui
var employees_ui
var calendar_ui
var game_log_manager
var settings_log_text: TextEdit
var settings_log_scroll: ScrollContainer
var next_week_button: Button
var next_day_overlay: Control
var guarded_modal_popups = {}
var calendar_screen_background: TextureRect
var finance_screen_background: TextureRect
var finance_screen_background_overlay: ColorRect
var reservations_screen_background: TextureRect
var reservations_screen_background_overlay: ColorRect

@onready var calendar_screen = $Root/MainLayout/Screens/CalendarScreen
@onready var reservations_screen = $Root/MainLayout/Screens/ReservationsScreen
@onready var employees_screen = $Root/MainLayout/Screens/EmployeesScreen
@onready var finance_screen = $Root/MainLayout/Screens/FinanceScreen
@onready var settings_screen = $Root/MainLayout/Screens/SettingsScreen

@onready var reservations_scroll = $Root/MainLayout/Screens/ReservationsScreen/ReservationsScroll
@onready var reservations_grid = $Root/MainLayout/Screens/ReservationsScreen/ReservationsScroll/ReservationsGrid
@onready var employees_grid = $Root/MainLayout/Screens/EmployeesScreen/EmployeesGrid
@onready var employees_info = $Root/MainLayout/Screens/EmployeesScreen/Info

@onready var calendar_button = $Root/MainLayout/BottomNav/CalendarButton
@onready var reservations_button = $Root/MainLayout/BottomNav/ReservationsButton
@onready var employees_button = $Root/MainLayout/BottomNav/EmployeesButton
@onready var finance_button = $Root/MainLayout/BottomNav/FinanceButton
@onready var settings_button = $Root/MainLayout/BottomNav/SettingsButton
@onready var bottom_nav = $Root/MainLayout/BottomNav
@onready var next_day_button = $Root/MainLayout/NextDayRow/NextDayButton


func _ready():
	print("ui debug: start UI")
	setup_tooltip_theme()
	setup_helper_nodes()
	setup_buttons()
	setup_settings_view()
	setup_calendar_layout()
	setup_reservations_scroll()
	setup_employees_layout()
	setup_global_balance_display()
	setup_next_day_dialogs()
	await get_tree().process_frame
	setup_data_sources()
	setup_assignment_manager()
	setup_hotel_manager_connection()
	setup_finance_connection()
	build_calendar_model()
	load_reservations_from_source()
	recalculate_average_hotel_rating()
	refresh_all_views()
	show_screen("calendar")
	print("ui debug: UI pripravené")


func setup_tooltip_theme():
	var tooltip_theme = Theme.new()
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.04, 0.04, 0.96)
	panel_style.border_color = Color(0.82, 0.76, 0.62, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left = 8
	panel_style.content_margin_right = 8
	panel_style.content_margin_top = 6
	panel_style.content_margin_bottom = 6
	tooltip_theme.set_stylebox("panel", "TooltipPanel", panel_style)
	tooltip_theme.set_color("font_color", "TooltipLabel", Color(0.98, 0.98, 0.94))
	tooltip_theme.set_font_size("font_size", "TooltipLabel", 13)
	var root_control = get_node_or_null("Root")
	if root_control != null and root_control is Control:
		root_control.theme = tooltip_theme


func setup_helper_nodes():
	button_signals = get_node_or_null("UiSignalyTlacidiel")
	assignment_manager = get_node_or_null("PriradovanieRezervacii")
	reservations_ui = get_node_or_null("UiRezervacie")
	employees_ui = get_node_or_null("UiOddelenia")
	calendar_ui = get_node_or_null("UiKalendar")
	setup_calendar_screen_background()
	setup_reservations_screen_background()
	setup_finance_screen_background()

	if button_signals == null:
		push_error("ui debug: UiSignalyTlacidiel node chýba v UI scéne")
	if assignment_manager == null:
		push_error("ui debug: PriradovanieRezervacii node chýba v UI scéne")
	if reservations_ui == null:
		push_error("ui debug: UiRezervacie node chýba v UI scéne")
	if employees_ui == null:
		push_error("ui debug: UiOddelenia node chýba v UI scéne")
	if calendar_ui == null:
		push_error("ui debug: UiKalendar node chýba v UI scéne")

	if reservations_ui != null and reservations_ui.has_method("setup"):
		reservations_ui.setup(self)
	if employees_ui != null and employees_ui.has_method("setup"):
		employees_ui.setup(self)
	if calendar_ui != null and calendar_ui.has_method("setup"):
		calendar_ui.setup(self)


func setup_calendar_screen_background():
	if calendar_screen == null:
		return
	var background_host = get_fullscreen_background_host()
	if background_host == null:
		return
	calendar_screen_background = background_host.get_node_or_null("CalendarScreenBackground")
	if calendar_screen_background == null:
		calendar_screen_background = TextureRect.new()
		calendar_screen_background.name = "CalendarScreenBackground"
		calendar_screen_background.set_anchors_preset(Control.PRESET_FULL_RECT)
		calendar_screen_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		calendar_screen_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		calendar_screen_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(calendar_screen_background)
	move_fullscreen_background_pair_to_back(calendar_screen_background, null)
	calendar_screen_background.texture = load_background_texture(CALENDAR_BACKGROUND_PATH)
	set_calendar_background_visible(false)


func setup_reservations_screen_background():
	if reservations_screen == null:
		return
	var background_host = get_fullscreen_background_host()
	if background_host == null:
		return
	reservations_screen_background = background_host.get_node_or_null("ReservationsScreenBackground")
	if reservations_screen_background == null:
		reservations_screen_background = TextureRect.new()
		reservations_screen_background.name = "ReservationsScreenBackground"
		reservations_screen_background.set_anchors_preset(Control.PRESET_FULL_RECT)
		reservations_screen_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		reservations_screen_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		reservations_screen_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(reservations_screen_background)
	reservations_screen_background_overlay = background_host.get_node_or_null("ReservationsScreenBackgroundOverlay")
	if reservations_screen_background_overlay == null:
		reservations_screen_background_overlay = ColorRect.new()
		reservations_screen_background_overlay.name = "ReservationsScreenBackgroundOverlay"
		reservations_screen_background_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		reservations_screen_background_overlay.color = RESERVATIONS_BACKGROUND_OVERLAY
		reservations_screen_background_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(reservations_screen_background_overlay)
	move_fullscreen_background_pair_to_back(reservations_screen_background, reservations_screen_background_overlay)
	reservations_screen_background.texture = load_background_texture(RESERVATIONS_BACKGROUND_PATH)
	set_reservations_background_visible(false)


func setup_finance_screen_background():
	if finance_screen == null:
		return
	var background_host = get_fullscreen_background_host()
	if background_host == null:
		return
	finance_screen_background = background_host.get_node_or_null("FinanceScreenBackground")
	if finance_screen_background == null:
		finance_screen_background = TextureRect.new()
		finance_screen_background.name = "FinanceScreenBackground"
		finance_screen_background.set_anchors_preset(Control.PRESET_FULL_RECT)
		finance_screen_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		finance_screen_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		finance_screen_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(finance_screen_background)
	finance_screen_background_overlay = background_host.get_node_or_null("FinanceScreenBackgroundOverlay")
	if finance_screen_background_overlay == null:
		finance_screen_background_overlay = ColorRect.new()
		finance_screen_background_overlay.name = "FinanceScreenBackgroundOverlay"
		finance_screen_background_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		finance_screen_background_overlay.color = FINANCE_BACKGROUND_OVERLAY
		finance_screen_background_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		background_host.add_child(finance_screen_background_overlay)
	move_fullscreen_background_pair_to_back(finance_screen_background, finance_screen_background_overlay)
	finance_screen_background.texture = load_background_texture(FINANCE_BACKGROUND_PATH)
	set_finance_background_visible(false)


func get_fullscreen_background_host() -> Control:
	var root = get_node_or_null("Root")
	if root != null and root is Control:
		return root
	return null


func move_fullscreen_background_pair_to_back(background: CanvasItem, overlay: CanvasItem):
	var background_host = get_fullscreen_background_host()
	if background_host == null:
		return
	if background != null and background.get_parent() == background_host:
		background_host.move_child(background, 0)
	if overlay != null and overlay.get_parent() == background_host:
		background_host.move_child(overlay, min(1, background_host.get_child_count() - 1))


func load_background_texture(path: String):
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
		push_warning("ui debug: pozadie sa nepodarilo nacitat: " + path)
		return null
	return ImageTexture.create_from_image(image)


func set_finance_background_visible(visible: bool):
	var has_texture = finance_screen_background != null and finance_screen_background.texture != null
	if finance_screen_background != null:
		finance_screen_background.visible = visible and has_texture
	if finance_screen_background_overlay != null:
		finance_screen_background_overlay.visible = visible and has_texture


func set_reservations_background_visible(visible: bool):
	var has_texture = reservations_screen_background != null and reservations_screen_background.texture != null
	if reservations_screen_background != null:
		reservations_screen_background.visible = visible and has_texture
	if reservations_screen_background_overlay != null:
		reservations_screen_background_overlay.visible = visible and has_texture


func set_calendar_background_visible(visible: bool):
	var has_texture = calendar_screen_background != null and calendar_screen_background.texture != null
	if calendar_screen_background != null:
		calendar_screen_background.visible = visible and has_texture


func has_active_finance_background() -> bool:
	return finance_screen_background != null and finance_screen_background.texture != null


func has_active_reservations_background() -> bool:
	return reservations_screen_background != null and reservations_screen_background.texture != null


func setup_assignment_manager():
	if assignment_manager != null and assignment_manager.has_method("setup"):
		assignment_manager.setup(reservation_source, rooms_manager)
	if reservations_ui != null and reservations_ui.has_method("setup"):
		reservations_ui.setup(self)
	if employees_ui != null and employees_ui.has_method("setup"):
		employees_ui.setup(self)
	if calendar_ui != null and calendar_ui.has_method("setup"):
		calendar_ui.setup(self)


func setup_buttons():
	if button_signals != null and button_signals.has_method("setup"):
		button_signals.setup(self)


func setup_settings_view():
	if settings_screen == null:
		return
	for child in settings_screen.get_children():
		child.queue_free()

	var content = HBoxContainer.new()
	content.name = "SettingsContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	settings_screen.add_child(content)

	var menu = VBoxContainer.new()
	menu.name = "SettingsMenu"
	menu.custom_minimum_size = Vector2(260, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_theme_constant_override("separation", 10)
	content.add_child(menu)

	var log_button = Button.new()
	log_button.text = "Denník"
	log_button.custom_minimum_size = Vector2(240, 46)
	log_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_button.focus_mode = Control.FOCUS_NONE
	log_button.add_theme_font_size_override("font_size", 15)
	apply_dialog_button_style(log_button, Color(0.42, 0.68, 0.95))
	log_button.pressed.connect(Callable(self, "_on_settings_log_button_pressed"))
	menu.add_child(log_button)

	menu.add_child(create_settings_menu_button("Štatistiky", Color(0.36, 0.78, 0.58)))
	menu.add_child(create_settings_menu_button("Uložiť a odísť", Color(0.92, 0.68, 0.30)))
	menu.add_child(create_settings_menu_button("Uložiť", Color(0.70, 0.62, 0.95)))
	menu.add_child(create_settings_menu_button("Zatvoriť hru", Color(0.92, 0.36, 0.36)))

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(spacer)

	var scroll = ScrollContainer.new()
	scroll.name = "LogScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.visible = false
	content.add_child(scroll)
	settings_log_scroll = scroll

	settings_log_text = TextEdit.new()
	settings_log_text.name = "LogText"
	settings_log_text.editable = false
	settings_log_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	settings_log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_log_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_log_text.custom_minimum_size = Vector2(480, 320)
	settings_log_text.add_theme_color_override("font_color", Color(0.94, 0.97, 0.98))
	settings_log_text.add_theme_font_size_override("font_size", 14)
	var text_style = StyleBoxFlat.new()
	text_style.bg_color = Color(0.05, 0.07, 0.07, 0.96)
	text_style.border_color = Color(0.42, 0.68, 0.95)
	text_style.set_border_width_all(1)
	text_style.set_corner_radius_all(6)
	text_style.content_margin_left = 12
	text_style.content_margin_right = 12
	text_style.content_margin_top = 10
	text_style.content_margin_bottom = 10
	settings_log_text.add_theme_stylebox_override("normal", text_style)
	settings_log_text.add_theme_stylebox_override("read_only", text_style)
	scroll.add_child(settings_log_text)

	refresh_settings_log()


func create_settings_menu_button(text: String, border_color: Color) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	apply_dialog_button_style(button, border_color)
	return button


func _on_settings_log_button_pressed():
	if settings_log_scroll == null:
		return
	settings_log_scroll.visible = not settings_log_scroll.visible
	if settings_log_scroll.visible:
		refresh_settings_log()


func refresh_settings_log():
	if settings_log_text == null:
		return
	if game_log_manager == null:
		game_log_manager = get_node_or_null("/root/HotelManagement/Dennik")
	if game_log_manager != null and game_log_manager.has_method("get_plain_text"):
		settings_log_text.text = str(game_log_manager.get_plain_text())
	else:
		settings_log_text.text = "Denník nie je dostupný."

func position_next_day_button_overlay():
	var root = $Root
	var row = next_day_overlay if next_day_overlay != null else next_day_button.get_parent()
	if row.get_parent() != root:
		row.get_parent().remove_child(row)
		root.add_child(row)
	row.name = "NextDayOverlay"
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -(GLOBAL_STATUS_WIDTH + GLOBAL_STATUS_RIGHT_MARGIN)
	row.offset_right = -GLOBAL_STATUS_RIGHT_MARGIN
	row.offset_top = -(GLOBAL_STATUS_BOTTOM_OFFSET + NEXT_DAY_BUTTON_HEIGHT)
	row.offset_bottom = -GLOBAL_STATUS_BOTTOM_OFFSET
	row.custom_minimum_size = Vector2(GLOBAL_STATUS_WIDTH, NEXT_DAY_BUTTON_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.size_flags_vertical = Control.SIZE_SHRINK_END


func setup_next_day_dialogs():
	next_day_error_dialog = AcceptDialog.new()
	next_day_error_dialog.title = "Ďalší deň"
	next_day_error_dialog.ok_button_text = "OK"
	next_day_error_dialog.confirmed.connect(_on_next_day_error_confirmed)
	add_child(next_day_error_dialog)
	apply_dialog_style(next_day_error_dialog, BLOCKING_DIALOG_BORDER)

	emergency_substitution_dialog = ConfirmationDialog.new()
	emergency_substitution_dialog.title = "Chýbajúce zmeny"
	emergency_substitution_dialog.ok_button_text = "Áno"
	emergency_substitution_dialog.cancel_button_text = "Nie"
	emergency_substitution_dialog.confirmed.connect(_on_emergency_substitution_confirmed)
	add_child(emergency_substitution_dialog)
	apply_dialog_style(emergency_substitution_dialog, BLOCKING_DIALOG_BORDER)

	external_help_dialog = ConfirmationDialog.new()
	external_help_dialog.title = "Externá výpomoc"
	external_help_dialog.ok_button_text = "Áno"
	external_help_dialog.cancel_button_text = "Nie"
	external_help_dialog.confirmed.connect(_on_external_help_confirmed)
	add_child(external_help_dialog)
	apply_dialog_style(external_help_dialog, BLOCKING_DIALOG_BORDER)

	next_day_earnings_dialog = AcceptDialog.new()
	next_day_earnings_dialog.title = "Odchody hostí"
	next_day_earnings_dialog.ok_button_text = "OK"
	next_day_earnings_dialog.confirmed.connect(_on_earnings_dialog_confirmed)
	add_child(next_day_earnings_dialog)
	apply_dialog_style(next_day_earnings_dialog, REPORT_DIALOG_BORDER)

	loan_warning_dialog = ConfirmationDialog.new()
	loan_warning_dialog.title = "Nedostatok peňazí"
	loan_warning_dialog.ok_button_text = "Pôžička"
	loan_warning_dialog.cancel_button_text = "Späť"
	loan_warning_dialog.confirmed.connect(_on_loan_warning_confirmed)
	add_child(loan_warning_dialog)
	apply_dialog_style(loan_warning_dialog, BLOCKING_DIALOG_BORDER)

	game_over_dialog = AcceptDialog.new()
	game_over_dialog.title = "Game over"
	game_over_dialog.ok_button_text = "OK"
	add_child(game_over_dialog)
	apply_dialog_style(game_over_dialog, BLOCKING_DIALOG_BORDER)

	hiring_candidate_dialog = ConfirmationDialog.new()
	hiring_candidate_dialog.title = "Nový zamestnanec"
	hiring_candidate_dialog.ok_button_text = "Prijať"
	hiring_candidate_dialog.cancel_button_text = "Odmietnuť"
	hiring_candidate_dialog.confirmed.connect(_on_hiring_candidate_accepted)
	hiring_candidate_dialog.canceled.connect(_on_hiring_candidate_rejected)
	add_child(hiring_candidate_dialog)
	apply_dialog_style(hiring_candidate_dialog, HIRING_DIALOG_BORDER)


func setup_hotel_manager_connection():
	if hotel_manager == null:
		push_warning("ui debug: HotelManagement manager nenajdeny, tlacidlo dalsi den nebude mat logiku")
		return
	var blocked_callable = Callable(self, "_on_manager_next_day_blocked")
	if hotel_manager.has_signal("next_day_blocked") and not hotel_manager.next_day_blocked.is_connected(blocked_callable):
		hotel_manager.next_day_blocked.connect(blocked_callable)
	var emergency_callable = Callable(self, "_on_manager_emergency_substitution_requested")
	if hotel_manager.has_signal("emergency_substitution_requested") and not hotel_manager.emergency_substitution_requested.is_connected(emergency_callable):
		hotel_manager.emergency_substitution_requested.connect(emergency_callable)
	var external_help_callable = Callable(self, "_on_manager_external_help_requested")
	if hotel_manager.has_signal("external_help_requested") and not hotel_manager.external_help_requested.is_connected(external_help_callable):
		hotel_manager.external_help_requested.connect(external_help_callable)
	var day_processed_callable = Callable(self, "_on_manager_day_processed")
	if hotel_manager.has_signal("day_processed") and not hotel_manager.day_processed.is_connected(day_processed_callable):
		hotel_manager.day_processed.connect(day_processed_callable)
	var game_over_callable = Callable(self, "_on_manager_game_over_requested")
	if hotel_manager.has_signal("game_over_requested") and not hotel_manager.game_over_requested.is_connected(game_over_callable):
		hotel_manager.game_over_requested.connect(game_over_callable)


func _on_manager_next_day_blocked(message: String):
	show_next_day_error(message)


func _on_manager_emergency_substitution_requested(message: String):
	if emergency_substitution_dialog == null:
		show_next_day_error(message)
		return
	emergency_substitution_dialog.dialog_text = message
	emergency_substitution_dialog.popup_centered()


func _on_emergency_substitution_confirmed():
	if hotel_manager != null and hotel_manager.has_method("process_next_day_with_emergency_substitution"):
		hotel_manager.process_next_day_with_emergency_substitution(self)



func _on_next_day_error_confirmed():
	continue_after_next_day_report()

func _on_manager_external_help_requested(message: String):
	if external_help_dialog == null:
		show_next_day_error(message)
		return
	external_help_dialog.dialog_text = message
	external_help_dialog.popup_centered()


func _on_external_help_confirmed():
	if hotel_manager != null and hotel_manager.has_method("process_next_day_with_external_help"):
		hotel_manager.process_next_day_with_external_help(self)


func _on_manager_game_over_requested(message: String):
	show_game_over(message)


func _on_manager_day_processed(summary: Dictionary):
	pending_finance_notification = summary.get("finance_notification", {})
	pending_finance_notification_after_summary = true
	queue_hiring_candidates(summary.get("hiring_candidates", []), false)
	pending_week_stop_message_after_summary = str(summary.get("week_stop_message", ""))
	next_day_earnings_dialog.title = "Súhrn týždňa" if summary.has("week_processed_days") else "Súhrn dňa"
	next_day_earnings_dialog.dialog_text = build_next_day_summary_text(summary)
	next_day_earnings_dialog.popup_centered()


func build_next_day_summary_text(summary: Dictionary) -> String:
	var lines = []
	if summary.has("week_processed_days"):
		lines.append("Preskočené dni: " + str(int(summary.get("week_processed_days", 0))))
	lines.append("Dátum: " + format_ui_date(int(summary.get("new_date", Datum.get_timestamp()))))
	lines.append("Zarobené: " + format_table_price(float(summary.get("earned", 0.0))))
	lines.append("Odchody: " + str(int(summary.get("departures", 0))))
	lines.append("Príchody: " + str(int(summary.get("arrivals", 0))))
	lines.append("Nové rezervácie: " + str(int(summary.get("new_reservations", 0))))
	lines.append("Recenzie: " + str(int(summary.get("reviews", 0))))
	var wellness = summary.get("wellness", {})
	if wellness is Dictionary and not wellness.is_empty():
		lines.append("Wellness: hoteloví hostia " + str(int(wellness.get("served_hotel_visitors", 0))) + "/" + str(int(wellness.get("wanted_hotel_visitors", 0))) + ", neupratané " + str(int(wellness.get("dirty_hotel_visitors", 0))) + ", externí " + str(int(wellness.get("served_external_guests", 0))) + "/" + str(int(wellness.get("external_guests", 0))))
	var extras = summary.get("extras", {})
	if extras is Dictionary:
		var massage = extras.get("massage", {})
		if massage is Dictionary and int(massage.get("wanted_hotel_guests", 0)) > 0:
			lines.append("Masáže: " + str(int(massage.get("served_hotel_guests", 0))) + "/" + str(int(massage.get("wanted_hotel_guests", 0))) + ", tržba " + format_table_price(float(massage.get("revenue", 0.0))))
	var maintenance = summary.get("maintenance", {})
	if maintenance is Dictionary and float(maintenance.get("repair_used", 0.0)) > 0.0:
		lines.append("Údržbár opravil technický stav izieb o " + ("%.1f" % float(maintenance.get("repair_used", 0.0))) + " bodu.")
	var room_technical = summary.get("room_technical", {})
	if room_technical is Dictionary:
		var cleanup = room_technical.get("assignment_cleanup", {})
		if cleanup is Dictionary and int(cleanup.get("count", 0)) > 0:
			lines.append("Uzavreté izby zrušili priradenie rezervácií: " + str(int(cleanup.get("count", 0))))
	var repair_warnings = summary.get("room_repair_warnings", [])
	if repair_warnings is Array and not repair_warnings.is_empty():
		var warning_rooms = []
		for warning in repair_warnings:
			if warning is Dictionary:
				var room_number = int(warning.get("room", 0))
				if room_number > 0 and not warning_rooms.has(room_number):
					warning_rooms.append(room_number)
		warning_rooms.sort()
		if not warning_rooms.is_empty():
			lines.append("Izby v havarijnom stave: " + join_int_values(warning_rooms))
		for warning in repair_warnings:
			if false and warning is Dictionary:
				lines.append("Nutná oprava izby č." + str(int(warning.get("room", 0))) + " (" + str(int(round(float(warning.get("condition", 0.0))))) + "/100), cena: " + format_table_price(float(warning.get("cost", 0.0))))
	if int(summary.get("housekeeping_deferred_rooms", 0)) > 0:
		lines.append("Neupratané izby prenesené do ďalšieho dňa: " + str(int(summary.get("housekeeping_deferred_rooms", 0))) + " (" + format_hours(float(summary.get("housekeeping_deferred_hours", 0.0))) + ")")
	var employee_daily = summary.get("employee_daily", {})
	if employee_daily is Dictionary:
		var sick_leaves = employee_daily.get("sick_leaves", [])
		if sick_leaves is Array and not sick_leaves.is_empty():
			for sick in sick_leaves:
				if sick is Dictionary:
					var sick_start = int(sick.get("start", summary.get("new_date", Datum.get_timestamp())))
					var employee_text = str(sick.get("position", "Zamestnanec")) + " " + str(sick.get("name", ""))
					if sick_start > int(summary.get("new_date", Datum.get_timestamp())):
						lines.append(employee_text + " bude PN od " + format_ui_date(sick_start) + "!")
					else:
						lines.append(employee_text + " je PN!")
		var resigned = employee_daily.get("resigned", [])
		if resigned is Array and not resigned.is_empty():
			lines.append("Výpovede zamestnancov: " + join_employee_names(resigned))
	var hiring_candidates = summary.get("hiring_candidates", [])
	if hiring_candidates is Array and not hiring_candidates.is_empty():
		lines.append("Nájdení kandidáti na pracovné miesta: " + str(hiring_candidates.size()))
	if int(summary.get("rejected_removed", 0)) > 0:
		lines.append("Vymazané odmietnuté rezervácie: " + str(int(summary.get("rejected_removed", 0))))
	if int(summary.get("confirmed_rejections", 0)) > 0:
		lines.append("Definitívne odmietnuté potvrdené rezervácie: " + str(int(summary.get("confirmed_rejections", 0))))
		if int(summary.get("confirmed_rejection_reviews", 0)) > 0:
			lines.append("Negatívne recenzie za odmietnutie: " + str(int(summary.get("confirmed_rejection_reviews", 0))))
	if int(summary.get("old_removed", 0)) > 0:
		lines.append("Archivované staré rezervácie: " + str(int(summary.get("old_removed", 0))))
	if bool(summary.get("month_closed", false)):
		lines.append("Mesačné financie boli uzavreté.")
	var events = summary.get("events", [])
	if events is Array and not events.is_empty():
		lines.append("")
		lines.append("Udalosti:")
		for event in events:
			lines.append("- " + format_day_event(event))
	return "\n".join(lines)


func format_day_event(event) -> String:
	if not (event is Dictionary):
		return str(event)
	var title = str(event.get("title", "Udalosť"))
	var description = str(event.get("description", ""))
	var text = title
	if description != "":
		text += ": " + description
	var results = event.get("results", [])
	if results is Array:
		for result in results:
			if result is Dictionary and str(result.get("message", "")) != "":
				text += " (" + str(result.get("message", "")) + ")"
	if str(event.get("type", "")) == "choice":
		text += " [čaká na rozhodnutie]"
	return text


func join_employee_names(items: Array) -> String:
	var names = []
	for item in items:
		if item is Dictionary:
			names.append(str(item.get("name", "")))
		else:
			names.append(str(item))
	return ", ".join(names)


func show_next_day_error(text: String):
	next_day_error_dialog.dialog_text = text
	next_day_error_dialog.popup_centered()
	print("ui debug: Next day stop - ", text)


func recalculate_average_hotel_rating():
	if hotel_manager != null and hotel_manager.has_method("recalculate_average_hotel_rating"):
		average_hotel_rating = float(hotel_manager.recalculate_average_hotel_rating())
	elif ratings_manager != null and ratings_manager.has_method("get_average_hotel_rating"):
		average_hotel_rating = float(ratings_manager.get_average_hotel_rating())
	else:
		average_hotel_rating = INITIAL_RATING_VALUE
	update_global_rating_label()


func sync_average_hotel_rating_from_manager():
	if hotel_manager != null and hotel_manager.has_method("get_average_hotel_rating"):
		average_hotel_rating = float(hotel_manager.get_average_hotel_rating())
	elif ratings_manager != null and ratings_manager.has_method("get_average_hotel_rating"):
		average_hotel_rating = float(ratings_manager.get_average_hotel_rating())
	else:
		average_hotel_rating = INITIAL_RATING_VALUE


func format_rating_value(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")


func join_int_values(values: Array) -> String:
	var parts = PackedStringArray()
	for value in values:
		parts.append(str(int(value)))
	return ", ".join(parts)


func set_review_rating_shift(value: float):
	if ratings_manager != null and ratings_manager.has_method("set_review_rating_shift"):
		ratings_manager.set_review_rating_shift(value)


func refresh_finances_after_day_change():
	if finance_content != null and finance_content.has_method("refresh_finances"):
		finance_content.refresh_finances()
	update_global_balance_label()


func _on_earnings_dialog_confirmed():
	if pending_week_stop_message_after_summary != "":
		var stop_message = pending_week_stop_message_after_summary
		pending_week_stop_message_after_summary = ""
		show_next_day_error(stop_message)
		return
	continue_after_next_day_report()


func continue_after_next_day_report():
	if show_next_hiring_candidate_if_any():
		return
	if pending_finance_notification_after_summary:
		pending_finance_notification_after_summary = false
		check_balance_after_next_day()


func queue_hiring_candidates(candidates, show_now = true):
	if candidates is Dictionary and not candidates.is_empty():
		pending_hiring_candidates.append(candidates)
	elif candidates is Array:
		for candidate in candidates:
			if candidate is Dictionary and not candidate.is_empty():
				pending_hiring_candidates.append(candidate)
	if show_now:
		show_next_hiring_candidate_if_any()


func show_hiring_candidate(candidate: Dictionary):
	queue_hiring_candidates([candidate], true)


func show_next_hiring_candidate_if_any() -> bool:
	if pending_hiring_candidates.is_empty():
		return false
	if has_blocking_popup_open():
		return false
	active_hiring_candidate = pending_hiring_candidates.pop_front()
	if not (active_hiring_candidate is Dictionary) or active_hiring_candidate.is_empty():
		active_hiring_candidate = {}
		return show_next_hiring_candidate_if_any()
	var section = str(active_hiring_candidate.get("section", ""))
	var position = str(active_hiring_candidate.get("position", ""))
	var candidate_name = str(active_hiring_candidate.get("name", ""))
	hiring_candidate_dialog.title = "Nový zamestnanec"
	hiring_candidate_dialog.dialog_text = "Našlo sa obsadenie pracovného miesta.\n\nOddelenie: %s\nPozícia: %s\nMeno: %s\n\nChceš zamestnanca prijať?" % [section, get_position_display_name_for_ui(position), candidate_name]
	hiring_candidate_dialog.popup_centered()
	return true


func _on_hiring_candidate_accepted():
	handle_hiring_candidate_decision(true)


func _on_hiring_candidate_rejected():
	handle_hiring_candidate_decision(false)


func handle_hiring_candidate_decision(accepted: bool):
	if employees_manager == null or active_hiring_candidate.is_empty():
		active_hiring_candidate = {}
		finish_hiring_candidate_flow()
		return
	var job_id = str(active_hiring_candidate.get("id", ""))
	var result = {}
	if accepted and employees_manager.has_method("accept_hiring_candidate"):
		result = employees_manager.accept_hiring_candidate(job_id)
	elif not accepted and employees_manager.has_method("reject_hiring_candidate"):
		result = employees_manager.reject_hiring_candidate(job_id)
	if not bool(result.get("ok", true)):
		show_next_day_error(str(result.get("message", "Zamestnanca sa nepodarilo spracovať.")))
	active_hiring_candidate = {}
	if finance_content != null and finance_content.has_method("refresh_finances"):
		finance_content.refresh_finances()
	if employees_ui != null and employees_ui.has_method("_refresh_section"):
		employees_ui.call_deferred("_refresh_section")
	finish_hiring_candidate_flow()


func finish_hiring_candidate_flow():
	if show_next_hiring_candidate_if_any():
		return
	if pending_finance_notification_after_summary:
		pending_finance_notification_after_summary = false
		check_balance_after_next_day()


func close_debug_autoplay_dialogs():
	for dialog in [
		next_day_error_dialog,
		emergency_substitution_dialog,
		external_help_dialog,
		next_day_earnings_dialog,
		loan_warning_dialog,
		hiring_candidate_dialog
	]:
		if dialog != null:
			dialog.hide()
	pending_hiring_candidates.clear()
	active_hiring_candidate = {}
	pending_finance_notification_after_summary = false
	pending_finance_notification = {}
	pending_week_stop_message_after_summary = ""


func get_position_display_name_for_ui(position: String) -> String:
	if employees_ui != null and employees_ui.has_method("get_position_display_name"):
		return str(employees_ui.get_position_display_name(position))
	return position


func check_balance_after_next_day():
	var notification = pending_finance_notification
	pending_finance_notification = {}
	if not (notification is Dictionary) or notification.is_empty():
		return
	var notification_type = str(notification.get("type", ""))
	var message = str(notification.get("message", ""))
	if notification_type == "game_over":
		show_game_over(message)
		return
	if notification_type == "loan_warning":
		loan_warning_dialog.dialog_text = message
		loan_warning_dialog.popup_centered()

func _on_loan_warning_confirmed():
	show_screen("finance")
	if finance_content != null and finance_content.has_method("show_detail_view"):
		finance_content.show_detail_view("Pôžička")


func show_game_over(text: String):
	game_over_active = true
	next_day_button.disabled = true
	game_over_dialog.dialog_text = text + "\nGame over."
	game_over_dialog.popup_centered()
	print("ui debug: GAME OVER - ", text)


func setup_calendar_layout():
	var title = calendar_screen.get_node_or_null("Title")
	if title != null:
		title.visible = false

	var old_scroll = calendar_screen.get_node_or_null("CalendarScroll")
	if old_scroll != null:
		old_scroll.visible = false

	var frame = calendar_screen.get_node_or_null("CalendarFrame")
	if frame == null:
		frame = VBoxContainer.new()
		frame.name = "CalendarFrame"
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		calendar_screen.add_child(frame)

	var header_row = frame.get_node_or_null("HeaderRow")
	if header_row == null:
		header_row = HBoxContainer.new()
		header_row.name = "HeaderRow"
		frame.add_child(header_row)

	var corner = header_row.get_node_or_null("HeaderCorner")
	if corner == null:
		corner = Label.new()
		corner.name = "HeaderCorner"
		corner.custom_minimum_size = Vector2(ROOM_COLUMN_WIDTH, HEADER_HEIGHT)
		header_row.add_child(corner)

	calendar_header_scroll = header_row.get_node_or_null("CalendarHeaderScroll")
	if calendar_header_scroll == null:
		calendar_header_scroll = ScrollContainer.new()
		calendar_header_scroll.name = "CalendarHeaderScroll"
		calendar_header_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		calendar_header_scroll.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
		calendar_header_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		calendar_header_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		header_row.add_child(calendar_header_scroll)

	calendar_header_grid = calendar_header_scroll.get_node_or_null("CalendarHeaderGrid")
	if calendar_header_grid == null:
		calendar_header_grid = CalendarCanvas.new()
		calendar_header_grid.name = "CalendarHeaderGrid"
		calendar_header_scroll.add_child(calendar_header_grid)
	calendar_header_grid.set("ui", self)
	calendar_header_grid.set("canvas_type", "header")

	var body_row = frame.get_node_or_null("BodyRow")
	if body_row == null:
		body_row = HBoxContainer.new()
		body_row.name = "BodyRow"
		body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.add_child(body_row)

	calendar_room_scroll = body_row.get_node_or_null("CalendarRoomScroll")
	if calendar_room_scroll == null:
		calendar_room_scroll = ScrollContainer.new()
		calendar_room_scroll.name = "CalendarRoomScroll"
		calendar_room_scroll.custom_minimum_size = Vector2(ROOM_COLUMN_WIDTH, 0)
		calendar_room_scroll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		calendar_room_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		calendar_room_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		calendar_room_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		body_row.add_child(calendar_room_scroll)

	calendar_room_grid = calendar_room_scroll.get_node_or_null("CalendarRoomGrid")
	if calendar_room_grid == null:
		calendar_room_grid = CalendarCanvas.new()
		calendar_room_grid.name = "CalendarRoomGrid"
		calendar_room_grid.custom_minimum_size = Vector2(ROOM_COLUMN_WIDTH, 0)
		calendar_room_scroll.add_child(calendar_room_grid)
	calendar_room_grid.set("ui", self)
	calendar_room_grid.set("canvas_type", "rooms")

	calendar_body_scroll = body_row.get_node_or_null("CalendarBodyScroll")
	if calendar_body_scroll == null:
		calendar_body_scroll = ScrollContainer.new()
		calendar_body_scroll.name = "CalendarBodyScroll"
		calendar_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		calendar_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		calendar_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		calendar_body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		body_row.add_child(calendar_body_scroll)
	else:
		calendar_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		calendar_body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS

	calendar_body_grid = calendar_body_scroll.get_node_or_null("CalendarBodyGrid")
	if calendar_body_grid == null:
		calendar_body_grid = CalendarCanvas.new()
		calendar_body_grid.name = "CalendarBodyGrid"
		calendar_body_scroll.add_child(calendar_body_grid)
	calendar_body_grid.set("ui", self)
	calendar_body_grid.set("canvas_type", "body")

	var scroll_row = frame.get_node_or_null("CalendarHorizontalScrollRow")
	if scroll_row == null:
		scroll_row = HBoxContainer.new()
		scroll_row.name = "CalendarHorizontalScrollRow"
		scroll_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_child(scroll_row)
	var scroll_spacer = scroll_row.get_node_or_null("CalendarHorizontalScrollSpacer")
	if scroll_spacer == null:
		scroll_spacer = Control.new()
		scroll_spacer.name = "CalendarHorizontalScrollSpacer"
		scroll_spacer.custom_minimum_size = Vector2(ROOM_COLUMN_WIDTH, 16)
		scroll_row.add_child(scroll_spacer)
	calendar_horizontal_scrollbar = scroll_row.get_node_or_null("CalendarHorizontalScrollBar")
	if calendar_horizontal_scrollbar == null:
		calendar_horizontal_scrollbar = HScrollBar.new()
		calendar_horizontal_scrollbar.name = "CalendarHorizontalScrollBar"
		calendar_horizontal_scrollbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll_row.add_child(calendar_horizontal_scrollbar)
	var h_sync_callable = Callable(self, "_on_calendar_horizontal_scrollbar_changed")
	if calendar_horizontal_scrollbar != null and not calendar_horizontal_scrollbar.value_changed.is_connected(h_sync_callable):
		calendar_horizontal_scrollbar.value_changed.connect(h_sync_callable)
	if calendar_ui != null and calendar_ui.has_method("setup_room_filter_row"):
		calendar_ui.setup_room_filter_row(frame)
	var body_v_scroll = calendar_body_scroll.get_v_scroll_bar()
	var v_sync_callable = Callable(self, "_sync_calendar_room_scroll")
	if body_v_scroll != null and not body_v_scroll.value_changed.is_connected(v_sync_callable):
		body_v_scroll.value_changed.connect(v_sync_callable)
	var resize_callable = Callable(self, "update_calendar_horizontal_scrollbar")
	if not calendar_body_scroll.resized.is_connected(resize_callable):
		calendar_body_scroll.resized.connect(resize_callable)
	var wheel_callable = Callable(self, "_on_calendar_body_scroll_gui_input")
	if not calendar_body_scroll.gui_input.is_connected(wheel_callable):
		calendar_body_scroll.gui_input.connect(wheel_callable)

	print("ui debug: layout kalendára pripravený")


func setup_reservations_scroll():
	var title = reservations_screen.get_node_or_null("Title")
	if title != null:
		title.visible = false
	if reservations_scroll == null:
		return
	reservations_header_scroll = reservations_screen.get_node_or_null("ReservationsHeaderScroll")
	if reservations_header_scroll == null:
		reservations_header_scroll = ScrollContainer.new()
		reservations_header_scroll.name = "ReservationsHeaderScroll"
		reservations_header_scroll.custom_minimum_size = Vector2(0, 30)
		reservations_header_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reservations_header_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		reservations_header_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		reservations_screen.add_child(reservations_header_scroll)
		reservations_screen.move_child(reservations_header_scroll, reservations_scroll.get_index())
	reservations_header_grid = reservations_header_scroll.get_node_or_null("ReservationsHeaderGrid")
	if reservations_header_grid == null:
		reservations_header_grid = GridContainer.new()
		reservations_header_grid.name = "ReservationsHeaderGrid"
		reservations_header_scroll.add_child(reservations_header_grid)
	reservations_header_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reservations_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reservations_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	reservations_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	var wheel_callable = Callable(self, "_on_reservations_scroll_gui_input")
	if not reservations_scroll.gui_input.is_connected(wheel_callable):
		reservations_scroll.gui_input.connect(wheel_callable)
	var sync_callable = Callable(self, "_sync_reservations_header_scroll")
	var h_scroll = reservations_scroll.get_h_scroll_bar()
	if h_scroll != null and not h_scroll.value_changed.is_connected(sync_callable):
		h_scroll.value_changed.connect(sync_callable)
	var viewport_callable = Callable(self, "_on_reservations_viewport_changed")
	var v_scroll = reservations_scroll.get_v_scroll_bar()
	if v_scroll != null and not v_scroll.value_changed.is_connected(viewport_callable):
		v_scroll.value_changed.connect(viewport_callable)
	if not reservations_scroll.resized.is_connected(viewport_callable):
		reservations_scroll.resized.connect(viewport_callable)
	if reservations_ui != null and reservations_ui.has_method("setup_auto_assign_panel"):
		reservations_ui.setup_auto_assign_panel()


func setup_employees_layout():
	var title = employees_screen.get_node_or_null("Title")
	if title != null:
		title.visible = false
	if employees_ui != null and employees_ui.has_method("setup_layout"):
		employees_ui.setup_layout()

func populate_employee_section_buttons():
	if employees_ui != null and employees_ui.has_method("populate_section_buttons"):
		employees_ui.populate_section_buttons()

func _on_reservations_scroll_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.shift_pressed:
				reservations_scroll.scroll_horizontal += 80
			else:
				reservations_scroll.scroll_vertical += 40
				_on_reservations_viewport_changed(float(reservations_scroll.scroll_vertical))
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.shift_pressed:
				reservations_scroll.scroll_horizontal = max(reservations_scroll.scroll_horizontal - 80, 0)
			else:
				reservations_scroll.scroll_vertical = max(reservations_scroll.scroll_vertical - 40, 0)
				_on_reservations_viewport_changed(float(reservations_scroll.scroll_vertical))
			get_viewport().set_input_as_handled()


func _on_reservations_viewport_changed(_value = 0.0):
	if reservations_ui != null and reservations_ui.has_method("schedule_viewport_refresh"):
		reservations_ui.schedule_viewport_refresh()


func _sync_reservations_header_scroll(value: float):
	if reservations_header_scroll == null:
		return
	var header_h_scroll = reservations_header_scroll.get_h_scroll_bar()
	if header_h_scroll != null:
		header_h_scroll.value = value


func _sync_calendar_header_scroll(value: float):
	if calendar_header_scroll == null:
		return
	var header_h_scroll = calendar_header_scroll.get_h_scroll_bar()
	if header_h_scroll != null:
		header_h_scroll.value = value


func _sync_calendar_room_scroll(value: float):
	if calendar_room_scroll != null:
		calendar_room_scroll.scroll_vertical = int(value)
	if calendar_ui != null and calendar_ui.has_method("schedule_viewport_refresh"):
		calendar_ui.schedule_viewport_refresh()


func _on_calendar_horizontal_scrollbar_changed(value: float):
	if calendar_body_scroll != null:
		calendar_body_scroll.scroll_horizontal = int(value)
	_sync_calendar_header_scroll(value)
	if calendar_ui != null and calendar_ui.has_method("schedule_viewport_refresh"):
		calendar_ui.schedule_viewport_refresh()


func _on_calendar_body_scroll_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			calendar_body_scroll.scroll_vertical += ROOM_ROW_HEIGHT
			_sync_calendar_room_scroll(calendar_body_scroll.scroll_vertical)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			calendar_body_scroll.scroll_vertical = max(calendar_body_scroll.scroll_vertical - ROOM_ROW_HEIGHT, 0)
			_sync_calendar_room_scroll(calendar_body_scroll.scroll_vertical)
			get_viewport().set_input_as_handled()


func setup_global_balance_display():
	var root = $Root

	var panel = PanelContainer.new()
	panel.name = "GlobalStatusPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -(GLOBAL_STATUS_WIDTH * 2 + GLOBAL_CONTROL_GAP + GLOBAL_STATUS_RIGHT_MARGIN)
	panel.offset_right = -(GLOBAL_STATUS_WIDTH + GLOBAL_CONTROL_GAP + GLOBAL_STATUS_RIGHT_MARGIN)
	panel.offset_top = -(GLOBAL_STATUS_BOTTOM_OFFSET + GLOBAL_STATUS_HEIGHT)
	panel.offset_bottom = -GLOBAL_STATUS_BOTTOM_OFFSET
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.90, 0.48)
	style.border_color = Color(0.42, 0.31, 0.05)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	var top_row = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(top_row)

	var date_box = PanelContainer.new()
	date_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	date_box.custom_minimum_size = Vector2(176, 30)
	var date_style = StyleBoxFlat.new()
	date_style.bg_color = Color.WHITE
	date_style.border_color = Color(0.42, 0.31, 0.05)
	date_style.set_border_width_all(1)
	date_box.add_theme_stylebox_override("panel", date_style)
	top_row.add_child(date_box)

	global_date_label = Label.new()
	global_date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	global_date_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	global_date_label.add_theme_color_override("font_color", Color.BLACK)
	global_date_label.add_theme_font_size_override("font_size", 18)
	date_box.add_child(global_date_label)

	var rating_box = PanelContainer.new()
	rating_box.custom_minimum_size = Vector2(82, 30)
	rating_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rating_style = StyleBoxFlat.new()
	rating_style.bg_color = Color(0.78, 0.90, 1.0)
	rating_style.border_color = Color(0.32, 0.48, 0.72)
	rating_style.set_border_width_all(1)
	rating_box.add_theme_stylebox_override("panel", rating_style)
	top_row.add_child(rating_box)

	hotel_rating_label = Label.new()
	hotel_rating_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hotel_rating_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hotel_rating_label.add_theme_color_override("font_color", Color.BLACK)
	hotel_rating_label.add_theme_font_size_override("font_size", 18)
	rating_box.add_child(hotel_rating_label)

	var money_box = PanelContainer.new()
	money_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var money_style = StyleBoxFlat.new()
	money_style.bg_color = Color(1.0, 0.90, 0.48)
	money_style.border_color = Color(0.42, 0.31, 0.05)
	money_style.set_border_width_all(1)
	money_box.add_theme_stylebox_override("panel", money_style)
	column.add_child(money_box)

	global_balance_label = Label.new()
	global_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	global_balance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	global_balance_label.add_theme_color_override("font_color", Color.BLACK)
	global_balance_label.add_theme_font_size_override("font_size", 20)
	money_box.add_child(global_balance_label)

	update_global_balance_label()


func setup_finance_connection():
	if finance_content == null:
		finance_content = get_node_or_null("/root/HotelManagement/Financie")
	if finance_content == null:
		return
	var finance_ui = finance_screen.get_node_or_null("UiFinancie")
	if finance_ui != null and finance_content.has_method("set_finance_ui"):
		finance_content.set_finance_ui(finance_ui)
	if finance_content.has_signal("balance_changed"):
		var balance_callable = Callable(self, "_on_finance_balance_changed")
		if not finance_content.balance_changed.is_connected(balance_callable):
			finance_content.balance_changed.connect(balance_callable)
	if finance_content.has_signal("rooms_changed"):
		var rooms_callable = Callable(self, "_on_finance_rooms_changed")
		if rooms_manager == null and not finance_content.rooms_changed.is_connected(rooms_callable):
			finance_content.rooms_changed.connect(rooms_callable)
	update_global_balance_label()


func _on_finance_balance_changed(value):
	update_global_balance_label(float(value))


func _on_finance_rooms_changed():
	var start = Time.get_ticks_msec()
	var previous_perf_debug = performance_debug_enabled
	performance_debug_enabled = true
	setup_assignment_manager()
	refresh_live_reservation_prices()
	build_calendar_model()
	refresh_active_view()
	performance_debug_enabled = previous_perf_debug
	print("ui perf: finance rooms_changed total ", Time.get_ticks_msec() - start, " ms")


func _on_rooms_manager_changed():
	var start = Time.get_ticks_msec()
	var previous_perf_debug = performance_debug_enabled
	performance_debug_enabled = true
	setup_assignment_manager()
	refresh_live_reservation_prices()
	build_calendar_model()
	refresh_active_view()
	performance_debug_enabled = previous_perf_debug
	print("ui perf: rooms_changed total ", Time.get_ticks_msec() - start, " ms")



func _on_departments_manager_changed():
	update_next_week_button_state()
	if active_screen == "employees":
		refresh_active_view()


func update_next_week_button_state():
	if button_signals != null and button_signals.has_method("update_next_week_button_state"):
		button_signals.update_next_week_button_state()
func refresh_live_reservation_prices():
	var manager = get_node_or_null("/root/HotelManagement")
	if manager != null and manager.has_method("refresh_today_new_reservation_prices"):
		manager.refresh_today_new_reservation_prices()


func update_global_balance_label(value = null):
	if global_balance_label == null:
		return
	update_global_date_label()
	update_global_rating_label()
	var shown_value = 50000.0
	if value != null:
		shown_value = float(value)
	elif finance_content != null and "current_balance" in finance_content:
		shown_value = float(finance_content.current_balance)
	global_balance_label.text = format_table_price(shown_value)
	update_next_week_button_state()


func update_global_date_label():
	if global_date_label == null:
		return
	global_date_label.text = format_ui_date(Datum.get_timestamp())


func update_global_rating_label():
	if hotel_rating_label == null:
		return
	sync_average_hotel_rating_from_manager()
	hotel_rating_label.text = "★ " + format_rating_value(average_hotel_rating)


func setup_data_sources():
	hotel_manager = get_node_or_null("/root/HotelManagement")
	generator = get_node_or_null("/root/HotelManagement/Rezervacie/Generovanie")
	reservation_source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	calendar_manager = get_node_or_null("/root/HotelManagement/Kalendar")
	ratings_manager = get_node_or_null("/root/HotelManagement/Hodnotenia")
	rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	employees_manager = get_node_or_null("/root/HotelManagement/Zamestnanci")
	departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	finance_content = get_node_or_null("/root/HotelManagement/Financie")
	game_log_manager = get_node_or_null("/root/HotelManagement/Dennik")
	if game_log_manager != null and game_log_manager.has_signal("entries_changed"):
		var log_callable = Callable(self, "refresh_settings_log")
		if not game_log_manager.entries_changed.is_connected(log_callable):
			game_log_manager.entries_changed.connect(log_callable)
	refresh_settings_log()
	if generator != null and generator.has_method("load_generation_data"):
		generator.load_generation_data()
	if rooms_manager != null and rooms_manager.has_signal("rooms_changed"):
		var rooms_callable = Callable(self, "_on_rooms_manager_changed")
		if not rooms_manager.rooms_changed.is_connected(rooms_callable):
			rooms_manager.rooms_changed.connect(rooms_callable)
	if generator != null:
		print("ui debug: generator path: ", generator.get_path())
	else:
		push_warning("ui debug: Generovanie node nenájdený")
	if reservation_source != null:
		print("ui debug: zdroj rezervácií path: ", reservation_source.get_path())
	else:
		push_warning("ui debug: zdroj rezervácií nenájdený")
	if employees_manager != null:
		print("ui debug: zamestnanci manager path: ", employees_manager.get_path())
		populate_employee_section_buttons()
	else:
		push_warning("ui debug: Zamestnanci node nenájdený, obrazovka oddelení použije prázdne UI")
	if departments_manager != null:
		print("ui debug: oddelenia manager path: ", departments_manager.get_path())
		if departments_manager.has_signal("department_upgrades_changed"):
			var departments_callable = Callable(self, "_on_departments_manager_changed")
			if not departments_manager.department_upgrades_changed.is_connected(departments_callable):
				departments_manager.department_upgrades_changed.connect(departments_callable)
		update_next_week_button_state()
	else:
		push_warning("ui debug: Oddelenia node nenájdený, potreba práce oddelení bude prázdna")


func load_reservations_from_source():
	if reservation_source != null and "all_reservations" in reservation_source:
		reservations = reservation_source.all_reservations
		print("ui debug: načítané rezervácie zo zdroja: ", reservations.size())
	if reservations.is_empty():
		print("ui debug: zoznam rezervácií je prázdny")


func build_calendar_model():
	var source_rooms = []
	if rooms_manager != null and rooms_manager.has_method("get_calendar_rooms"):
		source_rooms = rooms_manager.get_calendar_rooms()
	if calendar_ui != null and calendar_ui.has_method("filter_calendar_rooms"):
		source_rooms = calendar_ui.filter_calendar_rooms(source_rooms)
	if calendar_manager != null and calendar_manager.has_method("setup_model"):
		calendar_manager.setup_model(source_rooms, reservations, CALENDAR_FUTURE_DAYS)
		calendar_rooms = calendar_manager.get_rooms()
		calendar_days = calendar_manager.get_days()
	else:
		push_error("ui debug: Kalendar manager sa nenasiel, model kalendara sa nevytvoril")
		calendar_rooms.clear()
		calendar_days.clear()


func create_date(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func refresh_all_views():
	var start = Time.get_ticks_msec() if performance_debug_enabled else 0
	populate_calendar_view()
	log_performance_step("calendar view", start)
	start = Time.get_ticks_msec() if performance_debug_enabled else 0
	populate_reservations_view()
	log_performance_step("reservations view", start)
	start = Time.get_ticks_msec() if performance_debug_enabled else 0
	populate_employees_view()
	log_performance_step("employees view", start)
	update_global_balance_label()


func refresh_active_view():
	var start = Time.get_ticks_msec() if performance_debug_enabled else 0
	match active_screen:
		"calendar":
			populate_calendar_view()
			log_performance_step("calendar view", start)
		"reservations":
			populate_reservations_view()
			log_performance_step("reservations view", start)
		"employees":
			populate_employees_view()
			log_performance_step("employees view", start)
		"finance":
			if finance_content != null and finance_content.has_method("refresh_finances"):
				finance_content.refresh_finances()
			log_performance_step("finance view", start)
	update_global_balance_label()


func log_performance_step(label: String, start_msec: int):
	if not performance_debug_enabled:
		return
	print("ui perf: ", label, " ", Time.get_ticks_msec() - start_msec, " ms")


func populate_calendar_view():
	if calendar_ui != null and calendar_ui.has_method("populate_view"):
		calendar_ui.populate_view()


func refresh_after_reservation_assignment_changed(reservation_id: int):
	if reservations_ui != null and reservations_ui.has_method("update_reservation_row"):
		reservations_ui.update_reservation_row(reservation_id)
	populate_calendar_view()
	update_global_balance_label()


func update_calendar_horizontal_scrollbar():
	if calendar_horizontal_scrollbar == null or calendar_body_scroll == null:
		return
	var content_width = float(calendar_days.size() * DAY_WIDTH)
	var viewport_width = max(calendar_body_scroll.size.x, 1.0)
	var max_scroll = max(content_width - viewport_width, 0.0)
	calendar_horizontal_scrollbar.min_value = 0.0
	calendar_horizontal_scrollbar.max_value = max_scroll + viewport_width
	calendar_horizontal_scrollbar.page = viewport_width
	calendar_horizontal_scrollbar.step = DAY_HALF_WIDTH
	calendar_horizontal_scrollbar.visible = max_scroll > 0.0
	calendar_body_scroll.scroll_horizontal = int(clamp(float(calendar_body_scroll.scroll_horizontal), 0.0, max_scroll))
	calendar_horizontal_scrollbar.value = calendar_body_scroll.scroll_horizontal
	_sync_calendar_header_scroll(calendar_body_scroll.scroll_horizontal)
	if calendar_ui != null and calendar_ui.has_method("schedule_viewport_refresh"):
		calendar_ui.schedule_viewport_refresh()


func format_ui_date(timestamp) -> String:
	if timestamp == null:
		return "?"
	if generator != null and generator.has_method("format_date"):
		return generator.format_date(timestamp)
	var d = Time.get_datetime_dict_from_unix_time(int(timestamp))
	return "%02d.%02d.%04d" % [d.day, d.month, d.year]


func format_ui_price(value: float) -> String:
	if generator != null and generator.has_method("format_price"):
		return generator.format_price(value)
	return "%.2f EUR" % value


func format_table_price(value: float) -> String:
	return "%.2f €" % (round(value * 100.0) / 100.0)


func get_room_type_request_text(reservation: Dictionary) -> String:
	var text = str(reservation.get("room_request", {}).get("text", "-"))
	return "-" if text == "nezáleží" or text == "ziadne" or text == "žiadne" else text


func get_reservation_rating_text(reservation: Dictionary) -> String:
	var review = reservation.get("review", {})
	if review is Dictionary and bool(review.get("left", false)):
		return format_rating_value(float(review.get("rating", 0.0)))
	var departure = int(reservation.get("stay", {}).get("departure", 0))
	if departure <= Datum.get_timestamp() or str(reservation.get("status", "")) == "checked_out":
		return "-"
	return ""


func shorten_text(text: String, max_chars: int) -> String:
	if text.length() <= max_chars:
		return text
	if max_chars <= 3:
		return text.substr(0, max_chars)
	return text.substr(0, max_chars - 3) + "..."


func populate_reservations_view():
	if reservations_ui != null and reservations_ui.has_method("update_auto_assign_panel"):
		reservations_ui.update_auto_assign_panel()
	if reservations_ui != null and reservations_ui.has_method("populate_view"):
		reservations_ui.populate_view()


func get_reservation_auto_assign_state() -> Dictionary:
	if hotel_manager != null and hotel_manager.has_method("get_reservation_auto_assign_state"):
		return hotel_manager.get_reservation_auto_assign_state(Datum.get_timestamp())
	return {"available": false, "unlocked": false, "mode": "off", "debug_enabled": false}


func set_reservation_auto_assign_mode(mode: String) -> Dictionary:
	if hotel_manager != null and hotel_manager.has_method("set_reservation_auto_assign_mode"):
		return hotel_manager.set_reservation_auto_assign_mode(mode)
	return {"available": false, "unlocked": false, "mode": "off", "debug_enabled": false}

func apply_cell_color(label: Label, cell_color: Color, thick_left = false, room_header = false):
	var style = StyleBoxFlat.new()
	style.bg_color = cell_color
	style.border_color = Color.BLACK if thick_left else Color(0.45, 0.45, 0.45)
	style.set_border_width_all(1)
	if thick_left:
		style.border_width_left = 4
	if room_header:
		style.border_width_right = 4
	label.add_theme_stylebox_override("normal", style)


func apply_button_style(button: Button, button_color: Color, corner_radius = 0, thick_left = false):
	var normal = StyleBoxFlat.new()
	normal.bg_color = button_color
	normal.border_color = Color.BLACK if thick_left else Color(0.45, 0.45, 0.45)
	normal.set_border_width_all(1)
	if thick_left:
		normal.border_width_left = 4
	if corner_radius > 0:
		normal.set_corner_radius_all(corner_radius)
	var hover = normal.duplicate()
	hover.bg_color = button_color.lightened(0.08)
	var pressed = normal.duplicate()
	pressed.bg_color = button_color.darkened(0.08)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)


func get_employee_schedule_cell_color(cell_color: Color) -> Color:
	var result = cell_color
	result.a = min(result.a, EMPLOYEE_SCHEDULE_CELL_ALPHA)
	return result


func should_use_employee_schedule_transparency() -> bool:
	if employees_ui != null and employees_ui.has_method("has_active_employee_section_background"):
		return bool(employees_ui.has_active_employee_section_background())
	return false


func is_employee_schedule_cell_parent(parent: Node) -> bool:
	if parent == null:
		return false
	if employees_fixed_grid != null and (parent == employees_fixed_grid or employees_fixed_grid.is_ancestor_of(parent)):
		return true
	if employees_days_grid != null and (parent == employees_days_grid or employees_days_grid.is_ancestor_of(parent)):
		return true
	return false


func make_dialog_style(border_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = DIALOG_DARK_BG
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func make_dialog_button_style(border_color: Color, bg_color: Color) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func apply_dialog_button_style(button: Button, border_color: Color):
	var normal = make_dialog_button_style(border_color, Color(0.09, 0.12, 0.13, 1.0))
	var hover = make_dialog_button_style(border_color.lightened(0.25), Color(0.13, 0.17, 0.18, 1.0))
	var pressed = make_dialog_button_style(border_color.darkened(0.10), Color(0.06, 0.08, 0.09, 1.0))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)


func apply_dialog_style(dialog: Window, border_color: Color):
	dialog.add_theme_stylebox_override("panel", make_dialog_style(border_color))
	dialog.add_theme_color_override("font_color", Color.WHITE)
	dialog.add_theme_color_override("title_color", Color.WHITE)
	dialog.add_theme_color_override("close_button_color", Color.WHITE)
	dialog.add_theme_color_override("close_button_hover_color", border_color.lightened(0.25))
	if dialog.has_method("get_ok_button"):
		var ok_button = dialog.call("get_ok_button")
		if ok_button is Button:
			apply_dialog_button_style(ok_button, border_color)
	if dialog.has_method("get_cancel_button"):
		var cancel_button = dialog.call("get_cancel_button")
		if cancel_button is Button:
			apply_dialog_button_style(cancel_button, border_color.darkened(0.05))


func apply_nav_button_style(button: Button, active: bool):
	var base = Color(0.10, 0.13, 0.16)
	var border = Color(0.30, 0.36, 0.42)
	var accent = Color(0.07, 0.62, 1.0)

	var normal = StyleBoxFlat.new()
	normal.bg_color = base.lightened(0.04 if active else 0.0)
	normal.border_color = accent if active else border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	normal.shadow_size = 6
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	if active:
		normal.border_width_bottom = 5

	var hover = normal.duplicate()
	hover.bg_color = base.lightened(0.10)
	var pressed = normal.duplicate()
	pressed.bg_color = base.darkened(0.05)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	var text_color = Color(0.35, 0.75, 1.0) if active else Color(0.88, 0.92, 0.96)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", text_color)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)


func request_refresh_all_views():
	if refresh_deferred:
		return
	refresh_deferred = true
	call_deferred("_refresh_all_views_deferred")


func _refresh_all_views_deferred():
	refresh_deferred = false
	refresh_all_views()


func populate_employees_view():
	if employees_ui != null and employees_ui.has_method("populate_view"):
		employees_ui.populate_view()

func format_hours(value: float) -> String:
	var rounded = round(value * 10.0) / 10.0
	if is_equal_approx(rounded, round(rounded)):
		return str(int(round(rounded)))
	return "%.1f" % rounded


func format_signed_hours(value: float) -> String:
	if is_equal_approx(value, 0.0):
		return "0"
	var prefix = "+" if value > 0.0 else ""
	return prefix + format_hours(value)

func get_guest_name(reservation: Dictionary) -> String:
	return str(reservation["guest"]["first_name"]) + " " + str(reservation["guest"]["last_name"])


func clear_container(container: Node):
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func guard_modal_popup(popup: PopupPanel):
	if popup == null or not is_instance_valid(popup):
		return
	popup.exclusive = true
	var popup_id = popup.get_instance_id()
	guarded_modal_popups[popup_id] = {
		"popup": popup,
		"position": popup.position,
		"size": popup.size
	}
	popup.popup_hide.connect(Callable(self, "_on_guarded_modal_popup_hide").bind(popup_id))


func allow_modal_popup_close(popup: PopupPanel):
	if popup == null:
		return
	var popup_id = popup.get_instance_id()
	if guarded_modal_popups.has(popup_id):
		guarded_modal_popups.erase(popup_id)


func _on_guarded_modal_popup_hide(popup_id: int):
	if not guarded_modal_popups.has(popup_id):
		return
	var data = guarded_modal_popups[popup_id]
	var popup = data.get("popup", null)
	if popup == null or not is_instance_valid(popup) or popup.is_queued_for_deletion():
		guarded_modal_popups.erase(popup_id)
		return
	var target_position = Vector2i(data.get("position", popup.position))
	var target_size = Vector2i(data.get("size", popup.size))
	popup.call_deferred("popup", Rect2i(target_position, target_size))
	popup.call_deferred("set_position", target_position)
	popup.call_deferred("set_size", target_size)


func add_grid_label(parent: Node, text: String, min_size: Vector2, bg_color, thick_left = false, room_header = false, tooltip = "", bold = false, font_size = 12) -> Label:
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = min_size
	label.clip_text = true
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	if str(tooltip) != "":
		label.tooltip_text = str(tooltip)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", int(font_size))
	label.add_theme_color_override("font_color", Color.BLACK)
	if bold:
		var bold_font = SystemFont.new()
		bold_font.font_weight = 700
		label.add_theme_font_override("font", bold_font)
	if room_header:
		label.add_theme_font_size_override("font_size", 14)
	if bg_color != null:
		var final_bg_color = bg_color
		if final_bg_color is Color and should_use_employee_schedule_transparency() and is_employee_schedule_cell_parent(parent):
			final_bg_color = get_employee_schedule_cell_color(final_bg_color)
		apply_cell_color(label, final_bg_color, thick_left, room_header)
	parent.add_child(label)
	return label

func show_screen(screen_name: String):
	if screen_name != active_screen and has_blocking_popup_open():
		print("ui debug: prepnutie obrazovky zablokované, najprv zatvor otvorené okno")
		return
	active_screen = screen_name
	update_global_balance_label()
	calendar_screen.visible = screen_name == "calendar"
	reservations_screen.visible = screen_name == "reservations"
	employees_screen.visible = screen_name == "employees"
	finance_screen.visible = screen_name == "finance"
	settings_screen.visible = screen_name == "settings"
	set_calendar_background_visible(screen_name == "calendar")
	set_reservations_background_visible(screen_name == "reservations")
	set_finance_background_visible(screen_name == "finance")
	if employees_ui != null and employees_ui.has_method("set_employee_section_background_visible"):
		employees_ui.set_employee_section_background_visible(screen_name == "employees")
	if screen_name == "settings":
		refresh_settings_log()
	if reservations_ui != null and reservations_ui.has_method("update_auto_assign_panel"):
		reservations_ui.update_auto_assign_panel()
	refresh_active_view()
	update_bottom_nav_active(screen_name)
	print("ui debug: prepnutá obrazovka: ", screen_name)


func has_blocking_popup_open() -> bool:
	for dialog in [
		next_day_error_dialog,
		emergency_substitution_dialog,
		external_help_dialog,
		next_day_earnings_dialog,
		loan_warning_dialog,
		game_over_dialog,
		hiring_candidate_dialog
	]:
		if is_window_open(dialog):
			return true
	if calendar_ui != null and calendar_ui.has_method("has_blocking_popup_open") and bool(calendar_ui.has_blocking_popup_open()):
		return true
	if reservations_ui != null and reservations_ui.has_method("has_blocking_popup_open") and bool(reservations_ui.has_blocking_popup_open()):
		return true
	if employees_ui != null and employees_ui.has_method("has_blocking_popup_open") and bool(employees_ui.has_blocking_popup_open()):
		return true
	var finance_ui = finance_screen.get_node_or_null("UiFinancie") if finance_screen != null else null
	if finance_ui != null and finance_ui.has_method("has_blocking_popup_open") and bool(finance_ui.has_blocking_popup_open()):
		return true
	return false


func is_window_open(window) -> bool:
	return window != null and is_instance_valid(window) and bool(window.visible)


func update_bottom_nav_active(screen_name: String):
	apply_nav_button_style(calendar_button, screen_name == "calendar")
	apply_nav_button_style(reservations_button, screen_name == "reservations")
	apply_nav_button_style(employees_button, screen_name == "employees")
	apply_nav_button_style(finance_button, screen_name == "finance")
	apply_nav_button_style(settings_button, screen_name == "settings")
