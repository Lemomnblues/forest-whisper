extends Node2D
## Hunter polearm follows the physical tip. Hero strokes use the projected
## cutting plane in EdgeSweep, with detached sparks integrated in world space.
const PEAK := Color("fffdd7")
const GOLD := Color("ffda67")
const ORANGE := Color("ff802d")
const SCARLET := Color("da3915")
const SILVER := Color("d8f3ff")
const WINDOWS := {
	"chop":[0.31,0.54,0.15,19.5],
	"sweep":[0.333,0.54,0.128,16.0],
}
class Segment:
	var q:Vector2
	var origin:Vector2
	var t:float
	var length:float
	var speed:float
	var jitter:float

class Spark:
	var q:Vector2
	var velocity:Vector2
	var life:float
	var clock:=0.0
	var size:float
	var spin:float
	var k:float
	var ember:bool
	var flung:bool
	var floor_y:float
	var hot:bool

var _fire:=preload("res://whisper/blade_fire.gd").new()
var _smear:=preload("res://whisper/edge_sweep.gd").new()
var _rng:=RandomNumberGenerator.new()
var _glow:ImageTexture
var _trail:Array[Segment]=[]
var _particles:Array[Spark]=[]
var _last_phase:=-1.0
var _prev_tip:=Vector2.ZERO
var _last_act:=""
var _last_origin:=Vector2.ZERO
var _dir:=1
var _clock:=0.0
var _tip:=Vector2.ZERO
var _grip:=Vector2.ZERO
var _lit:=0.0
var _life:=0.13
var _width:=15.0
var _enemy:=false
var _drip:=0.0
var _motion:=0.0
var _bright:=1.0
var _blur:=0.0
var _lunge:=0.0
var _wake:=PackedVector2Array()
var _flame:=0.0

func _ready() -> void:
	var img:=Image.create(48,48,false,Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var r:=Vector2(x-23.5,y-23.5).length()/24.0
			img.set_pixel(x,y,Color(1,1,1,pow(maxf(0.0,1.0-r*r),4.2)))
	_glow=ImageTexture.create_from_image(img)
	reset()

func reset() -> void:
	_smear.reset()
	_fire.reset()
	_wake.clear()
	_blur=0
	_lunge=0
	_flame=0
	_lit=0
	_tip=Vector2.ZERO
	_grip=Vector2.ZERO
	_trail.clear()
	_particles.clear()
	_prev_tip=Vector2.ZERO
	_last_phase=-1.0
	_clock=0.0
	_drip=0.0
	_last_act=""
	_motion=0.0
	_rng.seed=73251

func _spark(q:Vector2, velocity:Vector2, life:float, size:float, ember:bool, flung:=false) -> void:
	if _particles.size()>=190:return
	var p:=Spark.new()
	p.q=q
	p.velocity=velocity
	p.life=life
	p.size=size
	p.k=_rng.randf_range(0,TAU)
	p.spin=_rng.randf_range(-12,12)
	p.ember=ember
	p.flung=flung
	p.floor_y=284.0
	if q.x<166 and q.y<=180:p.floor_y=180
	if q.x>711 and q.y<=209:p.floor_y=209
	p.hot=_smear.hot if flung else _lit>0.0
	_particles.append(p)

func _advance_particles(dt:float) -> void:
	for i in range(_particles.size()-1,-1,-1):
		var p:=_particles[i]
		p.clock+=dt
		if p.clock>=p.life:
			_particles.remove_at(i)
			continue
		var age:=p.clock/p.life
		p.velocity*=exp(-dt*(5.5 if p.flung else 6.4))
		if p.ember:
			p.velocity.x+=sin(p.clock*23+p.k)*196*dt
			p.velocity.y-=dt*85.0
		else:p.velocity.y+=dt*(210.0*age-44.0)
		p.q+=p.velocity*dt
		if p.q.y>p.floor_y-1 and p.velocity.y>0:
			p.q.y=p.floor_y-1
			p.velocity.y*=-.47
			p.velocity.x*=.72

func _sample_sweep(actor,action:String,from:float,to:float,dt:float) -> void:
	var w:Array=WINDOWS[action]
	var first:=maxf(from,w[0])
	var last:=minf(to,w[1])
	if first>=last:return
	_life=w[2]
	_width=w[3]
	var count:=maxi(1,ceili((last-first)*250))
	var initial:=_trail.is_empty()
	for i in range(0 if initial else 1,count+1):
		var f:=lerpf(first,last,float(i)/count)
		var part:=inverse_lerp(from,to,f)
		var sample:=Segment.new()
		sample.q=actor.blade_at(action,f,_dir)
		sample.origin=_last_origin.lerp(actor.position,part)
		sample.t=_clock-dt*(1-part)
		sample.jitter=_rng.randf_range(-1,1)
		sample.length=0.0
		sample.speed=0.0
		if not _trail.is_empty():
			var before:=_trail.back() as Segment
			var v:=sample.q-before.q
			var ds:=v.length()
			if ds<0.18:continue
			sample.length=before.length+ds
			sample.speed=ds/maxf(0.0004,sample.t-before.t)
		_trail.append(sample)

func follow(d,actor,reduce:bool) -> void:
	_enemy=actor.enemy
	var action:String=d.estate if _enemy else d.pstate
	var f:float=d.ep if _enemy else d.phase
	var direction:int=d.ef if _enemy else d.face
	var dt:=float(d.sim_delta) if d.sim_delta>0 else 0.004
	_bright=0.70 if reduce else 1.0
	_clock+=dt
	_advance_particles(dt)
	_tip=actor.position+actor.tip
	_grip=actor.position+actor.grip
	_lit=0 if _enemy else clampf(d.imbue*4,0,1)
	var change:=action!=_last_act or _dir!=direction or _last_phase>f
	_lunge=smoothstep(.31,.394,f)*(1-smoothstep(.402,.46,f))*(1-actor.rebound) if _enemy and action=="thrust" else 0.0
	if change:
		if WINDOWS.has(action) or _dir!=direction:_trail.clear()
		_last_phase=f
		_prev_tip=_tip
		_last_origin=actor.position
		_dir=direction
	var v:=(_tip-_prev_tip)/dt
	_motion=lerpf(_motion,minf(v.length()/1100,1.0),0.45)
	if not _enemy:
		_blur=actor.blade_blur()
		_smear.update(self,actor,d,action,f,direction,dt,change)
	elif WINDOWS.has(action) and d.sim_delta>0 and f>_last_phase:
		_sample_sweep(actor,action,_last_phase,f,dt)
	while not _trail.is_empty() and _clock-_trail[0].t>=_life*1.28:
		_trail.pop_front()
	if change or _lit<=0 or _blur>.26 or action=="dead":_wake.clear()
	if _lit>0 and action!="dead":
		_flame=_lit*(1.0-_blur)
		if _blur<=.26 and d.sim_delta>0:
			if not _wake.is_empty() and _wake[0].distance_to(_tip)>32:_wake.clear()
			_wake.insert(0,_tip)
			if _wake.size()>4:_wake.resize(4)
		_drip+=dt*(23.0+95.0*_motion)*_flame
		while _drip>=1:
			_drip-=1.0
			var u:=1.0-pow(_rng.randf_range(0,.81),1.53)
			var q:=_grip.lerp(_tip,u)
			q+=Vector2(_rng.randf_range(-1,1),_rng.randf_range(-3,1))
			var vel:=v.limit_length(950)*.11+Vector2(_rng.randf_range(-33,20),_rng.randf_range(-82,-29))
			var curl:=_rng.randf()<.25+.145*_motion
			_spark(q,vel,_rng.randf_range(.12,.34),_rng.randf_range(1.76,2.75) if curl else _rng.randf_range(.68,1.52),curl)
	else:_flame=0.0
	if not _enemy:
		actor.coating=_fire
		_fire.follow(self,d)
	_last_phase=f
	_last_act=action
	_prev_tip=_tip
	_last_origin=actor.position
	queue_redraw()

func _light(p:Vector2,w:float,h:float,c:Color) -> void:
	draw_texture_rect(_glow,Rect2(p-Vector2(w,h)*0.5,Vector2(w,h)),false,c)

func _ribbon() -> void:
	var n:=_trail.size()
	if n<3:return
	var length:=_trail[n-1].length-_trail[0].length
	if length<6:return
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var tail:=Color("b7929e")
	var body:=Color("e5ccd0")
	var edge:=Color("fff5ef")
	var fade:=clampf(length/65.0,0,1)*_bright
	var previous_speed:=_trail[1].speed
	var seed:=_clock*35
	# Five cross-sections form an irregular inner seam, translucent body and a
	# narrow incandescent bevel. The bevel hangs in the air after the body fades.
	for i in n:
		var s:=_trail[i]
		var age:=(_clock-s.t)/_life
		var u:=(s.length-_trail[0].length)/length
		var q:=s.q+_last_origin.lerp(s.origin,0.32)
		var radial:=(s.q+Vector2(-_dir*5,32)).normalized()
		var lap:=sin(s.length*0.086-seed*0.69)
		var grit:=sin(s.length*0.217-seed)*0.4+s.jitter*0.6
		previous_speed=lerpf(previous_speed,s.speed,0.15)
		var speed:=clampf(0.64+previous_speed*0.00029,0.74,1.17)
		var life:=1.0-smoothstep(0.27,0.89,age)
		var rim:=(1.0-smoothstep(0.48,1.25,age))*smoothstep(0,0.082,u)
		var front:=1-smoothstep(0.955,1.0,u)*0.68
		var w:=_width*speed*pow(maxf(0.0,sin(PI*u*0.84)),1.28)*front*life*fade
		var opacity:=clampf((1.1+grit*0.13)*life*fade,0,1)
		var molten:=body.lerp(edge,clampf(0.31*lap+grit*0.43+0.18,0,0.85))
		var line:=clampf(1.0+life+grit*0.45,0.7,2.6)
		points.append(q-radial*(w+1.15))
		points.append(q-radial*w*0.90)
		points.append(q-radial*maxf(w*0.4,line))
		points.append(q-radial*line)
		points.append(q+radial*0.36)
		colors.append(Color(tail,0))
		colors.append(Color(tail.lerp(body,0.6),opacity*0.83))
		colors.append(Color(molten,opacity*0.98))
		colors.append(Color(edge,rim*fade*0.96))
		colors.append(Color(edge.lerp(tail,age*0.65),rim*fade))
		if i<n-1:
			for j in 4:
				var k:=i*5+j
				indices.append_array(PackedInt32Array([k,k+1,k+5,k+5,k+1,k+6]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,colors)

# A moving fleck folds once and opens out, then breaks into two ash pixels.
# Its rotation, drift and heat continue after the sword changes direction.
func _ember(s:Spark,u:float,q:Vector2,w:float,c:Color,a:float) -> void:
	var radius:=s.size*(.84+.81*sin(u*PI))*(.72+.15*cos(s.k))
	var start:=s.k+s.spin*s.clock+u*u*1.8
	var length:=1.23+(1.51+.61*sin(s.k))*sin(PI*minf(1,u*1.4))
	var open:=smoothstep(.31,.83,u)
	var prev:=Vector2.ZERO
	for j in 7:
		var f:=j/6.0
		var arm:=Vector2.from_angle(start+length*f)*radius*(1+open*f)
		arm.x*=.63+.16*sin(s.k)
		var p:=(q+arm-s.velocity.limit_length(95)*(.028*f)).round()
		var size:=maxf(1,w-floorf(f*1.8))
		if j==3 and open>.24:continue
		var tint:=Color(c,a*(1-f*.55))
		if j>0 and open<.24:draw_line(prev,p,tint,maxf(1,size-.55))
		draw_rect(Rect2(p,Vector2.ONE*size),tint)
		prev=p
	if u>.34:
		var chip:=(q+Vector2.from_angle(start+length*.8)*radius*1.65).round()
		draw_rect(Rect2(chip,Vector2.ONE),Color(PEAK,a*.79))

func _live_edge() -> void:
	var s:=_flame*_bright
	var v:=(_tip-_grip).normalized()
	for i in 5:
		var p:=_grip.lerp(_tip,0.26+0.17*i)
		_light(p,20,19,Color(ORANGE,.157*s))
	_light(_tip,25,23,Color(GOLD,.22*s))
	var head:=_grip.lerp(_tip,0.22+0.78*fposmod(1.75*_clock,1))
	draw_line(head-v*4,head,Color(PEAK,.78*s),1)
	# A hairline only on the draw and recovery. During the slash the traced
	# blade itself takes over with no detached second stroke.
	for i in range(1,_wake.size()):
		var a:=_wake[i-1]
		var b:=_wake[i]
		var power:=smoothstep(6.0,22,a.distance_to(b))*(1-i*.26)*s*.64
		if power<=.02:continue
		draw_line(a,b,Color(ORANGE,power*.48),2.5)
		draw_line(a,b,Color(PEAK,power*.86),1)

func _draw() -> void:
	if _enemy:
		_ribbon()
		if _lunge>0:
			# The leading edge of a thrust shoots past the grip, then vanishes
			# as soon as it meets the guard.
			var v:=(_tip-_grip).normalized()
			var side:=v.orthogonal()
			var q:=_tip-v*15
			var a:=_lunge*_bright
			var spread:=side*(2+5*_lunge)
			draw_colored_polygon(PackedVector2Array([_tip+v*3,q-spread,_tip-v*34,q+spread]),Color("c3c2d6",.58*a))
			draw_line(_tip+v*3,q+spread,Color("fffef8",a),1.4)
			draw_line(_tip+v,q-spread,Color("ffedf7",a),1)
			draw_line(_tip-v*2,_grip,Color("fffdf6",.8*a),1)
			for i in [-1,1]:
				var arc:=PackedVector2Array()
				for k in 12:
					var t:float=k*PI/11
					arc.append(q+side*i*sin(t)*(10+11*_lunge)+v*cos(t)*4)
				draw_polyline(arc,Color("fffdfd",.87*a),1.1)
	else:_smear.paint(self)
	if _flame>0:_live_edge()
	for spark in _particles:
		var u:=spark.clock/spark.life
		var twinkle:=sin(spark.k+spark.clock*37)
		var a:=(1-smoothstep(.56,1,u))*(.93+.07*twinkle)*_bright
		var c:=SILVER
		if spark.hot:
			c=PEAK.lerp(GOLD,smoothstep(.25,.56,u)).lerp(ORANGE,smoothstep(.48,.78,u)).lerp(SCARLET,smoothstep(.66,1,u))
		var w:=maxf(1,roundf(spark.size*(1-u*.59)))
		var q:=spark.q.round()
		if spark.hot and spark.size>1.62:_light(q,10,10,Color(ORANGE,a*.31))
		if spark.ember:
			_ember(spark,u,q,w,c,a)
		else:
			draw_rect(Rect2(q,Vector2.ONE*w),Color(c,a))
			if spark.velocity.length()>48:
				draw_line(q,q-spark.velocity*.026,Color(c,a*.68),1)
