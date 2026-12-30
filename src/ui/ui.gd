class_name Ui
extends RefCounted
## Small builders shared by every screen.


static func label(text: String, kind: String = "", wraps: bool = true) -> Label:
	var result: Label = Label.new()
	result.text = text
	result.theme_type_variation = kind
	if wraps:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result


static func colored(text: String, kind: String, color: Color, wraps: bool = true) -> Label:
	var result: Label = label(text, kind, wraps)
	result.add_theme_color_override("font_color", color)
	return result


static func button(text: String, action: Callable, kind: String = "", icon_name: String = "") -> Button:
	var result: Button = Button.new()
	result.text = text
	result.theme_type_variation = kind
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	if not icon_name.is_empty():
		result.icon = icon(icon_name)
		result.expand_icon = text.is_empty()
	if text.is_empty():
		result.custom_minimum_size = Vector2(48, 48)
		result.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.pressed.connect(action)
	# A finger leaves the "mouse" on the last thing it touched, which would stay lit until the next touch.
	if DisplayServer.is_touchscreen_available():
		result.ready.connect(func() -> void: result.add_theme_stylebox_override("hover", result.get_theme_stylebox("normal")))
	return result


static func icon(name: String) -> Texture2D:
	return load("res://assets/icons/%s.svg" % name)


static func picture(name: String, size: float, color: Color) -> TextureRect:
	var result: TextureRect = TextureRect.new()
	result.texture = icon(name)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2(size, size)
	result.modulate = color
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func column(children: Array = [], gap: int = 10) -> VBoxContainer:
	return _fill(VBoxContainer.new(), children, gap)


static func row(children: Array = [], gap: int = 10) -> HBoxContainer:
	return _fill(HBoxContainer.new(), children, gap)


static func flow(children: Array = [], gap: int = 8) -> HFlowContainer:
	var result: HFlowContainer = HFlowContainer.new()
	result.add_theme_constant_override("h_separation", gap)
	result.add_theme_constant_override("v_separation", gap)
	return _fill(result, children, -1)


static func grid(columns: int, children: Array, gap: int = 8) -> GridContainer:
	var result: GridContainer = GridContainer.new()
	result.columns = columns
	result.add_theme_constant_override("h_separation", gap)
	result.add_theme_constant_override("v_separation", gap)
	return _fill(result, children, -1)


static func card(children: Array, gap: int = 8) -> PanelContainer:
	var result: PanelContainer = PanelContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.add_child(column(children, gap))
	return result


static func margin(child: Control, x: int = 16, y: int = 0) -> MarginContainer:
	var result: MarginContainer = MarginContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	for side: String in ["left", "right"]:
		result.add_theme_constant_override("margin_" + side, x)
	for side: String in ["top", "bottom"]:
		result.add_theme_constant_override("margin_" + side, y)
	result.add_child(child)
	return result


## Takes all the space of its parent, whether or not it is already inside it.
static func fill(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM] as Array[Side]:
		control.set_offset(side, 0.0)


static func expand(child: Control) -> Control:
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return child


## Makes any content work as one big button.
static func tappable(content: Control, action: Callable, pad: int = 0) -> Button:
	var result: Button = button("", action, "Row")
	result.custom_minimum_size = Vector2.ZERO
	var frame: MarginContainer = margin(content, pad, pad)
	let_touches_through(frame)
	result.add_child(frame)
	Ui.fill(frame)
	frame.minimum_size_changed.connect(func() -> void: result.custom_minimum_size = frame.get_combined_minimum_size())
	result.ready.connect(func() -> void: result.custom_minimum_size = frame.get_combined_minimum_size())
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return result


static func health_bar(current: int, maximum: int) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxi(1, maximum)
	bar.value = current
	bar.custom_minimum_size.y = 7
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var share: float = float(current) / maxi(1, maximum)
	if share <= 0.5:
		var color: Color = Ink.CRIMSON if share <= 0.25 else Ink.GOLD
		bar.add_theme_stylebox_override("fill", Ink.box(color, 3, color, 0, 0, 0))
	return bar


## Text whose dice can be tapped to roll them.
static func dice_text(title: String, body: String, on_roll: Callable) -> RichTextLabel:
	var result: RichTextLabel = RichTextLabel.new()
	result.bbcode_enabled = true
	result.fit_content = true
	result.scroll_active = false
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.meta_underlined = false
	var text: String = body.replace("[", "(").replace("]", ")")
	var dice: RegEx = RegEx.create_from_string("\\d+d\\d+(?:\\s*[+\\-−–]\\s*\\d+)?")
	var attack: RegEx = RegEx.create_from_string("\\+\\s?(\\d+)(?= (?:a|to)\\s*(?:impactar|hit|golpear))")
	text = dice.sub(text, "[url=$0][b][color=#8a1c1c]$0[/color][/b][/url]", true)
	text = attack.sub(text, "[url=1d20+$1][b][color=#8a1c1c]+$1[/color][/b][/url]", true)
	result.text = text if title.is_empty() else "[b]%s[/b] %s" % [title, text]
	result.meta_clicked.connect(func(meta: Variant) -> void: on_roll.call(str(meta)))
	return result


## Paragraphs of the books. Those written **like this** are small headings.
static func prose(paragraphs: Array, on_roll: Callable = Callable()) -> VBoxContainer:
	var lines: Array = []
	for text: String in paragraphs:
		if text.begins_with("**"):
			lines.append(label(text.replace("**", ""), "Strong"))
		elif on_roll.is_valid():
			lines.append(dice_text("", text, on_roll))
		else:
			lines.append(label(text))
	return column(lines, 8)


## A line that opens to show its text. "body" builds the inside the first time it is opened.
static func fold(title: String, note: String, body: Callable, is_open: bool = false) -> VBoxContainer:
	var result: VBoxContainer = column([], 6)
	var mark: TextureRect = picture("minus" if is_open else "plus", 18, Ink.SOFT)
	var head: Array = [label(title, "Strong")]
	if not note.is_empty():
		head.append(label(note, "Small"))
	var inside: Array[Control] = []
	var toggle: Callable = func() -> void:
		if inside.is_empty():
			inside.append(body.call())
			result.add_child(inside[0])
		else:
			inside[0].visible = not inside[0].visible
		mark.texture = icon("minus" if inside[0].visible else "plus")
	result.add_child(tappable(row([column(head, 0), mark], 8), toggle, 6))
	if is_open:
		inside.append(body.call())
		result.add_child(inside[0])
	return result


## A row of choices where one is on.
static func tabs(titles: Array, current: int, on_choose: Callable) -> HFlowContainer:
	var chips: Array = []
	for index: int in titles.size():
		chips.append(button(titles[index], on_choose.bind(index), "ChipOn" if index == current else "Chip"))
	return flow(chips, 6)


## − number +
static func stepper(value: String, on_change: Callable) -> HBoxContainer:
	var number: Label = label(value, "Number", false)
	number.custom_minimum_size.x = 44
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var result: HBoxContainer = row([button("", on_change.bind(-1), "Chip", "minus"), number, button("", on_change.bind(1), "Chip", "plus")], 4)
	result.size_flags_horizontal = Control.SIZE_SHRINK_END
	return result


## A card with a coloured edge: advice, text to read aloud…
static func strip(children: Array, color: Color, gap: int = 6) -> PanelContainer:
	var result: PanelContainer = card(children, gap)
	var style: StyleBoxFlat = Ink.box(Ink.SHEET, 10, Ink.LINE, 12, 14)
	style.border_width_left = 5
	style.border_color = color
	style.border_width_top = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	result.add_theme_stylebox_override("panel", style)
	return result


static func space(height: float) -> Control:
	var result: Control = Control.new()
	result.custom_minimum_size.y = height
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


static func _fill(container: Container, children: Array, gap: int) -> Container:
	if gap >= 0:
		container.add_theme_constant_override("separation", gap)
	container.mouse_filter = Control.MOUSE_FILTER_PASS
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for child: Control in children:
		if child != null:
			container.add_child(child)
	return container


## Nothing inside answers to the finger.
static func let_touches_through(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		let_touches_through(child)
