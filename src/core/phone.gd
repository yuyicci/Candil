class_name Phone
extends RefCounted
## The few things that only Android itself can do. Anywhere else they do nothing.


static var _has_dark_icons: bool = false


## The clock, the battery and the navigation buttons, in dark over our light pages or in white over pictures.
static func set_dark_icons(is_dark: bool) -> void:
	_has_dark_icons = is_dark
	var runtime: Object = _get_runtime()
	var activity: Object = runtime.call("getActivity") if runtime != null else null
	if activity != null:
		# Android only lets its own thread touch what is on screen.
		activity.call("runOnUiThread", runtime.call("createRunnableFromGodotCallable", _paint.bind(activity, is_dark)))


## Android forgets the colour while another window, such as the printer or the photos, is in front.
static func restore_icons() -> void:
	set_dark_icons(_has_dark_icons)


## Leaves the app in the background, still open: a master who goes back does not drop the players.
static func minimize() -> bool:
	var runtime: Object = _get_runtime()
	var activity: Object = runtime.call("getActivity") if runtime != null else null
	return activity != null and bool(activity.call("moveTaskToBack", true))


static func _get_runtime() -> Object:
	return Engine.get_singleton("AndroidRuntime") if OS.has_feature("android") and Engine.has_singleton("AndroidRuntime") else null


static func _paint(activity: Object, is_dark: bool) -> void:
	var window: Object = activity.call("getWindow")
	var bars: Object = JavaClassWrapper.wrap("androidx.core.view.WindowCompat").call("getInsetsController", window, window.call("getDecorView"))
	if bars != null:
		bars.call("setAppearanceLightStatusBars", is_dark)
		bars.call("setAppearanceLightNavigationBars", is_dark)
