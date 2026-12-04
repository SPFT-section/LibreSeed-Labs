extends PanelContainer
## Kept for compatibility with Main.tscn. LibreSeed Labs has no ads, so this
## prompt never opens; the handlers simply close it if it is ever triggered.


func _ready() -> void :
	visible = false


func open() -> void :
	visible = false


func _on_cancel_pressed() -> void :
	visible = false


func _on_watch_pressed() -> void :
	visible = false
