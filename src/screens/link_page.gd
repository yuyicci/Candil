class_name LinkPage
extends Screen
## Joining the phones. The master opens the table; the others find it on the same wifi.

var _is_master: bool
var _clock: float = 0.0


func _init(is_master: bool) -> void:
	super()
	_is_master = is_master
	follows_table = false
	Link.changed.connect(refresh)


func _process(delta: float) -> void:
	_clock -= delta
	if _clock <= 0.0 and not _is_master and Link.role == Link.Role.ALONE:
		_clock = 2.0
		Link.search()


func _build() -> void:
	content.add_child(Ui.margin(Ui.column(_master_lines() if _is_master else _guest_lines(), 14), 18, 10))


func _master_lines() -> Array:
	if Link.role != Link.Role.MASTER:
		return [
			Ui.label("Conectar jugadores", "Title"),
			Ui.label("Todos los móviles tienen que estar en el mismo wifi. Si no hay, enciende la zona wifi de tu móvil y que se conecten a ella: no gasta datos."),
			Ui.button("Abrir la mesa", _open, "Primary", "wifi"),
		]
	var lines: Array = [
		Ui.label("La mesa está abierta", "Title"),
		Ui.label("En cada móvil: «Soy jugador», pestaña «Mesa», «Unirme a la mesa»."),
		Ui.card([Ui.label("Si no la encuentran, que escriban este número", "Caption"), Ui.colored(Link.get_code() if not Link.get_code().is_empty() else "Sin wifi", "Title", Ink.CRIMSON)], 0),
		Ui.label("Conectados", "Heading"),
	]
	if Link.guests.is_empty():
		lines.append(Ui.label("Esperando al primero…", "Small"))
	for guest: String in Link.guests.values():
		lines.append(Ui.row([Ui.picture("check", 20, Ink.MOSS), Ui.label(guest, "Strong")], 8))
	lines.append(Ui.button("¿Alguien no tiene la app?", func() -> void: App.open("Copias y versión", CopiesPage.new()), "Button", "arrow-up"))
	lines.append(Ui.button("Cerrar la mesa", Link.leave, "Button", "x"))
	return lines


func _guest_lines() -> Array:
	if Link.role == Link.Role.GUEST:
		var is_in: bool = Link.is_connected_to_table()
		return [
			Ui.label("Estás en la mesa" if is_in else "Conectando", "Title"),
			Ui.label("Tu personaje se guarda también en este móvil. Si se corta el wifi, la app vuelve a entrar sola." if is_in else Link.status),
			Ui.button("Volver", App.close_page, "Primary", "check") if is_in else null,
			Ui.button("Salir de la mesa", Link.leave, "Button", "x"),
		]
	var lines: Array = [Ui.label("Unirme a la mesa", "Title"), Ui.label("Conéctate al mismo wifi que el GM y espera un momento.")]
	if Link.found.is_empty():
		lines.append(Ui.label("Buscando…", "Small"))
	for one: Dictionary in Link.found:
		if Backup.compare_versions(one.version, Backup.get_version()) > 0:
			lines.append(Ui.strip([
				Ui.label("Hay una versión nueva", "Heading"),
				Ui.label("El GM ya usa la %s y tú tienes la %s. Tus personajes no se pierden." % [one.version, Backup.get_version()]),
				Ui.button("Actualizar", OS.shell_open.bind("http://%s:%d/" % [one.address, AppShare.PORT]), "Primary", "arrow-up"),
				Ui.button("Entrar sin actualizar", Link.join.bind(one.address), "Button"),
			], Ink.GOLD))
			continue
		lines.append(Ui.button(one.name, Link.join.bind(one.address), "Primary", "wifi"))
		if Backup.compare_versions(one.version, Backup.get_version()) < 0:
			lines.append(Ui.label("El GM tiene una versión anterior a la tuya. Si algo falla, que actualice la suya.", "Small"))
	var code: LineEdit = LineEdit.new()
	code.placeholder_text = "Número del GM"
	code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.append(Ui.card([Ui.label("¿No aparece? Escribe el número que ve el GM", "Caption"), Ui.row([code, Ui.button("Entrar", func() -> void:
		if not code.text.strip_edges().is_empty():
			Link.join(code.text), "Button")], 8)], 6))
	if not Link.status.is_empty():
		lines.append(Ui.colored(Link.status, "Strong", Ink.CRIMSON))
	return lines


func _open() -> void:
	var error: String = Link.open_table("Mesa de " + Compendium.get_campaign(Table.state.data.campaign).title)
	if not error.is_empty():
		App.show_notice(error)
