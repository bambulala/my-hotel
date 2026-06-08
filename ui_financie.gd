extends Control

const LABEL_COL_WIDTH = 180
const MONTH_COL_WIDTH = 110
const HEADER_HEIGHT = 32
const ROW_HEIGHT = 30
const ROOM_PRICE_CONTROL_WIDTH = 360

const INCOME_COLOR = Color(0.82, 0.95, 0.82)
const EXPENSE_COLOR = Color(1.0, 0.88, 0.72)
const NEUTRAL_COLOR = Color.WHITE
const HEADER_COLOR = Color(0.92, 0.92, 0.92)
const PROFIT_COLOR = Color(0.74, 0.94, 0.74)
const LOSS_COLOR = Color(1.0, 0.70, 0.70)
const DEFERRED_EXPENSE_FONT_COLOR = Color(0.75, 0.05, 0.05)
const FINANCE_PINK = Color(1.0, 0.33, 0.67)
const FINANCE_PINK_SOFT = Color(1.0, 0.55, 0.78)
const FINANCE_DARK = Color(0.05, 0.08, 0.10)
const FINANCE_DARK_PANEL = Color(0.08, 0.11, 0.14)

var finance
var room_price_step = 2
var pending_action = ""
var pending_loan = {}
var finance_detail_popup: PopupPanel

var root_layout: VBoxContainer
var finance_view: VBoxContainer
var detail_view: VBoxContainer
var detail_title: Label
var detail_content: VBoxContainer
var confirmation_dialog: ConfirmationDialog
var balance_label: Label
var breakfast_price_edit: LineEdit
var breakfast_recommended_label: Label
var dinner_price_edit: LineEdit
var dinner_recommended_label: Label
var meal_price_error_dialog: AcceptDialog
var room_price_slider: HSlider
var room_price_label: Label
var table_frame: VBoxContainer
var body_row: HBoxContainer
var header_scroll: ScrollContainer
var values_scroll: ScrollContainer
var table_h_scroll: HScrollBar
var detail_scroll: ScrollContainer
var header_grid: GridContainer
var label_grid: GridContainer
var values_grid: GridContainer

const CENTER_POPUP_MIN_SIZE = Vector2i(540, 340)
const CENTER_POPUP_MAX_SIZE = Vector2i(760, 560)


func setup(finance_manager):
	finance = finance_manager


func build_ui():
	root_layout = VBoxContainer.new()
	root_layout.anchor_right = 1.0
	root_layout.anchor_bottom = 1.0
	root_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_layout)

	finance_view = VBoxContainer.new()
	finance_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finance_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_layout.add_child(finance_view)

	var top_bar = HBoxContainer.new()
	top_bar.visible = false
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finance_view.add_child(top_bar)

	var title = Label.new()
	title.text = "Financie"
	title.add_theme_color_override("font_color", Color.BLACK)
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)

	var balance_box = PanelContainer.new()
	balance_box.visible = false
	balance_box.custom_minimum_size = Vector2(320, 48)
	var balance_style = StyleBoxFlat.new()
	balance_style.bg_color = Color.WHITE
	balance_style.border_color = Color.BLACK
	balance_style.set_border_width_all(1)
	balance_box.add_theme_stylebox_override("panel", balance_style)
	top_bar.add_child(balance_box)

	balance_label = Label.new()
	balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	balance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	balance_label.add_theme_color_override("font_color", Color.BLACK)
	balance_label.add_theme_font_size_override("font_size", 24)
	balance_box.add_child(balance_label)

	build_finance_table_shell()
	build_bottom_controls()
	build_detail_view()
	build_confirmation_dialog()
	build_meal_price_error_dialog()


func build_finance_table_shell():
	table_frame = VBoxContainer.new()
	table_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	finance_view.add_child(table_frame)

	var header_row = HBoxContainer.new()
	table_frame.add_child(header_row)
	add_cell_to_parent(header_row, "", Vector2(LABEL_COL_WIDTH, HEADER_HEIGHT), HEADER_COLOR, HORIZONTAL_ALIGNMENT_LEFT, true, false, true, true)

	header_scroll = ScrollContainer.new()
	header_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_scroll.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	header_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	header_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	header_row.add_child(header_scroll)

	header_grid = GridContainer.new()
	header_scroll.add_child(header_grid)

	body_row = HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table_frame.add_child(body_row)

	label_grid = GridContainer.new()
	label_grid.columns = 1
	label_grid.custom_minimum_size = Vector2(LABEL_COL_WIDTH, 0)
	body_row.add_child(label_grid)

	values_scroll = ScrollContainer.new()
	values_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	values_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	values_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	values_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_row.add_child(values_scroll)
	var resize_callable = Callable(self, "update_table_scrollbar")
	if not values_scroll.resized.is_connected(resize_callable):
		values_scroll.resized.connect(resize_callable)

	values_grid = GridContainer.new()
	values_scroll.add_child(values_grid)

	var h_scroll = values_scroll.get_h_scroll_bar()
	var sync_callable = Callable(self, "_sync_header_scroll")
	if h_scroll != null and not h_scroll.value_changed.is_connected(sync_callable):
		h_scroll.value_changed.connect(sync_callable)

	var table_scroll_row = HBoxContainer.new()
	table_frame.add_child(table_scroll_row)

	var table_scroll_spacer = Control.new()
	table_scroll_spacer.custom_minimum_size = Vector2(LABEL_COL_WIDTH, 16)
	table_scroll_row.add_child(table_scroll_spacer)

	table_h_scroll = HScrollBar.new()
	table_h_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_h_scroll.custom_minimum_size = Vector2(0, 16)
	table_h_scroll.step = 16
	table_h_scroll.page = 100
	table_h_scroll.value_changed.connect(_on_table_h_scroll_changed)
	table_scroll_row.add_child(table_h_scroll)

	var wheel_callable = Callable(self, "_on_values_scroll_gui_input")
	if not values_scroll.gui_input.is_connected(wheel_callable):
		values_scroll.gui_input.connect(wheel_callable)
	for control in [table_frame, body_row, label_grid, values_grid]:
		if control != null and control is Control and not control.gui_input.is_connected(wheel_callable):
			control.gui_input.connect(wheel_callable)


func build_bottom_controls():
	var bottom_column = VBoxContainer.new()
	bottom_column.custom_minimum_size = Vector2(430, 0)
	bottom_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bottom_column.add_theme_constant_override("separation", 8)
	finance_view.add_child(bottom_column)
	build_action_buttons(bottom_column)


func build_meal_price_controls(parent: Node):
	var column = VBoxContainer.new()
	column.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH + 260, 0)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override("separation", 5)
	parent.add_child(column)

	var title = Label.new()
	title.text = "Cena stravy"
	title.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 24)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_font_size_override("font_size", 20)
	column.add_child(title)

	var breakfast_row = create_meal_price_row("raňajky:", "breakfast")
	column.add_child(breakfast_row)
	var dinner_row = create_meal_price_row("večere:", "dinner")
	column.add_child(dinner_row)
	update_meal_price_controls()


func create_meal_price_row(label_text: String, meal_id: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label = Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(86, 28)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_font_size_override("font_size", 15)
	row.add_child(label)

	var edit = LineEdit.new()
	edit.custom_minimum_size = Vector2(86, 28)
	edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit.add_theme_color_override("font_color", FINANCE_PINK_SOFT)
	edit.add_theme_color_override("font_placeholder_color", Color(1.0, 0.70, 0.86))
	edit.add_theme_stylebox_override("normal", make_meal_price_edit_style(Color(0.09, 0.10, 0.12), FINANCE_PINK))
	edit.add_theme_stylebox_override("focus", make_meal_price_edit_style(Color(0.11, 0.12, 0.14), FINANCE_PINK_SOFT, 2))
	edit.add_theme_stylebox_override("read_only", make_meal_price_edit_style(Color(0.07, 0.08, 0.09), Color(0.35, 0.35, 0.35)))
	edit.text_submitted.connect(func(value): _on_meal_price_submitted(meal_id, value))
	edit.focus_exited.connect(func(): _on_meal_price_submitted(meal_id, edit.text))
	row.add_child(edit)

	var currency = Label.new()
	currency.text = "€"
	currency.custom_minimum_size = Vector2(16, 28)
	currency.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	currency.add_theme_color_override("font_color", FINANCE_PINK_SOFT)
	row.add_child(currency)

	var recommended = Label.new()
	recommended.custom_minimum_size = Vector2(250, 28)
	recommended.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	recommended.add_theme_color_override("font_color", Color.WHITE)
	recommended.add_theme_font_size_override("font_size", 13)
	recommended.add_theme_font_override("font", get_theme_font("italics", "Label"))
	row.add_child(recommended)

	if meal_id == "breakfast":
		breakfast_price_edit = edit
		breakfast_recommended_label = recommended
	else:
		dinner_price_edit = edit
		dinner_recommended_label = recommended
	return row


func make_meal_price_edit_style(bg: Color, border: Color, border_width: int = 1) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func build_room_price_control(parent: Node):
	var column = VBoxContainer.new()
	column.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 0)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override("separation", 6)
	parent.add_child(column)

	var title = Label.new()
	title.text = "Ceny izieb"
	title.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 22)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)

	var slider_row = HBoxContainer.new()
	slider_row.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 30)
	slider_row.add_theme_constant_override("separation", 12)
	column.add_child(slider_row)

	room_price_slider = HSlider.new()
	room_price_slider.min_value = 0
	room_price_slider.max_value = finance.get_room_price_steps_count() - 1
	room_price_slider.step = 1
	room_price_step = finance.get_room_price_step()
	room_price_slider.value = room_price_step
	room_price_slider.custom_minimum_size = Vector2(260, 30)
	room_price_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_price_slider.tooltip_text = "Nastavenie cenovej hladiny izieb"
	apply_room_price_slider_style(room_price_slider)
	room_price_slider.value_changed.connect(_on_room_price_slider_changed)
	slider_row.add_child(room_price_slider)

	room_price_label = Label.new()
	room_price_label.custom_minimum_size = Vector2(82, 30)
	room_price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	room_price_label.add_theme_color_override("font_color", Color.WHITE)
	room_price_label.add_theme_font_size_override("font_size", 20)
	slider_row.add_child(room_price_label)
	update_room_price_label()


func _on_room_price_slider_changed(value: float):
	var new_step = int(round(value))
	if new_step == room_price_step:
		return
	room_price_step = new_step
	finance.set_room_price_step(room_price_step)
	update_room_price_label()


func update_room_price_label():
	if not is_instance_valid(room_price_label) or finance == null:
		return
	room_price_label.text = "x%s" % str(finance.get_room_price_multiplier())


func update_meal_price_controls():
	if finance == null:
		return
	update_meal_price_control("breakfast", breakfast_price_edit, breakfast_recommended_label)
	update_meal_price_control("dinner", dinner_price_edit, dinner_recommended_label)


func update_meal_price_control(meal_id: String, edit: LineEdit, recommended_label: Label):
	if is_instance_valid(edit) and finance.has_method("get_meal_price"):
		edit.text = format_plain_price(float(finance.get_meal_price(meal_id)))
	if is_instance_valid(recommended_label) and finance.has_method("get_meal_recommended_price"):
		recommended_label.text = "odporúčaná cena je " + finance.format_money(float(finance.get_meal_recommended_price(meal_id)))


func _on_meal_price_submitted(meal_id: String, value: String):
	if finance == null or not finance.has_method("set_meal_price"):
		return
	var parsed = parse_price_input(value)
	if is_nan(parsed):
		show_meal_price_error("Zadajte platnú sumu.")
		update_meal_price_controls()
		return
	var result = finance.set_meal_price(meal_id, parsed)
	if not bool(result.get("ok", false)):
		show_meal_price_error(str(result.get("message", "Neplatná suma.")))
	update_meal_price_controls()


func parse_price_input(value: String) -> float:
	var normalized = value.strip_edges().replace(",", ".").replace("€", "").strip_edges()
	if not normalized.is_valid_float():
		return NAN
	return float(normalized)


func format_plain_price(value: float) -> String:
	return "%.2f" % value


func show_meal_price_error(message: String):
	if meal_price_error_dialog == null:
		push_warning(message)
		return
	meal_price_error_dialog.dialog_text = message
	meal_price_error_dialog.popup_centered()


func build_action_buttons(parent: Node):
	var actions = HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions.add_theme_constant_override("separation", 10)
	parent.add_child(actions)
	add_action_button(actions, "Ceny", func(): show_detail_view("Ceny"))
	add_action_button(actions, "Pôžička", func(): show_detail_view("Pôžička"))
	add_action_button(actions, "Reklama", func(): show_detail_view("Reklama"))
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)


func add_action_button(parent: Node, text: String, callback: Callable):
	var button = Button.new()
	button.text = ""
	button.custom_minimum_size = Vector2(132, 46)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_stylebox_override("normal", make_finance_action_style(FINANCE_DARK_PANEL, FINANCE_PINK, 1))
	button.add_theme_stylebox_override("hover", make_finance_action_style(FINANCE_DARK_PANEL.lightened(0.08), FINANCE_PINK_SOFT, 2))
	button.add_theme_stylebox_override("pressed", make_finance_action_style(FINANCE_DARK_PANEL.darkened(0.04), FINANCE_PINK_SOFT, 2))
	button.add_theme_stylebox_override("focus", make_finance_action_style(FINANCE_DARK_PANEL, FINANCE_PINK_SOFT, 2))
	button.pressed.connect(callback)
	button.add_child(create_finance_action_content(text))
	parent.add_child(button)


func create_finance_action_content(text: String) -> Control:
	var label = Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.text = text.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.98))
	label.add_theme_font_size_override("font_size", 13)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func make_finance_action_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(7)
	style.shadow_color = Color(1.0, 0.24, 0.62, 0.18)
	style.shadow_size = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func make_finance_center_popup_style() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.10, 0.99)
	style.border_color = FINANCE_PINK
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


func create_finance_popup_ok_button() -> Button:
	var button = Button.new()
	button.text = "OK"
	button.custom_minimum_size = Vector2(120, 34)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", make_finance_action_style(FINANCE_DARK_PANEL, FINANCE_PINK, 1))
	button.add_theme_stylebox_override("hover", make_finance_action_style(FINANCE_DARK_PANEL.lightened(0.08), FINANCE_PINK_SOFT, 2))
	button.add_theme_stylebox_override("pressed", make_finance_action_style(FINANCE_DARK_PANEL.darkened(0.04), FINANCE_PINK_SOFT, 2))
	button.add_theme_stylebox_override("focus", make_finance_action_style(FINANCE_DARK_PANEL, FINANCE_PINK_SOFT, 2))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.pressed.connect(Callable(self, "hide_finance_detail_popup"))
	return button


func apply_finance_popup_option_style(button: Button):
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.56, 0.56, 0.56))
	button.add_theme_stylebox_override("normal", make_finance_popup_option_style(Color(0.18, 0.18, 0.18), Color(0.38, 0.38, 0.38), 1))
	button.add_theme_stylebox_override("hover", make_finance_popup_option_style(Color(0.24, 0.24, 0.24), FINANCE_PINK_SOFT, 1))
	button.add_theme_stylebox_override("pressed", make_finance_popup_option_style(Color(0.13, 0.13, 0.13), FINANCE_PINK, 1))
	button.add_theme_stylebox_override("focus", make_finance_popup_option_style(Color(0.18, 0.18, 0.18), FINANCE_PINK_SOFT, 1))
	button.add_theme_stylebox_override("disabled", make_finance_popup_option_style(Color(0.12, 0.12, 0.12), Color(0.28, 0.28, 0.28), 1))


func make_finance_popup_option_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


func apply_room_price_slider_style(slider: HSlider):
	var track = StyleBoxFlat.new()
	track.bg_color = Color(0.07, 0.09, 0.11)
	track.border_color = Color(0.25, 0.30, 0.34)
	track.set_border_width_all(1)
	track.set_corner_radius_all(7)
	track.content_margin_top = 6
	track.content_margin_bottom = 6

	var fill = StyleBoxFlat.new()
	fill.bg_color = FINANCE_PINK
	fill.border_color = FINANCE_PINK_SOFT
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(7)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6

	var fill_hover = fill.duplicate()
	fill_hover.bg_color = FINANCE_PINK_SOFT

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hover)
	var grabber = create_slider_grabber_texture(FINANCE_PINK_SOFT, Color(1.0, 0.78, 0.90))
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber)
	slider.add_theme_icon_override("grabber_disabled", grabber)


func create_slider_grabber_texture(fill_color: Color, border_color: Color) -> ImageTexture:
	var size = 38
	var radius = 17.0
	var center = Vector2(size / 2.0, size / 2.0)
	var image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in range(size):
		for x in range(size):
			var distance = Vector2(x + 0.5, y + 0.5).distance_to(center)
			if distance <= radius:
				image.set_pixel(x, y, fill_color)
			if distance > radius - 2.2 and distance <= radius:
				image.set_pixel(x, y, border_color)
	return ImageTexture.create_from_image(image)


func build_detail_view():
	detail_view = VBoxContainer.new()
	detail_view.visible = false
	detail_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_layout.add_child(detail_view)

	detail_title = Label.new()
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_title.add_theme_color_override("font_color", Color.BLACK)
	detail_title.add_theme_font_size_override("font_size", 18)
	detail_view.add_child(detail_title)

	detail_scroll = ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	detail_view.add_child(detail_scroll)

	detail_content = VBoxContainer.new()
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail_content)

	var back_button = Button.new()
	back_button.text = "Späť"
	back_button.pressed.connect(show_finance_view)
	detail_view.add_child(back_button)


func build_confirmation_dialog():
	confirmation_dialog = ConfirmationDialog.new()
	confirmation_dialog.ok_button_text = "Áno"
	confirmation_dialog.cancel_button_text = "Späť"
	confirmation_dialog.confirmed.connect(_on_confirmation_confirmed)
	add_child(confirmation_dialog)


func build_meal_price_error_dialog():
	meal_price_error_dialog = AcceptDialog.new()
	meal_price_error_dialog.ok_button_text = "OK"
	add_child(meal_price_error_dialog)


func refresh_finances(month_data: Array, current_balance: float):
	clear_container(header_grid)
	clear_container(label_grid)
	clear_container(values_grid)
	if balance_label != null:
		balance_label.text = "Aktuálny zostatok: " + finance.format_money(current_balance)
	update_meal_price_controls()
	populate_finance_table(month_data)
	call_deferred("update_table_scrollbar")


func populate_finance_table(month_data: Array):
	header_grid.columns = max(month_data.size(), 1)
	values_grid.columns = max(month_data.size(), 1)
	add_cell_to_parent(label_grid, "Zostatok", Vector2(LABEL_COL_WIDTH, ROW_HEIGHT), NEUTRAL_COLOR, HORIZONTAL_ALIGNMENT_LEFT, true, false, true)
	for data in month_data:
		add_cell_to_parent(header_grid, finance.get_month_header(data), Vector2(MONTH_COL_WIDTH, HEADER_HEIGHT), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER, true, false, false, true)
		add_cell_to_parent(values_grid, finance.format_money(float(data["opening_balance"])), Vector2(MONTH_COL_WIDTH, ROW_HEIGHT), NEUTRAL_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	add_money_row("Tržba z ubytovania", "income_accommodation", month_data, INCOME_COLOR)
	add_money_row("Tržba externí", "income_external", month_data, INCOME_COLOR)
	add_money_row("Pôžičky a dotácie", "loans_and_grants", month_data, INCOME_COLOR)
	add_money_row("Výdaje na izbonoc", "room_night_expense", month_data, EXPENSE_COLOR, true)
	add_money_row("Energie", "energy", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Kuchyňa", "kitchen", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Platy zamestnancov", "salaries", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Odvody", "contributions", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Sezónne", "seasonal", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Náhodné", "random_expense", month_data, EXPENSE_COLOR, true)
	add_money_row("Dane", "taxes", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Investície", "investments", month_data, EXPENSE_COLOR, true)
	add_money_row("Reklama", "advertising", month_data, EXPENSE_COLOR, true)
	add_money_row("Splátky", "repayments", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Čistý zisk", "net_profit", month_data, NEUTRAL_COLOR, false, true)
	add_money_row("Zostatok", "closing_balance", month_data, NEUTRAL_COLOR, false, true)


func add_money_row(label: String, key: String, month_data: Array, color: Color, negative = false, strong_top = false, font_color = Color.BLACK):
	add_cell_to_parent(label_grid, label, Vector2(LABEL_COL_WIDTH, ROW_HEIGHT), color, HORIZONTAL_ALIGNMENT_LEFT, true, strong_top, true)
	for data in month_data:
		var value = float(data.get(key, 0.0))
		var display_value = -abs(value) if negative and value != 0.0 else value
		var cell_color = color
		if key == "net_profit":
			cell_color = PROFIT_COLOR if value >= 0.0 else LOSS_COLOR
		add_cell_to_parent(values_grid, finance.format_money(display_value), Vector2(MONTH_COL_WIDTH, ROW_HEIGHT), cell_color, HORIZONTAL_ALIGNMENT_CENTER, false, strong_top, false, false, font_color)


func add_cell_to_parent(parent: Node, text: String, min_size: Vector2, bg_color: Color, alignment: HorizontalAlignment, header = false, strong_top = false, thick_right = false, thick_bottom = false, font_color = Color.BLACK):
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = min_size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", font_color)
	if header:
		label.add_theme_font_size_override("font_size", 13)
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color.BLACK if strong_top or thick_right or thick_bottom else Color(0.62, 0.62, 0.62)
	style.set_border_width_all(1)
	if strong_top:
		style.border_width_top = 3
	if thick_right:
		style.border_width_right = 3
	if thick_bottom:
		style.border_width_bottom = 3
	label.add_theme_stylebox_override("normal", style)
	parent.add_child(label)


func _sync_header_scroll(value: float):
	if header_scroll == null:
		return
	var h_scroll = header_scroll.get_h_scroll_bar()
	if h_scroll != null:
		h_scroll.value = value
	if table_h_scroll != null and not is_equal_approx(table_h_scroll.value, value):
		table_h_scroll.value = value


func _on_table_h_scroll_changed(value: float):
	if values_scroll != null:
		values_scroll.scroll_horizontal = int(value)
	_sync_header_scroll(value)


func update_table_scrollbar():
	if table_h_scroll == null or values_scroll == null:
		return
	var content_width = values_grid.get_combined_minimum_size().x if values_grid != null else 0.0
	var viewport_width = values_scroll.size.x
	var max_value = max(content_width - viewport_width, 0.0)
	table_h_scroll.max_value = max_value
	table_h_scroll.page = viewport_width
	table_h_scroll.visible = max_value > 0.0
	table_h_scroll.value = clamp(float(values_scroll.scroll_horizontal), 0.0, max_value)


func _on_values_scroll_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			values_scroll.scroll_horizontal += 80
			update_table_scrollbar()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			values_scroll.scroll_horizontal = max(values_scroll.scroll_horizontal - 80, 0)
			update_table_scrollbar()
			get_viewport().set_input_as_handled()


func show_detail_view(title: String):
	hide_finance_detail_popup()
	if detail_title != null:
		detail_title.text = title
	finance_detail_popup = PopupPanel.new()
	finance_detail_popup.name = "FinanceDetailPopup"
	finance_detail_popup.unresizable = true
	finance_detail_popup.add_theme_stylebox_override("panel", make_finance_center_popup_style())
	add_child(finance_detail_popup)

	var popup_layout = VBoxContainer.new()
	popup_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	popup_layout.add_theme_constant_override("separation", 10)
	finance_detail_popup.add_child(popup_layout)

	var title_label = Label.new()
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_color_override("font_color", Color.WHITE)
	title_label.add_theme_font_size_override("font_size", 18)
	popup_layout.add_child(title_label)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	popup_layout.add_child(scroll)

	detail_content = VBoxContainer.new()
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_theme_constant_override("separation", 8)
	scroll.add_child(detail_content)

	if title == "Ceny":
		populate_prices_view()
	elif title == "Pôžička":
		populate_loan_view()
	elif title == "Reklama":
		populate_advertisement_view()
	else:
		populate_empty_detail_view()

	popup_layout.add_child(create_finance_popup_ok_button())
	finance_detail_popup.popup_centered(get_center_popup_size())


func refresh_current_detail():
	if finance_detail_popup != null and detail_title != null:
		show_detail_view(str(detail_title.text))


func populate_empty_detail_view():
	var label = Label.new()
	label.text = "Pripravené."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.BLACK)
	detail_content.add_child(label)


func populate_prices_view():
	build_meal_price_controls(detail_content)
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	detail_content.add_child(spacer)
	build_room_price_control(detail_content)


func populate_advertisement_view():
	if finance.is_advertisement_active():
		var active = finance.get_active_advertisement()
		var info = Label.new()
		info.text = "%s beží ešte %d dní. Multiplikátor rezervácií: x%s" % [str(active.get("name", "Reklama")), int(active.get("days_remaining", 0)), str(float(active.get("multiplier", 1.0)))]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_color_override("font_color", Color.WHITE)
		info.add_theme_font_size_override("font_size", 18)
		detail_content.add_child(info)
		return
	for option in finance.get_advertisement_options():
		var button = Button.new()
		button.text = "%s - %s | x%s rezervácií | %d dní" % [str(option["name"]), finance.format_money(float(option["price"])), str(float(option["multiplier"])), int(option["days"])]
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		button.disabled = finance.current_balance < float(option["price"])
		apply_finance_popup_option_style(button)
		var option_data = option.duplicate(true)
		button.pressed.connect(func():
			if finance.buy_advertisement(option_data):
				show_detail_view("Reklama")
		)
		detail_content.add_child(button)


func populate_loan_view():
	var active_loan = finance.get_active_loan()
	if active_loan.is_empty():
		populate_loan_options()
	else:
		populate_active_loan(active_loan)


func populate_loan_options():
	for option in finance.get_loan_options():
		var button = Button.new()
		var option_payment = finance.get_loan_effective_payment(option) if finance.has_method("get_loan_effective_payment") else float(option["payment"])
		button.text = "%s     %s / mesiac     %d mesiacov" % [finance.format_money(float(option["amount"])), finance.format_money(option_payment), int(option["months"])]
		button.custom_minimum_size = Vector2(0, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		apply_finance_popup_option_style(button)
		var loan_data = option.duplicate(true)
		button.pressed.connect(func(): ask_take_loan(loan_data))
		detail_content.add_child(button)


func populate_active_loan(loan: Dictionary):
	var today = Datum.get_date_dict()
	var remaining = finance.get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	var info = Label.new()
	info.text = "Ostáva splatiť: " + finance.format_money(remaining)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_font_size_override("font_size", 18)
	detail_content.add_child(info)
	var details = Label.new()
	var payment = finance.get_loan_effective_payment(loan) if finance.has_method("get_loan_effective_payment") else float(loan["payment"])
	var total = finance.get_loan_effective_total(loan) if finance.has_method("get_loan_effective_total") else float(loan["total"])
	details.text = "Pôžička: %s | Splátka: %s / mesiac | Dĺžka: %d mesiacov | Celkovo: %s" % [finance.format_money(float(loan["amount"])), finance.format_money(payment), int(loan["months"]), finance.format_money(total)]
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_color_override("font_color", Color.WHITE)
	detail_content.add_child(details)
	var pay_button = Button.new()
	pay_button.text = "Splatiť"
	pay_button.disabled = finance.current_balance < remaining
	pay_button.pressed.connect(func(): ask_prepay_loan(loan))
	detail_content.add_child(pay_button)


func ask_take_loan(loan: Dictionary):
	pending_action = "take_loan"
	pending_loan = loan
	confirmation_dialog.dialog_text = "Naozaj si chceš zobrať pôžičku vo výške " + finance.format_money(float(loan["amount"])) + "?"
	confirmation_dialog.popup_centered()


func ask_prepay_loan(loan: Dictionary):
	pending_action = "prepay_loan"
	pending_loan = loan
	confirmation_dialog.dialog_text = "Chceš splatiť pôžičku hneď?"
	confirmation_dialog.popup_centered()


func _on_confirmation_confirmed():
	var ok = false
	if pending_action == "take_loan":
		ok = finance.take_loan(pending_loan)
	elif pending_action == "prepay_loan":
		ok = finance.prepay_loan(pending_loan)
	pending_action = ""
	pending_loan = {}
	if ok:
		show_detail_view("Pôžička")


func create_detail_label(text: String, min_size: Vector2, bg_color: Color, alignment: HorizontalAlignment) -> Label:
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = min_size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.BLACK)
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color(0.55, 0.55, 0.55)
	style.set_border_width_all(1)
	label.add_theme_stylebox_override("normal", style)
	return label


func show_finance_view():
	hide_finance_detail_popup()
	if detail_view != null:
		detail_view.visible = false
	if finance_view != null:
		finance_view.visible = true


func hide_finance_detail_popup():
	if finance_detail_popup != null:
		finance_detail_popup.queue_free()
		finance_detail_popup = null
	clear_price_control_refs()


func clear_price_control_refs():
	breakfast_price_edit = null
	breakfast_recommended_label = null
	dinner_price_edit = null
	dinner_recommended_label = null
	room_price_slider = null
	room_price_label = null


func clear_container(container: Node):
	if container == null:
		return
	for child in container.get_children():
		child.queue_free()
