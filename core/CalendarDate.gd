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
