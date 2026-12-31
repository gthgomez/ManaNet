extends RefCounted
## Three past breaches return every Monday at 00:00 UTC. Reuse the original
## daily snapshots so equipment, legal moves and rewards stay identical.
const Lab := preload("res://simulation/core/BreachLab.gd")
const DAY := 86400

static func schedule(date: String) -> Dictionary:
	var today := Time.get_unix_time_from_datetime_string(date + "T00:00:00")
	var weekday := int(Time.get_date_dict_from_unix_time(today).weekday)
	var monday := today - posmod(weekday - Time.WEEKDAY_MONDAY, 7) * DAY
	var missions := []
	for days_ago in [7, 5, 3]:
		var day := Time.get_date_string_from_unix_time(monday - days_ago * DAY)
		missions.append(Lab.daily(day))
	return {
		"start": Time.get_date_string_from_unix_time(monday),
		"end": Time.get_date_string_from_unix_time(monday + 6 * DAY),
		"missions": missions,
	}
