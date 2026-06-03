extends Node

var ui


func setup(owner):
	ui = owner


func populate_view():
	if ui.calendar_header_grid == null or ui.calendar_room_grid == null or ui.calendar_body_grid == null:
		return
	var width = ui.calendar_days.size() * ui.DAY_WIDTH
	var height = ui.calendar_rooms.size() * ui.ROOM_ROW_HEIGHT
	ui.calendar_header_grid.custom_minimum_size = Vector2(ui.ROOM_COLUMN_WIDTH + width, ui.HEADER_HEIGHT)
	ui.calendar_room_grid.custom_minimum_size = Vector2(ui.ROOM_COLUMN_WIDTH, height)
	ui.calendar_body_grid.custom_minimum_size = Vector2(width, height)
	ui.calendar_header_grid.queue_redraw()
	ui.calendar_room_grid.queue_redraw()
	ui.calendar_body_grid.queue_redraw()
	ui.update_calendar_horizontal_scrollbar()
	create_hover_buttons()
	print("ui debug: kalendár view naplnený")


func create_hover_buttons():
	clear_hover_buttons()
	create_room_hover_buttons()
	create_reservation_hover_buttons()


func clear_hover_buttons():
	for container in [ui.calendar_room_grid, ui.calendar_body_grid]:
		if container == null:
			continue
		for child in container.get_children():
			if child.is_in_group("calendar_hover_button"):
				child.queue_free()


func create_room_hover_buttons():
	if ui.calendar_room_grid == null:
		return
	for i in range(ui.calendar_rooms.size()):
		var room = ui.calendar_rooms[i]
		var button = create_hover_button(Rect2(0, i * ui.ROOM_ROW_HEIGHT, ui.ROOM_COLUMN_WIDTH, ui.ROOM_ROW_HEIGHT), build_room_tooltip(room))
		ui.calendar_room_grid.add_child(button)


func create_reservation_hover_buttons():
	if ui.calendar_body_grid == null:
		return
	for reservation in ui.reservations:
		if is_rejected_reservation(reservation) or not is_assignment_complete(reservation):
			continue
		var rooms = get_assigned_room_numbers(reservation)
		for room_number in rooms:
			var rect = get_reservation_rect(reservation, int(room_number))
			if rect.size.x <= 0 or rect.size.y <= 0:
				continue
			var room = get_room_by_number(int(room_number))
			ui.calendar_body_grid.add_child(create_hover_button(rect, build_reservation_tooltip(reservation, room, rooms)))


func create_hover_button(rect: Rect2, tooltip: String) -> Button:
	var button = Button.new()
	button.position = rect.position
	button.size = rect.size
	button.tooltip_text = tooltip
	button.text = ""
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_to_group("calendar_hover_button")
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0)
	style.border_color = Color(1, 1, 1, 0)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)
	return button


func draw_header(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for i in range(ui.calendar_days.size()):
		var day = ui.calendar_days[i]
		var x = i * ui.DAY_WIDTH
		var rect = Rect2(x, 0, ui.DAY_WIDTH, ui.HEADER_HEIGHT)
		canvas.draw_rect(rect, get_day_background(day), true)
		canvas.draw_line(Vector2(x, 0), Vector2(x, ui.HEADER_HEIGHT), Color.BLACK if is_first_day_of_month(day) else Color(0.62, 0.62, 0.62), 3.0 if is_first_day_of_month(day) else 1.0)
		canvas.draw_line(Vector2(x + ui.DAY_WIDTH, 0), Vector2(x + ui.DAY_WIDTH, ui.HEADER_HEIGHT), Color(0.62, 0.62, 0.62), 1.0)
		canvas.draw_line(Vector2(x, 0), Vector2(x + ui.DAY_WIDTH, 0), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(x, ui.HEADER_HEIGHT), Vector2(x + ui.DAY_WIDTH, ui.HEADER_HEIGHT), Color.BLACK, 2.0)
		draw_text_in_rect(canvas, font, str(day["short_date"]), rect, HORIZONTAL_ALIGNMENT_CENTER, 12, Color.BLACK)


func draw_rooms(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for i in range(ui.calendar_rooms.size()):
		var y = i * ui.ROOM_ROW_HEIGHT
		var rect = Rect2(0, y, ui.ROOM_COLUMN_WIDTH, ui.ROOM_ROW_HEIGHT)
		canvas.draw_rect(rect, get_room_header_background(ui.calendar_rooms[i]), true)
		canvas.draw_line(Vector2(0, y), Vector2(ui.ROOM_COLUMN_WIDTH, y), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(0, y + ui.ROOM_ROW_HEIGHT), Vector2(ui.ROOM_COLUMN_WIDTH, y + ui.ROOM_ROW_HEIGHT), Color(0.35, 0.35, 0.35), 1.0)
		canvas.draw_line(Vector2(ui.ROOM_COLUMN_WIDTH - 1, y), Vector2(ui.ROOM_COLUMN_WIDTH - 1, y + ui.ROOM_ROW_HEIGHT), Color.BLACK, 3.0)
		draw_text_in_rect(canvas, font, str(ui.calendar_rooms[i]["number"]), rect, HORIZONTAL_ALIGNMENT_CENTER, 13, Color.BLACK)


func get_room_header_background(room: Dictionary) -> Color:
	if is_dirty_housekeeping_room(int(room.get("number", 0))):
		return Color(1.0, 0.94, 0.58)
	return Color.WHITE


func is_dirty_housekeeping_room(room_number: int) -> bool:
	if ui == null or not ("employees_manager" in ui) or ui.employees_manager == null:
		return false
	if ui.employees_manager.has_method("get_dirty_room_numbers"):
		return ui.employees_manager.get_dirty_room_numbers().has(room_number)
	return false


func draw_body(canvas: Control):
	var height = ui.calendar_rooms.size() * ui.ROOM_ROW_HEIGHT
	var width = ui.calendar_days.size() * ui.DAY_WIDTH
	for i in range(ui.calendar_days.size()):
		var day = ui.calendar_days[i]
		var x = i * ui.DAY_WIDTH
		canvas.draw_rect(Rect2(x, 0, ui.DAY_WIDTH, height), get_day_background(day), true)
		canvas.draw_line(Vector2(x + ui.DAY_HALF_WIDTH, 0), Vector2(x + ui.DAY_HALF_WIDTH, height), Color(0.78, 0.78, 0.78), 1.0)
		canvas.draw_line(Vector2(x + ui.DAY_WIDTH, 0), Vector2(x + ui.DAY_WIDTH, height), Color(0.48, 0.48, 0.48), 1.0)
		if is_first_day_of_month(day):
			canvas.draw_line(Vector2(x, 0), Vector2(x, height), Color.BLACK, 3.0)
	for row in range(ui.calendar_rooms.size() + 1):
		var y = row * ui.ROOM_ROW_HEIGHT
		canvas.draw_line(Vector2(0, y), Vector2(width, y), Color(0.35, 0.35, 0.35), 1.0)
	draw_reservations(canvas)


func draw_reservations(canvas: Control):
	var font = canvas.get_theme_font("font", "Label")
	for reservation in ui.reservations:
		if is_rejected_reservation(reservation) or not is_assignment_complete(reservation):
			continue
		var rooms = get_assigned_room_numbers(reservation)
		for room_number in rooms:
			draw_reservation(canvas, font, reservation, int(room_number), rooms.size())


func get_reservation_rect(reservation: Dictionary, room_number: int) -> Rect2:
	var room_index = get_room_index(room_number)
	var arrival_index = get_day_index(int(reservation["stay"]["arrival"]))
	var departure_index = get_day_index(int(reservation["stay"]["departure"]))
	if room_index < 0 or arrival_index < 0 or departure_index < 0:
		return Rect2()
	var start_x = arrival_index * ui.DAY_WIDTH + ui.DAY_HALF_WIDTH
	var end_x = departure_index * ui.DAY_WIDTH + ui.DAY_HALF_WIDTH
	if end_x <= start_x:
		return Rect2()
	var y = room_index * ui.ROOM_ROW_HEIGHT + ui.RESERVATION_VERTICAL_PADDING
	return Rect2(start_x + 1, y, end_x - start_x - 2, ui.ROOM_ROW_HEIGHT - ui.RESERVATION_VERTICAL_PADDING * 2)


func draw_reservation(canvas: Control, font: Font, reservation: Dictionary, room_number: int, assigned_count: int):
	var rect = get_reservation_rect(reservation, room_number)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	canvas.draw_rect(rect, get_reservation_color(reservation, assigned_count), true)
	canvas.draw_rect(rect, Color.BLACK, false, 1.0)
	var count_text = str(get_room_guest_count(reservation, room_number))
	var count_width = 18.0
	var name_rect = Rect2(rect.position.x + 4, rect.position.y, max(rect.size.x - count_width - 8, 0), rect.size.y)
	var count_rect = Rect2(rect.position.x + rect.size.x - count_width - 4, rect.position.y, count_width, rect.size.y)
	draw_text_in_rect(canvas, font, ui.get_guest_name(reservation), name_rect, HORIZONTAL_ALIGNMENT_LEFT, 12, Color.BLACK)
	draw_text_in_rect(canvas, font, count_text, count_rect, HORIZONTAL_ALIGNMENT_RIGHT, 12, Color.BLACK)


func draw_text_in_rect(canvas: Control, font: Font, text: String, rect: Rect2, alignment: HorizontalAlignment, font_size: int, color: Color):
	if rect.size.x <= 2:
		return
	var fitted = fit_text_to_width(font, text, rect.size.x, font_size)
	var text_size = font.get_string_size(fitted, alignment, rect.size.x, font_size)
	var baseline_y = rect.position.y + (rect.size.y + text_size.y) / 2.0 - 2.0
	canvas.draw_string(font, Vector2(rect.position.x, baseline_y), fitted, alignment, rect.size.x, font_size, color)


func fit_text_to_width(font: Font, text: String, width: float, font_size: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var result = text
	while result.length() > 0:
		result = result.substr(0, result.length() - 1)
		var candidate = result + "..."
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			return candidate
	return ""


func get_day_index(timestamp: int) -> int:
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_day_index"):
		return int(ui.calendar_manager.get_day_index(timestamp))
	for i in range(ui.calendar_days.size()):
		if int(ui.calendar_days[i]["timestamp"]) == timestamp:
			return i
	return -1


func get_room_index(room_number: int) -> int:
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_index"):
		return int(ui.calendar_manager.get_room_index(room_number))
	for i in range(ui.calendar_rooms.size()):
		if int(ui.calendar_rooms[i]["number"]) == room_number:
			return i
	return -1


func get_room_by_number(room_number: int) -> Dictionary:
	if ui.rooms_manager != null and ui.rooms_manager.has_method("get_room_by_number"):
		return ui.rooms_manager.get_room_by_number(room_number)
	if ui.calendar_manager != null and ui.calendar_manager.has_method("get_room_by_number"):
		return ui.calendar_manager.get_room_by_number(room_number)
	for room in ui.calendar_rooms:
		if int(room["number"]) == room_number:
			return room
	return {}


func build_room_tooltip(room: Dictionary) -> String:
	var lines = []
	lines.append("Izba " + str(room.get("number", "")))
	lines.append("Typ: " + format_room_type(str(room.get("type", "double"))) + " " + str(room.get("category", "standard")) + " lvl " + str(room.get("level", 1)))
	lines.append("Poschodie: " + str(room.get("floor", "?")))
	lines.append("Kapacita: " + str(room.get("capacity", "?")) + " osoby")
	lines.append("Posteľ: jedno lôžko" if str(room.get("type", "")) == "single" else "Posteľ: " + ("manželská" if bool(room.get("double_bed", false)) else "oddelené lôžka"))
	lines.append("Kúpeľňa: " + format_bathroom(str(room.get("bathroom", "unknown"))))
	lines.append("Výhľad: " + ("hory" if bool(room.get("mountain_view", false)) else "bez výhľadu na hory"))
	return "\n".join(lines)


func build_reservation_tooltip(reservation: Dictionary, room: Dictionary, assigned_rooms: Array) -> String:
	var stay = reservation.get("stay", {})
	var services = reservation.get("services", {})
	var prices = reservation.get("prices", {})
	var review = reservation.get("review", {})
	var lines = []
	lines.append(ui.get_guest_name(reservation))
	lines.append("Izba: " + (str(room.get("number", "?")) if not room.is_empty() else "neznáma"))
	lines.append("Termín: " + ui.format_ui_date(stay.get("arrival", null)) + " - " + ui.format_ui_date(stay.get("departure", null)))
	lines.append("Osoby: " + str(stay.get("guest_count", 0)) + " | Noci: " + str(stay.get("nights", 0)))
	lines.append("Typ izby: " + str(reservation.get("room_request", {}).get("text", "")))
	lines.append("Cena spolu: " + ui.format_ui_price(float(prices.get("total", 0.0))))
	if review is Dictionary and bool(review.get("left", false)):
		lines.append("Hodnotenie: " + ui.format_rating_value(float(review.get("rating", 0.0))))
	elif int(stay.get("departure", 0)) <= Datum.get_timestamp():
		lines.append("Hodnotenie: bez recenzie")
	lines.append("Raňajky: " + format_meal_tooltip(services.get("breakfast", {})))
	lines.append("Večera: " + format_meal_tooltip(services.get("dinner", {})))
	lines.append("Požiadavky:")
	var requirement_lines = build_requirement_status_lines(reservation, room, assigned_rooms)
	if requirement_lines.is_empty():
		lines.append("- žiadne")
	else:
		for requirement_line in requirement_lines:
			lines.append("- " + requirement_line)
	return "\n".join(lines)


func build_requirement_status_lines(reservation: Dictionary, room: Dictionary, assigned_rooms: Array) -> Array:
	var lines = []
	for requirement in reservation.get("requirements", []):
		lines.append(str(requirement.get("text", requirement.get("label", "požiadavka"))) + " - " + check_requirement_status(requirement, room, assigned_rooms))
	return lines


func check_requirement_status(requirement: Dictionary, room: Dictionary, assigned_rooms: Array) -> String:
	if room.is_empty() and assigned_rooms.is_empty():
		return "nedá sa skontrolovať"
	var requirement_id = str(requirement.get("id", ""))
	var fulfilled = false
	match requirement_id:
		"adjacent_rooms":
			fulfilled = are_rooms_adjacent(assigned_rooms)
		"double_bed", "floor", "mountain_view", "bathroom":
			fulfilled = is_requirement_fulfilled_by_any_room(requirement, assigned_rooms)
		_:
			return "nedá sa skontrolovať"
	return "splnená" if fulfilled else "nesplnená"


func are_rooms_adjacent(room_numbers: Array) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("are_rooms_adjacent"):
		return bool(ui.assignment_manager.are_rooms_adjacent(room_numbers))
	if room_numbers.size() <= 1:
		return false
	var sorted_rooms = room_numbers.duplicate()
	sorted_rooms.sort()
	for i in range(1, sorted_rooms.size()):
		if int(sorted_rooms[i]) != int(sorted_rooms[i - 1]) + 1:
			return false
	return true


func format_meal_tooltip(meal: Dictionary) -> String:
	return "áno, " + ui.format_ui_price(float(meal.get("total_price", 0.0))) if bool(meal.get("selected", false)) else "nie"


func format_room_type(room_type: String) -> String:
	match room_type:
		"single":
			return "jednolôžková"
		"double":
			return "dvojlôžková"
		"triple":
			return "trojlôžková"
		"suite":
			return "suite"
		"apartment":
			return "apartmán"
		_:
			return room_type


func format_bathroom(value: String) -> String:
	match value:
		"bathtub":
			return "vaňa"
		"shower":
			return "sprcha"
		_:
			return value


func get_day_background(day: Dictionary) -> Color:
	var holiday = bool(day.get("is_holiday", day.get("holiday", false)))
	var today = int(day.get("timestamp", 0)) == Datum.get_timestamp()
	if today and holiday:
		return Color(0.66, 0.70, 1.0)
	if today:
		return Color(0.78, 0.90, 1.0)
	if holiday:
		return Color(0.88, 0.80, 1.0)
	if int(day.get("weekday_num", day.get("weekday", -1))) == Time.WEEKDAY_SUNDAY:
		return Color(1.0, 0.88, 0.88)
	return Color.WHITE


func is_first_day_of_month(day: Dictionary) -> bool:
	var date = Time.get_datetime_dict_from_unix_time(int(day["timestamp"]))
	return int(date["day"]) == 1


func get_reservation_color(reservation: Dictionary, assigned_count: int) -> Color:
	if assigned_count >= 2:
		return Color(1.0, 0.88, 0.35)
	if reservation.get("requirements", []).size() > 0:
		return Color(1.0, 0.72, 0.86)
	return Color(0.54, 0.86, 0.54)


func get_room_guest_count(reservation: Dictionary, room_number: int) -> int:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_room_guest_count"):
		return int(ui.assignment_manager.get_room_guest_count(reservation, room_number))
	return 0


func is_rejected_reservation(reservation: Dictionary) -> bool:
	if ui.reservation_source != null and ui.reservation_source.has_method("is_rejected_reservation"):
		return bool(ui.reservation_source.is_rejected_reservation(reservation))
	return str(reservation.get("status", "")) == "rejected_today"


func is_assignment_complete(reservation: Dictionary) -> bool:
	return ui.assignment_manager != null and ui.assignment_manager.has_method("is_assignment_complete") and bool(ui.assignment_manager.is_assignment_complete(reservation))


func get_assigned_room_numbers(reservation: Dictionary) -> Array:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("get_assigned_room_numbers"):
		return ui.assignment_manager.get_assigned_room_numbers(reservation)
	return []


func is_requirement_fulfilled_by_any_room(requirement: Dictionary, room_numbers: Array) -> bool:
	if ui.assignment_manager != null and ui.assignment_manager.has_method("is_requirement_fulfilled_by_any_room"):
		return bool(ui.assignment_manager.is_requirement_fulfilled_by_any_room(requirement, room_numbers))
	return false
