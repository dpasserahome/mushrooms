class_name GameSettings
## All tunable values for the prototype, kept in one place.
## Distances are in metres. Times are in seconds. Angles are in degrees.

## Width and depth of one grid cell.
const CELL_SIZE := 2.0

## Height of each panel. Panels stand on the floor (height 0).
const PANEL_HEIGHT := 2.0

## Height of the camera above the floor.
const CAMERA_HEIGHT := 1.0

## Vertical field of view: how much of the scene the camera takes in, top to bottom.
const FIELD_OF_VIEW := 75.0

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
