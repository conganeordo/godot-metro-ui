extends RefCounted
## WP7 timing profile. Baseline numbers refer to the 30 fps design guide;
## interpolation is continuous at higher render rates.
const FPS := 30.0
const IN := 15.0
const OUT := 10.0
const FEATHER_STEP := 2.0
const AXIS_INSET := -25.0
const LAUNCH_HOLD := 2.0
const SHELL_TILE_LEAD := 3.0
const SHELL_OTHER_DELAY := 1.0
const SHELL_ROW_STEP := 1.25
const SHELL_OUT := 8.0
const SHELL_IN := 10.0
static func phase(opening: bool, back: bool) -> Vector3:
	if opening:
		return Vector3(50. if back else -80.,0.,IN)
	return Vector3(0.,-80. if back else 50.,OUT)
## Zero velocity on the resting end, with a fast departure/arrival near the cut.
## Cubic is an approximation of the original After Effects temporal curve.
static func curve_sample(p: float, opening: bool) -> float:
	p=clampf(p,0.,1.)
	return 1.-pow(1.-p,3.) if opening else p*p*p
static func at(track: Vector3, frames: float, opening: bool) -> float:
	return lerpf(track.x,track.y,curve_sample(frames/track.z,opening))
static func shell_plan(n: int, back: bool) -> Dictionary:
	var groups:=maxi(n,0)
	if back:
		return {"tile":0.0,"others":SHELL_TILE_LEAD,"end":SHELL_TILE_LEAD+SHELL_IN+SHELL_ROW_STEP*maxi(groups-1,0)}
	var tail:=SHELL_OTHER_DELAY+SHELL_ROW_STEP*maxi(groups-1,0)+SHELL_OUT
	return {"tile":0.0,"others":SHELL_OTHER_DELAY,"end":maxf(tail,SHELL_TILE_LEAD+SHELL_IN)}
