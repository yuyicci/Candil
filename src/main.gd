class_name Main
extends Control
## Shows the entrance and, once the person says who they are, their tabs.


func _ready() -> void:
	# The name inside the project stays: on a computer it decides where the campaign is saved.
	get_window().title = Edition.text("name")
	theme = Ink.create_theme()
	App.home_wanted.connect(show_home)
	show_home()


func show_home() -> void:
	App.close_all()
	_replace(Home.new(_open_table))
	Phone.set_dark_icons(false)


## A master cannot be a guest of another table, nor a player hold one.
func _open_table(is_master: bool) -> void:
	if Link.role != Link.Role.ALONE and is_master == Link.is_guest():
		Link.leave()
	Table.is_master = is_master
	Table.state.keeps_history = is_master
	_replace(Shell.new(is_master))
	Phone.set_dark_icons(true)


func _replace(view: Control) -> void:
	Ui.clear(self)
	Ui.fill(view)
	add_child(view)
