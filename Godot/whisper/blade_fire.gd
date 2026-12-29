extends RefCounted
## 附魔时的刃火，与刀处于同一绘制层。刃面上游动的热斑把相邻的火舌连起来。
## 每一簇焰先贴刃、再受挥刀的气流拉长、最后断根。断根后在世界中继续上升。
const SIZE:=128
const GOLD:=Color("ffb436")
const PALETTE:=[
	Color("b6291d51"),Color("d746209c"),Color("fa762ac9"),
	Color("ffa637ec"),Color("ffd54ffd"),Color("ffea72"),
	Color("fff4a9"),Color("fffbc8"),Color("ffffe4")]
class Tongue:
	var u:float
	var age:=0.0
	var life:float
	var height:float
	var width:float
	var curl:float
	var phase:float
	var bend:float
	var base:Vector2
	var crest:Vector2
	var flow:Vector2
	var free:=false

var _field:=PackedFloat32Array()
var _used:=PackedInt32Array()
var _image:Image
var _tex:ImageTexture
var _origin:=Vector2.ZERO
var _blades:Array[Tongue]=[]
var _rng:=RandomNumberGenerator.new()
var _air:=FastNoiseLite.new()
var _timer:=0.0
var _clock:=0.0
var _elapsed:=0.0
var _count:=0
var _ignited:=-1
var _lit_age:=0.0
var _lag_hand:=Vector2.ZERO
var _lag_tip:=Vector2.ZERO
var _start:=Vector2.ZERO
var _end:=Vector2.ZERO
var _side:=1
var _strength:=0.0
var _surge:=0.0
var _stroke:=0.0
var _pulse:=0.0
var _front:=0.0
var _fresh:=false
var _active:=false

func reset() -> void:
	_blades.clear()
	_count=0
	_timer=0
	_clock=0
	_elapsed=0
	_ignited=-1
	_active=false
	_strength=0
	_rng.seed=16301

func _make_surface() -> void:
	_field.resize(SIZE*SIZE)
	_air.noise_type=FastNoiseLite.TYPE_SIMPLEX
	_air.frequency=.20
	_air.fractal_octaves=2
	_air.seed=4801
	_image=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	_tex=ImageTexture.create_from_image(_image)

# Each moving source contributes a rounded island of heat, quantised only once
# at the end. The overlapping lobes therefore share one silhouette and outline.
func _dab(world:Vector2,r:float,power:float) -> void:
	if power<=.075 or r<.42:return
	var q:=world-_origin
	var inv:=power/(r*r)
	for y in range(maxi(0,ceili(q.y-r)),mini(SIZE,floori(q.y+r)+1)):
		var a:=power-(y-q.y)*(y-q.y)*inv
		var off:=y*SIZE
		for x in range(maxi(0,ceili(q.x-r)),mini(SIZE,floori(q.x+r)+1)):
			var k:=off+x
			var h:=a-(x-q.x)*(x-q.x)*inv
			if h<=.075 or h<=_field[k]:continue
			if _field[k]==0:_used.append(k)
			_field[k]=h

func _bake() -> void:
	_image.fill(Color.TRANSPARENT)
	var scroll:=_origin-_start+Vector2(2*sin(6*_clock),44*_clock)
	var axis:=(_end-_start).normalized()
	var normal:=axis.orthogonal()
	for i in _used:
		var x:=i%SIZE
		var y:=floori(float(i)/SIZE)
		var dist:=absf((Vector2(x,y)+_origin-_start).dot(normal))
		# Heat ripples through a moving field. Higher up, the thin strands
		# split first, instead of a whole tongue fading out in unison.
		var free:=smoothstep(1.2,8.0,dist)
		var noise:=_air.get_noise_2d(x+scroll.x,y+scroll.y)
		var heat:=_field[i]*(.885+noise*(.43+.33*free))+noise*(.09+.13*free)
		var band:=mini(floori((heat-.075)*10.75),8)
		if band>=0:_image.set_pixel(x,y,PALETTE[band])
		_field[i]=0
	_used.clear()
	_tex.update(_image)

func _spawn(flash:bool=false) -> void:
	var p:=Tongue.new()
	_count+=1
	# Each crest feeds a cluster, with space between groups and a livelier tip.
	var along:=fposmod(.618034*_count+.084*_clock,1.0)
	p.u=.24+.74*along
	if _count%4==0:p.u=_rng.randf_range(.87,1.0)
	p.phase=_rng.randf_range(0,TAU)
	p.life=_rng.randf_range(.23,.41)
	p.height=_rng.randf_range(6.4,13.3)*(1.13 if p.u>.78 else 1.0)
	p.width=_rng.randf_range(2.18,3.57)
	p.curl=_rng.randf_range(2.15,4.0) if _rng.randf()<.6 else 0.0
	p.bend=-1 if _rng.randf()<.5 else 1
	if flash:
		p.height*=1.24
		p.width*=1.13
		p.age=p.life*_rng.randf_range(.03,.33)
	p.base=_start.lerp(_end,p.u)
	p.crest=p.base
	_blades.append(p)

func _surface() -> void:
	var v:=(_end-_start).normalized()
	var upper:=v.orthogonal()*v.x+Vector2(_side*(1-v.x*v.x),0)
	for i in 34:
		var s:=i/33.0
		if _fresh and s>_front:break
		var q:=_start.lerp(_end,.181+.819*s)
		var f:=s*9.3+_clock*13.1
		var heat:=clampf(.49+.29*sin(f+sin(2.9*s-_clock*6.2))+.23*sin(18*s-_clock*11.8)+.12*sin(34*s+_clock*17.3),0,1)
		var flicker:=.5+.5*sin(f*2.4+sin(_clock*9.0))
		var r:=1.65+heat*1.48+flicker*.48+_surge*.94
		var head:=1-smoothstep(.91,1,s)
		var blade:=q+upper*(.75+.66*flicker)*head
		var hot:=.28+.58*heat+.21*_surge
		_dab(blade,r*(.67+.33*head),hot)
		if heat>.44:
			var flow:=_lag_hand.lerp(_lag_tip,.18+.82*s)-q
			var tongue:=upper*(1+heat*2.35)+flow.limit_length(14)*.24
			_dab(blade+tongue*heat,r*.83,hot*.86)
	# Ignition runs from the guard to the tip before the heat settles.
	if _front<1:
		var q:=_start.lerp(_end,.18+_front*.82)
		for i in 5:_dab(q-v*i,2.4+_front*1.6,1.05-.06*i)
	else:
		_dab(_end-v*.65,1.3+1.93*_pulse,.53+.39*_pulse)

func _tongue(p:Tongue,dt:float) -> void:
	var u:=p.age/p.life
	var s:=clampf(p.u+(.48-u)*.084+sin(p.phase+u*6.0)*.038,.21,1)
	if not p.free:
		var anchor:=_start.lerp(_end,s)
		var stream:=(_lag_hand.lerp(_lag_tip,s)-anchor).limit_length(19)
		if u>.54 or _stroke>.55 or p.base.distance_to(anchor)>16:
			p.free=true
		else:
			p.base=anchor
			p.flow=stream
	else:
		p.base+=Vector2(17*cos(p.phase+u*4)*_side,-36)*dt
		p.flow*=exp(-3.5*dt)
	var rise:=smoothstep(.01,.61,u)
	var pinch:=smoothstep(.41,.80,u)
	var lean:=p.bend*(1.4+sin(4*u+p.phase)*2.2)
	var lateral:=p.flow*.63+Vector2(_side*lean,-p.height*(.21+.79*rise))
	var sway:=Vector2(_side,0)
	# Near-vertical guards need visible flame on the exposed side of the sword.
	lateral.x+=_side*(1-absf((_end-_start).normalized().x))*4.5*rise
	if absf(lateral.y)<2 and lateral.length()<4:lateral.y=-3
	var pinch_at:=pinch*.84
	var fold:=p.curl*(.32+.68*rise)
	var wave:=p.phase+u*6.2
	var radius:=p.width*(.69+.36*sin(PI*u))*(1+.27*_surge)
	var energy:=smoothstep(0,.18,u)*(1-smoothstep(.62,1,u))
	if _fresh:energy*=smoothstep(s-.10,s+.06,_front)
	for j in 17:
		var f:=j/16.0
		if f<pinch_at:continue
		var k:=minf(1,f/.71) if fold>0 else f
		var q:=p.base+lateral*k
		q+=sway*(sin(k*5.75-wave)+sin(wave))*k*(1.2+rise)
		if f>.71 and fold>0:
			# Turn the end back on itself, leaving a hole in the centre of a curl.
			var angle:=(f-.71)/.29*(1.3+3.32*rise)
			q+=Vector2(_side*p.bend*(1-cos(angle)),-sin(angle))*fold
		var taper:=1-.70*f
		var neck:=1-.32*sin(smoothstep(.19,.64,k)*PI)
		var w:=radius*taper*neck+.49+.4*sin(PI*f+u*3)*rise
		var a:=energy*(.89-.41*f+.16*sin(k*4-wave)+.19*pinch)
		_dab(q,maxf(.88,w),a)
		if j==12:p.crest=q
	# A single hot grain detaches ahead of the darker outer curl.
	if u>.45 and u<.91:
		var chip:=p.base+lateral+Vector2(_side*p.bend*(fold*2+1),-u*8)
		_dab(chip,1.4-u*.47,energy*.89)

# 进入高速挥砍时，焰尖从上一帧所在的位置甩出。火星继承部分速度，
# 其余焰光由刀尖扫过的弧面接手，避免收刀时闪回到已经走过的位置。
func _fling(fx) -> void:
	var velocity:=(_end-_lag_tip).limit_length(36)*3.65
	for p in _blades:
		if p.age<.057 or p.age>.85*p.life:continue
		var speed:=velocity*p.u+Vector2(24*cos(p.phase),-38-24*p.u)
		fx._spark(p.crest,speed,.15+.095*p.u,1.35+.86*p.u,p.curl>0,true)
	_blades.clear()
	_timer=0

func follow(fx,d) -> void:
	var dt:=clampf(d.elapsed-_elapsed,0,1.0/30)
	_elapsed=d.elapsed
	_strength=fx._flame*fx._bright
	var was:=_active
	_active=fx._lit>0 and d.pstate!="dead"
	if not _active:
		_blades.clear()
		return
	_start=fx._grip
	_end=fx._tip
	if was and _stroke<.48 and fx._blur>=.48:_fling(fx)
	_stroke=fx._blur
	if not was or _side!=d.face or _lag_tip.distance_to(_end)>100:
		_lag_hand=_start
		_lag_tip=_end
	_side=d.face
	if not was or _ignited!=d.parries:
		_fresh=not was
		_ignited=d.parries
		_lit_age=0
		_timer=0
		for i in 4:_spawn(true)
	_lit_age+=dt
	_front=smoothstep(.022,.171,_lit_age)
	# Freeze the cut, but keep heat rising slowly off the flat of the blade.
	var step:=dt*(.46 if d.sim_delta<=0 else 1.0)
	_clock+=step
	_surge=smoothstep(.025,.134,_lit_age)*(1-smoothstep(.22,.56,_lit_age))
	_pulse=clampf(.45+.35*sin(13*_clock)+.26*sin(27.1*_clock+1.7)+_surge*.38,0,1)
	var follow_weight:=1-exp(-step*17)
	_lag_hand=_lag_hand.lerp(_start,follow_weight)
	_lag_tip=_lag_tip.lerp(_end,follow_weight)
	if _stroke<.44:
		_timer-=step
		if _timer<=0:
			_spawn(_surge>.57)
			_timer=_rng.randf_range(.037,.064)/(1.0+_surge*.8)
	if _strength<=.04:return
	if not _image:_make_surface()
	_origin=((_start+_end)*.5).floor()-Vector2(SIZE/2,SIZE/2)
	_surface()
	for i in range(_blades.size()-1,-1,-1):
		var p:=_blades[i]
		p.age+=step
		if p.age>=p.life or p.base.distance_to(_start)>79:
			_blades.remove_at(i)
			continue
		_tongue(p,step)
	_bake()

func paint(body) -> void:
	if not _active or _strength<=.04 or not _tex:return
	body.draw_set_transform_matrix(Transform2D.IDENTITY)
	var mid:Vector2=_start.lerp(_end,.60)-body.position
	var to:Vector2=_end-body.position
	var c:=.13+.10*_pulse+.20*_surge
	body.draw_texture_rect(body._glow,Rect2(mid-Vector2(21,20),Vector2(42,40)),false,Color("ff6b16",c*_strength))
	body.draw_texture_rect(body._glow,Rect2(to-Vector2(17,17),Vector2(34,34)),false,Color(GOLD,(c+.12)*_strength))
	body.draw_texture(_tex,_origin-body.position,Color(Color.WHITE,_strength))
	# Keep a hairline of tempered steel visible through the bright crests.
	var v:=(_end-_start).normalized()
	var at:Vector2=_start-body.position
	var corner:=at.lerp(to,.83)
	body.draw_line(at.lerp(to,.23)-v.orthogonal(),corner,Color("fff3ca",.72*_strength),1)
	body.draw_line(corner,to+v.orthogonal()*1.5,Color("ffffdf",.88*_strength),1)
