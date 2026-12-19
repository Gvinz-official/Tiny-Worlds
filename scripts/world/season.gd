class_name Season
extends RefCounted
## Seasons and holidays follow the real calendar (northern hemisphere).

enum Kind { SPRING, SUMMER, AUTUMN, WINTER }

const NAME_KEYS := [&"SEASON_SPRING", &"SEASON_SUMMER", &"SEASON_AUTUMN", &"SEASON_WINTER"]

## A test or the dev panel may pin the season; -1 follows the calendar.
static var forced := -1
## Likewise for the holiday (&"" = none, &"auto" = calendar).
static var forced_holiday: StringName = &"auto"


static func of_month(month: int) -> Kind:
	match month:
		3, 4, 5:
			return Kind.SPRING
		6, 7, 8:
			return Kind.SUMMER
		9, 10, 11:
			return Kind.AUTUMN
	return Kind.WINTER


static func current() -> Kind:
	if forced >= 0:
		return forced as Kind
	return of_month(int(Time.get_date_dict_from_system().month))


## Holiday on [param month]/[param day]: &"new_year" (Dec 20 – Jan 10),
## &"halloween" (Oct 24 – Nov 2), &"spring_fest" (Mar 18 – 24), &"" otherwise.
static func holiday_on(month: int, day: int) -> StringName:
	if (month == 12 and day >= 20) or (month == 1 and day <= 10):
		return &"new_year"
	if (month == 10 and day >= 24) or (month == 11 and day <= 2):
		return &"halloween"
	if month == 3 and day >= 18 and day <= 24:
		return &"spring_fest"
	return &""


static func holiday() -> StringName:
	if forced_holiday != &"auto":
		return forced_holiday
	var d := Time.get_date_dict_from_system()
	return holiday_on(int(d.month), int(d.day))
