extends Node2D
const Clash = preload("res://whisper/clash_light.gd")
const Duel = preload("res://whisper/duel.gd")
const GOLD = Color("ffc555")
const LEMON = Color("fff9b0")
const HOT = Color("ff8a28")
const MIST = Color("95eedd")
const ICE = Color("e9ffff")
var d:Duel
var reduced := false
var events:Array = []
var spear:Vector2
var wave_origin:=Vector2.ZERO
var glow:Texture2D
var _indices:=PackedInt32Array([0,1,2,2,1,3])

func _ready() -> void:
	var img:=Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var dist:=Vector2(x-47.5,y-47.5).length()/48.0
			img.set_pixel(x,y,Color(1,1,1,pow(maxf(0,1-dist),2.35)))
	glow=ImageTexture.create_from_image(img)

func bind(model:Duel) -> void:
	events.clear()
	d=model
	wave_origin=d.shock
	d.effect.connect(burst)

func burst(kind:String, at:Vector2, direction:int, power:float) -> void:
	var style:=kind
	if kind=="block":
		if d.pstate in Duel.ATTACKS:style=d.pstate
		elif d.estate in Duel.MOVES:style=d.estate
	elif kind=="perfect" and absf(d.p.x-d.e.x)>108:style="bolt"
	# Perfect guard switches the hunter to hurt on the same tick. Save the
	# attack here so that a checked thrust can finish its recoil during hit-stop.
	events.append([kind,at,direction,power,d.elapsed,d.time,style,d.imbue>0,d.estate,Vector2.ZERO])

func update_fx(enemy,hero) -> void:
	if d.estate=="thrust" and d.pstate!="dodge" and d.invulnerable<=0:
		enemy.chamber_thrust(hero.position)
	# Reference the actual point of contact from the first frame of the wave.
	# Later motion of either blade must not drag its centre across the forest.
	if d.ripple>=.42:wave_origin=d.shock
	for item in events:
		if item[0] not in ["block","perfect"]:continue
		var age:float=d.elapsed-item[4]
		if age>.25:continue
		if item[8]=="thrust" and item[6] in ["perfect","thrust"] and d.pstate=="parry" and d.estate in ["thrust","hurt"]:
			var perfect:bool=item[6]=="perfect"
			var brace:Vector2=hero.position+hero.grip.lerp(hero.tip,.43)
			var release:=smoothstep(.167,.25,age) if perfect else smoothstep(.072,.145,age)
			enemy.catch_blade(brace,1-release,3+4*(1-smoothstep(0,.069,age)))
		if item[6]=="slash3" and d.pstate=="slash3" and d.estate=="guard":
			hero.catch_blade(item[1],smoothstep(0,.033,age)*(1-smoothstep(.058,.163,age)))
		if age>0:continue
		# Sample the contact once after the new guard pose has been drawn.
		# Outgoing slashes strike the shaft behind the hunter's front fist.
		var outgoing:bool=item[6].begins_with("slash")
		var actor=enemy if outgoing else hero
		var axis:Vector2=(actor.tip-actor.grip).normalized()
		item[9]=axis
		var launches_wave:bool=d.ripple>=.42 and d.shock.is_equal_approx(item[1])
		var hand:Vector2=actor.position+actor.grip
		var along:=clampf(axis.dot(item[1]-hand),-40.0 if outgoing else 5.0,37.0)
		item[1]=hand+axis*along
		if not outgoing and item[8] in Duel.MOVES and item[6]!="bolt":
			var crossing=Geometry2D.segment_intersects_segment(hand,hand+actor.tip-actor.grip,enemy.position+enemy.grip,enemy.position+enemy.tip)
			if crossing is Vector2:item[1]=crossing
		if launches_wave:wave_origin=item[1]
	spear=enemy.position+enemy.tip
	while events.size()>0 and d.elapsed-events[0][4]>1.2: events.pop_front()
	queue_redraw()

func _light(q:Vector2,w:float,h:float,c:Color) -> void:
	draw_texture_rect(glow,Rect2(q-Vector2(w,h)*0.5,Vector2(w,h)),false,c)

func _star(p:Vector2,l:float,c:Color,angle:=0.0) -> void:
	if l<1: return
	var ray:=Vector2.from_angle(angle)
	var ortho:=ray.orthogonal()
	var w:=clampf(l*0.11,1,4)
	for i in 2:
		draw_colored_polygon(PackedVector2Array([p-ray*l,p+ortho*w,p+ray*l,p-ortho*w]),c)
		ray=ortho
		ortho=ray.orthogonal()
		l*=0.73

func _draw() -> void:
	if not d: return
	if d.wave_speed!=0:
		var dir:=int(signf(d.wave_speed))
		var q:=d.return_wave-Vector2(dir*24,0)
		var fire:=d.imbue>0
		_crescent(q,dir,Vector2(29,46),-1.54,1.54,12,1,HOT if fire else MIST,LEMON if fire else ICE)
		_light(d.return_wave,97,81,Color("ffa32d80") if fire else Color(MIST,0.50))
		for i in 25:
			var v:=fposmod(4.0*d.time+0.41*i,1.0)
			var spark:=q+Vector2((18-89*v)*dir,37*sin(i*2.4))
			draw_line(spark,spark-Vector2(9*dir,0),Color(GOLD if fire else ICE,1-v),1)
	if d.bolt_speed!=0:
		var p:=d.bolt
		var dir:=-signf(d.bolt_speed)
		_light(p,46,20,Color("ffcb4ea3"))
		_star(p,6,LEMON)
		for i in 19:
			var a:=1.0-i/19.0
			var x:=p+Vector2(dir*i*4.1,cos(d.time*43+i*2.2)*i*0.31)
			draw_rect(Rect2(x,Vector2(1+i%3,2)),Color(LEMON,a))
		draw_line(p,p+Vector2(dir*25,0),LEMON,1.5)
	if d.glint>0 and d.estate in ["thrust","chop","sweep","shoot"]:
		_light(spear,58,52,Color(HOT,d.glint*0.86))
		_star(spear,16*d.glint,LEMON,0.18)
	for item in events:
		var kind:String=item[0]
		var at:Vector2=item[1]
		var dir:int=item[2]
		var power:float=item[3]
		var age:float=d.elapsed-item[4]
		var t:float=(d.time-item[5])*0.72+age*0.28
		if t>0.83: continue
		match kind:
			"break":
				# Guard break often coincides with a counter. Clear the line of
				# contact so the blade and the torso remain visible under it.
				Clash.draw(self,at+Vector2(0,-9),dir,.55*power,t,age,kind,.75)
			"block","perfect":
				Clash.draw(self,at,dir,power,t,age,item[6],fposmod(item[4]*3.1,1.0),item[9])
			"bless":
				_bless(at,age)
			"evade":
				_evade(at,dir,age)
			"cut","hurt","finish":
				_slash(at,dir,power,t,kind,item[7])
			"dust":
				_dust(at,dir,t,power)
			"counter":
				_light(at,245,22,Color(GOLD if item[7] else MIST,(.23 if reduced else .64)*(1-smoothstep(0,0.2,t))))

func _evade(at:Vector2,dir:int,age:float) -> void:
	if age>=0.30: return
	var u:=age/0.30
	var alpha:=(1-smoothstep(0.04,0.30,age))*(0.46 if reduced else 1.0)
	_light(at,154,52,Color(MIST,alpha*0.7))
	_star(at,18*alpha,Color(ICE,alpha),-0.20*dir)
	for i in 9:
		var y:=sin(i*2.4)*22
		var tip:=at+Vector2(dir*(20-48*u+sin(i*4.3)*18),y*(0.65+u))
		var tail:=tip-Vector2(dir*(10+23*alpha+i%4*5),-y*0.24)
		draw_line(tip,tail,Color(ICE if i%3==0 else MIST,alpha*0.84),1)
		if i%3==0: _star(tail,4*alpha,Color(ICE,alpha))

# Each ribbon follows an elliptical sweep, tapered at both ends with a hot outer edge.
func _crescent(center:Vector2, dir:int, size:Vector2, start:float, end:float, thick:float, alpha:float, warm:Color, edge:Color) -> void:
	if alpha<=0 or absf(end-start)<0.075: return
	var outer:=PackedVector2Array()
	var inner:=PackedVector2Array()
	var pts:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var n:=54
	for i in n+1:
		var u:=i/float(n)
		var v:=Vector2.from_angle(lerpf(start,end,u))*Vector2(dir,1)
		var w:=pow(sin(PI*u) if i<n else 0.0,0.72)*thick*(0.34+u)
		var q:=center+v*size
		outer.append(q)
		inner.append(q-v*w)
		pts.append(q)
		pts.append(q-v*w)
		colors.append(Color(edge,alpha*(0.32+0.68*u)))
		colors.append(Color(warm,alpha*u*0.83))
		if i<n:
			for idx in _indices: indices.append(i*2+idx)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,pts,colors)
	draw_polyline(outer,Color(edge,alpha*0.97),1.8)
	draw_polyline(inner,Color(warm,alpha*0.69),1.0)

func _bless(at:Vector2,t:float) -> void:
	if t>0.62: return
	for i in 29:
		var a:=i*2.4-5*t
		var p:=at+Vector2.from_angle(a)*(23+fmod(i*12.5,22.0))+Vector2(0,-25*t)
		draw_rect(Rect2(p,Vector2(1+i%3,1+i%2)),Color(GOLD,1-t/0.62))
		_light(p,13,13,Color(HOT,(1-t/0.62)*0.45))

# Each thick streak has an angular offset, reach, and width. The same shape
# is reflected for a left-facing cut, even if the attacker turns mid-splash.
const STREAKS := [
	Vector3(0.0,47,4.2),Vector3(-0.22,34,5.8),Vector3(0.22,58,3.4),
	Vector3(-0.50,27,3.4),Vector3(0.65,42,3.2),Vector3(0.08,32,6.6)
]
func _slash(pos:Vector2,dir:int,size:float,t:float,kind:String,lit:bool) -> void:
	# A fatal blow already has its own cut. Fire and the falling body take over.
	if kind=="finish" or t>=0.56: return
	var heavy:=size>=1.4
	var counter:=size>=1.75
	var overhead:=not heavy and size>1.06
	var angle:=-0.04 if counter else (0.76 if heavy else (1.06 if overhead else -0.47))
	var blade:=Vector2.from_angle(angle)*Vector2(dir,1)
	var fire:=kind=="cut" and lit
	var hit:=pos+blade*(smoothstep(0,0.032,t)*5.0)
	var strength:=(1.16 if heavy else 1.0) if kind=="cut" else 0.76
	var spray:=Vector2(-0.33,-1.0) if overhead else Vector2(-0.56,-0.92)
	var first_contact:=.026*(1-smoothstep(0,.12,t)) if kind=="cut" else 0.0
	_spray(hit,spray,dir,strength,t+first_contact,false)
	# The blade compresses into the target during hit-stop. The second spray
	# only clears the far side when the actors start moving again.
	if heavy:
		var exit_dir:=Vector2(1,-0.16) if counter else Vector2(0.94,0.44)
		_spray(hit+blade*13,exit_dir,dir,0.92,t-0.055,true)
	if t>=0.15: return
	# A sword passing through cloth gets one fine score, distinct from the
	# radial shower when two blades lock. Let the cut open before it glints.
	var flash:=(1.0-smoothstep(.064,.143,t))*(.42 if reduced else 1.0)
	var glint:=LEMON if fire else ICE
	var glimmer:=smoothstep(.003,.036,t)
	var release:=smoothstep(.052,.135,t)
	var tip:=hit+blade*((13+glimmer*(47 if counter else 30))*strength)
	var tail:=hit-blade*((5+glimmer*29)*(1-release))
	var edge:=blade.orthogonal()
	var center:=hit+blade*(2+release*18)
	var w:=(.65+1.33*glimmer)*(1-release*.82)*strength
	_light(hit,45*strength,33,Color(HOT if fire else MIST,.34*flash))
	draw_colored_polygon(PackedVector2Array([tail,center-edge*w,tip,center+edge*w]),Color(glint,flash*.80))
	draw_line(tail,tip,Color(Color.WHITE,flash),1.0)
	for i in 3:
		var q:=hit+edge*(i-1)*7
		var r:=q+blade*(10+10*i)*glimmer
		draw_line(r,r+blade*(3+i),Color(glint,flash*(.74-.14*i)),1)
	if glimmer>.48:
		draw_line(tip+blade*3,tip+blade*8,Color(glint,flash),1)

func _spray(origin:Vector2,vector:Vector2,dir:int,force:float,t:float,secondary:bool) -> void:
	if t<0 or t>=0.49: return
	var drag:=1.0-exp(-t*10.5)
	var bias:=1.46 if secondary else 0.0
	var mirror:=Vector2(dir,1)
	var count:=14 if secondary else 20
	if reduced: count-=6
	for i in count:
		var key:=float(i)+bias
		var life:=0.22+fposmod(key*0.113,0.24)
		var u:=t/life
		if u>=1: continue
		var wide:=i<STREAKS.size()
		var turn:=sin(key*2.4)*0.82
		var reach:=21.0+fposmod(key*15.63,44.0)
		if wide:
			turn=STREAKS[i].x
			reach=STREAKS[i].y
		var v:=vector.rotated(turn)*mirror
		reach*=force
		var p:=origin+v*(3+reach*drag)+Vector2(0,t*t*306)
		if p.y>Duel.GROUND-1: continue
		var alpha:=(1.0-smoothstep(0.41,1.0,u))*(0.8 if reduced else 1.0)
		var c:=Color(Color("aa121e") if i%3 else Color("6d0915"),alpha)
		if wide:
			# The broad streaks develop a ragged edge, then fracture into separate chips.
			var span:=minf(5.0+reach*drag,23.0)*(1.0-smoothstep(0.24,0.82,u))
			if span<2: continue
			var n:Vector2=v.orthogonal()*STREAKS[i].z*(1-u)*force
			var tail:=p-v*span
			var joint:=p-v*span*0.36
			draw_colored_polygon(PackedVector2Array([p,joint+n,joint+n*0.55-v*span*0.12,
				tail+v*span*0.24+n*0.72,tail,tail+v*span*0.35-n*0.94,joint-n*0.53]),c)
			draw_line(tail+v*2,joint-n*0.52,Color(Color("600c15"),alpha),2)
			draw_rect(Rect2((joint+n*1.42).round(),Vector2(2,3)),c)
		else:
			var tail:=p-v*(1-u)*float(3+i%7)-Vector2(0,7*u*u)
			draw_line(tail.round(),p.round(),c,1.0+i%3)
			if i%3==1:
				draw_rect(Rect2(p.round(),Vector2(3,2)),c)

func _dust(pos:Vector2,dir:int,t:float,size:float) -> void:
	if t>=0.37: return
	var u:=t/0.37
	for i in 10:
		var p:=pos+Vector2(dir*(4+i*3.5*u),-(i%5+1)*3*sin(PI*u))*size
		draw_rect(Rect2(p,Vector2(2+i%4,2)),Color(Color("d2cf99") if i%2 else Color("75994b"),0.75*(1-u)))
