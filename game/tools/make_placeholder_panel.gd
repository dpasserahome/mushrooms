extends SceneTree
## Draws the placeholder panel picture (thick border, "X" in the centre) and saves it as a PNG.
## Run from the repo root:
##   godot --headless --path game -s res://tools/make_placeholder_panel.gd

## 16:9, the same shape as the panels.
const WIDTH := 512
const HEIGHT := 288
const BORDER := 14.0
const X_THICKNESS := 12.0
const FILL := Color(0.45, 0.35, 0.55, 0.12)
const LINE := Color(0.95, 0.9, 0.75, 0.9)
const OUTPUT := "res://art/panels/placeholder.png"


func _init() -> void:
	var image := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var diag_length := sqrt(WIDTH * WIDTH + HEIGHT * HEIGHT)
	for y in HEIGHT:
		for x in WIDTH:
			var px := x + 0.5
			var py := y + 0.5
			# Distance from this pixel to the nearest line of the border or the X.
			var to_edge := minf(minf(px, WIDTH - px), minf(py, HEIGHT - py)) - BORDER
			# The two diagonals run corner to corner.
			var to_diag_a := absf(HEIGHT * px - WIDTH * py) / diag_length - X_THICKNESS / 2.0
			var to_diag_b := absf(HEIGHT * px + WIDTH * py - WIDTH * HEIGHT) / diag_length - X_THICKNESS / 2.0
			var dist := minf(to_edge, minf(to_diag_a, to_diag_b))
			# Soften the line edges over one pixel.
			var amount := clampf(0.5 - dist, 0.0, 1.0)
			image.set_pixel(x, y, FILL.lerp(LINE, amount))
	var err := image.save_png(ProjectSettings.globalize_path(OUTPUT))
	if err != OK:
		push_error("Could not save %s (error %d)" % [OUTPUT, err])
	else:
		print("Saved ", OUTPUT)
	quit()
