extends Node2D
## Two sparse depth planes, advanced by the preview clock only. A few
## nearby flecks can pass in front of a fighter without covering the UI.
var court := ""
var near := false
var elapsed := 0.0

func advance(id: String, dt: float) -> void:
	court = id
	elapsed += dt
	queue_redraw()

func _draw() -> void:
	var fire := court in ["temple", "lava_cave"]
	var snow := court == "frozen_lake"
	var pollen := court in ["twilight_forest", "marsh"]
	var count := 9 if near else 27
	if snow:
		count *= 2
	for i in count:
		var key := float(i + (33 if near else 0))
		var depth := fposmod(key * 0.618, 1.0)
		var rate := (0.12 + depth * 0.085) * (1.36 if near else 1.0)
		var life := fposmod(elapsed * rate + key * 0.377, 1.0)
		var alpha := sin(life * PI)
		var px := (1.2 + depth) * (1.62 if near else 1.0)
		var x := fposmod(key * 479.4, 1060.0)
		var y := fposmod(key * 147.3, 340.0)
		var color := Color("f4d095")
		if fire:
			# The brazier and the falling lava sit between the fighters.
			var reach := 194.0 if near else 87.0
			x = (542.0 if court == "temple" else 634.0) + sin(key * 14.0) * reach
			x += life * (61.0 * sin(key) + 23.0 * cos(life * 6.0 + key))
			y = (606.0 if court == "temple" else 494.0) - life * (177.0 + depth * 325.0)
			color = Color("ffcd68").lerp(Color("ff6526"), life)
			draw_circle(Vector2(x, y), px * 1.85, Color(color, 0.09 * alpha))
			alpha *= 0.87
		elif snow:
			x += 142.0 * life + 21.0 * sin(elapsed * 1.6 + key)
			y = 620.0 * life
			color = Color("e0f3ff")
			alpha *= 0.68
		elif pollen:
			x += 86.0 * life
			y += 124.0 + 76.0 * life + 16.0 * sin(key + elapsed * 1.2)
			color = Color("ffe697") if court == "marsh" else Color("dcbc6c")
			alpha *= 0.47
		else:
			x -= 168.0 * life
			y = 605.0 - y * 0.45 - 36.0 * alpha
			alpha *= 0.38
		draw_rect(Rect2(fposmod(x, 1060.0), y, px, px), Color(color, alpha))
