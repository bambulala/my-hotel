extends Node

signal balance_changed(value)
signal rooms_changed
signal meal_settings_changed

const INITIAL_BALANCE = 50000.0
const FINANCE_START_YEAR = 2000
const FINANCE_START_MONTH = 1
const ROOM_NIGHT_VARIABLE_COST = 0.10
const ROOM_NIGHT_FIXED_COST = 0.50
const ENERGY_BASE_MONTHLY_COST = 150.0
const ENERGY_ROOM_MONTHLY_COST = 10.0
const ENERGY_FLOOR_MONTHLY_COST = 50.0
const ENERGY_ANNUAL_GROWTH = 1.03
const ENERGY_STEP_YEAR_PERIOD = 5
const ENERGY_STEP_GROWTH_MIN = 0.05
const ENERGY_STEP_GROWTH_MAX = 0.10
const SEASONAL_BASE_MONTHLY_COST = 200.0
const SEASONAL_ROOM_MONTHLY_COST = 15.0
const SEASONAL_FLOOR_MONTHLY_COST = 50.0
const SEASONAL_ANNUAL_GROWTH = 1.04
const SEASONAL_STEP_YEAR_PERIOD = 3
const SEASONAL_STEP_GROWTH_MIN = 0.10
const SEASONAL_STEP_GROWTH_MAX = 0.25
const HOTEL_CLOSED_ENERGY_RATE = 0.30
const TAX_RATE = 0.15
const KITCHEN_COST_RATE = 0.35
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
const LOAN_UNLOCK_REPAID_THRESHOLDS = {
	75000.0: 10000.0,
	100000.0: 10000.0,
	150000.0: 50000.0,
	200000.0: 50000.0,
	300000.0: 50000.0,
	500000.0: 200000.0,
	1000000.0: 200000.0
}
const LOAN_PREPAY_WAIT_MONTHS = 3
const LOAN_NEW_WAIT_MONTHS_AFTER_REPAY = 1
var reservation_source
var rooms_manager
var calendar_manager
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
var total_loan_repaid = 0.0
var recorded_loan_repayments_by_month = {}
var next_loan_available_timestamp = 0
var bankruptcy_warning_active = false
var monthly_investments = {}
var monthly_investment_details = {}
var monthly_random_expenses = {}
var monthly_random_expense_details = {}
var monthly_advertising_expenses = {}
var monthly_debug_grants = {}
var monthly_accommodation_revenue = {}
var monthly_external_revenue = {}
var monthly_room_night_expense = {}
var monthly_kitchen_expense = {}
var recorded_departure_reservation_ids = {}
var recorded_kitchen_days = {}
var sealed_month_data = {}
var room_night_variable_cost_bonus = 0.0
var room_night_fixed_cost_bonus = 0.0
var energy_expansion_events = []
var energy_year_growth_log = {
	FINANCE_START_YEAR: {
		"energy_multiplier": 1.0,
		"seasonal_multiplier": 1.0,
		"energy_cumulative": 1.0,
		"seasonal_cumulative": 1.0,
		"energy_step": 0.0,
		"seasonal_step": 0.0
	}
}
var finance_ui


func _ready():
	print("financie debug: start")
	setup_data_sources()
	setup_finance_ui()
	refresh_finances()

func setup_data_sources():
	reservation_source = get_node_or_null("/root/HotelManagement/Rezervacie/Zoznam rezervacii")
	rooms_manager = get_node_or_null("/root/HotelManagement/Izby")
	calendar_manager = get_node_or_null("/root/HotelManagement/Kalendar")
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
		return
	connect_finance_ui(finance_ui)


func set_finance_ui(ui_node):
	finance_ui = ui_node
	connect_finance_ui(finance_ui)
	refresh_finances()


func connect_finance_ui(ui_node):
	if ui_node == null:
		return
	if ui_node.has_method("setup"):
		ui_node.setup(self)
	if ui_node.has_method("build_ui"):
		ui_node.build_ui()




























func refresh_finances():
	var today = Datum.get_date_dict()
	var year = int(today["year"])
	var current_month = int(today["month"])
	var current_month_data = get_month_finance_data_for_display(year, current_month)
	current_balance = float(current_month_data.get("actual_balance", current_balance))
	var visible_year_data = build_finance_data_for_year(year)
	if finance_ui != null and finance_ui.has_method("refresh_finances"):
		finance_ui.refresh_finances(visible_year_data, current_balance)
	balance_changed.emit(current_balance)
	print("financie debug: zostatok ", format_money(current_balance))


func build_finance_data_for_year(year: int) -> Array:
	var result = []
	for month in range(1, 13):
		var data = get_month_finance_data_for_display(year, month)
		if data.is_empty():
			continue
		result.append(data)
	return result


func get_month_finance_data_for_display(year: int, month: int) -> Dictionary:
	var today = Datum.get_date_dict()
	var current_year = int(today["year"])
	var current_month = int(today["month"])
	var target_index = get_month_index(year, month)
	var current_index = get_month_index(current_year, current_month)
	if target_index > current_index:
		return {}
	var key = get_month_key(year, month)
	if sealed_month_data.has(key):
		return sealed_month_data[key].duplicate(true)
	if year == current_year and month == current_month:
		return calculate_month_finance_data(year, month, get_opening_balance_for_month(year, month))
	return {}


func get_available_finance_years() -> Array:
	var years = []
	for key in sealed_month_data.keys():
		var data = sealed_month_data[key]
		if not (data is Dictionary):
			continue
		var year = int(data.get("year", 0))
		if year > 0 and not years.has(year):
			years.append(year)
	var current_year = int(Datum.get_date_dict()["year"])
	if not years.has(current_year):
		years.append(current_year)
	years.sort()
	return years


func build_finance_data_until(last_year: int, last_month: int) -> Array:
	var result = []
	var end_index = get_month_index(last_year, last_month)
	for data in get_sorted_sealed_months_until(end_index):
		result.append(data)
	var current_key = get_month_key(last_year, last_month)
	if not sealed_month_data.has(current_key):
		var current_data = get_month_finance_data_for_display(last_year, last_month)
		if not current_data.is_empty():
			result.append(current_data)
	return result


func get_sorted_sealed_months_until(end_index: int) -> Array:
	var rows = []
	for key in sealed_month_data.keys():
		var data = sealed_month_data[key]
		if not (data is Dictionary):
			continue
		var year = int(data.get("year", FINANCE_START_YEAR))
		var month = int(data.get("month", FINANCE_START_MONTH))
		var month_index = get_month_index(year, month)
		if month_index <= end_index:
			rows.append({"index": month_index, "data": data.duplicate(true)})
	rows.sort_custom(func(a, b): return int(a["index"]) < int(b["index"]))
	var result = []
	for row in rows:
		result.append(row["data"])
	return result


func get_opening_balance_for_month(year: int, month: int) -> float:
	if year == FINANCE_START_YEAR and month == FINANCE_START_MONTH:
		return INITIAL_BALANCE
	var previous_index = get_month_index(year, month) - 1
	var previous_key = get_month_key(get_year_from_month_index(previous_index), get_month_from_month_index(previous_index))
	if sealed_month_data.has(previous_key):
		return round_money(float(sealed_month_data[previous_key].get("closing_balance", INITIAL_BALANCE)))
	return round_money(current_balance)


func calculate_month_finance_data(year: int, month: int, running_balance: float) -> Dictionary:
	var income_accommodation = round_money(calculate_accommodation_revenue(year, month))
	var income_external = round_money(calculate_external_revenue(year, month))
	var loans_and_grants = round_money(calculate_loan_income(year, month))
	var room_night_expense = round_money(calculate_room_night_expense(year, month))
	var kitchen = round_money(calculate_kitchen_expense(year, month))
	var investments = round_money(get_monthly_investment(year, month))
	var advertising = round_money(get_monthly_advertising(year, month))
	var random_expense = round_money(get_monthly_random_expense(year, month))
	var energy = round_money(calculate_energy_cost(year, month))
	var salaries = round_money(calculate_employee_salaries(year, month))
	var contributions = round_money(calculate_employee_contributions(year, month) * get_economy_contribution_multiplier())
	var seasonal = round_money(calculate_seasonal_energy_cost(year, month)) if is_heating_season(month) else 0.0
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


func get_finance_row_tooltip(row_key: String, year = -1, month = -1) -> String:
	return get_finance_row_description(row_key)


func get_finance_row_cell_tooltip(row_key: String, year: int, month: int) -> String:
	var data = get_month_finance_data_for_tooltip(year, month)
	if data.is_empty() or bool(data.get("summary", false)):
		return ""
	var snapshot = data.get("tooltip_details", {})
	if snapshot is Dictionary and snapshot.has(row_key):
		return str(snapshot[row_key])
	return build_finance_cell_tooltip(row_key, year, month, data)


func build_finance_tooltip_snapshot(year: int, month: int, data: Dictionary) -> Dictionary:
	var snapshot = {}
	var row_keys = [
		"opening_balance",
		"income_accommodation",
		"income_external",
		"loans_and_grants",
		"room_night_expense",
		"energy",
		"kitchen",
		"salaries",
		"contributions",
		"seasonal",
		"random_expense",
		"taxes",
		"investments",
		"advertising",
		"repayments",
		"net_profit",
		"closing_balance",
	]
	for row_key in row_keys:
		var tooltip = build_finance_cell_tooltip(row_key, year, month, data)
		if tooltip != "":
			snapshot[row_key] = tooltip
	return snapshot


func build_finance_cell_tooltip(row_key: String, year: int, month: int, data: Dictionary) -> String:
	if should_skip_zero_finance_tooltip(row_key, data):
		return ""
	var lines = get_finance_row_detail_lines(row_key, year, month, data)
	if lines.is_empty():
		return ""
	return "\n".join(lines)


func should_skip_zero_finance_tooltip(row_key: String, data: Dictionary) -> bool:
	var zero_keys = [
		"income_accommodation",
		"income_external",
		"loans_and_grants",
		"room_night_expense",
		"kitchen",
		"salaries",
		"contributions",
		"seasonal",
		"random_expense",
		"taxes",
		"investments",
		"advertising",
		"repayments",
	]
	return zero_keys.has(row_key) and is_equal_approx(float(data.get(row_key, 0.0)), 0.0)


func get_month_finance_data_for_tooltip(year: int, month: int) -> Dictionary:
	var key = get_month_key(year, month)
	if sealed_month_data.has(key):
		return sealed_month_data[key].duplicate(true)
	return calculate_month_finance_data(year, month, get_opening_balance_for_month(year, month))


func get_finance_row_description(row_key: String) -> String:
	match row_key:
		"opening_balance":
			return "Zostatok prenesený zo začiatku mesiaca, teda koncový zostatok predchádzajúceho mesiaca."
		"income_accommodation":
			return "Súčet celkových cien pobytov hostí, ktorí v tomto mesiaci odišli z hotela."
		"income_external":
			return "Tržby od externých hostí za hotelové služby mimo ubytovaných hostí."
		"loans_and_grants":
			return "Jednorazové príjmy z pôžičiek, dotácií a debug pridaných peňazí v danom mesiaci."
		"room_night_expense":
			return "Prevádzkové výdaje za izbonoci pri odchádzajúcich rezerváciách. Vzorec: ((počet nocí - 1) x variabilná sadzba + fix odchodu) x počet izieb."
		"energy":
			return "Mesačné energie. Skladajú sa zo základnej ceny, rozšírení hotela a znížení cez údržbu."
		"kitchen":
			return "Náklady kuchyne na suroviny a energie pre stravu. Počíta sa 35 % z ceny objednaných raňajok a večerí."
		"salaries":
			return "Predpokladané alebo uzavreté mzdy zamestnancov podľa odpracovaných hodín, dovoleniek, PN, príplatkov a prémií."
		"contributions":
			return "Odvody za zamestnancov vypočítané zo mzdy a odvodového základu, vrátane BOZP školení."
		"seasonal":
			return "Sezónne náklady na kúrenie v mesiacoch november až apríl."
		"random_expense":
			return "Kumulované náhodné výdavky a externé výpomoci zaplatené počas mesiaca."
		"taxes":
			return "Daň z tržieb: (tržba z ubytovania + tržba externí) x 15 %, upravené efektmi ekonómky."
		"investments":
			return "Okamžite zaplatené investície: izby, vylepšenia, odomknutia oddelení a podobné nákupy."
		"advertising":
			return "Okamžite zaplatené reklamné kampane v danom mesiaci."
		"repayments":
			return "Mesačná splátka alebo predčasné splatenie aktívnej pôžičky."
		"net_profit":
			return "Čistý zisk mesiaca: okamžité príjmy a výdavky mínus mesačné paušálne výdavky."
		"closing_balance":
			return "Predpokladaný koncový zostatok po započítaní všetkých príjmov, okamžitých výdavkov a paušálnych mesačných platieb."
	return "Finančná položka v mesačnej tabuľke."


func get_finance_row_detail_lines(row_key: String, year: int, month: int, data: Dictionary) -> PackedStringArray:
	match row_key:
		"opening_balance":
			return money_detail_lines([["Počiatočný zostatok mesiaca", float(data.get("opening_balance", 0.0))]])
		"income_accommodation":
			return money_detail_lines([["Kumulovaná tržba z odchodov hostí", float(data.get("income_accommodation", 0.0))]])
		"income_external":
			return money_detail_lines([["Kumulovaná tržba externých hostí", float(data.get("income_external", 0.0))]])
		"loans_and_grants":
			return get_loan_income_detail_lines(year, month)
		"room_night_expense":
			return money_detail_lines([
				["Kumulované výdaje za odídené rezervácie", float(data.get("room_night_expense", 0.0))],
				["Fix za odchod izby v tomto roku", get_room_night_fixed_cost_for_year(year)],
				["Upratanie počas pobytu / izba / noc v tomto roku", get_room_night_variable_cost_for_year(year)]
			])
		"energy":
			return get_energy_detail_lines(year, month)
		"kitchen":
			return get_kitchen_detail_lines(year, month, data)
		"salaries":
			return get_salary_detail_lines(year, month)
		"contributions":
			return get_contribution_detail_lines(year, month, data)
		"seasonal":
			return get_seasonal_detail_lines(year, month)
		"random_expense":
			return get_random_expense_detail_lines(year, month, data)
		"taxes":
			return get_tax_detail_lines(data)
		"investments":
			return get_investment_detail_lines(year, month, data)
		"advertising":
			return money_detail_lines([["Kumulovaná reklama", float(data.get("advertising", 0.0))]])
		"repayments":
			return get_repayment_detail_lines(year, month, data)
		"net_profit":
			return get_net_profit_detail_lines(data)
		"closing_balance":
			return get_closing_balance_detail_lines(data)
	return money_detail_lines([["Suma", float(data.get(row_key, 0.0))]])


func money_detail_lines(items: Array) -> PackedStringArray:
	var lines = PackedStringArray()
	for item in items:
		if not (item is Array) or item.size() < 2:
			continue
		lines.append(str(item[0]) + ": " + format_money(float(item[1])))
	return lines


func get_investment_detail_lines(year: int, month: int, data: Dictionary) -> PackedStringArray:
	var details = get_monthly_investment_details(year, month)
	var total = float(data.get("investments", 0.0))
	if details.is_empty() and is_equal_approx(total, 0.0):
		return PackedStringArray()
	if details.is_empty():
		return money_detail_lines([["Investície", total]])
	var sum_details = 0.0
	for detail in details:
		if detail is Array and detail.size() >= 2:
			sum_details += float(detail[1])
	if not is_equal_approx(round_money(sum_details), round_money(total)):
		details.append(["Ostatné", round_money(total - sum_details)])
	details.append(["Spolu", total])
	return money_detail_lines(details)


func get_random_expense_detail_lines(year: int, month: int, data: Dictionary) -> PackedStringArray:
	var details = get_monthly_random_expense_details(year, month)
	var total = float(data.get("random_expense", 0.0))
	if details.is_empty():
		return money_detail_lines([["Kumulované náhodné výdavky", total]])
	details.append(["Spolu", total])
	return money_detail_lines(details)


func get_loan_income_detail_lines(year: int, month: int) -> PackedStringArray:
	var lines = PackedStringArray()
	var debug_grant = get_monthly_debug_grant(year, month)
	lines.append("Debug dotácie/pridané peniaze: " + format_money(debug_grant))
	var loans_total = 0.0
	for loan in loans:
		if int(loan.get("start_year", 0)) == year and int(loan.get("start_month", 0)) == month:
			var amount = float(loan.get("amount", 0.0))
			loans_total += amount
			lines.append("Pôžička " + format_money(amount) + ": " + format_money(amount))
	lines.append("Spolu: " + format_money(debug_grant + loans_total))
	return lines


func get_energy_detail_lines(year: int, month: int) -> PackedStringArray:
	var base = get_energy_base_for_year(year)
	var expansions = get_prorated_energy_expansion_total(year, month, false)
	var closure_discount = get_hotel_closure_energy_discount(year, month, false)
	var multiplier = get_maintenance_energy_multiplier()
	var total = calculate_energy_cost(year, month)
	var lines = PackedStringArray()
	if closure_discount > 0.0:
		lines.append("Zníženie za zatvorený hotel: -" + format_money(closure_discount))
	lines.append("Základ energií pre rok: " + format_money(base))
	lines.append("Rozšírenia hotela: " + format_money(expansions))
	lines.append("Koeficient údržby: x" + str(multiplier))
	lines.append("Spolu: " + format_money(total))
	return lines


func get_seasonal_detail_lines(year: int, month: int) -> PackedStringArray:
	var lines = PackedStringArray()
	if not is_heating_season(month):
		lines.append("Mimo vykurovacej sezóny: " + format_money(0.0))
		return lines
	var base = get_seasonal_base_for_year(year)
	var expansions = get_prorated_energy_expansion_total(year, month, true)
	var closure_discount = get_hotel_closure_energy_discount(year, month, true)
	var multiplier = get_maintenance_energy_multiplier()
	var total = calculate_seasonal_energy_cost(year, month)
	if closure_discount > 0.0:
		lines.append("Zníženie za zatvorený hotel: -" + format_money(closure_discount))
	lines.append("Základ kúrenia pre rok: " + format_money(base))
	lines.append("Rozšírenia hotela: " + format_money(expansions))
	lines.append("Koeficient údržby: x" + str(multiplier))
	lines.append("Spolu: " + format_money(total))
	return lines


func get_kitchen_detail_lines(year: int, month: int, data: Dictionary) -> PackedStringArray:
	var kitchen = float(data.get("kitchen", calculate_kitchen_expense(year, month)))
	var meal_revenue = round_money(kitchen / KITCHEN_COST_RATE) if KITCHEN_COST_RATE > 0.0 else 0.0
	var lines = PackedStringArray()
	lines.append("Tržba stravy použitá na výpočet: " + format_money(meal_revenue))
	lines.append("Sadzba kuchyne: " + str(KITCHEN_COST_RATE * 100.0) + " %")
	lines.append("Spolu: " + format_money(kitchen))
	return lines


func get_salary_detail_lines(year: int, month: int) -> PackedStringArray:
	var summary = get_employee_salary_summary_for_tooltip(year, month)
	var lines = PackedStringArray()
	lines.append("Spolu mzdy: " + format_money(float(summary.get("total", 0.0))))
	append_employee_money_lines(lines, summary.get("employees", []), "total")
	return lines


func get_contribution_detail_lines(year: int, month: int, data: Dictionary) -> PackedStringArray:
	var summary = get_employee_salary_summary_for_tooltip(year, month)
	var contribution_base = 0.0
	for employee_summary in summary.get("employees", []):
		if employee_summary is Dictionary:
			contribution_base += float(employee_summary.get("contribution_base", employee_summary.get("total", 0.0)))
	var safety_training = get_month_safety_training_cost_for_tooltip(year, month)
	var multiplier = get_economy_contribution_multiplier()
	var lines = PackedStringArray()
	lines.append("Odvodový základ zo miezd: " + format_money(contribution_base))
	lines.append("BOZP školenia: " + format_money(safety_training))
	lines.append("Koeficient ekonómky: x" + str(multiplier))
	lines.append("Spolu odvody: " + format_money(float(data.get("contributions", calculate_employee_contributions(year, month) * multiplier))))
	append_employee_money_lines(lines, summary.get("employees", []), "contribution_base", "odvodový základ")
	return lines


func get_tax_detail_lines(data: Dictionary) -> PackedStringArray:
	var accommodation = float(data.get("income_accommodation", 0.0))
	var external = float(data.get("income_external", 0.0))
	var base = accommodation + external
	var multiplier = get_economy_tax_multiplier()
	var lines = PackedStringArray()
	lines.append("Tržba z ubytovania: " + format_money(accommodation))
	lines.append("Tržba externí: " + format_money(external))
	lines.append("Základ dane: " + format_money(base))
	lines.append("Sadzba: " + str(TAX_RATE * 100.0) + " %")
	lines.append("Koeficient ekonómky: x" + str(multiplier))
	lines.append("Spolu: " + format_money(float(data.get("taxes", 0.0))))
	return lines


func get_repayment_detail_lines(year: int, month: int, data: Dictionary) -> PackedStringArray:
	var lines = PackedStringArray()
	var current_index = get_month_index(year, month)
	var total = 0.0
	for loan in loans:
		var payment = get_loan_payment_for_month(loan, current_index, year, month)
		if payment <= 0.0:
			continue
		total += payment
		lines.append("Pôžička " + format_money(float(loan.get("amount", 0.0))) + ": " + format_money(payment))
	lines.append("Spolu: " + format_money(float(data.get("repayments", total))))
	return lines


func get_loan_payment_for_month(loan: Dictionary, current_index: int, year: int, month: int) -> float:
	var start_index = get_month_index(int(loan.get("start_year", 0)), int(loan.get("start_month", 1)))
	var prepaid_index = get_loan_prepaid_index(loan)
	if prepaid_index >= 0 and current_index == prepaid_index:
		return float(loan.get("prepaid_amount", 0.0))
	if current_index <= start_index:
		return 0.0
	if prepaid_index >= 0 and current_index >= prepaid_index:
		return 0.0
	if current_index <= start_index + int(loan.get("months", 0)):
		return min(get_loan_effective_payment(loan), get_loan_remaining_before_month(loan, year, month))
	return 0.0


func get_net_profit_detail_lines(data: Dictionary) -> PackedStringArray:
	var income = float(data.get("income_accommodation", 0.0)) + float(data.get("income_external", 0.0)) + float(data.get("loans_and_grants", 0.0))
	var immediate_expenses = float(data.get("room_night_expense", 0.0)) + float(data.get("investments", 0.0)) + float(data.get("advertising", 0.0)) + float(data.get("random_expense", 0.0))
	var deferred = float(data.get("energy", 0.0)) + float(data.get("kitchen", 0.0)) + float(data.get("salaries", 0.0)) + float(data.get("contributions", 0.0)) + float(data.get("seasonal", 0.0)) + float(data.get("taxes", 0.0)) + float(data.get("repayments", 0.0))
	var lines = PackedStringArray()
	lines.append("Príjmy: " + format_money(income))
	lines.append("Okamžité výdavky: " + format_money(immediate_expenses))
	lines.append("Mesačné paušálne výdavky: " + format_money(deferred))
	lines.append("Čistý zisk: " + format_money(float(data.get("net_profit", 0.0))))
	return lines


func get_closing_balance_detail_lines(data: Dictionary) -> PackedStringArray:
	var lines = PackedStringArray()
	lines.append("Aktuálny zostatok pred paušálmi: " + format_money(float(data.get("actual_balance", 0.0))))
	var deferred = float(data.get("energy", 0.0)) + float(data.get("kitchen", 0.0)) + float(data.get("salaries", 0.0)) + float(data.get("contributions", 0.0)) + float(data.get("seasonal", 0.0)) + float(data.get("taxes", 0.0)) + float(data.get("repayments", 0.0))
	lines.append("Paušálne výdavky do konca mesiaca: " + format_money(deferred))
	lines.append("Koncový zostatok: " + format_money(float(data.get("closing_balance", 0.0))))
	return lines


func get_employee_salary_summary_for_tooltip(year: int, month: int) -> Dictionary:
	if employees_manager != null and employees_manager.has_method("get_month_salary_summary_for_contributions"):
		return employees_manager.get_month_salary_summary_for_contributions(year, month)
	return {"year": year, "month": month, "total": 0.0, "employees": []}


func get_month_safety_training_cost_for_tooltip(year: int, month: int) -> float:
	if employees_manager != null and employees_manager.has_method("get_month_safety_training_cost"):
		return float(employees_manager.get_month_safety_training_cost(year, month))
	return 0.0


func append_employee_money_lines(lines: PackedStringArray, employees: Array, amount_key: String, label = ""):
	var count = 0
	var hidden_count = 0
	for employee_summary in employees:
		if not (employee_summary is Dictionary):
			continue
		var amount = float(employee_summary.get(amount_key, 0.0))
		if is_equal_approx(amount, 0.0):
			continue
		count += 1
		if count > 8:
			hidden_count += 1
			continue
		var name = str(employee_summary.get("name", "zamestnanec"))
		var section = str(employee_summary.get("section", ""))
		var suffix = " " + label if str(label) != "" else ""
		lines.append(name + " (" + section + ")" + suffix + ": " + format_money(amount))
	if hidden_count > 0:
		lines.append("Ďalší zamestnanci: " + str(hidden_count))


func seal_previous_month(current_date: int) -> Dictionary:
	var previous_month_date = shift_months_from_timestamp(current_date, -1)
	var d = Time.get_datetime_dict_from_unix_time(previous_month_date)
	return seal_month(int(d["year"]), int(d["month"]))


func seal_month(year: int, month: int) -> Dictionary:
	var key = get_month_key(year, month)
	if sealed_month_data.has(key):
		return sealed_month_data[key].duplicate(true)
	var sealed = calculate_month_finance_data(year, month, get_opening_balance_for_month(year, month))
	sealed["sealed"] = true
	sealed["tooltip_details"] = build_finance_tooltip_snapshot(year, month, sealed)
	sealed_month_data[key] = sealed
	record_loan_repayment_credit(year, month, float(sealed.get("repayments", 0.0)))
	register_regular_loan_payoffs(year, month)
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


func calculate_energy_cost(year: int, month: int) -> float:
	return round_money(calculate_daily_energy_cost_before_maintenance(year, month, false) * get_maintenance_energy_multiplier())


func calculate_seasonal_energy_cost(year: int, month: int) -> float:
	if not is_heating_season(month):
		return 0.0
	return round_money(calculate_daily_energy_cost_before_maintenance(year, month, true) * get_maintenance_energy_multiplier())


func calculate_daily_energy_cost_before_maintenance(year: int, month: int, seasonal: bool) -> float:
	var days = max(get_days_in_month(year, month), 1)
	var base = get_seasonal_base_for_year(year) if seasonal else get_energy_base_for_year(year)
	var total = 0.0
	for day in range(1, days + 1):
		var day_timestamp = create_date(year, month, day)
		var daily_total = (base + get_energy_expansion_total_for_day(year, month, day, seasonal)) / float(days)
		if is_hotel_closed_for_energy(day_timestamp):
			daily_total *= HOTEL_CLOSED_ENERGY_RATE
		total += daily_total
	return round_money(total)


func get_energy_expansion_total_for_day(year: int, month: int, day: int, seasonal: bool) -> float:
	var total = 0.0
	for event in energy_expansion_events:
		if not is_energy_event_active_on_day(event, year, month, day):
			continue
		total += get_seasonal_event_value_for_year(event, year) if seasonal else get_energy_event_value_for_year(event, year)
	return round_money(total)


func is_energy_event_active_on_day(event: Dictionary, year: int, month: int, day: int) -> bool:
	var target_index = get_month_index(year, month)
	var start_index = int(event.get("start_month_index", get_month_index(int(event.get("start_year", year)), int(event.get("start_month", month)))))
	if target_index < start_index:
		return false
	if target_index > start_index:
		return true
	return day >= get_energy_event_start_day(event)


func get_energy_event_start_day(event: Dictionary) -> int:
	if event.has("start_day"):
		return clamp(int(event.get("start_day", 1)), 1, 31)
	if event.has("start_timestamp"):
		var d = Time.get_datetime_dict_from_unix_time(int(event.get("start_timestamp", 0)))
		return clamp(int(d.get("day", 1)), 1, 31)
	return 1


func is_hotel_closed_for_energy(timestamp: int) -> bool:
	if calendar_manager == null:
		calendar_manager = get_node_or_null("/root/HotelManagement/Kalendar")
	return calendar_manager != null and calendar_manager.has_method("is_hotel_closed_day") and bool(calendar_manager.is_hotel_closed_day(timestamp))


func get_prorated_energy_expansion_total(year: int, month: int, seasonal: bool) -> float:
	var days = max(get_days_in_month(year, month), 1)
	var total = 0.0
	for day in range(1, days + 1):
		total += get_energy_expansion_total_for_day(year, month, day, seasonal) / float(days)
	return round_money(total)


func get_hotel_closure_energy_discount(year: int, month: int, seasonal: bool) -> float:
	var days = max(get_days_in_month(year, month), 1)
	var base = get_seasonal_base_for_year(year) if seasonal else get_energy_base_for_year(year)
	var discount = 0.0
	for day in range(1, days + 1):
		var day_timestamp = create_date(year, month, day)
		if not is_hotel_closed_for_energy(day_timestamp):
			continue
		var daily_total = (base + get_energy_expansion_total_for_day(year, month, day, seasonal)) / float(days)
		discount += daily_total * (1.0 - HOTEL_CLOSED_ENERGY_RATE)
	return round_money(discount)


func ensure_energy_growth_log_to_year(target_year: int):
	for year in range(FINANCE_START_YEAR + 1, target_year + 1):
		if energy_year_growth_log.has(year):
			continue
		var previous = energy_year_growth_log.get(year - 1, {
			"energy_cumulative": 1.0,
			"seasonal_cumulative": 1.0
		})
		var energy_multiplier = ENERGY_ANNUAL_GROWTH
		var seasonal_multiplier = SEASONAL_ANNUAL_GROWTH
		var years_passed = year - FINANCE_START_YEAR
		var energy_step = 0.0
		var seasonal_step = 0.0
		if years_passed > 0 and years_passed % ENERGY_STEP_YEAR_PERIOD == 0:
			energy_step = randf_range(ENERGY_STEP_GROWTH_MIN, ENERGY_STEP_GROWTH_MAX)
			energy_multiplier *= 1.0 + energy_step
		if years_passed > 0 and years_passed % SEASONAL_STEP_YEAR_PERIOD == 0:
			seasonal_step = randf_range(SEASONAL_STEP_GROWTH_MIN, SEASONAL_STEP_GROWTH_MAX)
			seasonal_multiplier *= 1.0 + seasonal_step
		energy_year_growth_log[year] = {
			"energy_multiplier": energy_multiplier,
			"seasonal_multiplier": seasonal_multiplier,
			"energy_cumulative": round_factor(float(previous.get("energy_cumulative", 1.0)) * energy_multiplier),
			"seasonal_cumulative": round_factor(float(previous.get("seasonal_cumulative", 1.0)) * seasonal_multiplier),
			"energy_step": energy_step,
			"seasonal_step": seasonal_step
		}
		print("financie debug: rast energií ", year, ", energie x", energy_multiplier, ", sezónne x", seasonal_multiplier)


func get_energy_cumulative_factor(year: int) -> float:
	ensure_energy_growth_log_to_year(year)
	return float(energy_year_growth_log.get(year, {}).get("energy_cumulative", 1.0))


func get_seasonal_cumulative_factor(year: int) -> float:
	ensure_energy_growth_log_to_year(year)
	return float(energy_year_growth_log.get(year, {}).get("seasonal_cumulative", 1.0))


func get_energy_base_for_year(year: int) -> float:
	return round_money(ENERGY_BASE_MONTHLY_COST * get_energy_cumulative_factor(year))


func get_seasonal_base_for_year(year: int) -> float:
	return round_money(SEASONAL_BASE_MONTHLY_COST * get_seasonal_cumulative_factor(year))


func get_energy_room_cost_for_year(year: int) -> float:
	return round_money(ENERGY_ROOM_MONTHLY_COST * get_energy_cumulative_factor(year))


func get_energy_floor_cost_for_year(year: int) -> float:
	return round_money(ENERGY_FLOOR_MONTHLY_COST * get_energy_cumulative_factor(year))


func get_seasonal_room_cost_for_year(year: int) -> float:
	return round_money(SEASONAL_ROOM_MONTHLY_COST * get_seasonal_cumulative_factor(year))


func get_seasonal_floor_cost_for_year(year: int) -> float:
	return round_money(SEASONAL_FLOOR_MONTHLY_COST * get_seasonal_cumulative_factor(year))


func get_energy_expansion_total(year: int, month: int) -> float:
	var total = 0.0
	var target_index = get_month_index(year, month)
	for event in energy_expansion_events:
		if target_index < int(event.get("start_month_index", 0)):
			continue
		total += get_energy_event_value_for_year(event, year)
	return round_money(total)


func get_seasonal_expansion_total(year: int, month: int) -> float:
	var total = 0.0
	var target_index = get_month_index(year, month)
	for event in energy_expansion_events:
		if target_index < int(event.get("start_month_index", 0)):
			continue
		total += get_seasonal_event_value_for_year(event, year)
	return round_money(total)


func get_energy_event_value_for_year(event: Dictionary, year: int) -> float:
	var purchase_year = int(event.get("start_year", FINANCE_START_YEAR))
	var purchase_factor = max(float(event.get("energy_purchase_factor", get_energy_cumulative_factor(purchase_year))), 0.0001)
	var year_factor = get_energy_cumulative_factor(year)
	return round_money(float(event.get("energy_monthly", 0.0)) * year_factor / purchase_factor)


func get_seasonal_event_value_for_year(event: Dictionary, year: int) -> float:
	var purchase_year = int(event.get("start_year", FINANCE_START_YEAR))
	var purchase_factor = max(float(event.get("seasonal_purchase_factor", get_seasonal_cumulative_factor(purchase_year))), 0.0001)
	var year_factor = get_seasonal_cumulative_factor(year)
	return round_money(float(event.get("seasonal_monthly", 0.0)) * year_factor / purchase_factor)


func register_energy_expansion(label: String, energy_monthly: float, seasonal_monthly: float, event_type: String = "custom", metadata: Dictionary = {}) -> Dictionary:
	var today = Datum.get_date_dict()
	var year = int(today["year"])
	var month = int(today["month"])
	var day = int(today["day"])
	var event = metadata.duplicate(true)
	event["type"] = event_type
	event["label"] = label
	event["start_year"] = year
	event["start_month"] = month
	event["start_day"] = day
	event["start_timestamp"] = create_date(year, month, day)
	event["start_month_index"] = get_month_index(year, month)
	event["energy_monthly"] = round_money(max(float(energy_monthly), 0.0))
	event["seasonal_monthly"] = round_money(max(float(seasonal_monthly), 0.0))
	event["energy_purchase_factor"] = get_energy_cumulative_factor(year)
	event["seasonal_purchase_factor"] = get_seasonal_cumulative_factor(year)
	energy_expansion_events.append(event)
	print("financie debug: energia rozsirenie ", label, " od ", year, "-", month, "-", day, ", +", format_money(float(event["energy_monthly"])), " mesacne, sezonne +", format_money(float(event["seasonal_monthly"])), " mesacne")
	return event.duplicate(true)


func register_room_energy_expansion(room_number: int, opened_new_floor: bool):
	var today = Datum.get_date_dict()
	var year = int(today["year"])
	var energy_addition = get_energy_room_cost_for_year(year)
	var seasonal_addition = get_seasonal_room_cost_for_year(year)
	if opened_new_floor:
		energy_addition += get_energy_floor_cost_for_year(year)
		seasonal_addition += get_seasonal_floor_cost_for_year(year)
	register_energy_expansion(
		"Izba " + str(room_number),
		energy_addition,
		seasonal_addition,
		"room",
		{
			"room_number": room_number,
			"opened_new_floor": opened_new_floor
		}
	)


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


func calculate_single_room_night_expense(room_count: int, nights: int, year: int = -1) -> float:
	var target_year = year
	if target_year < 0:
		target_year = int(Datum.get_date_dict().get("year", FINANCE_START_YEAR))
	var single_room_cost = max(nights - 1, 0) * get_room_night_variable_cost_for_year(target_year) + get_room_night_fixed_cost_for_year(target_year)
	return round_money(single_room_cost * max(room_count, 0))


func get_room_night_variable_cost_for_year(year: int = -1) -> float:
	return round_money((ROOM_NIGHT_VARIABLE_COST + room_night_variable_cost_bonus) * get_general_price_multiplier(year))


func get_room_night_fixed_cost_for_year(year: int = -1) -> float:
	return round_money((ROOM_NIGHT_FIXED_COST + room_night_fixed_cost_bonus) * get_general_price_multiplier(year))


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	match effect_type:
		"room_night_variable_cost_delta":
			room_night_variable_cost_bonus = round_money(room_night_variable_cost_bonus + float(effect.get("value", 0.0)))
			print("financie debug: var izbonoci bonus ", format_money(room_night_variable_cost_bonus))
		"room_night_fixed_cost_delta":
			room_night_fixed_cost_bonus = round_money(room_night_fixed_cost_bonus + float(effect.get("value", 0.0)))
			print("financie debug: fix izbonoci bonus ", format_money(room_night_fixed_cost_bonus))
		_:
			print("financie debug: efekt vylepšenia zatiaľ nemá handler: ", effect)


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
		var room_night_cost = round_money(calculate_single_room_night_expense(room_count, nights, year))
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


func get_monthly_random_expense_details(year: int, month: int) -> Array:
	var key = get_month_key(year, month)
	var details = []
	var bucket = monthly_random_expense_details.get(key, {})
	if not (bucket is Dictionary):
		return details
	var names = bucket.keys()
	names.sort()
	for name in names:
		details.append([str(name), float(bucket[name])])
	return details


func add_monthly_investment(value: float, label: String = "Investícia"):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	var amount = round_money(float(value))
	monthly_investments[key] = round_money(float(monthly_investments.get(key, 0.0)) + amount)
	add_monthly_investment_detail(key, label, amount)


func get_monthly_investment_details(year: int, month: int) -> Array:
	var key = get_month_key(year, month)
	var details = []
	var bucket = monthly_investment_details.get(key, {})
	if not (bucket is Dictionary):
		return details
	var names = bucket.keys()
	names.sort()
	for name in names:
		details.append([str(name), float(bucket[name])])
	return details


func add_monthly_investment_detail(month_key: String, label: String, amount: float):
	var clean_label = label.strip_edges()
	if clean_label.is_empty():
		clean_label = "Investícia"
	if not monthly_investment_details.has(month_key) or not (monthly_investment_details[month_key] is Dictionary):
		monthly_investment_details[month_key] = {}
	var bucket = monthly_investment_details[month_key]
	bucket[clean_label] = round_money(float(bucket.get(clean_label, 0.0)) + amount)


func add_monthly_advertising(value: float):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	monthly_advertising_expenses[key] = float(monthly_advertising_expenses.get(key, 0.0)) + value


func add_random_expense(value: float, label: String = "Náhodný výdavok"):
	var d = Datum.get_date_dict()
	var key = get_month_key(int(d["year"]), int(d["month"]))
	var amount = round_money(float(value))
	monthly_random_expenses[key] = round_money(float(monthly_random_expenses.get(key, 0.0)) + amount)
	add_random_expense_detail(key, label, amount)
	refresh_finances()


func add_random_expense_detail(month_key: String, label: String, amount: float):
	var clean_label = label.strip_edges()
	if clean_label.is_empty():
		clean_label = "Náhodný výdavok"
	if not monthly_random_expense_details.has(month_key) or not (monthly_random_expense_details[month_key] is Dictionary):
		monthly_random_expense_details[month_key] = {}
	var bucket = monthly_random_expense_details[month_key]
	bucket[clean_label] = round_money(float(bucket.get(clean_label, 0.0)) + amount)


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


func create_date(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func get_year_from_month_index(month_index: int) -> int:
	return int(floor(float(month_index - 1) / 12.0))


func get_month_from_month_index(month_index: int) -> int:
	return int((month_index - 1) % 12) + 1


func get_days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			return 29 if is_leap_year(year) else 28
		_:
			return 30


func is_leap_year(year: int) -> bool:
	return year % 400 == 0 or (year % 4 == 0 and year % 100 != 0)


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


func get_available_loan_options() -> Array:
	var result = []
	for option in LOAN_OPTIONS:
		if is_loan_option_unlocked(option):
			result.append(option)
	return result


func is_loan_option_unlocked(loan: Dictionary) -> bool:
	return total_loan_repaid >= get_loan_unlock_required_repaid(float(loan.get("amount", 0.0)))


func get_loan_unlock_required_repaid(amount: float) -> float:
	return float(LOAN_UNLOCK_REPAID_THRESHOLDS.get(amount, 0.0))


func get_next_loan_unlock_remaining() -> float:
	var next_required = -1.0
	for option in LOAN_OPTIONS:
		var required = get_loan_unlock_required_repaid(float(option.get("amount", 0.0)))
		if required <= total_loan_repaid:
			continue
		if next_required < 0.0 or required < next_required:
			next_required = required
	if next_required < 0.0:
		return 0.0
	return round_money(max(next_required - total_loan_repaid, 0.0))


func get_total_loan_repaid() -> float:
	return total_loan_repaid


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


func can_take_new_loan() -> bool:
	return get_new_loan_wait_days() <= 0


func get_new_loan_wait_days() -> int:
	return get_days_until_timestamp(next_loan_available_timestamp)


func can_prepay_loan(loan: Dictionary) -> bool:
	return get_loan_prepay_wait_days(loan) <= 0


func get_loan_prepay_wait_days(loan: Dictionary) -> int:
	return get_days_until_timestamp(get_loan_prepay_available_timestamp(loan))


func get_loan_prepay_available_timestamp(loan: Dictionary) -> int:
	var start_timestamp = get_loan_start_timestamp(loan)
	return add_months_preserve_day(start_timestamp, LOAN_PREPAY_WAIT_MONTHS)


func get_loan_start_timestamp(loan: Dictionary) -> int:
	if loan.has("start_timestamp"):
		return int(loan["start_timestamp"])
	var year = int(loan.get("start_year", FINANCE_START_YEAR))
	var month = int(loan.get("start_month", FINANCE_START_MONTH))
	var day = int(loan.get("start_day", 1))
	day = clamp(day, 1, get_days_in_month(year, month))
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func get_days_until_timestamp(target_timestamp: int) -> int:
	if target_timestamp <= 0:
		return 0
	var diff = int(target_timestamp) - int(Datum.get_timestamp())
	if diff <= 0:
		return 0
	return int(ceil(float(diff) / 86400.0))


func add_months_preserve_day(timestamp: int, month_delta: int) -> int:
	var d = Time.get_datetime_dict_from_unix_time(timestamp)
	var month_index = get_month_index(int(d["year"]), int(d["month"])) + month_delta
	var year = get_year_from_month_index(month_index)
	var month = get_month_from_month_index(month_index)
	var day = min(int(d["day"]), get_days_in_month(year, month))
	return Time.get_unix_time_from_datetime_dict({
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	})


func set_new_loan_cooldown_after_repayment(year: int, month: int):
	var cooldown_month_index = get_month_index(year, month) + LOAN_NEW_WAIT_MONTHS_AFTER_REPAY + 1
	var cooldown_year = get_year_from_month_index(cooldown_month_index)
	var cooldown_month = get_month_from_month_index(cooldown_month_index)
	var cooldown_timestamp = Time.get_unix_time_from_datetime_dict({
		"year": cooldown_year,
		"month": cooldown_month,
		"day": 1,
		"hour": 0,
		"minute": 0,
		"second": 0
	})
	next_loan_available_timestamp = max(next_loan_available_timestamp, cooldown_timestamp)


func register_regular_loan_payoffs(year: int, month: int):
	for loan in loans:
		if loan.get("prepaid", false):
			continue
		if loan.get("paid_off_recorded", false):
			continue
		if get_loan_remaining_total(loan, year, month) > 0.0:
			continue
		loan["paid_off_recorded"] = true
		loan["paid_off_year"] = year
		loan["paid_off_month"] = month
		set_new_loan_cooldown_after_repayment(year, month)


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


func round_factor(value: float) -> float:
	return round(value * 1000000.0) / 1000000.0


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
	return round_money(base_price * get_general_price_multiplier(target_year))


func get_general_price_multiplier(year: int = -1) -> float:
	var target_year = int(year)
	if target_year < 0:
		target_year = int(Datum.get_date_dict()["year"])
	var economy = get_node_or_null("/root/HotelManagement/Ekonomika")
	if economy != null and economy.has_method("get_general_price_multiplier"):
		return float(economy.get_general_price_multiplier(target_year))
	return 1.0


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
		var year = int(Datum.get_date_dict()["year"])
		return float(rooms_manager.get_room_unlock_cost(room_number, year))
	return 0.0


func get_room_upgrade_cost(room_number: int = 0) -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_upgrade_cost"):
		var year = int(Datum.get_date_dict()["year"])
		return float(rooms_manager.get_room_upgrade_cost(room_number, year))
	return 0.0


func get_room_change_cost(room_number: int = 0, change_type: String = "bathroom") -> float:
	if rooms_manager != null and rooms_manager.has_method("get_room_change_cost"):
		var year = int(Datum.get_date_dict()["year"])
		return float(rooms_manager.get_room_change_cost(room_number, year, change_type))
	return 0.0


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
	if not can_take_new_loan():
		return false
	if not is_loan_option_unlocked(loan):
		return false
	var today = Datum.get_date_dict()
	var stored_loan = loan.duplicate(true)
	stored_loan["start_year"] = int(today["year"])
	stored_loan["start_month"] = int(today["month"])
	stored_loan["start_day"] = int(today["day"])
	stored_loan["start_timestamp"] = int(Datum.get_timestamp())
	stored_loan["prepaid"] = false
	stored_loan["paid_off_recorded"] = false
	loans.append(stored_loan)
	refresh_finances()
	print("financie debug: zobrata pozicka ", format_money(float(stored_loan["amount"])))
	return true

func prepay_loan(loan: Dictionary) -> bool:
	if not can_prepay_loan(loan):
		return false
	var today = Datum.get_date_dict()
	var remaining = get_loan_remaining_total(loan, int(today["year"]), int(today["month"]))
	if current_balance < remaining:
		return false
	loan["prepaid"] = true
	loan["prepaid_year"] = int(today["year"])
	loan["prepaid_month"] = int(today["month"])
	loan["prepaid_amount"] = remaining
	loan["paid_off_recorded"] = true
	loan["paid_off_year"] = int(today["year"])
	loan["paid_off_month"] = int(today["month"])
	record_loan_repayment_credit(int(today["year"]), int(today["month"]), remaining)
	set_new_loan_cooldown_after_repayment(int(today["year"]), int(today["month"]))
	refresh_finances()
	print("financie debug: pozicka splatena ", format_money(remaining))
	return true


func record_loan_repayment_credit(year: int, month: int, amount: float):
	var rounded_amount = round_money(max(amount, 0.0))
	if rounded_amount <= 0.0:
		return
	var key = get_month_key(year, month)
	var already_recorded = round_money(float(recorded_loan_repayments_by_month.get(key, 0.0)))
	var delta = round_money(max(rounded_amount - already_recorded, 0.0))
	if delta <= 0.0:
		return
	recorded_loan_repayments_by_month[key] = round_money(already_recorded + delta)
	total_loan_repaid = round_money(total_loan_repaid + delta)
	print("financie debug: banka eviduje splatené pôžičky spolu ", format_money(total_loan_repaid))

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
	if not pay_investment(get_room_upgrade_cost(room_number), "Vylepšenie izby " + str(room_number)):
		return false
	rooms_manager.upgrade_room_level(room_number)
	add_game_log("Vylepšená izba " + str(room_number) + ".")
	return true

func buy_bathroom_change(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if rooms_manager == null or not rooms_manager.has_method("change_room_bathroom"):
		return false
	if not pay_investment(get_room_change_cost(room_number, "bathroom"), "Kúpeľňa izba " + str(room_number)):
		return false
	rooms_manager.change_room_bathroom(room_number)
	add_game_log("Zmenená kúpeľňa v izbe " + str(room_number) + ".")
	return true

func buy_bed_change(room_number: int) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty() or not can_change_bed(room):
		return false
	if rooms_manager == null or not rooms_manager.has_method("change_room_bed"):
		return false
	if not pay_investment(get_room_change_cost(room_number, "bed"), "Lôžka izba " + str(room_number)):
		return false
	rooms_manager.change_room_bed(room_number)
	add_game_log("Zmenený typ lôžok v izbe " + str(room_number) + ".")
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
	if not pay_investment(cost, "Oprava izby " + str(room_number)):
		return false
	rooms_manager.repair_room_to_full(room_number)
	add_game_log("Opravená izba " + str(room_number) + ".")
	return true

func buy_room_unlock(room_number: int, bathroom: String, double_bed: bool) -> bool:
	var room = get_room_by_number(room_number)
	if room.is_empty():
		return false
	if rooms_manager == null or not rooms_manager.has_method("unlock_room"):
		return false
	if rooms_manager.has_method("can_unlock_room") and not bool(rooms_manager.can_unlock_room(room_number)):
		return false
	var opens_new_floor = rooms_manager.has_method("is_new_floor_unlock_room") and bool(rooms_manager.is_new_floor_unlock_room(room_number))
	if not pay_investment(get_room_unlock_cost(room_number), "Odomknutie izby " + str(room_number)):
		return false
	if not bool(rooms_manager.unlock_room(room_number, bathroom, double_bed)):
		return false
	register_room_energy_expansion(room_number, opens_new_floor)
	refresh_finances()
	add_game_log("Odomknutá izba " + str(room_number) + ".")
	return true

func pay_investment(price: float, label: String = "Investícia") -> bool:
	if current_balance < price:
		return false
	add_monthly_investment(price, label)
	refresh_finances()
	return true


func show_finance_view():
	if finance_ui != null and finance_ui.has_method("show_finance_view"):
		finance_ui.show_finance_view()


func add_game_log(text: String):
	var log = get_node_or_null("/root/HotelManagement/Dennik")
	if log != null and log.has_method("add_entry"):
		log.add_entry(text)
