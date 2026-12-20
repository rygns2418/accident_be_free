extends "res://scripts/maneuver_rules.gd"

const Shorts = preload("res://scripts/short_stages.gd")
const Street = preload("res://scripts/street.gd")
const Junction = preload("res://scripts/crossing_street.gd")
const START_COMPONENT := sin(deg_to_rad(5.0))
const TURN_COMPONENT := sin(deg_to_rad(14.0))
var turn_side := 0
var pending_side := 0
var pending_input := Missing.NONE

# The approach points north (-Z). After the corner the driver faces east
# (+X), so moving towards +Z is now a change to the right.
func divider(game,previous: Vector3,p: Vector3) -> float:
	match game.stage:
		1:
			if absf(p.z-game.street.cross_z)>6.8:
				return game.S2_DIVIDER_X if previous.x+p.x>0 else -game.S2_DIVIDER_X
		3:
			if p.z>=-30: return Street.S4_DIVIDER_X if previous.x+p.x>0 else -Street.S4_DIVIDER_X
		4:
			# The school street has one lane each way and no extra lane
			# between the parking bays and the player's lane.
			return 0.0
		Shorts.CROSSING:
			if p.z>Junction.WALK_Z+2:
				return -Junction.LANE*.5 if previous.x+p.x>-2*Junction.LANE else -Junction.LANE*1.5
	return INF

func lane_change(game,previous: Vector3,p: Vector3) -> int:
	var before:=previous.x
	var after:=p.x
	var line:=divider(game,previous,p)
	if game.stage==Shorts.CROSSING and p.x>Junction.CROSS_X+2:
		before=previous.z
		after=p.z
		line=Junction.EXIT_Z-Junction.LANE*.5
	if (before<line and after>=line) or (before>line and after<=line):
		if line==crossed_line and game.elapsed-last_crossing<.7: return 0
		crossed_line=line
		last_crossing=game.elapsed
		return 1 if after>before else -1
	return 0

# Detect the turn once on entry, not on every steering correction. These
# windows follow the alley opening, end of the three-lane approach, foot
# of the slip road and the first crossing. Straight lessons have no turn.
func in_turn_zone(game,p: Vector3) -> bool:
	match game.stage:
		0: return p.z<=game.CHECK_ZONE_Z and p.z>=-5.2
		1: return absf(p.z-game.street.cross_z)<=12
		2: return p.z<=Street.S3_SLIP_START_Z+2 and p.z>=Street.S3_LANE_Z-2
		Shorts.CROSSING:
			return game.crossing.entered and game.crossing.stopped and not game.crossing.failed_yield
	return false

func evaluate(game,previous: Vector3,dt: float) -> bool:
	var car=game.driver
	update_signal(car,dt)
	update_glance(car.look_yaw,dt)
	var p: Vector3=car.position
	if car.speed<=0 or p.is_equal_approx(previous):
		pending_side=0
		if car.reversing and not in_turn_zone(game,p): turn_side=0
		return false
	var side:=lane_change(game,previous,p)
	if side:
		pending_side=0
		if assess_move(game,side,false,missing_input(car,side,Move.SHORT_LANE)): return true
	var heading: float=-car.basis.z.x
	if absf(heading)<START_COMPONENT or not in_turn_zone(game,p):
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
