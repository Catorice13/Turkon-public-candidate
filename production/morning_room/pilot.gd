extends "../dungeon_floor/pilot.gd"
## 样板房的自动玩家：认路和打架都沿用整层地牢那一套，这里没有暗门。


class SampleNav:
	extends "../dungeon_floor/pilot.gd".Nav

	func _plugs(_shut: bool) -> void:
		pass


func drive(s: Session, f: Fighter, t: int) -> InputFrame:
	if s.world != null and lead == null and (nav == null or nav.world != s.world):
		nav = SampleNav.new(s.world)
		trail.clear()
		target = -1
	return super.drive(s, f, t)
