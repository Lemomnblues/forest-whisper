extends RefCounted
## Simulation is stepped at 60 Hz. Hit-stop suspends combat, including input expiry,
## but the camera impulse and the leading edge of a shock wave still travel.
signal effect(kind:String, at:Vector2, facing:int, power:float)
signal cue(name:String, variant:int)
const Rehearsal = preload("res://whisper/rehearsal.gd")
const GROUND := 284.0
const EMAX := 162.0
const ATTACKS := ["slash1","slash2","slash3","counter"]
const MOVES := ["thrust","sweep","chop"]
# Each string gets a recovery beat. The first blow has a longer tell than its follow-ups.
const STRINGS := [
	["thrust","sweep"], ["sweep","sweep","thrust"],
	["chop","thrust"], ["thrust","sweep","chop"]
]
const OPENING := {"thrust":0.52,"sweep":0.39,"chop":0.71}
const FOLLOW := {"thrust":0.43,"sweep":0.35,"chop":0.58}
const LUNGE := {"thrust":83.0,"sweep":46.0,"chop":66.0}
const LENGTH := [0.34,0.38,0.54,0.47]
const POWER := [12.0,15.0,23.0,38.0]
const COST := [13.0,15.0,18.0,8.0]
const REACH := [84.0,82.0,96.0,98.0]
const ADVANCE := [23.0,26.0,42.0,76.0]
const DODGE_TIME := 0.37
const PRECISION_TIME := 0.15
const COUNTER_TIME := 0.85
# Only direct, unguarded contact gets a cutting impulse. Duration in 60 Hz ticks.
const HIT_FRAMES := [3,4,9,10]
const HIT_FORCE := [2.55,3.1,6.65,7.6]
const HIT_WEIGHT := [1.0,1.12,1.60,1.85]
const CUT_ANGLES := [-0.28,0.96,0.69,-0.075]
var p := Vector2(250,GROUND)
var e := Vector2(678,GROUND)
var face := 1
var ef := -1
var camera := Vector2.ZERO
var hp := 100.0
var stamina := 100.0
var enemy_hp := EMAX
var posture := 0.0
var burn := 0.0
var imbue := 0.0
var perfect := 0.0
var perfect_dodges := 0
var dodge_riposte := false
var _dodge_start := Vector2.ZERO
var _precision_used := false
var invulnerable := 0.0
var pflash := 0.0
var eflash := 0.0
var pstate := "idle"
var estate := "idle"
var phase := 0.0
var ep := 0.0
var time := 0.0
var elapsed := 0.0
var stop := 0.0
var sim_delta := 0.0
var shock := Vector2.ZERO
var ripple := 0.0
var shock_scale := 0.0
var impulse := 0.0
var shake_time := 0.0
var cut_age := 1.0
var cut_index := -1
var cut_direction := 1
var cut_origin := Vector2.ZERO
var cut_melee := false
var cut_span := 0.0
var hero_wound := ""
var enemy_wound := ""
var wound_dir := 1
var wound_age := 1.0
var bolt := Vector2.ZERO
var bolt_speed := 0.0
var return_wave := Vector2.ZERO
var wave_speed := 0.0
var glint := 0.0
var engaged := false
var seen := false
var outcome := ""
var ending := 0.0
var death_age := -1.0
var dash_speed := 0.0
var hits := 0
var blocks := 0
var parries := 0
var guarding := false
var replay = null
var buffer := {}
var _guard_window := 0.0
var _rearm := 0.0
var _regen := 0.0
var _vy := 0.0
var _footstep := 0.0
var _grounded := true
var _pknock := 0.0
var _eknock := 0.0
var _length := 0.0
var _elength := 0.0
var _chain := -1
var _link := 0.0
var _committed := false
var _eswung := false
var _plan := 0
var _swing_index := 0
var _step_length := 0.0
var _step_cd := 0.0
var _step_dust := 0.0
var _delay := 0.0
var _shot_cd := 0.0
var _punish := 0
var _last_hit := 0.0
var _posture_delay := 0.0
var _land := 0.0

func watch() -> void:
	replay = Rehearsal.new()
	replay.advance(self,0.0)

func _event(kind:String, at:Vector2, direction:int, strength:=1.0) -> void:
	effect.emit(kind,at,direction,strength)

func _impact(at:Vector2, freeze:float, force:float, wave:=0.0) -> void:
	stop = maxf(stop,freeze)
	impulse = maxf(impulse,force)
	shake_time = 0
	if cut_age>0.0001: cut_index=-1
	if wave > 0:
		ripple = 0.42
		shock = at
		shock_scale = wave

# The first kick follows the edge. A smaller reverse stroke releases the
# tension before the camera settles. All offsets are in world pixels.
func camera_kick() -> Vector2:
	if impulse<=0: return Vector2.ZERO
	if cut_index<0:
		return Vector2(cos(shake_time*107),sin(shake_time*156))*impulse
	var axis:=Vector2.from_angle(CUT_ANGLES[cut_index])*Vector2(cut_direction,1)
	var side:=Vector2(-axis.y,axis.x)*cut_direction
	var t:=cut_age
	var drive:=cos(t*90.0)*exp(-t*10.6)
	var snap:=sin(t*147.0)*exp(-t*17.0)
	if cut_index>=2:
		var release:=maxf(0,t-cut_span+0.035)
		drive+=0.34*sin(release*99.0)*exp(-release*20.0)
	return (axis*drive+side*(.39*snap))*impulse

func cut_pressure() -> float:
	if cut_index<0: return 0
	var load_time:=minf(0.046,cut_span*0.52)
	var push:=0.2+0.8*smoothstep(0,load_time,cut_age)
	var release:=1-smoothstep(cut_span*.79,cut_span+.068,cut_age)
	return push*release*(1.0 if cut_index>=2 else 0.48)

func _pose(action:String, duration:=0.0) -> void:
	pstate = action
	phase = 0
	_length = duration
	_committed = false

func _enemy(action:String, duration:=0.0) -> void:
	estate = action
	dash_speed = 0
	if action in ["hurt","guard","stun"]:
		_swing_index = 0
	ep = 0
	_elength = duration
	_eswung = false
	glint = 0

func _spend(cost:float) -> void:
	stamina = maxf(0,stamina-cost)
	_regen = 0.39

func _bless() -> void:
	imbue = 7.0
	cue.emit("enchant",0)
	_event("bless",p+Vector2(10*face,-38),face)

func _posture(amount:float) -> void:
	if replay or estate=="stun": return
	posture = minf(100,posture+amount)
	_posture_delay = 2.2
	if posture >= 100:
		_enemy("stun",1.45)
		_punish = 0
		_event("break",e+Vector2(0,-46),face)
		cue.emit("break",0)
		_impact(e+Vector2(0,-35),0.12,3.5,0.4)

func defend(timed:bool, heavy:=false, variant:=0) -> void:
	var point := p+Vector2(21*face,-34)
	blocks += 1
	if timed:
		parries += 1
		perfect = COUNTER_TIME
		dodge_riposte = false
		stamina = minf(100,stamina+26)
		_bless()
		cue.emit("parry",0)
		cue.emit("wave",0)
		_event("perfect",point,face,1.25)
		_impact(point,0.15,5.8,1.0)
		_pose("parry",0.22)
		_pknock = -face*106.0
		_eknock = ef*-230.0
		if estate in MOVES: _plan = (_plan+1)%STRINGS.size()
		enemy_wound="deflected"
		_enemy("hurt",0.45)
		_posture(39.0)
	else:
		cue.emit("block",variant)
		_event("block",point,face,1.0 if heavy else 0.8)
		_impact(point,0.083 if heavy else 0.05,3.2 if heavy else 1.9,0.23 if heavy else 0.0)
		_pose("parry",0.13)
		_pknock = -face*(390.0 if heavy else 170.0)
		_spend(24 if heavy else 16)
		if stamina<=0:
			hp=maxf(1,hp-8)
			_pose("stun",0.63)
			_event("break",point,-face)
			cue.emit("break",0)
	_guard_window = 0.0

func cut(index:int, blocked:bool, scripted_damage:=-1.0) -> void:
	var heavy := index >= 2
	var point := e+Vector2(ef*(13 if blocked else 6),-35)
	var flaming := imbue>0
	hits += 1
	_last_hit = time
	if flaming:
		var strong := (index==2 or scripted_damage>=enemy_hp) if replay else heavy
		burn = 2.2 if strong else 0.65
	if blocked:
		enemy_wound=""
		cue.emit("block",3+index%2)
		_event("block",point,face,1.0)
		_impact(point,0.063,2.3)
		_eknock = face*116.0
		_pknock = -face*94.0
		if not replay: _enemy("guard",0.12)
		_posture(31.0 if heavy else 20.0)
	else:
		enemy_wound=["flinch","fold","crumple","stagger"][index]
		cut_index=index
		cut_direction=face
		cut_origin=point
		cut_melee=absf(e.x-p.x)<=REACH[index]+3
		cut_age=0.0
		cut_span=HIT_FRAMES[index]/60.0
		eflash = 0.116 if heavy else 0.083
		_eknock = face*(320.0 if heavy else 94.0)
		_event("cut",point,face,HIT_WEIGHT[index])
		cue.emit("hit",3 if heavy else index+1)
		if heavy: cue.emit("weight",index)
		_impact(point,cut_span,HIT_FORCE[index],0.52 if index==3 else 0.0)
		if index==3:
			cue.emit("wave",0)
			_event("counter",point,face)
		if estate!="stun":
			_punish += 1
			if heavy or not estate in MOVES:
				_enemy("hurt",0.29 if heavy else 0.14)
		_posture(28 if heavy else 11)
	var damage:float = POWER[index]*(1.42 if flaming else 1.0)*(0.13 if blocked else 1.0)
	if scripted_damage>=0: damage = scripted_damage
	enemy_hp = maxf(0,enemy_hp-damage)
	if enemy_hp<=0:
		_enemy("dead",0.70)
		outcome = "win"
		death_age = 0.0
		bolt_speed = 0
		wave_speed = 0
		_eknock = face*380.0
		_event("finish",point,face,1.4)
		if not blocked: cut_span=11.0/60.0
		_impact(point,0.15 if blocked else cut_span,5.0 if blocked else 8.15,0.58)

func _timely_dodge() -> bool:
	return pstate=="dodge" and not _precision_used and phase*DODGE_TIME<=PRECISION_TIME+0.00001

func _incoming(heavy:bool, ranged:=false) -> void:
	if hp<=0 or enemy_hp<=0: return
	if invulnerable>0:
		if _timely_dodge():
			_precision_used = true
			perfect_dodges += 1
			perfect = COUNTER_TIME
			dodge_riposte = true
			stamina = minf(100,stamina+COST[3])
			var point := p+Vector2(0,-31)
			_event("evade",point,face)
			_impact(point,0.066,1.2)
			cue.emit("swing",2)
		return
	if guarding and (e.x-p.x)*face>0:
		defend(_guard_window>0,heavy,5 if heavy else 1+blocks%2)
		return
	var damage := 15 if ranged else (28 if heavy else (15 if _swing_index>0 else 20))
	hp = maxf(0,hp-damage)
	_spend(6)
	hero_wound="crush" if heavy else ("graze" if ranged else "pierced")
	wound_age=0
	wound_dir=ef
	_pose("hurt",0.30)
	pflash = 0.085
	_pknock = ef*(382 if heavy else 211)
	invulnerable = 0.37
	perfect = 0
	cue.emit("hurt",0)
	_event("hurt",p+Vector2(0,-32),ef)
	_impact(p+Vector2(0,-36),0.09,3.2)
	if hp<=0:
		outcome = "loss"
		bolt_speed = 0
		wave_speed = 0
		_pose("dead",0.72)

func _attack(index:int) -> void:
	_pose(ATTACKS[index],LENGTH[index])
	_spend(COST[index])
	_chain = index if index<3 else 0
	_link = LENGTH[index]+0.29
	if index==3: perfect = 0
	face = 1 if e.x>p.x else -1

func _progress_player(dt:float) -> void:
	if _length<=0: return
	var prev := phase
	phase = minf(1,phase+dt/_length)
	if pstate in ATTACKS:
		var i := ATTACKS.find(pstate)
		var step:float = ADVANCE[i]*(smoothstep(0.08,0.48,phase)-smoothstep(0.08,0.48,prev))
		p.x += face*minf(step,maxf(0,absf(e.x-p.x)-62.0))
		if prev<0.235 and phase>=0.235:
			cue.emit("counter" if i==3 else "swing",i+1 if i<3 else 0)
		if phase>=0.45 and phase<=0.61 and not _committed:
			var dx := face*(e.x-p.x)
			if dx>=-7 and dx<REACH[i] and absf(e.y-p.y)<60 and enemy_hp>0:
				_committed = true
				cut(i,estate=="guard" and i!=3 and (p.x-e.x)*ef>0)
			elif i==3:
				_committed = true
				return_wave = p + Vector2(face*79,-32)
				wave_speed = 674.0*face
	elif pstate=="dodge":
		p.x += face*118*(pow(1-prev,2)-pow(1-phase,2))
	if phase>=1 and pstate!="dead": _pose("idle")

func _inputs(dt:float, axis:float, held:Dictionary) -> void:
	guarding = false
	var free := _length<=0
	var chaining := pstate in ATTACKS and phase>=0.78
	var cancel := (pstate in ATTACKS and phase>=0.62) or (pstate=="parry" and phase>0.38)
	if pstate=="parry" and held.has("guard"): guarding = true
	if pstate=="dodge" and _precision_used and phase>=0.37 and perfect>0 and buffer.has("attack") and stamina>=COST[3]:
		buffer.erase("attack")
		_attack(3)
		return
	if not free and not cancel: return
	if buffer.has("dodge") and stamina>=22:
		face = int(signf(axis)) if axis!=0 else (-face if absf(e.x-p.x)<120 else face)
		buffer.clear()
		_spend(22)
		_dodge_start = p
		_precision_used = false
		_pose("dodge",DODGE_TIME)
		invulnerable = 0.285
		cue.emit("dodge",0)
		_event("dust",p,-face)
		return
	if perfect>0 and buffer.has("attack") and stamina>=COST[3]:
		buffer.erase("attack")
		_attack(3)
		return
	if (stamina>=12 or pstate in ["guard","parry"]) and (held.has("guard") or buffer.has("guard") or _guard_window>0):
		if buffer.has("guard"):
			if _rearm<=0:
				_guard_window = 0.183
				_rearm = 0.34
			buffer.erase("guard")
		face = 1 if e.x>p.x else -1
		guarding = true
		_pose("guard")
		phase = 1.0-_guard_window/0.183
		p.x += axis*dt*73
		return
	if not free and not chaining: return
	if free and _grounded and buffer.has("jump"):
		buffer.erase("jump")
		if p.y==180 and held.has("down"):
			p.y += 3
		else:
			_vy = -458
			cue.emit("jump",0)
			_event("dust",p,-face,0.55)
		_grounded = false
	if buffer.has("attack") or held.has("attack"):
		var i := (_chain+1)%3 if _link>0 else 0
		if stamina>=COST[i]:
			buffer.erase("attack")
			_attack(i)
			return
	if not free: return
	if axis!=0:
		face = int(signf(axis))
		p.x += dt*axis*211.0
		if _grounded and _footstep<=0:
			_footstep = 0.203
			cue.emit("step",0)
			_event("dust",p,-face,0.48)
	if not _grounded:
		pstate = "jump" if _vy<0 else "fall"
		phase = clampf(absf(_vy)/460,0,1)
	elif axis!=0: pstate="run"
	elif _land>0:
		pstate="land"
		phase=1-_land/0.1
	else: pstate="idle"

func _motion(dt:float) -> void:
	p.x += _pknock*dt
	e.x += _eknock*dt
	_pknock *= exp(-dt*10)
	_eknock *= exp(-dt*10)
	e.x = clampf(e.x,50,701)
	if absf(p.x-e.x)<37 and absf(p.y-e.y)<49 and pstate!="dodge" and outcome=="":
		var dir := 1 if p.x>e.x else -1
		var shift := 37-absf(e.x-p.x)
		e.x = clampf(e.x-dir*shift*0.45,50,701)
		p.x = e.x + dir*37
	p.x = clampf(p.x,42,838)
	if p.y>209: p.x = minf(p.x,711)
	var floor_y := GROUND
	if p.x>=712: floor_y = 209
	elif p.x<166 and p.y<=180: floor_y = 180
	_vy += 867*dt
	p.y += _vy*dt
	if p.y>=floor_y and _vy>=0:
		if not _grounded and _vy>155:
			_event("dust",Vector2(p.x,floor_y),face)
			cue.emit("land",0)
			_land = 0.10
		_grounded = true
		_vy=0
		p.y=floor_y
	else: _grounded=false

func _quickstep(distance:float, duration:float) -> void:
	_enemy("run",duration)
	_step_length = distance
	_step_cd = 0.55
	_step_dust = 0
	dash_speed = distance/duration

func _step_enemy(dt:float, old:float) -> void:
	# Accelerate over the first few frames, brake before reaching the other fighter.
	var delta_x := _step_length * (smoothstep(0,1,ep)-smoothstep(0,1,old))
	if _step_length*ef>0:
		delta_x = ef*minf(absf(delta_x),maxf(0,(p.x-e.x)*ef-67))
	e.x += delta_x
	dash_speed = delta_x/dt
	_step_dust -= dt
	if _step_dust<=0 and absf(dash_speed)>80:
		_event("dust",e,-int(signf(dash_speed)),0.85)
		_step_dust = 0.115

# During a precision roll a strike can cross the space the player just left.
func _melee_reaches(target:Vector2) -> bool:
	return (target.x-e.x)*ef>=0 and absf(target.x-e.x)<105 and e.y-target.y<65

func _bolt_reaches(target:Vector2) -> bool:
	return absf(target.x-bolt.x)<24 and absf(target.y-33-bolt.y)<32

func _enemy_strike(old:float) -> void:
	var heavy := estate=="chop"
	glint = smoothstep(0.02,0.21,ep)*(1.0-smoothstep(0.26,0.41,ep))
	if old<0.29 and ep>=0.29: cue.emit("swing",3 if heavy else (2 if estate=="sweep" else 1))
	if estate=="shoot":
		if old<0.45 and ep>=0.45:
			bolt = e+Vector2(ef*64,-35)
			bolt_speed = ef*425
			_shot_cd = 2.7
		return
	# A committed lunge cannot turn or track a roll through the spear.
	var step:float = LUNGE[estate]*(smoothstep(0.17,0.46,ep)-smoothstep(0.17,0.46,old))
	e.x += ef*minf(step,maxf(0,(p.x-e.x)*ef-55))
	if _eswung or ep<0.45 or ep>0.59: return
	if _melee_reaches(p) or (_timely_dodge() and _melee_reaches(_dodge_start)):
		_eswung=true
		_incoming(heavy)

func _end_move() -> void:
	var previous := estate
	_enemy("idle")
	if previous=="stun": posture=0
	if not previous in MOVES: return
	_swing_index += 1
	if _swing_index<STRINGS[_plan].size(): return
	_swing_index = 0
	_plan = (_plan+1)%STRINGS.size()
	_delay = 0.39
	ef = 1 if p.x>e.x else -1
	var room := (701.0-e.x) if ef<0 else (e.x-50.0)
	if _plan%2==1 and room>41 and absf(p.x-e.x)<135:
		_quickstep(-ef*minf(room,73.0),0.20)

func _ai(dt:float) -> void:
	var dx := absf(e.x-p.x)
	if not engaged:
		if dx>359: return
		engaged=true
		_delay=0.09
	_delay -= dt
	_shot_cd -= dt
	_step_cd -= dt
	if _elength>0:
		var old := ep
		ep = minf(1,ep+dt/_elength)
		if estate in MOVES or estate=="shoot": _enemy_strike(old)
		elif estate=="run": _step_enemy(dt,old)
		if ep>=1: _end_move()
		return
	ef = 1 if p.x>e.x else -1
	if time-_last_hit>1.12: _punish=0
	if (_punish>=2 or (_punish==1 and _swing_index>0)) and dx<135 and pstate in ATTACKS:
		_punish=0
		_enemy("guard",0.38)
		return
	if dx>208 and _shot_cd<=0 and _delay<=0 and p.y>220:
		_swing_index=0
		_enemy("shoot",0.54)
		return
	var move:String = STRINGS[_plan][_swing_index]
	var reach:float = LUNGE[move]+76
	if dx>reach or (_delay>0 and dx>122 and _step_cd<=0):
		if dx>reach+12 and dx<269 and _step_cd<=0 and bolt_speed==0 and p.y>215:
			_quickstep(ef*minf(126,dx-79),0.195)
		else:
			estate = "run"
			e.x += ef*dt*252
		return
	if _delay>0 or p.y<215:
		estate = "idle"
		return
	_enemy(move,OPENING[move] if _swing_index==0 else FOLLOW[move])

func _timers(dt:float) -> void:
	time+=dt
	for k in buffer.keys():
		buffer[k]-=dt
		if buffer[k]<=0: buffer.erase(k)
	_guard_window=maxf(0,_guard_window-dt)
	_rearm=maxf(0,_rearm-dt)
	_regen=maxf(0,_regen-dt)
	_land=maxf(0,_land-dt)
	_link=maxf(0,_link-dt)
	_footstep-=dt
	invulnerable=maxf(0,invulnerable-dt)
	perfect=maxf(0,perfect-dt)
	imbue=maxf(0,imbue-dt)
	if burn>0:
		burn=maxf(0,burn-dt)
		if not replay and enemy_hp>1: enemy_hp=maxf(1,enemy_hp-5*dt)
	_posture_delay-=dt
	if _posture_delay<0 and estate!="stun": posture=maxf(0,posture-dt*11)
	if _regen<=0 and not pstate in ATTACKS and pstate!="stun":
		stamina=minf(100,stamina+dt*(14 if guarding else 36))

func tick(dt:float, axis:float, held:Dictionary, taps:Array) -> void:
	for action in taps: buffer[action]=0.215
	elapsed+=dt
	if death_age>=0: death_age+=dt
	pflash=maxf(0,pflash-dt)
	eflash=maxf(0,eflash-dt)
	ripple=maxf(0,ripple-dt)
	shake_time+=dt
	cut_age+=dt
	wound_age+=dt
	impulse=maxf(0,impulse-22*dt)
	sim_delta = 0 if stop>0.00001 else dt
	stop=maxf(0,stop-dt)
	if sim_delta>0: _timers(dt)
	if replay:
		replay.advance(self,elapsed)
		return
	if sim_delta==0: return
	if outcome=="":
		_progress_player(dt)
		if outcome=="": _inputs(dt,axis,held)
		if outcome=="" and stop<=0: _ai(dt)
		if bolt_speed!=0 and outcome=="":
			bolt.x+=bolt_speed*dt
			if _bolt_reaches(p) or (_timely_dodge() and _bolt_reaches(_dodge_start)):
				bolt_speed=0
				_incoming(false,true)
			elif bolt.x<30 or bolt.x>722: bolt_speed=0
		if wave_speed!=0:
			return_wave.x+=wave_speed*dt
			if absf(return_wave.x-e.x)<29 and absf(e.y-32-return_wave.y)<55:
				wave_speed=0
				cut(3,false)
			elif return_wave.x<25 or return_wave.x>730: wave_speed=0
	else:
		ending+=dt
		if outcome=="win":
			# The dead pose meets the floor at phase 0.68, then settles after a small bounce.
			ep=clampf((death_age-0.15)*0.68/0.55,0,1)
			_progress_player(dt)
			if ending>=0.55 and ending-dt<0.55: cue.emit("death",0)
			if ending>=1.1 and ending-dt<1.1: cue.emit("win",0)
		else:
			phase=minf(1,phase+dt/0.72)
			if estate!="idle": _enemy("idle")
			if ending>=0.45 and ending-dt<0.45: cue.emit("death",0)
	_motion(dt)
	seen = seen or enemy_hp<EMAX or blocks>0
	var target := Vector2(clampf(p.x-237+(e.x-p.x)*0.13,0,224),clampf((p.y-225)*0.35,-25,0))
	camera=camera.lerp(target,1-exp(-dt*6.4))
