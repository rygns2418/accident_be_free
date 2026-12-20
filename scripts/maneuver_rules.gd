extends RefCounted

# Shared by short drives and course practice. Free drive never runs these checks.
const SIGNAL_GRACE := 1.0
const CHECK_ANGLE := deg_to_rad(30.0)
const FORWARD_ANGLE := deg_to_rad(5.0)
const CHECK_HOLD := .15
const CHECK_WINDOW := 4.0

enum Move { SHORT_LANE, PRACTICE_LANE, TURN }
enum Missing { NONE, SIGNAL, LEFT, RIGHT, BOTH }
var move_failure:=""
var auto_side:=0
var auto_time:=0.0
var left_check:=0.0
var right_check:=0.0
var glance_side:=0
var glance_time:=0.0
var glance_used:=false
var crossed_line:=INF
var last_crossing:=-INF

func fail(game,title: String,detail: String) -> bool:
	game.end_route("FAIL  "+title,detail,false)
	return true

# A real lane change can finish just after the driver has straightened
# the wheel. Manual cancellation and hazards never carry a signal over.
func update_signal(car,dt: float) -> void:
	if auto_side!=car.auto_cancelled_side:
		auto_side=car.auto_cancelled_side
		auto_time=SIGNAL_GRACE if auto_side!=0 else 0.0
	else:
		auto_time=maxf(0,auto_time-dt)

func signalled(car,side: int) -> bool:
	return not car.hazards_on and (car.turn_signal==side or (car.turn_signal==0 and auto_time>0 and auto_side==side))

# Relative yaw is positive to the left. Use the smoothed view shared by
# keyboard, mouse and gamepad so steering alone cannot earn a check.
func update_glance(yaw: float,dt: float) -> void:
	left_check=maxf(0,left_check-dt)
	right_check=maxf(0,right_check-dt)
	# Require a return to the front before repeating a same-side check.
	var side:=0 if absf(yaw)<FORWARD_ANGLE else (-1 if yaw>0 else 1)
	if side!=glance_side:
		glance_used=false
		glance_side=side
		glance_time=0
	if absf(yaw)<CHECK_ANGLE or glance_used:
		glance_time=0
		return
	glance_time+=dt
	if glance_time+.00001<CHECK_HOLD: return
	if side<0: left_check=CHECK_WINDOW
	else: right_check=CHECK_WINDOW

func side_checked(side: int) -> bool:
	return left_check>0 if side<0 else right_check>0

# Snapshot both independent check windows at turn-in. A look during the
# bend cannot retroactively change which side the driver missed.
func missing_input(car,side: int,move: Move) -> Missing:
	if not signalled(car,side): return Missing.SIGNAL
	if move==Move.SHORT_LANE: return Missing.NONE
	if move==Move.TURN and side>0 and not side_checked(-1):
		return Missing.LEFT if side_checked(1) else Missing.BOTH
	if not side_checked(side): return Missing.LEFT if side<0 else Missing.RIGHT
	return Missing.NONE

func right_turn_hint(car) -> String:
	match missing_input(car,1,Move.TURN):
		Missing.SIGNAL: return "X 우측 깜빡이 · Q와 E로 양쪽 확인"
		Missing.BOTH: return "Q 왼쪽 · E 오른쪽 모두 확인"
		Missing.LEFT: return "Q로 왼쪽에서 오는 차 확인"
		Missing.RIGHT: return "E로 오른쪽 확인"
	return "전방을 다시 살피고 안전할 때 우회전"

func assess_move(game,side: int,turn: bool,missing: Missing) -> bool:
	var action:=("좌회전" if side<0 else "우회전") if turn else ("왼쪽 차로로 옮기기" if side<0 else "오른쪽 차로로 옮기기")
	if missing==Missing.SIGNAL:
		move_failure=("좌측" if side<0 else "우측")+" 방향지시등 미사용"
		var key:="Z" if side<0 else "X"
		return fail(game,"방향지시등 미사용","%s 전에 %s 키로 %s 방향지시등을 켜세요. 거울과 옆 창으로 주변 차량을 확인한 뒤 움직이세요."%[action,key,"왼쪽" if side<0 else "오른쪽"])
	if missing!=Missing.NONE:
		var direction:="좌우" if missing==Missing.BOTH else ("좌측" if missing==Missing.LEFT else "우측")
		move_failure=direction+" 미확인"
		var key:="Q" if missing==Missing.LEFT else "E"
		var tip:="%s 전에 %s 키로 %s을 살피세요."%[action,key,direction]
		if turn and side>0:
			tip="우회전 전에는 Q로 왼쪽에서 오는 차를, E로 오른쪽을 확인하세요."
		tip+=" 확인은 %d초간 유효합니다."%int(CHECK_WINDOW)
		if turn and last_crossing>-INF: tip+=" 차로를 바꿨다면 다시 확인하세요."
		return fail(game,move_failure,tip)
	# Each manoeuvre needs a new look. Holding the same view across
	# two dividers must not automatically credit a second check.
	left_check=0
	right_check=0
	glance_used=glance_side!=0
	auto_time=0.0
	return false
