extends Node

const INITIAL_RATING_VALUE = 1.0
const REVIEW_SETTINGS_PATH = "res://data/hodnotenia.json"

var review_settings = {}
var review_rating_shift = 0.0
var debug_rating_override = -1.0
var average_hotel_rating = INITIAL_RATING_VALUE
var initial_rating_review_active = true


func _ready():
	load_review_settings()


func load_review_settings():
	var file = FileAccess.open(REVIEW_SETTINGS_PATH, FileAccess.READ)
	if file == null:
		review_settings = {}
		push_error("hodnotenia debug: hodnotenia sa nepodarilo načítať z " + REVIEW_SETTINGS_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		review_settings = parsed
	else:
		review_settings = {}
		push_error("hodnotenia debug: hodnotenia majú neplatný JSON")
	review_rating_shift = float(review_settings.get("upgrade_rating_shift", 0.0))


func maybe_create_guest_review(reservation: Dictionary, has_requirements: bool, requirements_fulfilled: bool, extra_rating_bonus = 0.0, extra_review_chance_bonus = 0.0) -> bool:
	if reservation.has("review"):
		return bool(reservation.get("review", {}).get("left", false))
	var review_chance = clamp(get_review_chance() + float(extra_review_chance_bonus), 0.0, 1.0)
	if randf() > review_chance:
		reservation["review"] = {
			"left": false,
			"group": get_review_group_name(has_requirements, requirements_fulfilled),
			"requirements_fulfilled": requirements_fulfilled,
			"review_chance": review_chance
		}
		return false
	var rating = generate_guest_review_rating(has_requirements, requirements_fulfilled, float(extra_rating_bonus))
	reservation["review"] = {
		"left": true,
		"rating": rating,
		"group": get_review_group_name(has_requirements, requirements_fulfilled),
		"requirements_fulfilled": requirements_fulfilled,
		"review_chance": review_chance,
		"extra_rating_bonus": float(extra_rating_bonus)
	}
	print("hodnotenia debug: recenzia rezervacie #", reservation.get("id", "?"), ": ", format_rating_value(rating), " (", reservation["review"]["group"], ")")
	return true


func recalculate_average_hotel_rating(reservations: Array, include_initial_rating: bool) -> float:
	if debug_rating_override >= 0.0:
		average_hotel_rating = debug_rating_override
		return average_hotel_rating
	var total = 0.0
	var count = 0
	if include_initial_rating:
		total += INITIAL_RATING_VALUE
		count += 1
	for reservation in reservations:
		var review = reservation.get("review", {})
		if review is Dictionary and bool(review.get("left", false)):
			total += float(review.get("rating", INITIAL_RATING_VALUE))
			count += 1
	average_hotel_rating = round_rating_to_cents(total / float(count)) if count > 0 else INITIAL_RATING_VALUE
	return average_hotel_rating


func recalculate_from_reservations(reservations: Array) -> float:
	return recalculate_average_hotel_rating(reservations, initial_rating_review_active)


func deactivate_initial_rating():
	initial_rating_review_active = false


func get_average_hotel_rating() -> float:
	return clamp(average_hotel_rating, 1.0, 5.0)


func get_review_group_name(has_requirements: bool, requirements_fulfilled: bool) -> String:
	if not has_requirements:
		return "bez poziadaviek"
	return "poziadavky splnene" if requirements_fulfilled else "poziadavky nesplnene"


func generate_guest_review_rating(has_requirements: bool, requirements_fulfilled: bool, extra_rating_bonus = 0.0) -> float:
	if has_requirements and not requirements_fulfilled:
		return get_fixed_review_rating("unfulfilled_requirements", 1.0, 0.0, false)
	var group_key = "fulfilled_requirements" if has_requirements else "no_requirements"
	var group = get_review_group_settings(group_key)
	var options = group.get("ratings", [])
	if options.is_empty():
		return INITIAL_RATING_VALUE
	var center = float(group.get("center", 3.0))
	var sigma = max(float(group.get("sigma", 1.0)), 0.01)
	var weights = build_gaussian_weights(options, center, sigma)
	var base_rating = weighted_pick_rating(options, weights)
	return round_rating_to_half(clamp(base_rating + review_rating_shift + float(extra_rating_bonus), 1.0, 5.0))


func get_review_chance() -> float:
	return clamp(float(review_settings.get("review_chance", 0.2)), 0.0, 1.0)


func apply_upgrade_effect(effect: Dictionary):
	var effect_type = str(effect.get("type", ""))
	match effect_type:
		"review_rating_shift_delta":
			review_rating_shift = clamp(review_rating_shift + float(effect.get("value", 0.0)), 0.0, 5.0)
			print("hodnotenia debug: bonus hodnotení ", "%.3f" % review_rating_shift)
		"review_chance_delta":
			review_settings["review_chance"] = clamp(get_review_chance() + float(effect.get("value", 0.0)), 0.0, 1.0)
			print("hodnotenia debug: šanca recenzie ", str(get_review_chance()))
		_:
			print("hodnotenia debug: efekt vylepšenia zatiaľ nemá handler: ", effect)


func get_review_group_settings(group_key: String) -> Dictionary:
	var groups = review_settings.get("groups", {})
	if groups is Dictionary and groups.has(group_key) and groups[group_key] is Dictionary:
		return groups[group_key]
	push_error("hodnotenia debug: chýba skupina hodnotenia " + group_key)
	return {}


func get_fixed_review_rating(group_key: String, fallback: float, extra_rating_bonus = 0.0, apply_upgrade_shift = true) -> float:
	var group = get_review_group_settings(group_key)
	var shift = review_rating_shift if bool(apply_upgrade_shift) else 0.0
	var bonus = float(extra_rating_bonus) if bool(apply_upgrade_shift) else 0.0
	return round_rating_to_half(clamp(float(group.get("fixed_rating", fallback)) + shift + bonus, 1.0, 5.0))


func build_gaussian_weights(options: Array, center: float, sigma: float) -> Array:
	var weights = []
	for option in options:
		var distance = float(option) - center
		weights.append(exp(-(distance * distance) / (2.0 * sigma * sigma)))
	return weights


func weighted_pick_rating(options: Array, weights: Array) -> float:
	var total = 0.0
	for weight in weights:
		total += float(weight)
	if total <= 0.0:
		return float(options[0])
	var roll = randf() * total
	var cumulative = 0.0
	for i in range(options.size()):
		cumulative += float(weights[i])
		if roll <= cumulative:
			return float(options[i])
	return float(options[options.size() - 1])


func round_rating_to_half(value: float) -> float:
	return clamp(round(value * 2.0) / 2.0, 1.0, 5.0)


func round_rating_to_cents(value: float) -> float:
	return clamp(round(value * 100.0) / 100.0, 1.0, 5.0)


func format_rating_value(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")


func set_review_rating_shift(value: float):
	review_rating_shift = float(value)
	review_settings["upgrade_rating_shift"] = review_rating_shift


func debug_set_hotel_rating(value: float):
	debug_rating_override = round_rating_to_cents(clamp(value, 1.0, 5.0))
	average_hotel_rating = debug_rating_override
	print("hodnotenia debug: debug hodnotenie hotela nastavene na ", format_rating_value(debug_rating_override))
