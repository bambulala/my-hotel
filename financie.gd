extends Control

signal balance_changed(value)
signal rooms_changed

const INITIAL_BALANCE = 50000.0
const FINANCE_START_YEAR = 2000
const FINANCE_START_MONTH = 1
const ROOM_NIGHT_VARIABLE_COST = 0.50
const ROOM_NIGHT_FIXED_COST = 2.0
const ENERGY_COST = 1000.0
const SEASONAL_MULTIPLIER = 0.7
const TAX_RATE = 0.15
const LABEL_COL_WIDTH = 180
const MONTH_COL_WIDTH = 110
const HEADER_HEIGHT = 32
const ROW_HEIGHT = 30
const ROOM_PRICE_CONTROL_WIDTH = 320

const INCOME_COLOR = Color(0.82, 0.95, 0.82)
const EXPENSE_COLOR = Color(1.0, 0.88, 0.72)
const NEUTRAL_COLOR = Color.WHITE
const HEADER_COLOR = Color(0.92, 0.92, 0.92)
const PROFIT_COLOR = Color(0.74, 0.94, 0.74)
const LOSS_COLOR = Color(1.0, 0.70, 0.70)
const DEFERRED_EXPENSE_FONT_COLOR = Color(0.75, 0.05, 0.05)
const LOAN_OPTIONS = [
	{"amount": 10000.0, "payment": 450.0, "months": 24, "total": 10800.0},
	{"amount": 25000.0, "payment": 780.0, "months": 36, "total": 28000.0},
	{"amount": 50000.0, "payment": 1015.0, "months": 60, "total": 60900.0},
	{"amount": 75000.0, "payment": 1330.0, "months": 72, "total": 95700.0},
	{"amount": 100000.0, "payment": 1610.0, "months": 84, "total": 135000.0},
	{"amount": 150000.0, "payment": 2050.0, "months": 120, "total": 246000.0},
	{"amount": 200000.0, "payment": 2550.0, "months": 120, "total": 306000.0},
	{"amount": 300000.0, "payment": 2950.0, "months": 180, "total": 531000.0},
	{"amount": 500000.0, "payment": 3950.0, "months": 240, "total": 948000.0},
	{"amount": 1000000.0, "payment": 6250.0, "months": 300, "total": 1875000.0}
]
const UPGRADE_SECTIONS = [
	"Recepcia",
	"Wellness",
	"Bar",
	"Reštaurácia a kuchyňa",
	"Housekeeping",
	"Prevádzka a údržba",
	"Iné"
]

var reservation_source
var rooms_manager
var upgrades_manager
var advertisement_manager
var reservations = []
var current_balance = INITIAL_BALANCE
var room_price_step = 2
var loans = []
var bankruptcy_warning_active = false
var monthly_investments = {}
var monthly_random_expenses = {}
var monthly_advertising_expenses = {}
var monthly_debug_grants = {}
var archived_monthly_accommodation_revenue = {}
var archived_monthly_room_night_expense = {}
var sealed_month_data = {}
var pending_action = ""
var pending_loan = {}
var pending_room_number = 0
var room_upgrade_popup: PopupPanel
var room_upgrade_content: VBoxContainer
var room_unlock_popup: PopupPanel
var room_unlock_content: VBoxContainer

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


func _ready():
	print("financie debug: start")
	setup_data_sources()
	build_ui()
	refresh_finances()


func setup_data_sources():
	reservation_source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	upgrades_manager = get_node_or_null("/root/HotelManagement/Vylepsenia")
	advertisement_manager = get_node_or_null("/root/HotelManagement/Reklama")
	if rooms_manager != null and rooms_manager.has_signal("rooms_changed"):
		var rooms_callable = Callable(self, "_on_rooms_manager_changed")
		if not rooms_manager.rooms_changed.is_connected(rooms_callable):
			rooms_manager.rooms_changed.connect(rooms_callable)
	if upgrades_manager != null and upgrades_manager.has_signal("upgrades_changed"):
		var upgrades_callable = Callable(self, "_on_upgrades_changed")
		if not upgrades_manager.upgrades_changed.is_connected(upgrades_callable):
			upgrades_manager.upgrades_changed.connect(upgrades_callable)
	if reservation_source != null and "all_reservations" in reservation_source:
		reservations = reservation_source.all_reservations
		print("financie debug: načítané rezervácie: ", reservations.size())
	else:
		print("financie debug: zoznam rezervácií nenájdený, používam prázdne dáta")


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
	bottom_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finance_view.add_child(bottom_column)

	build_room_price_control(bottom_column)
	build_action_buttons(bottom_column)


func build_room_price_control(parent: Node):
	var column = VBoxContainer.new()
	column.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 0)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(column)

	var title = Label.new()
	title.text = "Ceny izieb"
	title.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 22)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_color", Color.BLACK)
	column.add_child(title)

	room_price_slider = HSlider.new()
	room_price_slider.min_value = 0
	room_price_slider.max_value = get_room_price_steps_count() - 1
	room_price_slider.step = 1
	room_price_step = get_room_price_step()
	room_price_slider.value = room_price_step
	room_price_slider.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 24)
	room_price_slider.tooltip_text = "Nastavenie cenovej hladiny izieb"
	room_price_slider.value_changed.connect(_on_room_price_slider_changed)
	column.add_child(room_price_slider)

	room_price_label = Label.new()
	room_price_label.custom_minimum_size = Vector2(ROOM_PRICE_CONTROL_WIDTH, 22)
	room_price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	room_price_label.add_theme_color_override("font_color", Color.BLACK)
	column.add_child(room_price_label)
	update_room_price_label()


func _on_room_price_slider_changed(value: float):
	var new_step = int(round(value))
	if new_step == room_price_step:
		return
	room_price_step = new_step
	if rooms_manager != null and rooms_manager.has_method("set_room_price_step"):
		rooms_manager.set_room_price_step(room_price_step)
	update_room_price_label()
	rooms_changed.emit()
	print("financie debug: cenova hladina izieb ", room_price_step + 1, ", koeficient ", get_room_price_multiplier())


func update_room_price_label():
	if room_price_label == null:
		return
	room_price_label.text = "stupeň %d/10 | x%s" % [room_price_step + 1, str(get_room_price_multiplier())]


func build_action_buttons(parent: Node):
	var actions = HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(actions)

	var rooms_button = Button.new()
	rooms_button.text = "Izby"
	rooms_button.pressed.connect(func(): show_detail_view("Izby"))
	actions.add_child(rooms_button)

	var employees_button = Button.new()
	employees_button.text = "Zamestnanci"
	employees_button.pressed.connect(func(): show_detail_view("Zamestnanci"))
	actions.add_child(employees_button)

	var hotel_button = Button.new()
	hotel_button.text = "Hotel"
	hotel_button.pressed.connect(func(): show_detail_view("Hotel"))
	actions.add_child(hotel_button)

	var loan_button = Button.new()
	loan_button.text = "Pôžička"
	loan_button.pressed.connect(func(): show_detail_view("Pôžička"))
	actions.add_child(loan_button)

	var advertisement_button = Button.new()
	advertisement_button.text = "Reklama"
	advertisement_button.pressed.connect(func(): show_detail_view("Reklama"))
	actions.add_child(advertisement_button)

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)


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


func refresh_finances():
	clear_container(header_grid)
	clear_container(label_grid)
	clear_container(values_grid)
	var year = int(Datum.get_date_dict()["year"])
	var current_month = int(Datum.get_date_dict()["month"])
	var month_data = build_finance_data_until(year, current_month)
	current_balance = float(month_data[month_data.size() - 1]["actual_balance"])
	balance_label.text = "Aktuálny zostatok: " + format_money(current_balance)
	populate_finance_table(month_data)
	call_deferred("update_table_scrollbar")
	balance_changed.emit(current_balance)
	print("financie debug: zostatok ", format_money(current_balance))


func build_finance_data_until(last_year: int, last_month: int) -> Array:
	var result = []
	var running_balance = INITIAL_BALANCE
	var start_index = get_month_index(FINANCE_START_YEAR, FINANCE_START_MONTH)
	var end_index = get_month_index(last_year, last_month)
	for month_index in range(start_index, end_index + 1):
		var year = get_year_from_month_index(month_index)
		var month = get_month_from_month_index(month_index)
		var key = get_month_key(year, month)
		var data = {}
		if sealed_month_data.has(key):
			data = sealed_month_data[key].duplicate(true)
		else:
			data = calculate_month_finance_data(year, month, running_balance)
		result.append(data)
		running_balance = float(data["closing_balance"])
	return result


func calculate_month_finance_data(year: int, month: int, running_balance: float) -> Dictionary:
	var income_accommodation = round_money(calculate_accommodation_revenue(year, month))
	var income_external = round_money(calculate_external_revenue(year, month))
	var loans_and_grants = round_money(calculate_loan_income(year, month))
	var room_night_expense = round_money(calculate_room_night_expense(year, month))
	var kitchen = 0.0
	var investments = round_money(get_monthly_investment(year, month))
	var advertising = round_money(get_monthly_advertising(year, month))
	var random_expense = round_money(get_monthly_random_expense(year, month))
	var energy = ENERGY_COST
	var salaries = 0.0
	var seasonal = round_money(energy * SEASONAL_MULTIPLIER) if is_heating_season(month) else 0.0
	var taxes = round_money((income_accommodation + income_external) * TAX_RATE)
	var repayments = round_money(calculate_loan_repayments(year, month))
	var immediate_profit = round_money(income_accommodation + income_external + loans_and_grants - room_night_expense - kitchen - investments - advertising - random_expense)
	var deferred_expenses = round_money(energy + salaries + seasonal + taxes + repayments)
	var actual_balance = round_money(running_balance + immediate_profit)
	var net_profit = round_money(immediate_profit - deferred_expenses)
	var closing_balance = round_money(actual_balance - deferred_expenses)
	return {
		"year": year,
		"month": month,
		"opening_balance": running_balance,
		"actual_balance": actual_balance,
		"income_accommodation": income_accommodation,
		"income_external": income_external,
		"loans_and_grants": loans_and_grants,
		"room_night_expense": room_night_expense,
		"kitchen": kitchen,
		"investments": investments,
		"advertising": advertising,
		"energy": energy,
		"salaries": salaries,
		"seasonal": seasonal,
		"random_expense": random_expense,
		"taxes": taxes,
		"repayments": repayments,
		"net_profit": net_profit,
		"closing_balance": closing_balance,
		"sealed": false
	}


func seal_previous_month(current_date: int):
	var previous_month_date = shift_months_from_timestamp(current_date, -1)
	var d = Time.get_datetime_dict_from_unix_time(previous_month_date)
	seal_month(int(d["year"]), int(d["month"]))


func seal_month(year: int, month: int):
	var key = get_month_key(year, month)
	if sealed_month_data.has(key):
		return
	var month_data = build_finance_data_until(year, month)
	if month_data.is_empty():
		return
	var sealed = month_data[month_data.size() - 1].duplicate(true)
	sealed["sealed"] = true
	sealed_month_data[key] = sealed
	print("financie debug: zapečatený mesiac ", get_month_header(sealed), ", zostatok ", format_money(float(sealed["closing_balance"])))


func populate_finance_table(month_data: Array):
	header_grid.columns = month_data.size()
	values_grid.columns = month_data.size()
	for data in month_data:
		add_cell_to_parent(header_grid, get_month_header(data), Vector2(MONTH_COL_WIDTH, HEADER_HEIGHT), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER, true, false, false, true)

	add_money_row("Zostatok", "opening_balance", month_data, NEUTRAL_COLOR)
	add_money_row("Tržba z ubytovania", "income_accommodation", month_data, INCOME_COLOR)
	add_money_row("Tržba externí", "income_external", month_data, INCOME_COLOR)
	add_money_row("Pôžičky a dotácie", "loans_and_grants", month_data, INCOME_COLOR)
	add_money_row("Výdaje na izbonoc", "room_night_expense", month_data, EXPENSE_COLOR, true)
	add_money_row("Kuchyňa", "kitchen", month_data, EXPENSE_COLOR, true)
	add_money_row("Investície", "investments", month_data, EXPENSE_COLOR, true)
	add_money_row("Reklama", "advertising", month_data, EXPENSE_COLOR, true)
	add_money_row("Náhodné", "random_expense", month_data, EXPENSE_COLOR, true)
	add_money_row("Energie", "energy", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Platy zamestnancov", "salaries", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Sezónne", "seasonal", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Dane", "taxes", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Splátky", "repayments", month_data, EXPENSE_COLOR, true, false, DEFERRED_EXPENSE_FONT_COLOR)
	add_money_row("Čistý zisk", "net_profit", month_data, NEUTRAL_COLOR, false, true)
	add_money_row("Zostatok", "closing_balance", month_data, NEUTRAL_COLOR, false, true)


func add_money_row(label: String, key: String, month_data: Array, color: Color, negative = false, strong_top = false, font_color = Color.BLACK):
	add_cell_to_parent(label_grid, label, Vector2(LABEL_COL_WIDTH, ROW_HEIGHT), color, HORIZONTAL_ALIGNMENT_LEFT, false, strong_top, true, false, font_color)
	for data in month_data:
		var value = round_money(float(data[key]))
		var cell_color = color
		if key == "net_profit":
			cell_color = PROFIT_COLOR if value >= 0.0 else LOSS_COLOR
		var shown_value = -abs(value) if negative and value != 0.0 else value
		add_cell_to_parent(values_grid, format_money(shown_value), Vector2(MONTH_COL_WIDTH, ROW_HEIGHT), cell_color, HORIZONTAL_ALIGNMENT_CENTER, false, strong_top, false, false, font_color)


func add_cell_to_parent(parent: Node, text: String, min_size: Vector2, bg_color: Color, alignment: HorizontalAlignment, header = false, strong_top = false, thick_right = false, thick_bottom = false, font_color = Color.BLACK):
	var label = Label.new()
	label.text = text
	label.custom_minimum_size = min_size
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_font_size_override("font_size", 12 if not header else 13)
	if alignment == HORIZONTAL_ALIGNMENT_LEFT:
		label.text = "  " + text
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = Color.BLACK if strong_top or thick_right or thick_bottom else Color(0.55, 0.55, 0.55)
	style.set_border_width_all(1)
	if strong_top:
		style.border_width_top = 3
	if thick_right:
		style.border_width_right = 3
	if thick_bottom:
		style.border_width_bottom = 3
	label.add_theme_stylebox_override("normal", style)
	parent.add_child(label)


func calculate_accommodation_revenue(year: int, month: int) -> float:
	var total = get_archived_monthly_accommodation_revenue(year, month)
	for reservation in get_month_departures(year, month):
		total += float(reservation.get("prices", {}).get("total", 0.0))
	return total


func calculate_external_revenue(year: int, month: int) -> float:
	return 0.0


func calculate_room_night_expense(year: int, month: int) -> float:
	var total = get_archived_monthly_room_night_expense(year, month)
	for reservation in get_month_departures(year, month):
		var room_count = max(get_reservation_room_count(reservation), 1)
		var nights = int(reservation.get("stay", {}).get("nights", 0))
		total += calculate_single_room_night_expense(room_count, nights)
	return total


func calculate_single_room_night_expense(room_count: int, nights: int) -> float:
	return max(nights - 1, 0) * room_count * ROOM_NIGHT_VARIABLE_COST + ROOM_NIGHT_FIXED_COST


func archive_departed_reservations_for_finances(reservations_to_archive: Array):
	for reservation in reservations_to_archive:
		var departure = int(reservation.get("stay", {}).get("departure", 0))
		if departure <= 0:
			continue
		var d = Time.get_datetime_dict_from_unix_time(departure)
		var key = get_month_key(int(d["year"]), int(d["month"]))
		archived_monthly_accommodation_revenue[key] = float(archived_monthly_accommodation_revenue.get(key, 0.0)) + float(reservation.get("prices", {}).get("total", 0.0))
		var room_count = max(get_reservation_room_count(reservation), 1)
		var nights = int(reservation.get("stay", {}).get("nights", 0))
		archived_monthly_room_night_expense[key] = float(archived_monthly_room_night_expense.get(key, 0.0)) + calculate_single_room_night_expense(room_count, nights)
	print("financie debug: archivované staré rezervácie: ", reservations_to_archive.size())


func get_archived_monthly_accommodation_revenue(year: int, month: int) -> float:
	return float(archived_monthly_accommodation_revenue.get(get_month_key(year, month), 0.0))


func get_archived_monthly_room_night_expense(year: int, month: int) -> float:
	return float(archived_monthly_room_night_expense.get(get_month_key(year, month), 0.0))


func calculate_loan_income(year: int, month: int) -> float:
	var total = get_monthly_debug_grant(year, month)
	for loan in loans:
		if int(loan.get("start_year", 0)) == year and int(loan.get("start_month", 0)) == month:
			total += float(loan.get("amount", 0.0))
	return total


func calculate_loan_repayments(year: int, month: int) -> float:
	var total = 0.0
	var current_index = get_month_index(year, month)
	for loan in loans:
		var start_index = get_month_index(int(loan["start_year"]), int(loan["start_month"]))
		var prepaid_index = get_loan_prepaid_index(loan)
		if prepaid_index >= 0 and current_index == prepaid_index:
			total += float(loan.get("prepaid_amount", 0.0))
			continue
		if current_index <= start_index:
			continue
		if prepaid_index >= 0 and current_index >= prepaid_index:
			continue
		if current_index <= start_index + int(loan["months"]):
			total += min(float(loan["payment"]), get_loan_remaining_before_month(loan, year, month))
	return total


func get_monthly_investment(year: int, month: int) -> float:
	return float(monthly_investments.get(get_month_key(year, month), 0.0))


func get_monthly_advertising(year: int, month: int) -> float:
	return float(monthly_advertising_expenses.get(get_month_key(year, month), 0.0))


func get_monthly_debug_grant(year: int, month: int) -> float:
	return float(monthly_debug_grants.get(get_month_key(year, month), 0.0))


func get_monthly_random_expense(year: int, month: int) -> float:
	return float(monthly_random_expenses.get(get_month_key(year, month), 0.0))


func add_monthly_investment(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_investments[key] = float(monthly_investments.get(key, 0.0)) + value


func add_monthly_advertising(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_advertising_expenses[key] = float(monthly_advertising_expenses.get(key, 0.0)) + value


func add_random_expense(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_random_expenses[key] = float(monthly_random_expenses.get(key, 0.0)) + value
	refresh_finances()


func debug_add_money(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_debug_grants[key] = float(monthly_debug_grants.get(key, 0.0)) + value
	refresh_finances()
	print("financie debug: debug grant +", format_money(value))


func is_advertisement_active() -> bool:
	return advertisement_manager != null and advertisement_manager.has_method("is_advertisement_active") and bool(advertisement_manager.is_advertisement_active())

func get_active_advertisement() -> Dictionary:
	if advertisement_manager != null and advertisement_manager.has_method("get_active_advertisement"):
		return advertisement_manager.get_active_advertisement()
	return {}

func get_daily_reservation_multiplier() -> float:
	if advertisement_manager != null and advertisement_manager.has_method("get_daily_reservation_multiplier"):
		return float(advertisement_manager.get_daily_reservation_multiplier())
	return 1.0

func consume_advertisement_day():
	if advertisement_manager != null and advertisement_manager.has_method("consume_day"):
		advertisement_manager.consume_day()
	if detail_view != null and detail_view.visible and detail_title != null and detail_title.text == "Reklama":
		show_detail_view("Reklama")

func buy_advertisement(option: Dictionary):
	if is_advertisement_active():
		return
	if advertisement_manager == null or not advertisement_manager.has_method("start_advertisement"):
		return
	var price = float(option.get("price", 0.0))
	if current_balance < price:
		return
	if not bool(advertisement_manager.start_advertisement(option)):
		return
	add_monthly_advertising(price)
	refresh_finances()
	show_detail_view("Reklama")

func get_month_key(year: int, month: int) -> String:
	return str(year) + "-" + str(month)


func get_year_from_month_index(month_index: int) -> int:
	return int(floor(float(month_index - 1) / 12.0))


func get_month_from_month_index(month_index: int) -> int:
	return int((month_index - 1) % 12) + 1


func shift_months_from_timestamp(timestamp: int, month_delta: int) -> int:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var month_index = get_month_index(int(d["year"]), int(d["month"])) + month_delta
	var year = get_year_from_month_index(month_index)
	var month = get_month_from_month_index(month_index)
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": 1,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func get_month_departures(year: int, month: int) -> Array:
	var result = []
	var today = Datum.get_timestamp()
	for reservation in reservations:
		if str(reservation.get("status", "")) == "rejected_today":
			continue
		var departure = int(reservation.get("stay", {}).get("departure", 0))
		if departure > today:
			continue
		var d = Time.get_datetime_dict_from_unix_time(departure)
		if int(d["year"]) == year and int(d["month"]) == month:
			result.append(reservation)
	return result


func get_reservation_room_count(reservation: Dictionary) -> int:
	var assigned = reservation.get("assigned_rooms", [])
	if assigned.size() > 0:
		return assigned.size()
	return reservation.get("room_request", {}).get("rooms", []).size()


func get_active_loan() -> Dictionary:
	var today = Datum.get_date_dict()
	for loan in loans:
		if get_loan_remaining_total(loan, int(today["year"]), int(today["month"])) > 0.0:
			return loan
	return {}


func should_game_over_before_next_day() -> bool:
	return current_balance < 0.0 and (bankruptcy_warning_active or not get_active_loan().is_empty())


func check_bankruptcy_after_day() -> Dictionary:
	if current_balance >= 0.0:
		bankruptcy_warning_active = false
		return {}
	if not get_active_loan().is_empty() or bankruptcy_warning_active:
		return {"type": "game_over", "message": "Peniaze klesli pod nulu."}
	bankruptcy_warning_active = true
	return {
		"type": "loan_warning",
		"message": "Peniaze klesli pod nulu. Vezmi si pôžičku, inak po ďalšom dni hotel skrachuje."
	}


func get_loan_remaining_total(loan: Dictionary, year: int, month: int) -> float:
	if loan.get("prepaid", false):
		return 0.0
	var paid = get_loan_paid_before_or_in_month(loan, year, month)
	return max(float(loan["total"]) - paid, 0.0)


func get_loan_remaining_before_month(loan: Dictionary, year: int, month: int) -> float:
	var paid = get_loan_paid_before_month(loan, year, month)
	return max(float(loan["total"]) - paid, 0.0)


func get_loan_paid_before_or_in_month(loan: Dictionary, year: int, month: int) -> float:
	var start_index = get_month_index(int(loan["start_year"]), int(loan["start_month"]))
	var current_index = get_month_index(year, month)
	var paid_months = clamp(current_index - start_index, 0, int(loan["months"]))
	return min(float(loan["total"]), paid_months * float(loan["payment"]))


func get_loan_paid_before_month(loan: Dictionary, year: int, month: int) -> float:
	var start_index = get_month_index(int(loan["start_year"]), int(loan["start_month"]))
	var current_index = get_month_index(year, month)
	var paid_months = clamp(current_index - start_index - 1, 0, int(loan["months"]))
	return min(float(loan["total"]), paid_months * float(loan["payment"]))


func get_loan_prepaid_index(loan: Dictionary) -> int:
	if not loan.get("prepaid", false):
		return -1
	return get_month_index(int(loan["prepaid_year"]), int(loan["prepaid_month"]))


func get_month_index(year: int, month: int) -> int:
	return year * 12 + month


func is_heating_season(month: int) -> bool:
	return month >= 11 or month <= 4


func get_month_label(month: int) -> String:
	var labels = ["Jan", "Feb", "Mar", "Apr", "Máj", "Jún", "Júl", "Aug", "Sep", "Okt", "Nov", "Dec"]
	return labels[month - 1]


func get_month_header(data: Dictionary) -> String:
	return get_month_label(int(data["month"])) + " " + str(int(data.get("year", FINANCE_START_YEAR)))


func format_money(value: float) -> String:
	return "%.2f €" % round_money(value)


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0


func get_room_price_steps_count() -> int:
	if rooms_manager != null and rooms_manager.has_method("get_room_price_steps_count"):
		return int(rooms_manager.get_room_price_steps_count())
	return 10


func get_room_price_step() -> int:
	if rooms_manager != null and rooms_manager.has_method("get_room_price_step"):
		return int(rooms_manager.get_room_price_step())
	return room_price_step


func get_room_unlock_cost() -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_unlock_cost"):
		return float(rooms_manager.get_room_unlock_cost())
	return 1000.0


func get_room_upgrade_cost() -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_upgrade_cost"):
		return float(rooms_manager.get_room_upgrade_cost())
	return 1000.0


func get_room_change_cost() -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_change_cost"):
		return float(rooms_manager.get_room_change_cost())
	return 1000.0


func get_all_rooms() -> Array:
	if rooms_manager != null and rooms_manager.has_method("get_all_rooms"):
		return rooms_manager.get_all_rooms()
	return []


func get_room_price_multiplier() -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_price_multiplier"):
		return float(rooms_manager.get_room_price_multiplier())
	return 1.0


func _on_rooms_manager_changed():
	rooms_changed.emit()
	refresh_finances()


func _on_upgrades_changed():
	refresh_finances()
	if detail_view != null and detail_view.visible and detail_title != null:
		var title = str(detail_title.text)
		if title.begins_with("Hotel - "):
			show_upgrade_section_view("Hotel", title.replace("Hotel - ", ""))
		elif title.begins_with("Zamestnanci - "):
			show_upgrade_section_view("Zamestnanci", title.replace("Zamestnanci - ", ""))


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


func populate_empty_detail_view():
	var label = Label.new()
	label.text = "Pripravene."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.BLACK)
	detail_content.add_child(label)


func populate_advertisement_view():
	if is_advertisement_active():
		var active = get_active_advertisement()
		var info = Label.new()
		info.text = "%s beží ešte %d dní. Multiplikátor rezervácií: x%s" % [
			str(active.get("name", "Reklama")),
			int(active.get("days_remaining", 0)),
			str(float(active.get("multiplier", 1.0)))
		]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_color_override("font_color", Color.BLACK)
		info.add_theme_font_size_override("font_size", 18)
		detail_content.add_child(info)
		return
	var options = []
	if advertisement_manager != null and advertisement_manager.has_method("get_options"):
		options = advertisement_manager.get_options()
	for option in options:
		var button = Button.new()
		button.text = "%s - %s | x%s rezervácií | %d dní" % [
			str(option["name"]),
			format_money(float(option["price"])),
			str(float(option["multiplier"])),
			int(option["days"])
		]
		button.custom_minimum_size = Vector2(520, 34)
		button.disabled = current_balance < float(option["price"])
		button.add_theme_color_override("font_color", Color.BLACK)
		var option_data = option.duplicate(true)
		button.pressed.connect(func(): buy_advertisement(option_data))
		detail_content.add_child(button)

func populate_upgrades_main():
	add_detail_button("Izby", func(): show_rooms_upgrade_view())
	add_detail_button("Zamestnanci", func(): show_employees_upgrade_view())
	add_detail_button("Hotel", func(): show_hotel_upgrade_view())


func show_rooms_upgrade_view():
	detail_title.text = "Vylepšenia - Izby"
	populate_rooms_upgrade_view()
	finance_view.visible = false
	detail_view.visible = true


func populate_rooms_upgrade_view():
	clear_container(detail_content)
	for room in get_all_rooms():
		add_room_upgrade_row(room)
	add_detail_button("Späť", show_finance_view)


func show_employees_upgrade_view():
	detail_title.text = "Vylepšenia - Zamestnanci"
	populate_employees_upgrade_view()
	finance_view.visible = false
	detail_view.visible = true


func populate_employees_upgrade_view():
	clear_container(detail_content)
	var sections = get_upgrade_sections("Zamestnanci")
	for section in sections:
		var section_name = str(section)
		add_detail_button(section_name, Callable(self, "show_upgrade_section_view").bind("Zamestnanci", section_name))
	add_detail_button("Späť", show_finance_view)


func show_hotel_upgrade_view():
	detail_title.text = "Vylepšenia - Hotel"
	populate_hotel_upgrade_view()
	finance_view.visible = false
	detail_view.visible = true


func populate_hotel_upgrade_view():
	clear_container(detail_content)
	var sections = get_upgrade_sections("Hotel")
	for section in sections:
		var section_name = str(section)
		add_detail_button(section_name, Callable(self, "show_upgrade_section_view").bind("Hotel", section_name))
	var floor_button = Button.new()
	floor_button.text = "Postaviť ďalšie poschodie - cenu doplníme neskôr"
	floor_button.disabled = true
	detail_content.add_child(floor_button)
	add_detail_button("Späť", show_finance_view)


func show_upgrade_section_view(group_name: String, section_name: String):
	detail_title.text = group_name + " - " + section_name
	clear_container(detail_content)
	populate_upgrade_section_view(group_name, section_name)
	add_detail_button("Späť", func(): show_detail_view(group_name))


func get_upgrade_sections(group_name: String) -> Array:
	if upgrades_manager != null and upgrades_manager.has_method("get_sections_for_group"):
		var manager_sections = upgrades_manager.get_sections_for_group(group_name)
		if not manager_sections.is_empty():
			return manager_sections
	return UPGRADE_SECTIONS


func populate_upgrade_section_view(group_name: String, section_name: String):
	if upgrades_manager == null or not upgrades_manager.has_method("get_upgrades"):
		populate_empty_detail_view()
		return
	var section_upgrades = upgrades_manager.get_upgrades(group_name, section_name)
	if section_upgrades.is_empty():
		populate_empty_detail_view()
		return
	for upgrade in section_upgrades:
		add_global_upgrade_row(upgrade)


func add_global_upgrade_row(upgrade: Dictionary):
	var row = VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_child(row)

	var is_purchased = upgrades_manager.is_upgrade_purchased(upgrade) if upgrades_manager != null and upgrades_manager.has_method("is_upgrade_purchased") else false
	var is_unlocked = upgrades_manager.is_upgrade_unlocked(upgrade) if upgrades_manager != null and upgrades_manager.has_method("is_upgrade_unlocked") else true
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
	elif current_balance < price:
		button.text = str(upgrade.get("name", "")) + " - " + format_money(price)
		button.disabled = true
	else:
		button.text = str(upgrade.get("name", "")) + " - " + format_money(price)
		var upgrade_id = str(upgrade.get("id", ""))
		button.pressed.connect(func(): buy_global_upgrade(upgrade_id))
	row.add_child(button)

	var description = Label.new()
	description.text = str(upgrade.get("description", ""))
	description.custom_minimum_size = Vector2(560, 24)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", Color.BLACK)
	row.add_child(description)


func buy_global_upgrade(upgrade_id: String):
	if upgrades_manager == null or not upgrades_manager.has_method("purchase_upgrade"):
		return
	var result = upgrades_manager.purchase_upgrade(upgrade_id, self)
	if not bool(result.get("ok", false)):
		print("financie debug: vylepšenie sa nedá kúpiť: ", result.get("reason", ""))
		return
	refresh_finances()
	if detail_title != null:
		var title = str(detail_title.text)
		if title.begins_with("Hotel - "):
			show_upgrade_section_view("Hotel", title.replace("Hotel - ", ""))
		elif title.begins_with("Zamestnanci - "):
			show_upgrade_section_view("Zamestnanci", title.replace("Zamestnanci - ", ""))


func add_room_upgrade_row(room: Dictionary):
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_child(row)
	var bg = Color.WHITE if bool(room.get("unlocked", false)) else Color(0.72, 0.72, 0.72)
	var info = create_detail_label(get_room_description(room), Vector2(520, 30), bg, HORIZONTAL_ALIGNMENT_LEFT)
	row.add_child(info)
	if bool(room.get("unlocked", false)):
		if not is_room_max_level(room):
			var upgrade_button = Button.new()
			upgrade_button.text = "Vylepšiť"
			upgrade_button.pressed.connect(func(): show_room_upgrade_popup(int(room["number"])))
			row.add_child(upgrade_button)
	else:
		var unlock_button = Button.new()
		unlock_button.text = "Odomknúť " + format_money(get_room_unlock_cost())
		unlock_button.disabled = current_balance < get_room_unlock_cost()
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
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return
	var title = create_detail_label("Izba " + str(room_number), Vector2(360, 30), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	room_upgrade_content.add_child(title)
	var next_label = get_next_room_level_label(room)
	if next_label != "":
		var block_reason = get_room_category_upgrade_block_reason(room)
		add_popup_purchase_button(
			room_upgrade_content,
			"Vylepšenie na " + next_label + " - " + format_money(get_room_upgrade_cost()),
			get_room_upgrade_cost(),
			func(): buy_room_level_upgrade(room_number),
			block_reason != "",
			block_reason
		)
	add_popup_purchase_button(room_upgrade_content, "Výmena kúpeľne na " + get_opposite_bathroom_label(room) + " - " + format_money(get_room_change_cost()), get_room_change_cost(), func(): buy_bathroom_change(room_number))
	if can_change_bed(room):
		add_popup_purchase_button(room_upgrade_content, "Výmena postelí na " + get_opposite_bed_label(room) + " - " + format_money(get_room_change_cost()), get_room_change_cost(), func(): buy_bed_change(room_number))
	room_upgrade_popup.popup_centered()


func show_room_unlock_popup(room_number: int):
	pending_room_number = room_number
	clear_container(room_unlock_content)
	var room = get_room_by_number(room_number)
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
	if can_change_bed(room):
		bed_choice.add_item("Manželská posteľ")
		bed_choice.set_item_metadata(0, true)
		bed_choice.add_item("Oddelené lôžka")
		bed_choice.set_item_metadata(1, false)
		room_unlock_content.add_child(bed_choice)
	var buy_button = Button.new()
	buy_button.text = "Kúpiť za " + format_money(get_room_unlock_cost())
	buy_button.disabled = current_balance < get_room_unlock_cost()
	buy_button.pressed.connect(func():
		var bathroom = str(bathroom_choice.get_item_metadata(bathroom_choice.selected))
		var double_bed = bool(bed_choice.get_item_metadata(bed_choice.selected)) if can_change_bed(room) else bool(room.get("double_bed", false))
		buy_room_unlock(room_number, bathroom, double_bed)
	)
	room_unlock_content.add_child(buy_button)
	room_unlock_popup.popup_centered()


func add_popup_purchase_button(parent: Node, text: String, price: float, callback: Callable, force_disabled = false, tooltip = ""):
	var button = Button.new()
	button.text = text
	button.disabled = current_balance < price or force_disabled
	if str(tooltip) != "":
		button.tooltip_text = str(tooltip)
	button.pressed.connect(callback)
	parent.add_child(button)


func populate_loan_view():
	var active_loan = get_active_loan()
	if active_loan.is_empty():
		populate_loan_options()
	else:
		populate_active_loan(active_loan)


func populate_loan_options():
	var header = HBoxContainer.new()
	detail_content.add_child(header)
	for text in ["Pôžička", "Splátka", "Dĺžka"]:
		header.add_child(create_detail_label(text, Vector2(180, 30), HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
	for option in LOAN_OPTIONS:
		var button = Button.new()
		button.text = "%s     %s / mesiac     %d mesiacov" % [
			format_money(float(option["amount"])),
			format_money(float(option["payment"])),
			int(option["months"])
		]
		button.custom_minimum_size = Vector2(540, 32)
		button.add_theme_color_override("font_color", Color.BLACK)
		var loan_data = option.duplicate(true)
		button.pressed.connect(func(): ask_take_loan(loan_data))
		detail_content.add_child(button)


func populate_active_loan(loan: Dictionary):
	var today = Datum.get_date_dict()
	var remaining = get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	var info = Label.new()
	info.text = "Ostáva splatiť: " + format_money(remaining)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_color_override("font_color", Color.BLACK)
	info.add_theme_font_size_override("font_size", 18)
	detail_content.add_child(info)

	var details = Label.new()
	details.text = "Pôžička: %s | Splátka: %s / mesiac | Dĺžka: %d mesiacov | Celkovo: %s" % [
		format_money(float(loan["amount"])),
		format_money(float(loan["payment"])),
		int(loan["months"]),
		format_money(float(loan["total"]))
	]
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_color_override("font_color", Color.BLACK)
	detail_content.add_child(details)

	var pay_button = Button.new()
	pay_button.text = "Splatiť"
	pay_button.disabled = current_balance < remaining
	pay_button.pressed.connect(func(): ask_prepay_loan(loan))
	detail_content.add_child(pay_button)


func ask_take_loan(loan: Dictionary):
	pending_action = "take_loan"
	pending_loan = loan
	confirmation_dialog.dialog_text = "Naozaj si chceš zobrať pôžičku vo výške " + format_money(float(loan["amount"])) + "?"
	confirmation_dialog.popup_centered()


func ask_prepay_loan(loan: Dictionary):
	pending_action = "prepay_loan"
	pending_loan = loan
	confirmation_dialog.dialog_text = "Chceš splatiť pôžičku hneď?"
	confirmation_dialog.popup_centered()


func _on_confirmation_confirmed():
	if pending_action == "take_loan":
		take_loan(pending_loan)
	elif pending_action == "prepay_loan":
		prepay_loan(pending_loan)
	pending_action = ""
	pending_loan = {}


func take_loan(loan: Dictionary):
	if not get_active_loan().is_empty():
		return
	var today = Datum.get_date_dict()
	var stored_loan = loan.duplicate(true)
	stored_loan["start_year"] = int(today["year"])
	stored_loan["start_month"] = int(today["month"])
	stored_loan["prepaid"] = false
	loans.append(stored_loan)
	refresh_finances()
	show_detail_view("Pôžička")
	print("financie debug: zobratá pôžička ", format_money(float(stored_loan["amount"])))


func prepay_loan(loan: Dictionary):
	var today = Datum.get_date_dict()
	var remaining = get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	if current_balance < remaining:
		return
	loan["prepaid"] = true
	loan["prepaid_year"] = int(today["year"])
	loan["prepaid_month"] = int(today["month"])
	loan["prepaid_amount"] = remaining
	refresh_finances()
	show_detail_view("Pôžička")
	print("financie debug: pôžička splatená ", format_money(remaining))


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


func get_room_by_number(room_number: int) -> Dictionary:
	if rooms_manager != null and rooms_manager.has_method("get_room_by_number"):
		return rooms_manager.get_room_by_number(room_number)
	return {}


func get_room_description(room: Dictionary) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_room_description"):
		return rooms_manager.get_room_description(room)
	return ""


func can_change_bed(room: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("can_change_bed"):
		return bool(rooms_manager.can_change_bed(room))
	return false


func get_opposite_bathroom_label(room: Dictionary) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_opposite_bathroom_label"):
		return str(rooms_manager.get_opposite_bathroom_label(room))
	return ""


func get_opposite_bed_label(room: Dictionary) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_opposite_bed_label"):
		return str(rooms_manager.get_opposite_bed_label(room))
	return ""


func is_room_max_level(room: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("is_room_max_level"):
		return bool(rooms_manager.is_room_max_level(room))
	return true


func get_room_category_upgrade_block_reason(room: Dictionary) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_room_category_upgrade_block_reason"):
		return str(rooms_manager.get_room_category_upgrade_block_reason(room))
	return "Správca izieb nie je dostupný."


func can_upgrade_room_level(room: Dictionary) -> bool:
	if rooms_manager != null and rooms_manager.has_method("can_upgrade_room_level"):
		return bool(rooms_manager.can_upgrade_room_level(room))
	return false


func get_next_room_level_label(room: Dictionary) -> String:
	if rooms_manager != null and rooms_manager.has_method("get_next_room_level_label"):
		return str(rooms_manager.get_next_room_level_label(room))
	return ""

func buy_room_level_upgrade(room_number: int):
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_upgrade_room_level(room):
		return
	if rooms_manager == null or not rooms_manager.has_method("upgrade_room_level"):
		return
	if not pay_investment(get_room_upgrade_cost()):
		return
	rooms_manager.upgrade_room_level(room_number)
	room_upgrade_popup.hide()
	show_rooms_upgrade_view()
	rooms_changed.emit()


func buy_bathroom_change(room_number: int):
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return
	if rooms_manager == null or not rooms_manager.has_method("change_room_bathroom"):
		return
	if not pay_investment(get_room_change_cost()):
		return
	rooms_manager.change_room_bathroom(room_number)
	room_upgrade_popup.hide()
	show_rooms_upgrade_view()
	rooms_changed.emit()


func buy_bed_change(room_number: int):
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_change_bed(room):
		return
	if rooms_manager == null or not rooms_manager.has_method("change_room_bed"):
		return
	if not pay_investment(get_room_change_cost()):
		return
	rooms_manager.change_room_bed(room_number)
	room_upgrade_popup.hide()
	show_rooms_upgrade_view()
	rooms_changed.emit()


func buy_room_unlock(room_number: int, bathroom: String, double_bed: bool):
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return
	if rooms_manager == null or not rooms_manager.has_method("unlock_room"):
		return
	if not pay_investment(get_room_unlock_cost()):
		return
	rooms_manager.unlock_room(room_number, bathroom, double_bed)
	room_unlock_popup.hide()
	show_rooms_upgrade_view()
	rooms_changed.emit()


func pay_investment(price: float) -> bool:
	if current_balance < price:
		return false
	add_monthly_investment(price)
	refresh_finances()
	return true


func show_finance_view():
	detail_view.visible = false
	finance_view.visible = true


func clear_container(container: Node):
	for child in container.get_children():
		child.queue_free()
