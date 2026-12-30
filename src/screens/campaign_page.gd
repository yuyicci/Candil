class_name CampaignPage
extends Screen
## What a campaign is about, before choosing it.

var _campaign: Dictionary


static func open_campaign(campaign: Dictionary) -> void:
	App.open(campaign.title, CampaignPage.new(campaign))


func _init(campaign: Dictionary) -> void:
	super()
	_campaign = campaign


func _build() -> void:
	var now: String = Table.state.data.campaign
	var has_begun: bool = not Table.state.data.bookmarks.get(_campaign.id, "").is_empty()
	var lines: Array = [
		ArtView.new(Compendium.get_cover(_campaign), 300, Ink.PAPER, 0.2, _campaign.get("focus", 0.0)),
		Ui.colored(_campaign.title, "Title", Ink.CRIMSON),
		Ui.label("%s. %s." % [AdventureScreen.describe_levels(_campaign), _campaign.length], "Small"),
		Ui.label(_campaign.summary),
	]
	if now == _campaign.id:
		lines.append(Ui.label("Es la que estáis jugando.", "Strong"))
	else:
		lines.append(Ui.button("Volver a esta campaña" if has_begun else "Jugar esta campaña", _play, "Primary", "play"))
		lines.append(Ui.label("Los personajes, las misiones y las notas siguen con vosotros. Lo que lleváis hecho en %s se guarda y podéis volver cuando queráis." % Compendium.get_campaign(now).title, "Small"))
	if _campaign.has("after"):
		lines.append(Ui.strip([Ui.label("Si venís de " + Edition.text("first_campaign_name"), "Caption"), Ui.label(_campaign.after)], Ink.GOLD))
	var level: int = CampaignsPage.get_party_level()
	if level > 0 and level < _campaign.from:
		lines.append(Ui.strip([Ui.label("Vuestro grupo", "Caption"), Ui.label("Vais por el nivel %d y esta empieza en el %d. Jugad antes otra, o subid de nivel a los personajes desde sus fichas." % [level, _campaign.from])], Ink.CRIMSON))
	content.add_child(Ui.margin(Ui.column(lines, 14), 16, 0))


func _play() -> void:
	Table.submit({"type": "campaign", "campaign": _campaign.id})
	App.close_all()
	App.tab_wanted.emit("Aventura")
