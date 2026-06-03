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
var pending_room_number = 0

var root_layout: VBoxContainer
var finance_view: VBoxContainer
var detail_view: VBoxContainer
var detail_title: Label
var detail_content: VBoxContainer
var confirmation_dialog: ConfirmationDialog
var balance_label: Label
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
var room_upgrade_popup: PopupPanel
var room_upgrade_content: VBoxContainer
var room_unlock_popup: PopupPanel
var room_unlock_content: VBoxContainer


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
	build_room_popups()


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
	bottom_column.custom_minimum_size = Vector2(820, 0)
	bottom_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bottom_column.add_theme_constant_override("separation", 8)
	finance_view.add_child(bottom_column)
	build_room_price_control(bottom_column)
	build_action_buttons(bottom_column)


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
	title.add_theme_color_override("font_color", FINANCE_PINK_SOFT)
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
	room_price_label.add_theme_color_override("font_color", FINANCE_PINK_SOFT)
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
	if room_price_label == null or finance == null:
		return
	room_price_label.text = "x%s" % str(finance.get_room_price_multiplier())


func build_action_buttons(parent: Node):
	var actions = HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions.add_theme_constant_override("separation", 10)
	parent.add_child(actions)
	add_action_button(actions, "Izby", func(): show_detail_view("Izby"))
	add_action_button(actions, "Zamestnanci", func(): show_detail_view("Zamestnanci"))
	add_action_button(actions, "Hotel", func(): show_detail_view("Hotel"))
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


func build_room_popups():
	room_upgrade_popup = PopupPanel.new()
	room_upgrade_popup.name = "RoomUpgradePopup"
	add_child(room_upgrade_popup)
	room_upgrade_content = VBoxContainer.new()
	room_upgrade_content.custom_minimum_size = Vector2(360, 0)
	room_upgrade_popup.add_child(room_upgrade_content)

	room_unlock_popup = PopupPanel.new()
	room_unlock_popup.name = "RoomUnlockPopup"
	add_child(room_unlock_popup)
	room_unlock_content = VBoxContainer.new()
	room_unlock_content.custom_minimum_size = Vector2(360, 0)
	room_unlock_popup.add_child(room_unlock_content)


func refresh_finances(month_data: Array, current_balance: float):
	clear_container(header_grid)
	clear_container(label_grid)
	clear_container(values_grid)
	if balance_label != null:
		balance_label.text = "Aktuálny zostatok: " + finance.format_money(current_balance)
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
	add_money_row("Kuchyňa", "kitchen", month_data, EXPENSE_COLOR, true)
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
	detail_title.text = title
	clear_container(detail_content)
	if title == "Pôžička":
		populate_loan_view()
	elif title == "Reklama":
		populate_advertisement_view()
	elif title == "Izby":
		populate_rooms_upgrade_view()
	elif title == "Zamestnanci":
		populate_employees_upgrade_view()
	elif title == "Hotel":
		populate_hotel_upgrade_view()
	else:
		populate_empty_detail_view()
	finance_view.visible = false
	detail_view.visible = true


func refresh_current_detail():
	if detail_view != null and detail_view.visible and detail_title != null:
		show_detail_view(str(detail_title.text))


func populate_empty_detail_view():
	var label = Label.new()
	label.text = "Pripravené."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.BLACK)
	detail_content.add_child(label)


func populate_advertisement_view():
	if finance.is_advertisement_active():
		var active = finance.get_active_advertisement()
		var info = Label.new()
		info.text = "%s beží ešte %d dní. Multiplikátor rezervácií: x%s" % [str(active.get("name", "Reklama")), int(active.get("days_remaining", 0)), str(float(active.get("multiplier", 1.0)))]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_color_override("font_color", Color.BLACK)
		info.add_theme_font_size_override("font_size", 18)
		detail_content.add_child(info)
		return
	for option in finance.get_advertisement_options():
		var button = Button.new()
		button.text = "%s - %s | x%s rezervácií | %d dní" % [str(option["name"]), finance.format_money(float(option["price"])), str(float(option["multiplier"])), int(option["days"])]
		button.custom_minimum_size = Vector2(520, 34)
		button.disabled = finance.current_balance < float(option["price"])
		button.add_theme_color_override("font_color", Color.BLACK)
		var option_data = option.duplicate(true)
		button.pressed.connect(func():
			if finance.buy_advertisement(option_data):
				show_detail_view("Reklama")
		)
		detail_content.add_child(button)


func show_rooms_upgrade_view():
	show_detail_view("Izby")


func populate_rooms_upgrade_view():
	for room in finance.get_all_rooms():
		add_room_upgrade_row(room)


func show_employees_upgrade_view():
	show_detail_view("Zamestnanci")


func populate_employees_upgrade_view():
	for section in finance.get_upgrade_sections("Zamestnanci"):
		var section_name = str(section)
		add_detail_button(section_name, Callable(self, "show_upgrade_section_view").bind("Zamestnanci", section_name))


func show_hotel_upgrade_view():
	show_detail_view("Hotel")


func populate_hotel_upgrade_view():
	for section in finance.get_upgrade_sections("Hotel"):
		var section_name = str(section)
		add_detail_button(section_name, Callable(self, "show_upgrade_section_view").bind("Hotel", section_name))
	var floor_button = Button.new()
	floor_button.text = "Postaviť ďalšie poschodie - cenu doplníme neskôr"
	floor_button.disabled = true
	detail_content.add_child(floor_button)


func show_upgrade_section_view(group_name: String, section_name: String):
	detail_title.text = group_name + " - " + section_name
	clear_container(detail_content)
	populate_upgrade_section_view(group_name, section_name)
	add_detail_button("Späť", func(): show_detail_view(group_name))


func populate_upgrade_section_view(group_name: String, section_name: String):
	var section_upgrades = finance.get_upgrades(group_name, section_name)
	if section_upgrades.is_empty():
		populate_empty_detail_view()
		return
	for upgrade in section_upgrades:
		add_global_upgrade_row(upgrade)


func add_global_upgrade_row(upgrade: Dictionary):
	var row = VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_child(row)
	var is_purchased = finance.is_upgrade_purchased(upgrade)
	var is_unlocked = finance.is_upgrade_unlocked(upgrade)
	var price = float(upgrade.get("price", 0.0))
	var button = Button.new()
	button.custom_minimum_size = Vector2(560, 34)
	button.add_theme_color_override("font_color", Color.BLACK)
	if is_purchased and not bool(upgrade.get("repeatable", false)):
		button.text = str(upgrade.get("name", "")) + " - kúpené"
		button.disabled = true
	elif not is_unlocked:
		button.text = str(upgrade.get("name", "")) + " - zamknuté"
		button.disabled = true
	elif finance.current_balance < price:
		button.text = str(upgrade.get("name", "")) + " - " + finance.format_money(price)
		button.disabled = true
	else:
		button.text = str(upgrade.get("name", "")) + " - " + finance.format_money(price)
		var upgrade_id = str(upgrade.get("id", ""))
		button.pressed.connect(func():
			if finance.buy_global_upgrade(upgrade_id):
				refresh_current_detail()
		)
	row.add_child(button)
	var description = Label.new()
	description.text = str(upgrade.get("description", ""))
	description.custom_minimum_size = Vector2(560, 24)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", Color.BLACK)
	row.add_child(description)


func add_room_upgrade_row(room: Dictionary):
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_child(row)
	var bg = Color.WHITE if bool(room.get("unlocked", false)) else Color(0.72, 0.72, 0.72)
	var info = create_detail_label(finance.get_room_description(room), Vector2(520, 30), bg, HORIZONTAL_ALIGNMENT_LEFT)
	row.add_child(info)
	if bool(room.get("unlocked", false)):
		if not finance.is_room_max_level(room):
			var upgrade_button = Button.new()
			upgrade_button.text = "Vylepšiť"
			upgrade_button.pressed.connect(func(): show_room_upgrade_popup(int(room["number"])))
			row.add_child(upgrade_button)
	else:
		var unlock_button = Button.new()
		unlock_button.text = "Odomknúť " + finance.format_money(finance.get_room_unlock_cost())
		unlock_button.disabled = finance.current_balance < finance.get_room_unlock_cost()
		unlock_button.pressed.connect(func(): show_room_unlock_popup(int(room["number"])))
		row.add_child(unlock_button)


func add_detail_button(text: String, callback: Callable):
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 34)
	button.pressed.connect(callback)
	detail_content.add_child(button)


func show_room_upgrade_popup(room_number: int):
	pending_room_number = room_number
	clear_container(room_upgrade_content)
	var room = finance.get_room_by_number(room_number)
	if room.is_empty():
		return
	room_upgrade_content.add_child(create_detail_label("Izba " + str(room_number), Vector2(360, 30), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
	var next_label = finance.get_next_room_level_label(room)
	if next_label != "":
		var block_reason = finance.get_room_category_upgrade_block_reason(room)
		add_popup_purchase_button(room_upgrade_content, "Vylepšenie na " + next_label + " - " + finance.format_money(finance.get_room_upgrade_cost()), finance.get_room_upgrade_cost(), func():
			if finance.buy_room_level_upgrade(room_number):
				room_upgrade_popup.hide()
				show_detail_view("Izby")
		, block_reason != "", block_reason)
	add_popup_purchase_button(room_upgrade_content, "Výmena kúpeľne na " + finance.get_opposite_bathroom_label(room) + " - " + finance.format_money(finance.get_room_change_cost()), finance.get_room_change_cost(), func():
		if finance.buy_bathroom_change(room_number):
			room_upgrade_popup.hide()
			show_detail_view("Izby")
	)
	if finance.can_change_bed(room):
		add_popup_purchase_button(room_upgrade_content, "Výmena postelí na " + finance.get_opposite_bed_label(room) + " - " + finance.format_money(finance.get_room_change_cost()), finance.get_room_change_cost(), func():
			if finance.buy_bed_change(room_number):
				room_upgrade_popup.hide()
				show_detail_view("Izby")
		)
	room_upgrade_popup.popup_centered()


func show_room_unlock_popup(room_number: int):
	pending_room_number = room_number
	clear_container(room_unlock_content)
	var room = finance.get_room_by_number(room_number)
	if room.is_empty():
		return
	room_unlock_content.add_child(create_detail_label("Odomknúť izbu " + str(room_number), Vector2(360, 30), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
	var bathroom_choice = OptionButton.new()
	bathroom_choice.add_item("Sprcha")
	bathroom_choice.set_item_metadata(0, "shower")
	bathroom_choice.add_item("Vaňa")
	bathroom_choice.set_item_metadata(1, "bathtub")
	room_unlock_content.add_child(bathroom_choice)
	var bed_choice = OptionButton.new()
	if finance.can_change_bed(room):
		bed_choice.add_item("Manželská posteľ")
		bed_choice.set_item_metadata(0, true)
		bed_choice.add_item("Oddelené lôžka")
		bed_choice.set_item_metadata(1, false)
		room_unlock_content.add_child(bed_choice)
	var buy_button = Button.new()
	buy_button.text = "Kúpiť za " + finance.format_money(finance.get_room_unlock_cost())
	buy_button.disabled = finance.current_balance < finance.get_room_unlock_cost()
	buy_button.pressed.connect(func():
		var bathroom = str(bathroom_choice.get_item_metadata(bathroom_choice.selected))
		var double_bed = bool(bed_choice.get_item_metadata(bed_choice.selected)) if finance.can_change_bed(room) else bool(room.get("double_bed", false))
		if finance.buy_room_unlock(room_number, bathroom, double_bed):
			room_unlock_popup.hide()
			show_detail_view("Izby")
	)
	room_unlock_content.add_child(buy_button)
	room_unlock_popup.popup_centered()


func add_popup_purchase_button(parent: Node, text: String, price: float, callback: Callable, force_disabled = false, tooltip = ""):
	var button = Button.new()
	button.text = text
	button.disabled = finance.current_balance < price or force_disabled
	if str(tooltip) != "":
		button.tooltip_text = str(tooltip)
	button.pressed.connect(callback)
	parent.add_child(button)


func populate_loan_view():
	var active_loan = finance.get_active_loan()
	if active_loan.is_empty():
		populate_loan_options()
	else:
		populate_active_loan(active_loan)


func populate_loan_options():
	var header = HBoxContainer.new()
	detail_content.add_child(header)
	for text in ["Pôžička", "Splátka", "Dĺžka"]:
		header.add_child(create_detail_label(text, Vector2(180, 30), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
	for option in finance.get_loan_options():
		var button = Button.new()
		button.text = "%s     %s / mesiac     %d mesiacov" % [finance.format_money(float(option["amount"])), finance.format_money(float(option["payment"])), int(option["months"])]
		button.custom_minimum_size = Vector2(540, 32)
		button.add_theme_color_override("font_color", Color.BLACK)
		var loan_data = option.duplicate(true)
		button.pressed.connect(func(): ask_take_loan(loan_data))
		detail_content.add_child(button)


func populate_active_loan(loan: Dictionary):
	var today = Datum.get_date_dict()
	var remaining = finance.get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	var info = Label.new()
	info.text = "Ostáva splatiť: " + finance.format_money(remaining)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color.BLACK)
	info.add_theme_font_size_override("font_size", 18)
	detail_content.add_child(info)
	var details = Label.new()
	details.text = "Pôžička: %s | Splátka: %s / mesiac | Dĺžka: %d mesiacov | Celkovo: %s" % [finance.format_money(float(loan["amount"])), finance.format_money(float(loan["payment"])), int(loan["months"]), finance.format_money(float(loan["total"]))]
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_color_override("font_color", Color.BLACK)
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
	detail_view.visible = false
	finance_view.visible = true


func clear_container(container: Node):
	if container == null:
		return
	for child in container.get_children():
		child.queue_free()
