extends Node

var datum = Time.get_unix_time_from_datetime_dict({
	"year": 2000,
	"month": 1,
	"day": 1,
	"hour": 0,
	"minute": 0,
	"second": 0
})

var easter_days = {}
var easter_days_by_year = {}
var cached_year


func _ready():
	randomize()
	update_year_special_days()


func get_timestamp():
	return datum


func get_date_dict():
	return Time.get_datetime_dict_from_unix_time(datum)


func get_date_string():
	var d = get_date_dict()
	return str(d.day) + ". " + str(d.month) + "., " + str(d.year) + ". rok"


func create_date(year, month, day):
	var date_dict = {
		"year": year,
		"month": month,
		"day": day,
		"hour": 0,
		"minute": 0,
		"second": 0
	}
	return Time.get_unix_time_from_datetime_dict(date_dict)


func update_year_special_days():
	var current_year = get_date_dict()["year"]
	if cached_year != current_year:
		cached_year = current_year
		setup_year_special_days()


func generate_easter_dates(year):
	if easter_days_by_year.has(year):
		return easter_days_by_year[year].duplicate(true)
	var start = create_date(year, 3, 22)
	var end = create_date(year, 4, 25)
	while true:
		var offset_days = randi_range(0, int((end - start) / 86400.0))
		var candidate = start + offset_days * 86400
		var weekday = Time.get_datetime_dict_from_unix_time(candidate)["weekday"]
		if weekday == 5: # piatok
			var good_friday = candidate
			var generated = {
				"thursday": good_friday - 86400,
				"friday": good_friday,
				"saturday": good_friday + 86400
			}
			easter_days_by_year[year] = generated
			return generated.duplicate(true)


func setup_year_special_days():
	var year = get_date_dict()["year"]
	easter_days = generate_easter_dates(year)


# NEXT DAY
func next_day():
	datum += 86400
	update_year_special_days()
