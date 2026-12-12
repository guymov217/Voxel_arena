class_name Ornament
extends Control
## A thin rule for type and a quiet inset border on old and new pages.
var kind := "rule"
var color := Color(0.85, 0.68, 0.36)
var pad := Vector2.ZERO   # ("frame") drawn this far out past its own rect: to a panel's edge from inside its margins

func _init(kind_ := "rule", size_ := Vector2(360, 18)) -> void:
	kind = kind_
	custom_minimum_size = size_
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := Vector2(w * 0.5, h * 0.5)
	match kind:
		"rule":
			draw_line(Vector2(0, c.y), Vector2(w, c.y), Color(color, 0.64), 1.0, true)
		"frame":
			# Leave the corner detail to the panel itself.
			var inset := 7.0
			var col := Color(color, 0.5)
			var o := -pad
			var full := size + pad * 2.0
			draw_rect(Rect2(o + Vector2(inset, inset), full - Vector2(inset, inset) * 2.0), col, false, 1.0)
