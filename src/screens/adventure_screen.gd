class_name AdventureScreen
extends Screen
## The adventure, place by place, with a button that always leads to where the group is now.


## The first campaign has no prefix in its marks.
static func key_of(place: Dictionary, scene: Dictionary) -> String:
	var campaign: String = Compendium.adventure.id
	return "%s%s/%s" % ["" if campaign == Edition.get_first() else campaign + ":", place.id, scene.title]


static func get_places() -> Array:
	Compendium.open_campaign(Table.state.data.campaign)
	return Compendium.adventure.get("places", [])


## [place, index] of the scene the master opened last, or the first one.
static func get_current() -> Array:
	for place: Dictionary in get_places():
		for index: int in place.scenes.size():
			if key_of(place, place.scenes[index]) == Table.state.data.scene:
				return [place, index]
	return [get_places()[0], 0]


static func describe_levels(campaign: Dictionary) -> String:
	return "Nivel %d" % campaign.from if campaign.from == campaign.to else "Niveles %d a %d" % [campaign.from, campaign.to]


func _build() -> void:
	if not Compendium.is_loaded:
		content.add_child(Ui.margin(Ui.label(Edition.text("loading")), 18, 60))
		Compendium.loaded.connect(refresh, CONNECT_ONE_SHOT)
		return
	var campaign: Dictionary = Compendium.get_campaign(Table.state.data.campaign)
	content.add_child(ArtView.new(Compendium.get_cover(campaign), 250 + App.get_insets().x, Ink.PAPER, 0.3, campaign.get("focus", 0.0)))
	var now: Array = get_current()
	var is_new: bool = Table.state.data.scene.is_empty()
	var scene: Dictionary = now[0].scenes[now[1]]
	var lines: Array = [
		Ui.column([Ui.colored(campaign.title, "Title", Ink.CRIMSON), Ui.label("%s · %s" % [describe_levels(campaign), campaign.tone], "Small")], 0),
		Ui.strip([Ui.label("Empezad por aquí" if is_new else "Vais por aquí", "Caption"), Ui.label(scene.title, "Heading"), Ui.label(now[0].title, "Small") if now[0].title != scene.title else null, Ui.button("Empezar" if is_new else "Seguir", ScenePage.open_scene.bind(now[0], now[1]), "Primary", "play")], Ink.CRIMSON),
		Ui.button("Preparar la sesión de hoy", func() -> void: App.open("Guía de la sesión", GuidePage.new()), "Button", "lightbulb"),
		Ui.button("Cambiar de campaña", CampaignsPage.open_page, "Button", "map-pin") if Compendium.catalogue.campaigns.size() > 1 else null,
		Ui.label("Lugares" if campaign.id == Edition.get_first() else "Capítulos", "Heading"),
	]
	for place: Dictionary in get_places():
		lines.append(_place_card(place, campaign))
	lines.append(Ui.space(14))
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 0))


func _place_card(place: Dictionary, campaign: Dictionary) -> Control:
	var done: int = place.scenes.filter(func(scene: Dictionary) -> bool: return Table.state.data.scenes_done.has(key_of(place, scene))).size()
	var art: Texture2D
	if campaign.id == Edition.get_first():
		art = Compendium.get_art("adventure/" + (place.map if not place.map.is_empty() else Edition.text("plain_picture")))
	else:
		art = Compendium.get_cover(campaign, true) if place.maps.is_empty() else Compendium.get_art(place.maps[0].art + "-s")
	var picture: ArtView = ArtView.new(art, 74, Ink.PAPER, 0.0, 0.4)
	picture.custom_minimum_size.x = 74
	var texts: VBoxContainer = Ui.column([Ui.label(place.title, "Strong"), Ui.health_bar(done, place.scenes.size()), Ui.label("%d de %d %s" % [done, place.scenes.size(), "escenas" if campaign.id == Edition.get_first() else "apartados"], "Caption")], 4)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	(texts.get_child(1) as ProgressBar).remove_theme_stylebox_override("fill")
	return Ui.tappable(Ui.row([picture, texts], 14), func() -> void: App.open(place.title, PlacePage.new(place)), 4)
