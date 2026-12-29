extends Node2D
## Feet-relative puppet. The simulation owns the clock, including pauses.
## tip and grip already include mirroring, so effects don't need to know the rig.
const Stances = preload("res://whisper/stances.gd")
const BladePath = preload("res://whisper/blade_path.gd")
const GoldenArt = preload("res://whisper/golden_art.gd")
const HunterArt = preload("res://whisper/hunter_art.gd")
var _art:RefCounted
var pressure:=0.0
var wound:=""
var wound_phase:=1.0
var flinch:=0.0
var stroke:=-1
var force_dir:=1
const INK = Color("170f22")
const GOLD = Color("ffc963")
const CREAM = Color("fff2be")

var enemy := false
var stride_speed := 0.0
var tip := Vector2.ZERO
var grip := Vector2.ZERO
var _action := ""
var _time := 0.0
var _phase := 0.0
var _fire := 0.0
var _face := 1
var _hip := Vector2.ZERO
var _hand := Vector2.ZERO
var _roll := 0.0
var _gust := 0.0
var _last_gust := 0.0
var _length := 1.0
var rebound := 0.0
var coating:RefCounted
var _glow:Texture2D
var _tint := ShaderMaterial.new()
var _rest: Array
var _previous: Array
var _transition := 0.0

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_art=HunterArt.new() if enemy else GoldenArt.new()
	_tint.shader=Shader.new()
	_tint.shader.code="""
shader_type canvas_item;
uniform float white;
uniform float heat;
uniform float fallen;
uniform float ash;
uniform float ember;
void fragment() {
	vec3 lit = COLOR.rgb * vec3(1.09,1.06,1.04);
	float metal = smoothstep(.13,.26,lit.b)*smoothstep(-.12,.08,lit.b-lit.r);
	lit = mix(lit, lit * vec3(1.14,0.85,0.70) + vec3(0.055,0.022,0.0), heat*(1.-metal));
	lit *= mix(vec3(1.),vec3(.58,.50,.42),fallen*(1.-metal));
	lit = mix(lit,vec3(.98,.42,.48),ember);
	COLOR.rgb = mix(lit,vec3(1.0,.965,.87),white);
	if (ash>0.0) {
		vec2 px = floor(FRAGCOORD.xy * .5);
		float grain = fract(sin(dot(px,vec2(42.3, 78.17))) * 12943.1);
		COLOR.a *= 1.-smoothstep(0.0,1.,ash*1.34 - grain*.34);
	}
}
"""
	material=_tint
	var shape:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 40:
			var d:=Vector2(x-19.5,y-19.5).length()/20
			shape.set_pixel(x,y, Color(1,1,1,pow(maxf(0,1-d*d),4)))
	_glow=ImageTexture.create_from_image(shape)

func _sample(action:String,u:float,t:float) -> Array:
	if action=="hurt" and Stances.TRACKS.has(wound):
		return Stances.sample(wound,u,t,enemy,stride_speed)
	if enemy and action=="stun" and wound_phase<1 and Stances.TRACKS.has(wound):
		# A fresh hit while guard-broken may move the torso again. Never
		# restart the enemy's actual stagger timer or shorten the punish.
		var v:=smoothstep(0,.16,wound_phase)*(1-smoothstep(.51,1,wound_phase))
		var hit:=Stances.sample(wound,minf(wound_phase,.63),t,true,0)
		var stunned:=Stances.sample("stun",u,t,true,0)
		for i in range(1,12):
			stunned[i]=lerpf(stunned[i],hit[i],v)
		return stunned
	return Stances.sample(action,u,t,enemy,stride_speed)

func _blade_vector(p:Array) -> Vector2:
	var v:=Vector2.from_angle(deg_to_rad(p[6]))*(58 if enemy else 43)*float(p[11])
	if v.y>.1: v*=clampf((-p[5]-2)/v.y,0,1)
	return v

func _pose_data(action:String,u:float,dir:int) -> Array:
	var p:=_sample(action,u,_time)
	var span:=.090
	if action in ["guard","land"]: span=.058
	if action in ["hurt","stun","dead"]: span=.048
	if action=="parry": span=.048
	if not _previous.is_empty() and _time-_transition<span:
		var w:=smoothstep(0,span,_time-_transition)
		# The guard reaches the collision immediately, even if pressed during
		# the last simulation tick. Recovery starts from that actual position.
		if action=="parry": w=.90+.10*w
		elif Stances.TRACKS.has(action): w=maxf(w,smoothstep(0,.22,u))
		for i in range(1,12):
			if i==6:
				# Keep the signed winding of a full slash when crossing 180 degrees.
				var entry:float=Stances.TRACKS[action][0][6] if Stances.TRACKS.has(action) else p[i]
				var start:=entry+wrapf(_previous[i]-entry,-180,180)
				p[i]=lerpf(start,p[i],w)
			else:
				p[i]=lerpf(_previous[i],p[i],w)
	if not enemy: BladePath.pose(p,action,u)
	# The tip follows the hand all the way through the compression frames.
	# Recoil is local to the torso, leaving both collision roots fixed.
	if pressure>0:
		if enemy:
			var kick:=float(force_dir*dir)*pressure
			p[1]+=3.5*kick
			p[2]+=(3.6 if stroke==2 else .8)*pressure
			p[3]+=kick*(16 if stroke==3 else (-11 if stroke in [1,2] else 12))
			p[4]+=kick*5
			p[5]-=pressure*3
			p[6]+=kick*9
			p[8]-=pressure*3
		elif action in ["slash1","slash2","slash3","counter"]:
			p[1]+=pressure*1.7
			p[3]+=pressure*4
			p[4]+=pressure*(5 if stroke==3 else 3)
			p[5]+=pressure*(3.2 if stroke in [1,2] else 0)
			p[6]+=pressure*(4.0 if stroke in [1,2] else -1.8)
	if flinch>0 and not enemy:
		var kick:=float(force_dir*dir)*flinch
		p[1]+=kick*3.3
		p[2]+=flinch*(4 if wound=="crush" else 1)
		p[3]+=kick*(-16 if wound=="crush" else 17)
		p[4]+=kick*4
		p[6]+=kick*10
		p[8]-=flinch*3
	return p

func blade_at(action:String,phase:float,dir:int) -> Vector2:
	var p:=_pose_data(action,clampf(phase,0,1),dir)
	return (Vector2(p[4],p[5])+_blade_vector(p))*Vector2(-1 if dir<0 else 1,1)

func fade_body(age:float,reduced:bool) -> void:
	visible=age<1.88
	var ember:=smoothstep(1.29,1.37,age)*(1.0-smoothstep(1.38,1.75,age))
	_tint.set_shader_parameter("fallen",smoothstep(0.28,0.63,age))
	_tint.set_shader_parameter("ember",ember*(0.36 if reduced else 0.92))
	_tint.set_shader_parameter("ash",clampf((age-1.40)/0.46,0,1))

func pose(action:String, phase:float, dir:int, clock:float, fire:float, flash:float) -> void:
	rebound=0
	if _action!=action or clock<_time or dir!=_face or (phase<_phase and action in Stances.TRACKS):
		_previous=[] if clock<_time else _rest.duplicate()
		if dir!=_face and not _previous.is_empty():
			# Preserve the world-space hilt when a roll turns into a back attack.
			_previous[4]=-_previous[4]
			_previous[6]=180.0-_previous[6]
		_transition=clock
		_last_gust=_gust
	_action=action
	_time=clock
	_phase=clampf(phase,0,1)
	_face=-1 if dir<0 else 1
	_fire=clampf(fire,0,1)
	var p:=_pose_data(_action,_phase,_face)
	_rest=p
	_hip=Vector2(p[1],p[2])
	_roll=deg_to_rad(p[3])
	_hand=Vector2(p[4],p[5])
	var mirror:=Vector2(_face,1)
	grip=_hand*mirror
	var blade:=_blade_vector(p)
	_length=blade.length()/(58 if enemy else 43)
	tip=(_hand+blade)*mirror
	_gust=clampf(absf(_roll)+absf(_hip.x)*.04,.05,1.1)
	if action in ["run","jump","dodge","fall"]: _gust=1.05
	if action in ["enchant","slash1","slash2","slash3","counter"]:
		_gust=maxf(_gust,sin(_phase*PI)*1.13)
	_gust=lerpf(_last_gust,_gust,smoothstep(0,.10,clock-_transition)) if not _previous.is_empty() else _gust
	_tint.set_shader_parameter("white",clampf(flash,0,1))
	_tint.set_shader_parameter("heat",_fire*(.84+.16*sin(clock*26)) if enemy else 0.)
	queue_redraw()

# 近身蓄力时，猎人收肘让长杆从掌中后滑。枪尖和预警光停在身前，
# 最后一小段距离留给真正的出枪帧。双脚与伤害判定仍由 Duel 决定。
func chamber_thrust(target:Vector2) -> void:
	if not enemy or _action!="thrust" or _phase>=.45:return
	var gap:=(target.x-position.x)*_face
	if gap<30 or absf(target.y-position.y)>46:return
	var clearance:=lerpf(32,18,smoothstep(.32,.45,_phase))
	var reach:=maxf(19,gap-clearance)
	var excess:=tip.x*_face-reach
	if excess<=0:return
	var tuck:=smoothstep(0,47,excess)
	_rest[1]*=1-.71*tuck
	_rest[3]*=1-.63*tuck
	_hand.x=clampf(_hand.x-.47*excess,-10,reach-29)
	_rest[4]=_hand.x
	_length=(reach-_hand.x)/(58*maxf(.7,cos(deg_to_rad(_rest[6]))))
	_rest[11]=_length
	var mirror:=Vector2(_face,1)
	grip=_hand*mirror
	tip=(_hand+_blade_vector(_rest))*mirror

# 接触后把刀尖带到对方兵器上。手掌、刀身和拖尾在同一帧使用新的握点。
func catch_blade(at:Vector2,weight:float,overrun:float=0.0) -> void:
	if weight<=0 or _rest.is_empty():return
	var mirror:=Vector2(_face,1)
	var goal:=(at-position)*mirror
	if goal.x<6 or goal.y> -8 or goal.y< -72:return
	var wrist:Vector2
	if enemy:
		# 枪尖擦过格挡面，前手收向枪头，把长杆挑开。
		goal.x+=overrun
		var close:=clampf(goal.x-28,-10,12)
		wrist=Vector2(clampf(goal.x-50,close,39),clampf(goal.y+5,-43,-32))
	else:
		wrist=Vector2(clampf(goal.x-37,7,29),-25)
	var blade:=(goal-wrist).limit_length(58.0 if enemy else 43.0)
	if blade.length()<14:return
	rebound=weight
	if enemy:
		# 先收臂，肩膀再被顶回去。双脚在顿帧里仍然钉在原地。
		var brace:=weight*(1-smoothstep(4,25,overrun))
		_rest[1]*=1-.63*brace
		_rest[2]-=2.6*brace
		_rest[3]*=1-.57*brace
	_hand=_hand.lerp(wrist,weight)
	_rest[4]=_hand.x
	_rest[5]=_hand.y
	_rest[6]+=wrapf(rad_to_deg(blade.angle())-_rest[6],-180,180)*weight
	_rest[11]=lerpf(_length,blade.length()/(58.0 if enemy else 43.0),weight)
	grip=_hand*mirror
	tip=(_hand+_blade_vector(_rest))*mirror
	_length=_rest[11]

func _draw() -> void:
	if _rest.is_empty(): return
	_art.paint(self,_rest,_face,_action,_phase,_time,_gust,_fire)

func _panel(p:Array,c:Color,outline:=true) -> void:
	var poly:=PackedVector2Array()
	for pt in p: poly.append(Vector2(pt[0],pt[1]))
	draw_colored_polygon(poly,c)
	if outline:
		poly.append(poly[0])
		draw_polyline(poly,INK,1.6)

func _box(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func blade_blur() -> float:
	return BladePath.blur(_action,_phase)*(1-smoothstep(.48,.93,rebound))

func _sword() -> void:
	_box(-8,-2,14,4,INK)
	_box(-8,-1,12,3,Color("973421"))
	_box(-9,-2,2,4,GOLD)
	_box(-9,-1,2,1,CREAM)
	for i in range(2): _box(-6+i*3,-1,1,2,GOLD)
	var heat:=_fire
	# As the blade traverses the plane of the shot, let the arc carry its
	# silhouette instead of drawing a second, equally bright straight line.
	var blur:=blade_blur()
	var opacity:=1-blur*.975
	if heat>.01:
		var flicker:=.34+.05*sin(_time*19)+.03*sin(_time*31)
		draw_texture_rect(_glow,Rect2(-9,-11,68,22),false,Color(1,.44,.08,flicker*heat*opacity))
	_panel([[6,-2],[37,-2],[44,-3],[40,1],[32,2],[6,3]],Color(INK.lerp(Color("a7432e"),heat),opacity),false)
	_panel([[6,-2],[37,-1],[43,-2],[37,1],[6,2]],Color(Color("7591be").lerp(Color("f3895f"),heat),opacity),false)
	draw_line(Vector2(7,1),Vector2(35,0),Color(Color("eafaff").lerp(Color("ffd1a3"),heat),opacity),2)
	draw_line(Vector2(34,0),Vector2(43,-2),Color(Color.WHITE,opacity),1)
	_box(4,-5,3,10,INK)
	_box(5,-5,1,10,GOLD)
	_box(4,-2,5,4,Color("be6129"))
	_box(5,-1,3,2,CREAM)
	if coating and heat>.0:coating.paint(self)
