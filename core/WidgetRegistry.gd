extends RefCounted

const WIDGETS := [
	{"id": "date_time", "name": "Date & Time", "description": "Local time, date, and year progress.", "icon": "◷", "category": "Essentials", "preview_type": "clock", "scene": preload("res://widgets/clock/ClockWidget.tscn"), "default_size": Vector2(320, 224), "min_size": Vector2(240, 180), "available": true},
	{"id": "calendar", "name": "Calendar", "description": "Browse a simple monthly calendar.", "icon": "▦", "category": "Essentials", "preview_type": "calendar", "scene": preload("res://widgets/calendar/CalendarWidget.tscn"), "default_size": Vector2(352, 352), "min_size": Vector2(300, 300), "available": true},
	{"id": "countdown", "name": "Countdown", "description": "Keep track of an upcoming date.", "icon": "◴", "category": "Productivity", "preview_type": "", "scene": null, "default_size": Vector2(300, 220), "min_size": Vector2(240, 180), "available": false},
	{"id": "quick_notes", "name": "Quick Notes", "description": "Keep a note close at hand.", "icon": "✎", "category": "Productivity", "preview_type": "", "scene": null, "default_size": Vector2(300, 220), "min_size": Vector2(240, 180), "available": false}
]


static func find(type_id: String) -> Dictionary:
	for entry in WIDGETS:
		if entry.id == type_id:
			return entry
	return {}
