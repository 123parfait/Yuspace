extends RefCounted

const DAY := 86400
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


# Civil day numbers are only used to step through Gregorian dates.
static func first_grid_day(year: int, month: int) -> int:
	var first := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 1})
	var weekday: int = Time.get_date_dict_from_unix_time(first).weekday
	return first - ((weekday + 6) % 7) * DAY


static func is_valid(value: String) -> bool:
	var parts := value.split("-")
	if parts.size() != 3:
		return false
	for index in 3:
		var part := parts[index]
		if part.length() != (4 if index == 0 else 2) or not part.is_valid_int() or part.begins_with("+"):
			return false
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year < 1 or month < 1 or month > 12 or day < 1 or day > 31:
		return false
	var lengths := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		lengths[1] = 29
	return day <= lengths[month - 1]


# Proleptic Gregorian ordinal: a civil date, independent of time zone and DST.
static func day_number(value: String) -> int:
	var year := int(value.substr(0, 4))
	var month := int(value.substr(5, 2))
	var day := int(value.substr(8, 2))
	var previous := year - 1
	var ordinal := previous * 365 + previous / 4 - previous / 100 + previous / 400
	var lengths := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		lengths[1] = 29
	for i in range(month - 1):
		ordinal += lengths[i]
	return ordinal + day


static func days_between(from_date: String, to_date: String) -> int:
	return day_number(to_date) - day_number(from_date)


static func add_days(value: String, days: int) -> String:
	# Time's dictionary conversion treats these values as UTC civil dates; no
	# local offset or daylight-saving transition enters the calculation.
	var midnight := Time.get_unix_time_from_datetime_string(value + "T00:00:00")
	return Time.get_date_string_from_unix_time(midnight + days * DAY)
