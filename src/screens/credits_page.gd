class_name CreditsPage
extends Screen
## Who made the rules, the pictures, the letters and the icons, and under which licence.


func _build() -> void:
	var lines: Array = []
	for part: Array in Edition.list("credits"):
		lines.append(Ui.label(part[0], "Heading"))
		lines.append(Ui.label(part[1], "Small"))
	content.add_child(Ui.margin(Ui.column(lines, 8), 16, 10))
