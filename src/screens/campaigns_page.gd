class_name CampaignsPage
extends Screen
## Choosing what to play next: what follows the current story, or a place in the world.

var _tab: int = 0
var _region: String = ""


static func open_page() -> void:
	App.open("Campañas", CampaignsPage.new())


func _init() -> void:
	super()
	_tab = 0 if Table.state.data.campaign == Edition.get_first() else 1


func _build() -> void:
	var lines: Array = [Ui.tabs(["Después de " + Edition.text("first_campaign_name"), "Elegir dónde"], _tab, func(index: int) -> void:
		_tab = index
		scroll_vertical = 0
		refresh())]
	lines.append_array(_after() if _tab == 0 else _everywhere())
	content.add_child(Ui.margin(Ui.column(lines, 12), 16, 6))


## The campaigns that go on from the first one, and the others a group of level five can join.
func _after() -> Array:
	var level: int = get_party_level()
	var lines: Array = [
		Ui.label("Seguir la historia", "Heading"),
		Ui.label("Los mismos personajes y la misma tierra. Se juegan en este orden y llegan hasta el nivel 13."),
	]
	var route: Array = Compendium.catalogue.route
	for index: int in route.size():
		lines.append(_card(Compendium.get_campaign(route[index].campaign), route[index].why, "%d. " % (index + 1)))
	lines.append(Ui.label("Cambiar de aires", "Heading"))
	lines.append(Ui.label("Estas también se pueden empezar con personajes que acaban de terminar %s, a nivel 5." % Edition.text("first_campaign_name") if level < 6 else "Estas encajan con vuestro grupo, que va por el nivel %d." % level))
	var wanted: int = maxi(5, level)
	var known: Array = route.map(func(step: Dictionary) -> String: return step.campaign) + [Edition.get_first()]
	for one: Dictionary in Compendium.catalogue.campaigns:
		# Those that end at level five or six would be over before they start.
		if one.from <= wanted and one.to >= wanted + 2 and not known.has(one.id):
			lines.append(_card(one, one.summary))
	return lines


func _everywhere() -> Array:
	var regions: Array = Compendium.catalogue.regions
	var chips: Array = [Ui.button("Todo", _choose.bind(""), "ChipOn" if _region.is_empty() else "Chip")]
	for region: Dictionary in regions:
		chips.append(Ui.button(region.title, _choose.bind(region.id), "ChipOn" if _region == region.id else "Chip"))
	var lines: Array = [Ui.label("¿Dónde queréis jugar?", "Heading"), Ui.flow(chips, 6)]
	# Each one with its region, first those the app has and then those on paper.
	var shown: Array = []
	for region: Dictionary in regions:
		if _region.is_empty() or region.id == _region:
			for one: Dictionary in Compendium.catalogue.campaigns + Compendium.catalogue.paper:
				if one.region == region.id:
					shown.append([region, one])
	lines.append(PagedList.new(PagedList.cut(shown), func(pair: Array) -> Control: return _card(pair[1], pair[1].tone) if pair[1].has("tone") else _paper_card(pair[1]), 12, open_pages, _region, 0, func(pair: Array) -> Array: return [pair[0].title, pair[0].text]))
	return lines


func _paper_card(one: Dictionary) -> Control:
	return Ui.card([Ui.label(one.title, "Strong"), Ui.label(AdventureScreen.describe_levels(one), "Caption"), Ui.label(one.text, "Small"), Ui.label("Se juega con el libro delante: el vuestro está en inglés o no se puede leer bien.", "Caption")], 2)


func _choose(region: String) -> void:
	_region = region
	refresh()


func _card(campaign: Dictionary, text: String, number: String = "") -> Control:
	var cover: ArtView = ArtView.new(Compendium.get_cover(campaign, true), 104, Ink.PAPER, 0.0, 0.35)
	cover.custom_minimum_size.x = 78
	cover.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var is_current: bool = Table.state.data.campaign == campaign.id
	return Ui.tappable(Ui.row([cover, Ui.column([
		Ui.label(number + campaign.title, "Strong"),
		Ui.colored(AdventureScreen.describe_levels(campaign) + (" · La que jugáis ahora" if is_current else ""), "Caption", Ink.CRIMSON),
		Ui.label(text, "Small"),
	], 2)], 14), CampaignPage.open_campaign.bind(campaign), 4)


## The level most of the group has, or 0 without characters.
static func get_party_level() -> int:
	var levels: Array = Table.state.data.characters.values().map(func(hero: Dictionary) -> int: return hero.level)
	levels.sort()
	return 0 if levels.is_empty() else levels[levels.size() / 2]
