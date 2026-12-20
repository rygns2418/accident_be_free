extends "res://scripts/maneuver_rules.gd"

const START_COMPONENT := sin(deg_to_rad(5.0))
const TURN_COMPONENT := sin(deg_to_rad(14.0))
var turn_side := 0
var pending_side := 0
var pending_input := Missing.NONE

# Only a marked boundary between lanes can start a lane change.
func lane_change(game,previous: Vector3,p: Vector3) -> int:
	var lines: Array=game.street.lane_dividers
	for i in lines.size():
		var side: int=lines[i].crossing_side(previous,p)
		if not side: continue
		if i==crossed_line and game.elapsed-last_crossing<.7: return 0
		crossed_line=i
		last_crossing=game.elapsed
		return side
	return 0

# A bend within one continuous lane has no junction entry. At a pedestrian
# crossing the stop and yield checks take precedence over turn-in.
func in_turn_zone(game,p: Vector3) -> bool:
	var entry=game.street.turn_entry
	if not entry or not entry.contains(p): return false
	var walk=game.crossing
	return not walk or (walk.entered and walk.stopped and not walk.failed_yield)

func evaluate(game,previous: Vector3,dt: float) -> bool:
	var car=game.driver
	update_signal(car,dt)
	if game.street.turn_entry: update_glance(car.look_yaw,dt)
	var p: Vector3=car.position
	if car.speed<=0 or p.is_equal_approx(previous):
		pending_side=0
		if car.reversing and not in_turn_zone(game,p): turn_side=0
		return false
	var side:=lane_change(game,previous,p)
	if side:
		pending_side=0
		if assess_move(game,side,false,missing_input(car,side,Move.SHORT_LANE)): return true
	if not in_turn_zone(game,p):
		pending_side=0
		return false
	var heading: float=(-car.basis.z).dot(game.street.turn_entry.right)
	if absf(heading)<START_COMPONENT:
		pending_side=0
		return false
	side=1 if heading>0 else -1
	if side==turn_side: return false
	# Remember what the driver did before turn-in. Discard a small correction
	# or an aborted start, but a late look in the middle of a turn cannot pass.
	if side!=pending_side:
		pending_side=side
		pending_input=missing_input(car,side,Move.TURN)
	if absf(heading)<TURN_COMPONENT: return false
	turn_side=side
	pending_side=0
	if not signalled(car,side): pending_input=Missing.SIGNAL
	return assess_move(game,side,true,pending_input)
