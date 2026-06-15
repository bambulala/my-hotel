extends Node

signal general_inflation_changed(year, multiplier)

const BASE_YEAR = 2000
const GENERAL_PRICE_GROWTH = 1.073

var current_price_year = BASE_YEAR
var general_price_multiplier = 1.0
var general_price_multiplier_by_year = {
	BASE_YEAR: 1.0
}


func _ready():
	sync_to_current_year()


func sync_to_current_year():
	advance_to_year(int(Datum.get_date_dict().get("year", BASE_YEAR)))


func process_date_change(date: Dictionary):
	advance_to_year(int(date.get("year", BASE_YEAR)))


func advance_to_year(target_year: int):
	if target_year <= current_price_year:
		return
	while current_price_year < target_year:
		current_price_year += 1
		general_price_multiplier *= GENERAL_PRICE_GROWTH
		general_price_multiplier_by_year[current_price_year] = general_price_multiplier
		general_inflation_changed.emit(current_price_year, general_price_multiplier)
		print("ekonomika debug: inflácia 7.3 %, rok ", current_price_year, ", cenový index ", general_price_multiplier)


func get_general_price_multiplier(year: int = -1) -> float:
	var target_year = year
	if target_year < 0:
		target_year = int(Datum.get_date_dict().get("year", BASE_YEAR))
	if target_year > current_price_year:
		advance_to_year(target_year)
	if general_price_multiplier_by_year.has(target_year):
		return float(general_price_multiplier_by_year[target_year])
	if target_year < BASE_YEAR:
		return 1.0
	return pow(GENERAL_PRICE_GROWTH, target_year - BASE_YEAR)


func apply_general_price_growth(base_price: float, year: int = -1) -> float:
	return round_money(base_price * get_general_price_multiplier(year))


func round_money(value: float) -> float:
	return round(value * 100.0) / 100.0
