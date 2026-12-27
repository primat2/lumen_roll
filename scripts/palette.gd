extends RefCounted
## The shared colour story for Lumen Roll.
## Change a colour here and it updates across the UI and the world.

const INK := Color("#1a1438")
const DEEP := Color("#281c4d")
const PLUM := Color("#4b347d")
const LAVENDER := Color("#ad8df5")
const LILAC := Color("#d4c3ff")
const CREAM := Color("#fff3d9")
const WHITE := Color("#fffdf5")
const GOLD := Color("#ffd166")
const GOLD_SOFT := Color("#ffe8a3")
const PEACH := Color("#ffb08e")
const CORAL := Color("#ff758f")
const ROSE := Color("#ff9cba")
const MINT := Color("#7fe7c4")
const TEAL := Color("#3fa99f")
const CYAN := Color("#79e6f2")
const VIOLET := Color("#7f6ce0")
const GREEN := Color("#78c684")
const MOSS := Color("#3f8f72")
const DIM := Color("#9389b6")
const DANGER := Color("#ff5c7a")

const SKY_TOP := Color("#1f1647")
const SKY_MID := Color("#5a3c80")
const SKY_HORIZON := Color("#ff9e93")
const GROUND := Color("#5aa89b")
const CLIFF := Color("#4c3e76")
const PATH := Color("#f2d6aa")
const PLAZA := Color("#f6dfb5")
const MEADOW := Color("#80c99a")
const QUARRY := Color("#7b70bc")
const ARENA := Color("#473876")


static func alpha(color: Color, a: float) -> Color:
	return Color(color.r, color.g, color.b, a)
