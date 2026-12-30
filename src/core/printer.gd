class_name Printer
extends RefCounted
## Sends a page to the printer. On Android it opens the system's own window, which prints or saves a PDF.
## On a computer it opens the page in the browser, ready to print.

## The hidden browser has to stay alive while the system reads the page.
static var _view: Object = null


## Returns an error for the person, or "".
static func print_page(title: String, page: String) -> String:
	if not OS.has_feature("android"):
		return _open(title, page.replace("</body>", "<script>window.onload = () => print()</script></body>"))
	var runtime: Object = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	var activity: Object = runtime.call("getActivity") if runtime != null else null
	if activity == null:
		return _open(title, page)
	# Android only lets its own thread touch what is on screen.
	activity.call("runOnUiThread", runtime.call("createRunnableFromGodotCallable", _load.bind(activity, page)))
	_wait(runtime, activity, title, page)
	return ""


static func _load(activity: Object, page: String) -> void:
	_view = JavaClassWrapper.wrap("android.webkit.WebView").call("WebView", activity)
	_view.call("loadDataWithBaseURL", "about:blank", page, "text/html", "UTF-8", "about:blank")


## Gives the page a moment to be laid out before handing it over.
static func _wait(runtime: Object, activity: Object, title: String, page: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.create_timer(1.2).timeout
	activity.call("runOnUiThread", runtime.call("createRunnableFromGodotCallable", _send.bind(activity, title, page)))


static func _send(activity: Object, title: String, page: String) -> void:
	if _view != null and _print_view(activity, title) == null:
		push_warning("Impresión de Android no disponible: %s" % JavaClassWrapper.get_exception())
		_open.call_deferred(title, page)


## Same as `manager.print(title, view.createPrintDocumentAdapter(title), null)`. It cannot be written like that:
## the adapter belongs to a class inside Android's browser that Godot does not find, and it would arrive as null.
## So Java joins both calls into one, and the adapter never passes through here.
static func _print_view(activity: Object, title: String) -> Object:
	var handles: Object = JavaClassWrapper.wrap("java.lang.invoke.MethodHandles")
	var lookup: Object = handles.call("publicLookup")
	if lookup == null:
		return null
	var print_it: Object = _find(lookup, "android.print.PrintManager", "print", "(Ljava/lang/String;Landroid/print/PrintDocumentAdapter;Landroid/print/PrintAttributes;)Landroid/print/PrintJob;")
	var adapt: Object = _find(lookup, "android.webkit.WebView", "createPrintDocumentAdapter", "(Ljava/lang/String;)Landroid/print/PrintDocumentAdapter;")
	if print_it == null or adapt == null:
		return null
	# What is left to fill in: manager, title, view, title and attributes.
	var joined: Object = handles.call("collectArguments", print_it, 2, adapt)
	for value: Variant in [activity.call("getSystemService", "print"), _java_text(title), _view, _java_text(title), null]:
		if joined == null:
			return null
		joined = joined.call("bindTo", value)
	return joined.call("invokeWithArguments", JavaClassWrapper.wrap("java.util.ArrayList").call("ArrayList")) if joined != null else null


static func _find(lookup: Object, owner: String, method: String, signature: String) -> Object:
	var type: Object = JavaClassWrapper.wrap("java.lang.invoke.MethodType").call("fromMethodDescriptorString", signature, null)
	return lookup.call("findVirtual", JavaClassWrapper.wrap("java.lang.Class").call("forName", owner), method, type)


## A text that stays a Java object: Godot turns them into its own as soon as Java declares them as text.
static func _java_text(text: String) -> Object:
	return JavaClassWrapper.wrap("java.util.StringTokenizer").call("StringTokenizer", text, "\n").call("nextElement")


static func _open(title: String, page: String) -> String:
	DirAccess.make_dir_recursive_absolute("user://hojas")
	var path: String = "user://hojas/%s.html" % title.validate_filename()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "No se ha podido preparar la hoja"
	file.store_string(page)
	file.close()
	return "" if OS.shell_open(ProjectSettings.globalize_path(path)) == OK else "No se ha podido abrir la hoja"
