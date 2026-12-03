extends Node
## Test helper. Sends a fixed list of input actions, as if keys were pressed, and prints
## where the player is after each one. Then it quits.
##
## Run:      godot --path game --fixed-fps 60 -- --autoplay
## Pictures: add `--capture=<folder>` after `--autoplay` to save every 3rd frame as a PNG.
##           <folder> must be a full path. The window must be open, so don't use --headless.

## Each entry is [action name, seconds to wait before pressing it].
## Half a second is longer than any move, so each press normally starts a new move.
const MOVES := [
	["step_forward", 0.5],
	["step_forward", 0.1], # pressed during the step above, so it should be ignored
	["step_forward", 0.5],
	["turn_right", 0.5],
	["step_forward", 0.5],
	["step_back", 0.5],
	["turn_left", 0.5],
	["turn_left", 0.5],
	["step_forward", 0.5],
	["step_forward", 0.5], # facing west at the map edge, so it should be blocked
	["turn_left", 0.5],
	["step_forward", 0.5],
	["step_forward", 0.5],
	["step_forward", 0.5], # at the south edge, so it should be blocked
]

## Save one picture every this many frames.
const CAPTURE_EVERY := 3

var player: Node3D
var hud: CanvasLayer
var _capture_dir := ""
var _frame := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_dir = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(_capture_dir)
		elif arg == "--show-stats" and hud != null:
			hud.set_stats_visible(true)
		elif arg == "--show-grid-position" and hud != null:
			hud.set_grid_position_visible(true)
	_run()


func _process(_delta: float) -> void:
	if _capture_dir != "" and _frame % CAPTURE_EVERY == 0:
		var image := get_viewport().get_texture().get_image()
		image.save_png(_capture_dir.path_join("frame%05d.png" % _frame))
	_frame += 1


func _run() -> void:
	_report("start")
	for move in MOVES:
		await get_tree().create_timer(move[1]).timeout
		_press(move[0])
		# Input is handled on a later frame, so wait before reporting.
		await get_tree().process_frame
		await get_tree().process_frame
		_report(move[0])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)


func _report(label: String) -> void:
	print("frame %4d  %-13s cell=%s facing=%s" % [_frame, label, player.cell, "NESW"[player.facing]])
