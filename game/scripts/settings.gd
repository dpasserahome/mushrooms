class_name GameSettings
## All tunable values for the prototype, kept in one place.
## Distances are in metres. Times are in seconds. Angles are in degrees.

## Width and depth of one grid cell.
const CELL_SIZE := 2.0

## Shape of the screen and of each panel: width divided by height (16:9).
## The window size in project.godot should match it.
const ASPECT := 16.0 / 9.0

## Height of each panel. Panels stand on the floor (height 0).
## Panels have the same shape as the screen, so the panel in front of the camera fills it.
const PANEL_HEIGHT := CELL_SIZE / ASPECT

## Height of the camera above the floor: the middle of the panels.
const CAMERA_HEIGHT := PANEL_HEIGHT / 2.0

## Field of view, side to side: how much of the scene the camera takes in.
## The panel in front of the camera is half a cell away and one cell wide, so at 90°
## it fills the screen from edge to edge.
const FIELD_OF_VIEW := 90.0

## How long one step forward or back takes.
const STEP_TIME := 0.35

## How long one 90° turn takes.
const TURN_TIME := 0.3

## Panels closer than this are fully visible.
const FADE_START := 2.0

## Panels farther than this are fully invisible. Between the two they fade.
const FADE_END := 8.0

## Picture used on every panel for now.
const PLACEHOLDER_PANEL := "res://art/panels/placeholder.png"
