extends RefCounted
## 每次只画刀尖扫过的部分。踏步的前冲带动热流，收腕后旧刃痕留在世界坐标。
## 挥刀不到 6 个物理帧，在同一条手腕动画上补采样，避免连点变成多边形。
const Path = preload("res://whisper/blade_path.gd")
const STEPS:=104
const PANEL:=[0,1,6,6,1,7]
const PEARL:=Color("fffed2")
const LEMON:=Color("fff5a1")
const AMBER:=Color("ffcb7c")
const PEACH:=Color("f49567")
const ROSE:=Color("c96453")
const SILVER:=Color("d3e4ff")
const STEEL:=Color("8497c6")
var edge:=PackedVector2Array()
var inside:=PackedVector2Array()
var noise:=PackedFloat32Array()
var kind:=""
var hot:=false
var mirror:=Vector2.ONE
var released:=false
var age:=0.0
var strength:=1.0
var clock:=0.0
var previous_phase:=0.0
var previous_root:=Vector2.ZERO
var _seed:=0

func reset() -> void:
	edge.clear()
	inside.clear()
	kind=""
	released=false
	age=0
	clock=0
	_seed=0
	previous_phase=0
	previous_root=Vector2.ZERO

func _begin(action:String,dir:int,flame:bool) -> void:
	kind=action
	mirror=Vector2(dir,1)
	hot=flame
	age=0
	released=false
	edge.clear()
	inside.clear()
	_seed=(_seed+17)%STEPS
	if noise.is_empty():
		for i in STEPS:
			noise.append(fposmod(39.514*sin(i*27.411+.52),1.0))

func _grain(i:int) -> float:
	return noise[(i+_seed)%STEPS]

func _record(fx,actor,u:float) -> void:
	var table:Array=Path.PATHS[kind]
	var start:float=Path.BEGIN[kind]
	var end:=Path.end_phase(kind)
	var progress:=Path.fraction(kind,u)
	var front:=floori(progress*STEPS)
	for i in range(edge.size(),front+1):
		var f:=i/float(STEPS)
		if i==front:f=progress
		var sample:=lerpf(start,end,f)
		var part:=clampf((sample-previous_phase)/maxf(.0001,u-previous_phase),0,1)
		var origin:=previous_root.lerp(actor.position,part)
		# Keep the local sweep round during a forward drive, including the
		# sub-frames generated on this tick.
		if (actor.position.x-previous_root.x)*mirror.x>0:origin.x=actor.position.x
		var tip:Vector2=actor.blade_at(kind,sample,int(mirror.x))
		var blade:=Path.point(table,f,4)-Path.point(table,f,0)
		var p:=origin+tip
		edge.append(p)
		inside.append(blade*mirror)
		if i<1:continue
		# On the fast half-turn, the molten edge casts off larger hooked cinders.
		var r:=_grain(i)
		if r>(.052+.19*f+.35*smoothstep(.75,.89,f) if hot else .036):continue
		var v:=(p-edge[i-1]).normalized()
		var radial:=(p-origin-Vector2(0,-31)).normalized()
		var h:=_grain(i+13)
		var speed:=(66.0+91*h)*(1.45 if f>.77 else 1.0)
		var fling:=v*speed+radial*(24+68*_grain(i+29))
		fx._spark(p+radial*(h*4-2),fling,.132+(.222 if hot else .015)*_grain(i+15),1.08+2.10*h,hot and h>.65,true)
	if front==STEPS:released=true

func _shed(fx,old:float) -> void:
	# When the band opens up the chips take their own trajectories, including
	# those over the shoulder. Never re-emit them during a hit-stop.
	if not hot:return
	for i in range(2,edge.size()-1,2):
		var f:=i/float(STEPS)
		var r:=_grain(i+7)
		if r>.24+.67*f or inside[i].length()<3:continue
		var time:=_dissolve(f)+.022*(_grain(i+2)-.5)
		if old>=time or time>age:continue
		var v:=(edge[i+1]-edge[i-1]).normalized()
		var pos:=edge[i]+inside[i]*_grain(i+32)
		var fling:=v*(35+118*r)-inside[i].normalized()*(19+52*_grain(i+14))
		fx._spark(pos,fling,.125+.152*r,1.45+1.94*_grain(i+5),r>.46,true)

func update(fx,actor,d,action:String,u:float,dir:int,dt:float,changed:bool) -> void:
	strength=fx._bright
	var real_dt:=clampf(d.elapsed-clock,0,1.0/30.0)
	clock=d.elapsed
	if changed:
		previous_root=actor.position
		previous_phase=0
		if not released and not edge.is_empty():
			released=true
			age=.087
	if Path.PATHS.has(action) and u>=Path.BEGIN[action] and (changed or previous_phase<Path.BEGIN[action]):
		_begin(action,dir,fx._lit>0)
	if not kind.is_empty():
		# Carry the ribbon with the air pushed by the step. The emitted
		# particles never inherit this translation after leaving the edge.
		if action==kind and not changed and age<.145:
			var step:Vector2=actor.position-previous_root
			var drift:=maxf(0,step.x*mirror.x)*(1.0-smoothstep(.012,.145,age))
			if drift>0:
				for i in edge.size():edge[i].x+=drift*mirror.x
		if released:
			# Only the heavy contact holds the full silhouette. Otherwise the
			# first half of the trail can disappear while the hand is still.
			var old:=age
			var freeze:bool=d.sim_delta<=0 and d.cut_melee and d.cut_index>=2
			if d.sim_delta<=0 and d.death_age>=0:freeze=age>.08
			age+=dt*.56 if freeze else real_dt
			_shed(fx,old)
			if age>.34:
				kind=""
				edge.clear()
				inside.clear()
		elif action==kind:
			_record(fx,actor,u)
	previous_phase=u
	previous_root=actor.position

# Local times at which the flame comes away from the polished edge.
func _dissolve(f:float) -> float:
	match kind:
		"slash1":return .075+.055*smoothstep(.46,.87,f)
		"slash2":return .044+.087*smoothstep(.50,.82,f)
		"slash3":return .060+.016*smoothstep(.22,.82,f)
		_:return .098+.026*(1.0-f)

func _rim_time(f:float) -> float:
	match kind:
		"slash1":return .084+.06*smoothstep(.47,.85,f)
		"slash2":return .067+.134*smoothstep(.29,.86,f)+.029*sin(f*22)
		"slash3":return .081+.012*sin(11*f)
		_:return .185+.053*cos(14*f)+.023*f

func paint(canvas) -> void:
	var n:=edge.size()
	if n<3 or age>.29:return
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var glow:=AMBER if hot else SILVER
	var rim:=PEARL if hot else Color("f8fcff")
	var full:=STEPS==n-1
	var chips:=PackedInt32Array()
	for i in n:
		var f:=i/float(STEPS)
		var r:=_grain(i)
		var h:=_grain(i+13)
		var tuft:=sin(f*49+age*29)*.52+sin(f*127-age*21)*.25+r*.44-.22
		var heat:=smoothstep(.67,.91,f) if kind!="slash2" else smoothstep(.42,.86,f)
		var life:=1-smoothstep(-.021,.026,age-_dissolve(f)+.013*tuft)
		var polish:=1-smoothstep(-.012,.020,age-_rim_time(f)+.039*tuft)
		var head:=smoothstep(.69,.86,f) if kind!="slash2" else smoothstep(.75,.98,f)*.56
		var hot_end:=head*life if hot else .0
		var v:=inside[i].normalized()
		var taper:=1.0 if full else .4+.6*smoothstep(0,4,n-1-i)
		var alpha:=strength*smoothstep(0,.037,f)
		var distort:=tuft*(.47+1.5*hot_end)*life
		var drift:=maxf(0.0,age-.057)*(9+12*h)
		var q:=edge[i]+v*(distort*(.24+.76*heat)-drift)
		var width:=inside[i].length()*(1.0 if hot else .72)*taper
		width*=life*(1+tuft*.085+hot_end*r*.095)
		var cell:=_grain(4*floori(i*.25)+2)
		var facet:=clampf(.4+.44*sin(f*32+.38)+.18*sin(f*67+age*21)+.32*(cell-.5),0,1)
		var base:=ROSE.lerp(PEACH,.44+.56*facet) if hot else STEEL
		var cream:=glow.lerp(rim,.44+.38*facet)
		var tint:=base.lerp(cream,clampf(.61*facet*facet+.82*hot_end,0,.98))
		# Break the inner face of a dying crescent into moving islands.
		var holes:=smoothstep(.47,.93,tuft+.25)*(1-smoothstep(.46,.99,life))
		life*=1-holes*.95
		if hot and kind in ["counter","enchant"] and f<.58:
			tint=tint.lerp(LEMON,.72*smoothstep(.25,.43,f))
		var a:=alpha*life
		var glint:=alpha*maxf(.80*life,polish)
		var line:=minf(inside[i].length()*.62+.21,(.81+.53*h+1.04*heat)*(.56+.44*polish))
		if kind in ["counter","enchant"] and f>.28 and f<.56:
			line+=2.4*polish*smoothstep(.28,.47,f)
		var bevel:=minf(width*.62,line+.84*life)
		var band:=clampf(.51+.20*sin(f*37+age*12)+tuft*.1,.32,.85)
		var spread:=maxf(width,line)
		points.append(q+v*(spread+maxf(0,distort)+.8))
		points.append(q+v*spread*.95)
		var tangent:=(edge[mini(i+1,n-1)]-edge[maxi(0,i-1)]).normalized()
		points.append(q+v*maxf(bevel,width*band)-tangent*minf(3.6,width*.16)*(.38+.52*cell))
		points.append(q+v*maxf(bevel,line))
		points.append(q)
		points.append(q-v*(.38+.44*hot_end))
		colors.append(Color(base,0))
		colors.append(Color(base.lerp(rim,.12+.64*hot_end+.15*cell),a*.89))
		colors.append(Color(tint,a*.99))
		colors.append(Color(tint.lerp(cream,.19+.32*facet),a*.97))
		colors.append(Color(cream.lerp(rim,life*.52),glint))
		colors.append(Color(glow.lerp(rim,.55),glint*.88))
		if i<n-1:
			for j in 5:
				var at:=i*6+j
				for idx in PANEL:indices.append(at+idx)
		if hot and width>3:
			if i%6==0:canvas._light(q+v*width*.43,width*1.6+12,width*1.2+14,Color("ff8825",a*.112))
			if i>0 and i<n-1:chips.append(i)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors)
	# Highlight the current blade segment while it is cutting, never past it.
	if not full and not released:
		var q:=edge[n-1]
		var start:Vector2=canvas._grip.lerp(q,.26)
		canvas.draw_line(start.lerp(q,.52),q,Color(glow,.76*strength),2.5)
		canvas.draw_line(start,q,Color(rim,.90*strength),1.25)
	for i in chips:
		var f:=i/float(STEPS)
		var r:=_grain(i)
		var h:=_grain(i+11)
		var q:=points[i*6+4]
		var lane:=points[i*6+1]-q
		var v:=(edge[i+1]-edge[i-1]).normalized()
		var w:=lane.normalized()
		var a:=colors[i*6+2].a
		var gleam:=LEMON.lerp(PEARL,h)
		# Small flat glints running along the metal and angular tongues of flame.
		if r<.31:
			var p:=q+lane*(.16+.66*h)
			var len_v:=v*(1.0+h*3)
			canvas.draw_colored_polygon(PackedVector2Array([p-len_v,p+w*(.6+1.6*h),p+len_v*.53,p-w]),Color(gleam,a*.86))
		if r>.82 and f>.43:
			var ember:=(q+lane*(.32+.42*h)).round()
			var drift:=v*(2+h*4)
			canvas.draw_line(ember,ember+drift,Color(AMBER,a*.96),3.3)
			canvas.draw_line(ember+w,ember+drift*.73,Color(PEARL,a*.92),1.45)
		if _grain(i+51)<.21 and f>.32:
			var along:=v*(1+5*h)
			var across:=lane*(.09+.37*r)
			canvas.draw_colored_polygon(PackedVector2Array([q-along,q-w*r*2,q+along*1.3+across*.3,q+across]),Color(PEARL,a*(.40+.46*h)))
		if f<.75 or h>.75:continue
		var tip:=(q+v*(2+9*r)-w*(h*16-4)).round()
		var size:=1+floorf(r*3.4)
		canvas.draw_rect(Rect2(tip,Vector2(size+1,size)),Color(PEARL,a))
		canvas.draw_line(tip,tip-v*(2+h*6),Color(gleam,a*.93),1.3+2*r)
