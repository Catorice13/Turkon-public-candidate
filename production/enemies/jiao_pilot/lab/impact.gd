extends RefCounted

enum Level { LIGHT, MEDIUM, HEAVY, EXTREME }
enum Poise { LOW, MEDIUM, HIGH }

const MELEE_LEVELS := {
	"hand": Level.LIGHT,
	"sweep": Level.MEDIUM,
	"thrust": Level.LIGHT,
	"double": Level.LIGHT,
	"heavy": Level.HEAVY,
	"sauce1": Level.MEDIUM,
	"sauce2": Level.MEDIUM,
	"sauce3": Level.HEAVY,
}
const INTERRUPT_LEVEL := [Level.MEDIUM, Level.HEAVY, Level.EXTREME]
# Open-floor travel in metres before poise and collision.
const KNOCKBACK_M := [.075, .16, .38, .55]
const POISE_MULTIPLIER := [1.0, .65, .35]
