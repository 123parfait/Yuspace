extends RefCounted

const WIDGETS := [
	{"id": "date_time", "name": "Date & Time", "description": "Local time, date, and year progress.", "icon": "◷", "category": "Essentials", "preview_type": "clock", "scene": preload("res://widgets/clock/ClockWidget.tscn"), "default_size": Vector2(320, 224), "min_size": Vector2(240, 180), "available": true},
	{"id": "calendar", "name": "Calendar", "description": "Browse a simple monthly calendar.", "icon": "▦", "category": "Essentials", "preview_type": "calendar", "scene": preload("res://widgets/calendar/CalendarWidget.tscn"), "default_size": Vector2(352, 352), "min_size": Vector2(300, 300), "available": true},
	{"id": "countdown", "name": "Countdown", "description": "Keep track of an upcoming date.", "icon": "◴", "category": "Productivity", "preview_type": "countdown", "scene": preload("res://widgets/countdown/CountdownWidget.tscn"), "default_size": Vector2(300, 220), "min_size": Vector2(240, 180), "available": true},
	{"id": "quick_notes", "name": "Quick Notes", "description": "Capture thoughts instantly.", "icon": "✎", "category": "Notes", "preview_type": "quick_notes", "scene": preload("res://widgets/quick_notes/QuickNotesWidget.tscn"), "default_size": Vector2(300, 220), "min_size": Vector2(240, 180), "available": true},
	{"id": "smart_notes", "name": "Smart Notes", "description": "Write and organize your knowledge with Markdown.", "icon": "✎", "category": "Notes", "preview_type": "smart_notes", "scene": preload("res://widgets/smart_notes/SmartNotesWidget.tscn"), "default_size": Vector2(352, 280), "min_size": Vector2(280, 200), "available": true}
]


static func find(type_id: String) -> Dictionary:
	for entry in WIDGETS:
		if entry.id == type_id:
			return entry
	return {}
