extends Control

signal balance_changed(value)
signal rooms_changed
signal meal_settings_changed

const INITIAL_BALANCE = 50000.0
const FINANCE_START_YEAR = 2000
const FINANCE_START_MONTH = 1
const ROOM_NIGHT_VARIABLE_COST = 0.50
const ROOM_NIGHT_FIXED_COST = 2.0
const ENERGY_COST = 1000.0
const SEASONAL_MULTIPLIER = 0.7
const TAX_RATE = 0.15
const KITCHEN_COST_RATE = 0.35
const MEAL_PRICE_ANNUAL_GROWTH = 1.073
const MEAL_PRICE_MIN_RATIO = 0.0
const MEAL_PRICE_MAX_RATIO = 2.0
const MEAL_DEMAND_TOP_BASE = 0.50
const MEAL_DEMAND_UPGRADE_STEP = 0.10
const MEAL_DEMAND_ROW_STEP = 0.03
const MEAL_DEMAND_MIN_RATIO_PERCENT = 50.0
const MEAL_DEMAND_RATIO_STEP = 5.0
const MEAL_DEMAND_MAX_UPGRADE_LEVEL = 12
const MEAL_BASE_RECOMMENDED_PRICES = {
	"breakfast": 2.0,
	"dinner": 4.0
}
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
var advertisement_manager
var employees_manager
var departments_manager
var reservations = []
var current_balance = INITIAL_BALANCE
var room_price_step = 2
var meal_prices = {
	"breakfast": 2.0,
	"dinner": 4.0
}
var loans = []
var bankruptcy_warning_active = false
var monthly_investments = {}
var monthly_random_expenses = {}
var monthly_advertising_expenses = {}
var monthly_debug_grants = {}
var monthly_accommodation_revenue = {}
var monthly_external_revenue = {}
var monthly_room_night_expense = {}
var monthly_kitchen_expense = {}
var recorded_departure_reservation_ids = {}
var recorded_kitchen_days = {}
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
	advertisement_manager = get_node_or_null("/root/HotelManagement/Reklama")
	employees_manager = get_node_or_null("/root/HotelManagement/Zamestnanci")
	departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	if rooms_manager != null and rooms_manager.has_signal("rooms_changed"):
		var rooms_callable = Callable(self, "_on_rooms_manager_changed")
		if not rooms_manager.rooms_changed.is_connected(rooms_callable):
			rooms_manager.rooms_changed.connect(rooms_callable)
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
	var kitchen = round_money(calculate_kitchen_expense(year, month))
	var investments = round_money(get_monthly_investment(year, month))
	var advertising = round_money(get_monthly_advertising(year, month))
	var random_expense = round_money(get_monthly_random_expense(year, month))
	var energy = round_money(ENERGY_COST * get_maintenance_energy_multiplier())
	var salaries = round_money(calculate_employee_salaries(year, month))
	var contributions = round_money(calculate_employee_contributions(year, month) * get_economy_contribution_multiplier())
	var seasonal = round_money(energy * SEASONAL_MULTIPLIER) if is_heating_season(month) else 0.0
	var taxes = round_money((income_accommodation + income_external) * TAX_RATE * get_economy_tax_multiplier())
	var repayments = round_money(calculate_loan_repayments(year, month))
	var immediate_profit = round_money(income_accommodation + income_external + loans_and_grants - room_night_expense - investments - advertising - random_expense)
	var deferred_expenses = round_money(energy + kitchen + salaries + contributions + seasonal + taxes + repayments)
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


func seal_previous_month(current_date: int) -> Dictionary:
	var previous_month_date = shift_months_from_timestamp(current_date, -1)
	var d = Time.get_datetime_dict_from_unix_time(previous_month_date)
	return seal_month(int(d["year"]), int(d["month"]))


func seal_month(year: int, month: int) -> Dictionary:
	var key = get_month_key(year, month)
	if sealed_month_data.has(key):
		return sealed_month_data[key].duplicate(true)
	var month_data = build_finance_data_until(year, month)
	if month_data.is_empty():
		return {}
	var sealed = month_data[month_data.size() - 1].duplicate(true)
	sealed["sealed"] = true
	sealed_month_data[key] = sealed
	print("financie debug: zapečatený mesiac ", get_month_header(sealed), ", zostatok ", format_money(float(sealed["closing_balance"])))
	return sealed.duplicate(true)








func calculate_accommodation_revenue(year: int, month: int) -> float:
	return get_monthly_accommodation_revenue(year, month)


func calculate_external_revenue(year: int, month: int) -> float:
	return get_monthly_external_revenue(year, month)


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


func get_economy_effect() -> Dictionary:
	if departments_manager == null:
		departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	if departments_manager != null and departments_manager.has_method("get_economy_effect"):
		return departments_manager.get_economy_effect()
	return {}


func get_economy_tax_multiplier() -> float:
	return float(get_economy_effect().get("tax_multiplier", 1.0))


func get_economy_contribution_multiplier() -> float:
	return float(get_economy_effect().get("contribution_multiplier", 1.0))


func get_economy_loan_interest_multiplier() -> float:
	return float(get_economy_effect().get("loan_interest_multiplier", 1.0))


func get_maintenance_effect() -> Dictionary:
	if departments_manager == null:
		departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	if departments_manager != null and departments_manager.has_method("get_maintenance_effect"):
		return departments_manager.get_maintenance_effect()
	return {}


func get_maintenance_energy_multiplier() -> float:
	return float(get_maintenance_effect().get("energy_multiplier", 1.0))


func calculate_room_night_expense(year: int, month: int) -> float:
	return get_monthly_room_night_expense(year, month)


func calculate_single_room_night_expense(room_count: int, nights: int) -> float:
	return max(nights - 1, 0) * room_count * ROOM_NIGHT_VARIABLE_COST + ROOM_NIGHT_FIXED_COST


func record_departed_reservations(reservations_to_record: Array) -> Dictionary:
	var accommodation = 0.0
	var room_nights = 0.0
	var recorded_count = 0
	for reservation in reservations_to_record:
		var reservation_id = int(reservation.get("id", -1))
		if reservation_id >= 0 and recorded_departure_reservation_ids.has(reservation_id):
			continue
		var departure = int(reservation.get("stay", {}).get("departure", Datum.get_timestamp()))
		var d = Time.get_datetime_dict_from_unix_time(departure)
		var year = int(d["year"])
		var month = int(d["month"])
		var key = get_month_key(year, month)
		var reservation_total = round_money(float(reservation.get("prices", {}).get("total", 0.0)))
		var room_count = max(get_reservation_room_count(reservation), 1)
		var nights = int(reservation.get("stay", {}).get("nights", 0))
		var room_night_cost = round_money(calculate_single_room_night_expense(room_count, nights))
		monthly_accommodation_revenue[key] = round_money(float(monthly_accommodation_revenue.get(key, 0.0)) + reservation_total)
		monthly_room_night_expense[key] = round_money(float(monthly_room_night_expense.get(key, 0.0)) + room_night_cost)
		if reservation_id >= 0:
			recorded_departure_reservation_ids[reservation_id] = true
		accommodation += reservation_total
		room_nights += room_night_cost
		recorded_count += 1
	return {
		"count": recorded_count,
		"accommodation": round_money(accommodation),
		"room_night_expense": round_money(room_nights)
	}


func record_kitchen_expense_for_date(date: int, source_reservations: Array) -> float:
	var day_key = get_day_key(date)
	if recorded_kitchen_days.has(day_key):
		return 0.0
	var meal_revenue = calculate_meal_revenue_for_date(date, source_reservations)
	var expense = round_money(meal_revenue * KITCHEN_COST_RATE)
	var d = Time.get_datetime_dict_from_unix_time(date)
	var month_key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_kitchen_expense[month_key] = round_money(float(monthly_kitchen_expense.get(month_key, 0.0)) + expense)
	recorded_kitchen_days[day_key] = true
	return expense


func calculate_meal_revenue_for_date(date: int, source_reservations: Array) -> float:
	var total = 0.0
	for reservation in source_reservations:
		if not is_countable_food_reservation(reservation):
			continue
		total += get_reservation_meal_price_for_date(reservation, "breakfast", date)
		total += get_reservation_meal_price_for_date(reservation, "dinner", date)
	return round_money(total)


func calculate_kitchen_expense(year: int, month: int) -> float:
	return get_monthly_kitchen_expense(year, month)


func get_reservation_meal_price_for_date(reservation: Dictionary, meal_id: String, timestamp: int) -> float:
	var services = reservation.get("services", {})
	var meal = services.get(meal_id, {}) if services is Dictionary else {}
	if not (meal is Dictionary) or not bool(meal.get("selected", false)):
		return 0.0
	if not is_meal_served_on_date(reservation, meal_id, timestamp):
		return 0.0
	var guest_count = int(reservation.get("stay", {}).get("guest_count", 0))
	return round_money(float(meal.get("price_per_person_per_night", 0.0)) * guest_count)


func is_meal_served_on_date(reservation: Dictionary, meal_id: String, timestamp: int) -> bool:
	var stay = reservation.get("stay", {})
	var arrival = int(stay.get("arrival", 0))
	var departure = int(stay.get("departure", 0))
	if meal_id == "breakfast":
		return timestamp > arrival and timestamp <= departure
	if meal_id == "dinner":
		return timestamp >= arrival and timestamp < departure
	return false


func is_countable_food_reservation(reservation: Dictionary) -> bool:
	var status = str(reservation.get("status", ""))
	if status in ["new", "partial", "rejected_today"]:
		return false
	return reservation.get("assigned_rooms", []).size() > 0


func archive_departed_reservations_for_finances(reservations_to_archive: Array):
	print("financie debug: staré rezervácie vymazané z aktívneho zoznamu, financie už sú v mesačných súčtoch: ", reservations_to_archive.size())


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
			total += min(get_loan_effective_payment(loan), get_loan_remaining_before_month(loan, year, month))
	return total


func get_monthly_investment(year: int, month: int) -> float:
	return float(monthly_investments.get(get_month_key(year, month), 0.0))


func get_monthly_advertising(year: int, month: int) -> float:
	return float(monthly_advertising_expenses.get(get_month_key(year, month), 0.0))


func get_monthly_debug_grant(year: int, month: int) -> float:
	return float(monthly_debug_grants.get(get_month_key(year, month), 0.0))


func get_monthly_accommodation_revenue(year: int, month: int) -> float:
	return float(monthly_accommodation_revenue.get(get_month_key(year, month), 0.0))


func get_monthly_external_revenue(year: int, month: int) -> float:
	return float(monthly_external_revenue.get(get_month_key(year, month), 0.0))


func get_monthly_room_night_expense(year: int, month: int) -> float:
	return float(monthly_room_night_expense.get(get_month_key(year, month), 0.0))


func get_monthly_kitchen_expense(year: int, month: int) -> float:
	return float(monthly_kitchen_expense.get(get_month_key(year, month), 0.0))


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


func add_external_revenue(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_external_revenue[key] = round_money(float(monthly_external_revenue.get(key, 0.0)) + value)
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


func get_day_key(timestamp: int) -> String:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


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
	return max(get_loan_effective_total(loan) - paid, 0.0)


func get_loan_remaining_before_month(loan: Dictionary, year: int, month: int) -> float:
	var paid = get_loan_paid_before_month(loan, year, month)
	return max(get_loan_effective_total(loan) - paid, 0.0)


func get_loan_paid_before_or_in_month(loan: Dictionary, year: int, month: int) -> float:
	var start_index = get_month_index(int(loan["start_year"]), int(loan["start_month"]))
	var current_index = get_month_index(year, month)
	var paid_months = clamp(current_index - start_index, 0, int(loan["months"]))
	return min(get_loan_effective_total(loan), paid_months * get_loan_effective_payment(loan))


func get_loan_paid_before_month(loan: Dictionary, year: int, month: int) -> float:
	var start_index = get_month_index(int(loan["start_year"]), int(loan["start_month"]))
	var current_index = get_month_index(year, month)
	var paid_months = clamp(current_index - start_index - 1, 0, int(loan["months"]))
	return min(get_loan_effective_total(loan), paid_months * get_loan_effective_payment(loan))


func get_loan_effective_total(loan: Dictionary) -> float:
	var principal = float(loan.get("amount", 0.0))
	var base_total = float(loan.get("total", principal))
	var interest = max(base_total - principal, 0.0)
	return round_money(principal + interest * get_economy_loan_interest_multiplier())


func get_loan_effective_payment(loan: Dictionary) -> float:
	var months = max(int(loan.get("months", 1)), 1)
	return round_money(get_loan_effective_total(loan) / float(months))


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


func get_meal_label(meal_id: String) -> String:
	match meal_id:
		"breakfast":
			return "raňajky"
		"dinner":
			return "večere"
		_:
			return meal_id


func get_meal_recommended_price(meal_id: String, year = -1) -> float:
	var target_year = int(year)
	if target_year < 0:
		target_year = int(Datum.get_date_dict()["year"])
	var base_price = float(MEAL_BASE_RECOMMENDED_PRICES.get(meal_id, 0.0))
	var years_passed = max(target_year - FINANCE_START_YEAR, 0)
	return round_money(base_price * pow(MEAL_PRICE_ANNUAL_GROWTH, years_passed))


func get_meal_price(meal_id: String) -> float:
	return round_money(float(meal_prices.get(meal_id, get_meal_recommended_price(meal_id))))


func get_meal_min_price(meal_id: String) -> float:
	return round_money(get_meal_recommended_price(meal_id) * MEAL_PRICE_MIN_RATIO)


func get_meal_max_price(meal_id: String) -> float:
	return round_money(get_meal_recommended_price(meal_id) * MEAL_PRICE_MAX_RATIO)


func set_meal_price(meal_id: String, value: float) -> Dictionary:
	var recommended = get_meal_recommended_price(meal_id)
	var min_price = round_money(recommended * MEAL_PRICE_MIN_RATIO)
	var max_price = round_money(recommended * MEAL_PRICE_MAX_RATIO)
	var rounded_value = round_money(value)
	if rounded_value < min_price:
		return {
			"ok": false,
			"message": "Vložte väčšiu sumu. Minimum pre " + get_meal_label(meal_id) + " je " + format_money(min_price) + "."
		}
	if rounded_value > max_price:
		return {
			"ok": false,
			"message": "Vložte menšiu sumu. Maximum pre " + get_meal_label(meal_id) + " je " + format_money(max_price) + "."
		}
	meal_prices[meal_id] = rounded_value
	meal_settings_changed.emit()
	return {"ok": true, "message": ""}


func get_meal_price_ratio_percent(meal_id: String) -> float:
	var recommended = max(get_meal_recommended_price(meal_id), 0.01)
	return clamp(get_meal_price(meal_id) / recommended, MEAL_PRICE_MIN_RATIO, MEAL_PRICE_MAX_RATIO) * 100.0


func get_meal_demand_upgrade_level(meal_id: String) -> int:
	if departments_manager == null:
		departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	if departments_manager != null and departments_manager.has_method("get_meal_upgrade_level"):
		return clamp(int(departments_manager.get_meal_upgrade_level(meal_id)), 0, MEAL_DEMAND_MAX_UPGRADE_LEVEL)
	return 0


func get_meal_demand_percent(meal_id: String) -> float:
	var ratio_percent = get_meal_price_ratio_percent(meal_id)
	var ratio_index = get_meal_demand_ratio_index(ratio_percent)
	var upgrade_level = get_meal_demand_upgrade_level(meal_id)
	var chance = MEAL_DEMAND_TOP_BASE + float(upgrade_level) * MEAL_DEMAND_UPGRADE_STEP - float(ratio_index) * MEAL_DEMAND_ROW_STEP
	return clamp(chance, 0.0, 1.0)


func get_meal_demand_ratio_index(ratio_percent: float) -> int:
	var clamped_ratio = clamp(ratio_percent, MEAL_DEMAND_MIN_RATIO_PERCENT, MEAL_PRICE_MAX_RATIO * 100.0)
	var breakpoints = get_meal_demand_ratio_breakpoints()
	var best_index = 0
	var best_distance = INF
	for i in range(breakpoints.size()):
		var distance = abs(float(breakpoints[i]) - clamped_ratio)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index


func get_meal_demand_ratio_breakpoints() -> Array:
	var breakpoints = []
	for value in range(50, 151, int(MEAL_DEMAND_RATIO_STEP)):
		breakpoints.append(float(value))
	for value in range(165, 201, int(MEAL_DEMAND_RATIO_STEP)):
		breakpoints.append(float(value))
	return breakpoints


func get_meal_generation_settings() -> Dictionary:
	var meals_enabled = are_meal_departments_unlocked()
	return {
		"breakfast": {
			"enabled": meals_enabled,
			"chance": get_meal_demand_percent("breakfast"),
			"price_per_person_per_night": get_meal_price("breakfast"),
			"currency": "EUR"
		},
		"dinner": {
			"enabled": meals_enabled,
			"requires": "breakfast",
			"chance": get_meal_demand_percent("dinner"),
			"price_per_person_per_night": get_meal_price("dinner"),
			"currency": "EUR"
		}
	}


func are_meal_departments_unlocked() -> bool:
	if departments_manager == null:
		departments_manager = get_node_or_null("/root/HotelManagement/Oddelenia")
	if departments_manager != null and departments_manager.has_method("are_meal_departments_unlocked"):
		return bool(departments_manager.are_meal_departments_unlocked())
	return true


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


func get_room_repair_cost(room_number: int) -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_repair_cost"):
		var year = int(Datum.get_date_dict()["year"])
		return float(rooms_manager.get_room_repair_cost(room_number, year))
	return 0.0


func get_all_rooms() -> Array:
	if rooms_manager != null and rooms_manager.has_method("get_all_rooms"):
		return rooms_manager.get_all_rooms()
	return []


func get_room_price_multiplier() -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_price_multiplier"):
		return float(rooms_manager.get_room_price_multiplier())
	return 1.0


func _on_rooms_manager_changed():
	refresh_finances()
	if finance_ui != null and finance_ui.has_method("refresh_current_detail"):
		finance_ui.refresh_current_detail()

func show_detail_view(title: String):
	if finance_ui != null and finance_ui.has_method("show_detail_view"):
		finance_ui.show_detail_view(title)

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
	return true

func buy_room_repair(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if rooms_manager == null or not rooms_manager.has_method("repair_room_to_full"):
		return false
	var cost = get_room_repair_cost(room_number)
	if cost <= 0.0:
		return false
	if not pay_investment(cost):
		return false
	rooms_manager.repair_room_to_full(room_number)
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
