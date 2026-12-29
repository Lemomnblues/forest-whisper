extends Node2D
## 火星在命中点散开，卷焰贴在敌人身上片刻，再脱离衣物向上飘。
## 以战斗时钟推进，不依赖渲染帧率。回放和手动游戏共用同一组粒子。
enum { SPARK, CURL, ASH, DUST }
const WHITE := Color("fffbc3")
const GOLD := Color("ffce52")
const AMBER := Color("ff8629")
const COAL := Color("b5391b")
const SOIL := Color("9b825b")
const FLAKE := Color("e0bc82")

class Ember:
	var kind: int
	var pos: Vector2
	var vel: Vector2
	var life: float
	var age := 0.0
	var phase: float
	var side: int

var _particles: Array[Ember] = []
var _rng := RandomNumberGenerator.new()
var _feet := Vector2.ZERO
var _elapsed := 0.0
var _burn := 0.0
var _death := -1.0
var _carry := 0.0
var _intense := false

func reset() -> void:
	_rng.seed = 17403
	_particles.clear()
	_elapsed = 0.0
	_burn = 0.0
	_death = -1.0
	_carry = 0.0
	_intense = false
	queue_redraw()

func _add(kind: int, pos: Vector2, vel: Vector2, life: float) -> void:
	var p := Ember.new()
	p.kind = kind
	p.pos = pos
	p.vel = vel
	p.life = life
	p.phase = _rng.randf_range(0, TAU)
	p.side = -1 if p.phase < PI else 1
	_particles.append(p)

func _ignite(d) -> void:
	_intense = d.burn > 1.5
	var at: Vector2 = d.e + Vector2(d.ef * 11, -32)
	for i in (67 if _intense else 8):
		var v := Vector2.from_angle(_rng.randf_range(-PI, PI))
		var pos := at + v * Vector2(7, 12) + Vector2(0, _rng.randf_range(-11, 11))
		v *= _rng.randf_range(42, 170 if _intense else 96)
		v.x += d.ef * 27
		_add(SPARK, pos, v, _rng.randf_range(.23, .59))
	_carry = 4 if _intense else 1

func _shed(d) -> void:
	var x := _rng.randf_range(-18, 18)
	var height := _rng.randf_range(7, 50)
	var lean := 0.0
	if d.estate in ["thrust", "sweep", "chop"]:
		lean = 19 * smoothstep(.29, .49, d.ep) * (1 - smoothstep(.63, 1, d.ep))
	elif d.estate == "hurt":
		lean = -10 * (1 - d.ep)
	var origin := Vector2(x + d.ef * lean * height / 40, -height)
	if d.death_age >= 0:
		var fall := smoothstep(.25, .70, d.death_age)
		origin = origin.lerp(Vector2(1.3*x - d.ef*4, -4-height*.14), fall)
	var v := Vector2(_rng.randf_range(-13, 13), _rng.randf_range(-55, -30))
	var kind := CURL if _rng.randf() < .64 else ASH
	_add(kind, d.e + origin, v, _rng.randf_range(.32, .55))

func _settle(d) -> void:
	for i in 11:
		var side := -1 if i % 2 else 1
		var pos: Vector2 = d.e + Vector2(side * _rng.randf_range(7, 24) - d.ef*6, -2)
		_add(DUST, pos, Vector2(side*_rng.randf_range(25, 84), -_rng.randf_range(22, 62)), _rng.randf_range(.16, .32))

func update_fire(d) -> void:
	if d.elapsed < _elapsed:
		reset()
	var dt: float = d.elapsed - _elapsed
	if dt <= 0: return
	_elapsed = d.elapsed
	# 顿帧保留接触时的粒子轮廓。倒下后，尘土和余烬按真实时间消散。
	if d.death_age < 0:
		dt = lerpf(d.sim_delta, dt, .24)
	var drift: Vector2 = d.e - _feet
	_feet = d.e
	for i in range(_particles.size()-1, -1, -1):
		var p := _particles[i]
		p.age += dt
		if p.age >= p.life:
			_particles.remove_at(i)
			continue
		match p.kind:
			SPARK:
				p.vel *= exp(-4.8 * dt)
				p.vel.y += 67 * dt
			DUST:
				p.vel.y += 292 * dt
			_:
				p.pos += drift * (1 - smoothstep(.04, .19, p.age))
				p.vel.x += sin(p.age*18 + p.phase) * 104 * dt
		p.pos += p.vel * dt
		if p.pos.y > _feet.y: _particles.remove_at(i)
	if d.burn > _burn + .01:
		_ignite(d)
	if d.death_age >= .70 and _death < .70:
		_settle(d)
	if d.death_age >= 1.36 and _death < 1.36:
		for i in 8:
			var at: Vector2 = d.e + Vector2(_rng.randf_range(-18, 25), -6)
			_add(ASH, at, Vector2(_rng.randf_range(-18, 18), -_rng.randf_range(25, 67)), _rng.randf_range(.32, .67))
	_death = d.death_age
	_burn = d.burn
	if _death < 0:
		var rate:=43.0+95*smoothstep(1.62,2.2,_burn) if _intense else 19.0
		_carry += dt * rate * smoothstep(0, .36, _burn)
	elif _death < 1.77:
		_carry += dt * (24 if _burn > 0 else 6) * (1 - smoothstep(1.5, 1.77, _death))
	else:
		_carry = 0.0
	while _carry >= 1:
		_carry -= 1
		_shed(d)
	if _death >= 2.08: _particles.clear()
	queue_redraw()

func _draw() -> void:
	for p in _particles:
		var q := p.pos.round()
		var u := p.age / p.life
		var alpha := (1 - smoothstep(.60, 1, u)) * (1 - smoothstep(1.85, 2.08, _death))
		var temp := WHITE.lerp(GOLD, smoothstep(.17, .50, u)).lerp(COAL, smoothstep(.39, 1, u))
		match p.kind:
			CURL:
				# A bright hooked tongue curls into a broken loop, then flakes away.
				var r := 1.1 + 2.65*sin(PI*u)
				var n := 4 + int(6*sin(PI*u))
				var angle := -1.1 + 6*u + p.phase*.29
				for j in n:
					var t := j / float(n)
					var off := Vector2.from_angle(angle - t*4.75) * Vector2(p.side, 1.12) * r
					var color := temp.lerp(AMBER, t*t).lerp(COAL, t*t*t)
					var size := 2 if t < .6 and u < .73 else 1
					draw_rect(Rect2(q + off.round(), Vector2(size,size)), Color(color, alpha*(1-.5*t)))
			DUST:
				draw_rect(Rect2(q,Vector2(2+floorf(p.phase*.46),2)),Color(SOIL if p.phase<4 else FLAKE,.75*alpha))
			_:
				var bright := (p.phase < 3 or p.kind == SPARK) and u < .45
				var size := 2 if bright else 1
				if p.kind == SPARK and u < .3:
					var tail := (p.vel.normalized() * 2).round()
					draw_rect(Rect2(q-tail, Vector2(2,2)), Color(AMBER,.7*alpha))
				draw_rect(Rect2(q, Vector2(size,size)), Color(temp,alpha))
