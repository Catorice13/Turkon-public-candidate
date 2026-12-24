extends RefCounted
## A local compliance pulse. The torso and weapon keep sampling the live strike.

static func sample(age: float, settle: float) -> float:
	if age < 0.0 or settle <= 0.0 or age >= settle * 2.0:
		return 0.0
	if age <= settle:
		return 1.0 - smoothstep(0.0, settle, age)
	return -0.28 * sin(PI * (age / settle - 1.0))
