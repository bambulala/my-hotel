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
var reservation_source
var rooms_manager
var upgrades_manager
var advertisement_manager
var employees_manager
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
var finance_ui


func _ready():
	print("financie debug: start")
	setup_data_sources()
	setup_finance_ui()
	refresh_finances()

func setup_data_sources():
	reservation_source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	upgrades_manager = get_node_or_null("/root/HotelManagement/Vylepsenia")
	advertisement_manager = get_node_or_null("/root/HotelManagement/Reklama")
	employees_manager = get_node_or_null("/root/HotelManagement/Zamestnanci")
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



func setup_finance_ui():
	finance_ui = get_node_or_null("UiFinancie")
	if finance_ui == null:
		push_error("financie debug: UiFinancie node chyba v scene financie")
		return
	if finance_ui.has_method("setup"):
		finance_ui.setup(self)
	if finance_ui.has_method("build_ui"):
		finance_ui.build_ui()




























func refresh_finances():
	var year = int(Datum.get_date_dict()["year"])
	var current_month = int(Datum.get_date_dict()["month"])
	var month_data = build_finance_data_until(year, current_month)
	current_balance = float(month_data[month_data.size() - 1]["actual_balance"])
	if finance_ui != null and finance_ui.has_method("refresh_finances"):
		finance_ui.refresh_finances(month_data, current_balance)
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
	var salaries = round_money(calculate_employee_salaries(year, month))
	var contributions = round_money(calculate_employee_contributions(year, month))
	var seasonal = round_money(energy * SEASONAL_MULTIPLIER) if is_heating_season(month) else 0.0
	var taxes = round_money((income_accommodation + income_external) * TAX_RATE)
	var repayments = round_money(calculate_loan_repayments(year, month))
	var immediate_profit = round_money(income_accommodation + income_external + loans_and_grants - room_night_expense - kitchen - investments - advertising - random_expense)
	var deferred_expenses = round_money(energy + salaries + contributions + seasonal + taxes + repayments)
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
		"contributions": contributions,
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








func calculate_accommodation_revenue(year: int, month: int) -> float:
	var total = get_archived_monthly_accommodation_revenue(year, month)
	for reservation in get_month_departures(year, month):
		total += float(reservation.get("prices", {}).get("total", 0.0))
	return total


func calculate_external_revenue(year: int, month: int) -> float:
	return 0.0


func calculate_employee_salaries(year: int, month: int) -> float:
	if employees_manager != null and employees_manager.has_method("get_month_salary_table_value"):
		return float(employees_manager.get_month_salary_table_value(year, month))
	if employees_manager != null and employees_manager.has_method("get_month_salary_expense"):
		return float(employees_manager.get_month_salary_expense(year, month))
	return 0.0


func calculate_employee_contributions(year: int, month: int) -> float:
	if employees_manager != null and employees_manager.has_method("get_month_contribution_table_value"):
		return float(employees_manager.get_month_contribution_table_value(year, month))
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

func get_advertisement_options() -> Array:
	if advertisement_manager != null and advertisement_manager.has_method("get_options"):
		return advertisement_manager.get_options()
	return []

func get_daily_reservation_multiplier() -> float:
	if advertisement_manager != null and advertisement_manager.has_method("get_daily_reservation_multiplier"):
		return float(advertisement_manager.get_daily_reservation_multiplier())
	return 1.0

func consume_advertisement_day():
	if advertisement_manager != null and advertisement_manager.has_method("consume_day"):
		advertisement_manager.consume_day()
	if finance_ui != null and finance_ui.has_method("refresh_current_detail"):
		finance_ui.refresh_current_detail()

func buy_advertisement(option: Dictionary) -> bool:
	if is_advertisement_active():
		return false
	if advertisement_manager == null or not advertisement_manager.has_method("start_advertisement"):
		return false
	var price = float(option.get("price", 0.0))
	if current_balance < price:
		return false
	if not bool(advertisement_manager.start_advertisement(option)):
		return false
	add_monthly_advertising(price)
	refresh_finances()
	return true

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

func get_loan_options() -> Array:
	return LOAN_OPTIONS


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

func set_room_price_step(value: int):
	room_price_step = int(value)
	if rooms_manager != null and rooms_manager.has_method("set_room_price_step"):
		rooms_manager.set_room_price_step(room_price_step)
	rooms_changed.emit()
	refresh_finances()
	print("financie debug: cenova hladina izieb ", room_price_step + 1, ", koeficient ", get_room_price_multiplier())


func get_room_unlock_cost(room_number: int = 0) -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_unlock_cost"):
		return float(rooms_manager.get_room_unlock_cost(room_number))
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
	if finance_ui != null and finance_ui.has_method("refresh_current_detail"):
		finance_ui.refresh_current_detail()

func _on_upgrades_changed():
	refresh_finances()
	if finance_ui != null and finance_ui.has_method("refresh_current_detail"):
		finance_ui.refresh_current_detail()

func show_detail_view(title: String):
	if finance_ui != null and finance_ui.has_method("show_detail_view"):
		finance_ui.show_detail_view(title)

func get_upgrade_sections(group_name: String) -> Array:
	if upgrades_manager != null and upgrades_manager.has_method("get_sections_for_group"):
		var manager_sections = upgrades_manager.get_sections_for_group(group_name)
		if not manager_sections.is_empty():
			return manager_sections
	return []

func get_upgrades(group_name: String, section_name: String) -> Array:
	if upgrades_manager != null and upgrades_manager.has_method("get_upgrades"):
		return upgrades_manager.get_upgrades(group_name, section_name)
	return []


func is_upgrade_purchased(upgrade: Dictionary) -> bool:
	if upgrades_manager != null and upgrades_manager.has_method("is_upgrade_purchased"):
		return bool(upgrades_manager.is_upgrade_purchased(upgrade))
	return false


func is_upgrade_unlocked(upgrade: Dictionary) -> bool:
	if upgrades_manager != null and upgrades_manager.has_method("is_upgrade_unlocked"):
		return bool(upgrades_manager.is_upgrade_unlocked(upgrade))
	return true





func buy_global_upgrade(upgrade_id: String) -> bool:
	if upgrades_manager == null or not upgrades_manager.has_method("purchase_upgrade"):
		return false
	var result = upgrades_manager.purchase_upgrade(upgrade_id, self)
	if not bool(result.get("ok", false)):
		print("financie debug: vylepsenie sa neda kupit: ", result.get("reason", ""))
		return false
	refresh_finances()
	return true

func take_loan(loan: Dictionary) -> bool:
	if not get_active_loan().is_empty():
		return false
	var today = Datum.get_date_dict()
	var stored_loan = loan.duplicate(true)
	stored_loan["start_year"] = int(today["year"])
	stored_loan["start_month"] = int(today["month"])
	stored_loan["prepaid"] = false
	loans.append(stored_loan)
	refresh_finances()
	print("financie debug: zobrata pozicka ", format_money(float(stored_loan["amount"])))
	return true

func prepay_loan(loan: Dictionary) -> bool:
	var today = Datum.get_date_dict()
	var remaining = get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	if current_balance < remaining:
		return false
	loan["prepaid"] = true
	loan["prepaid_year"] = int(today["year"])
	loan["prepaid_month"] = int(today["month"])
	loan["prepaid_amount"] = remaining
	refresh_finances()
	print("financie debug: pozicka splatena ", format_money(remaining))
	return true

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

func buy_room_level_upgrade(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_upgrade_room_level(room):
		return false
	if rooms_manager == null or not rooms_manager.has_method("upgrade_room_level"):
		return false
	if not pay_investment(get_room_upgrade_cost()):
		return false
	rooms_manager.upgrade_room_level(room_number)
	rooms_changed.emit()
	return true

func buy_bathroom_change(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if rooms_manager == null or not rooms_manager.has_method("change_room_bathroom"):
		return false
	if not pay_investment(get_room_change_cost()):
		return false
	rooms_manager.change_room_bathroom(room_number)
	rooms_changed.emit()
	return true

func buy_bed_change(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_change_bed(room):
		return false
	if rooms_manager == null or not rooms_manager.has_method("change_room_bed"):
		return false
	if not pay_investment(get_room_change_cost()):
		return false
	rooms_manager.change_room_bed(room_number)
	rooms_changed.emit()
	return true

func buy_room_unlock(room_number: int, bathroom: String, double_bed: bool) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if rooms_manager == null or not rooms_manager.has_method("unlock_room"):
		return false
	if rooms_manager.has_method("can_unlock_room") and not bool(rooms_manager.can_unlock_room(room_number)):
		return false
	if not pay_investment(get_room_unlock_cost(room_number)):
		return false
	if not bool(rooms_manager.unlock_room(room_number, bathroom, double_bed)):
		return false
	rooms_changed.emit()
	return true

func pay_investment(price: float) -> bool:
	if current_balance < price:
		return false
	add_monthly_investment(price)
	refresh_finances()
	return true


func show_finance_view():
	if finance_ui != null and finance_ui.has_method("show_finance_view"):
		finance_ui.show_finance_view()
