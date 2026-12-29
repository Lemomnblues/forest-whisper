extends Node2D
## Crisp overlay on top of the pixel-resolution world. Menu slots are shared by mouse and keys.
const Duel = preload("res://whisper/duel.gd")
const PAPER := Color("fff5d4")
const HONEY := Color("ffdb80")
const GOLD := Color("cead64")
const MINT := Color("a1d9b4")
const INK := Color("091916")
const FADE := Color("e1e9ce")
const NAMES := {
	"play":"进入林地","watch":"观摩片段","guide":"招式一览","back":"返回",
	"resume":"继续交锋","again":"重新挑战","home":"返回标题","watch_again":"再次观摩",
	"mute":"声音","reduce":"弱化震动与闪光","fullscreen":"全屏"
}
const GUIDE := [
	["A  D","移步","左右移动，也可用方向键。向右靠近持刀的猎人。"],
	["空格","跳跃","跳上木桥或草坡。在木桥上按住 S 再跳可落下。"],
	["J","连斩","连按或按住，依次横斩、下劈、回旋重斩。"],
	["L","格挡","按住架刀。在被击中前一刻按下，可完美格挡。"],
	["K","闪避","配合方向穿过敌人。贴着来袭的刀锋或飞弹闪避可反击。"],
	["J","反击","完美格挡或完美闪避后按 J，近身回旋斩，远处放剑气。"],
	["弹反","焰刃","只有完美格挡能为武器附魔，持续 7 秒。再次弹反可刷新。"]
]

# 独立于角色受击停帧，随对局暂停。每次重开都从当前生命值开始。
class HealthTrail:
	const HOLD:=.28
	const FALL:=.30
	const DURATION:=HOLD+FALL
	var value:=0.0
	var origin:=0.0
	var loss:=0.0
	var age:=DURATION

	func reset(hp:float) -> void:
		value=hp
		origin=hp
		loss=0.
		age=DURATION

	func edge() -> float:
		return lerpf(origin,value,smoothstep(HOLD,DURATION,age))

	func advance(hp:float,dt:float) -> void:
		if hp>value:
			reset(hp)
			return
		# 灼烧每帧不到 1 点，只推移红条，不重置白段或反复弹字。
		if value-hp>=1.:
			origin=edge()
			loss=value-hp
			age=0.
		else:
			age=minf(DURATION,age+dt)
		value=hp

var portrait:=preload("res://whisper/portrait.gd").new()
var player_bar:=HealthTrail.new()
var enemy_bar:=HealthTrail.new()
var d:Duel:
	set(value):
		d=value
		if d:
			player_bar.reset(d.hp)
			enemy_bar.reset(d.enemy_hp)
var mode := "title"
var regular := SystemFont.new()
var damage_font := SystemFont.new()
var book := SystemFont.new()
var ink := SystemFont.new()
var tick := 0.0
var selection := 0
var muted := false
var reduced := false
var toast := ""
var toast_t := 0.0
var glow:Texture2D
var camera := Vector2.ZERO

func _ready() -> void:
	portrait.position=Vector2(88,94)
	add_child(portrait)
	regular.font_names = PackedStringArray(["PingFang SC","Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC"])
	regular.font_weight=500
	damage_font.font_names=regular.font_names
	damage_font.font_weight=850
	book.font_names=PackedStringArray(["Kaiti SC","STKaiti","KaiTi","Songti SC","Source Han Serif SC"])
	book.font_weight=900
	ink.font_names=PackedStringArray(["Xingkai SC","Kaiti SC","STKaiti","KaiTi"])
	ink.font_weight=700
	var image:=Image.create(256,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 256:
			var r:=Vector2((x-127.5)/128.0,(y-63.5)/64.0).length()
			image.set_pixel(x,y,Color(1,1,1,pow(maxf(0,1-r*r),2)))
	glow=ImageTexture.create_from_image(image)

func change(screen:String, index:=0) -> void:
	mode=screen
	portrait.visible=mode=="live"
	if portrait.visible:portrait.show_at(d.elapsed,reduced)
	selection=index
	toast_t=0
	queue_redraw()

func commands() -> Array:
	match mode:
		"title":return ["play","watch","guide"]
		"pause":return ["resume","again","guide","mute","reduce","fullscreen","home"]
		"guide":return ["back"]
		"end":return ["again","watch","home"]
		"watched":return ["play","watch_again","home"]
		"live":return ["guide","pause"]
	return []

func _slot(i:int) -> Rect2:
	if mode=="guide":return Rect2(532,583,216,56)
	if mode=="pause":return Rect2(409,194+i*57,462,50)
	if mode=="live":return Rect2(1064+91*i,26,85,46)
	return Rect2(640+(i-1)*238-105,593,210,60)

func at(p:Vector2) -> int:
	for i in commands().size():
		if _slot(i).has_point(p):return i
	return -1

func notice(label:String) -> void:
	toast=label
	toast_t=1.3

func _label(pos:Vector2,s:String,size:int,c:=PAPER,font:Font=null,align:=1,shadow:=0) -> void:
	var f:=font if font else regular
	var length:=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var base:=(pos+Vector2(-length*align*0.5,(f.get_ascent(size)-f.get_descent(size))*0.5)).round()
	if shadow>0: draw_string_outline(f,base,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,shadow,Color(INK,0.86*c.a))
	draw_string(f,base,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func _spot(pos:Vector2,w:float,h:float,c:Color) -> void:
	draw_texture_rect(glow,Rect2(pos-Vector2(w,h)/2,Vector2(w,h)),false,c)

func _gem(pos:Vector2,w:float,h:float,c:Color) -> void:
	draw_colored_polygon(PackedVector2Array([pos-Vector2(0,h),pos+Vector2(w,0),pos+Vector2(0,h),pos-Vector2(w,0)]),c)

func _leaf(p:Vector2,v:Vector2,width:float,c:Color) -> void:
	var w:=v.normalized().orthogonal()*width
	draw_colored_polygon(PackedVector2Array([p,p+v*0.42+w,p+v*0.74+w*0.63,p+v,p+v*0.44-w]),c)
	draw_line(p,p+v*0.76,Color(INK,0.42*c.a),1,true)

func _sprig(p:Vector2,dir:float,len:float,modulate_color:Color) -> void:
	var v:=Vector2(dir*len,0)
	draw_line(p,p+v,modulate_color,1.0,true)
	for i in 3:
		var q:=p+v*(0.27+i*0.16)
		var length:float=(18.0-i*4)*dir
		_leaf(q,Vector2(length,-10+i*2),3.2,modulate_color)
		if i!=1:_leaf(q,Vector2(length,8-i),2.5,modulate_color)
	_gem(p+v,4,2.5,modulate_color)

func _title() -> void:
	_spot(Vector2(640,206),1040,526,Color("09242194"))
	_spot(Vector2(640,228),780,312,Color("16251f87"))
	for i in 2:
		var x:=1 if i else -1
		var theta:float=0.1 if i else PI+0.1
		draw_arc(Vector2(640,198),155+i*5,theta,theta+1.92,68,Color("ffe7a357"),1.1,true)
		_sprig(Vector2(640+x*74,315),x,117,Color("eed79c"))
	for i in 3:
		var pos:=Vector2([495,640,777][i],[176,200,181][i])
		var sz:int=[170,122,163][i]
		_label(pos+Vector2(3,7),"森之语"[i],sz,Color("17251cdf"),ink)
		_label(pos+Vector2(0,2),"森之语"[i],sz,Color("bb974d"),ink)
		_label(pos,"森之语"[i],sz,Color("fff4cc") if i!=1 else HONEY,ink)
	_leaf(Vector2(513,88),Vector2(37,-17),8,HONEY)
	_leaf(Vector2(519,83),Vector2(8,-23),4,MINT)
	_label(Vector2(640,315),"林 间 交 锋",22,PAPER,book,1,3)
	_options()

func _options() -> void:
	var menu:=commands()
	var inset:=119*menu.size()+9
	for side in [-1,1]:
		draw_line(Vector2(640+side*(inset+100),623),Vector2(640+side*inset,623),Color("ccbb826b"),1)
	for i in menu.size():
		var hot:=i==selection
		var q:=_slot(i).get_center()
		if hot:
			_spot(q,272,76,Color("deb64839"))
			for side in [-1,1]:
				var pos:=q+Vector2(side*(83+sin(tick*3.4)*3),0)
				_gem(pos,9,4,HONEY)
				_gem(pos+Vector2(side*13,0),2,2,HONEY)
		_label(q,NAMES[menu[i]],32 if hot else 29,HONEY if hot else FADE,book,1,3)
	_label(Vector2(640,681),"←  →   选择       回车   确认",16,Color("becbb5"))

func _panel(w:float,h:float,title:String) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("081a18a5"))
	var r:=Rect2(Vector2(640,360)-Vector2(w,h)/2,Vector2(w,h))
	draw_rect(r,Color("0b211eee"))
	draw_rect(r.grow(-7),Color("c1a76c82"),false,1)
	for x in [r.position.x+7,r.end.x-7]:
		for y in [r.position.y+7,r.end.y-7]:
			_gem(Vector2(x,y),4,6,HONEY)
	_label(Vector2(640,r.position.y+62),title,48,HONEY,ink)
	for i in [-1,1]: _sprig(Vector2(640+125*i,r.position.y+62),i,92,GOLD)

func _pause() -> void:
	_panel(566,566,"暂 歇")
	var list:=commands()
	for i in list.size():
		var q:=_slot(i).get_center()
		var hot:=i==selection
		if hot:
			_spot(q,645,84,Color("dfc6781f"))
			_gem(q-Vector2(216,0),6,4,HONEY)
		var label:String=NAMES[list[i]]
		if list[i]=="mute":label+="     关" if muted else "     开"
		if list[i]=="reduce":label+="     开" if reduced else "     关"
		if list[i]=="fullscreen":label+="     开" if get_window().mode==Window.MODE_FULLSCREEN else "     关"
		_label(q-Vector2(192,0),label,24,HONEY if hot else FADE,regular,0)
		_label(q+Vector2(188,0),["Esc","R","F1","M","V","F11",""][i],18,GOLD if hot else MINT,regular,2)

func _guide() -> void:
	_panel(904,612,"招式一览")
	for i in GUIDE.size():
		var y:=198+i*48
		_label(Vector2(303,y),GUIDE[i][0],21,HONEY)
		_label(Vector2(405,y),GUIDE[i][1],25,PAPER,book)
		_label(Vector2(475,y),GUIDE[i][2],18,FADE,regular,0)
	draw_line(Vector2(249,524),Vector2(1031,524),Color("a6b77e55"))
	_label(Vector2(640,556),"鼠标左键攻击，右键格挡。敌人头顶的金条蓄满后会破防。",18,MINT)
	_label(_slot(0).get_center(),"‹   返 回   ›",26,HONEY,book)

func _result() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("07181942"))
	_spot(Vector2(640,236),934,463,Color("071c19dd"))
	var win:=d.outcome=="win"
	var c:=HONEY if win else Color("ff846a")
	_label(Vector2(640,217),"胜 负 已 分" if win else "力 尽",82,c,ink,1,4)
	for i in [-1,1]:_sprig(Vector2(640+197*i,217),i,108,c)
	_label(Vector2(640,311),"命中  %d      格挡  %d      完美格挡  %d      完美闪避  %d" % [d.hits,d.blocks,d.parries,d.perfect_dodges],21,PAPER,regular,1,4)
	_options()

func update_health(dt:float) -> void:
	if portrait.visible:portrait.show_at(d.elapsed,reduced)
	player_bar.advance(d.hp,dt)
	enemy_bar.advance(d.enemy_hp,dt)

# 边框、槽底、红条和拖尾都先画成直边，再用同一组坐标轴斜切。
const BAR_DOWN:=Vector2(-.4,1.)
func _health_frame(w:float,h:float) -> void:
	var right:=w+11
	var rim:=PackedVector2Array([Vector2(-28,-6),Vector2(right,-6),
		Vector2(right,h+9),Vector2(right-8,h+5),Vector2(-28,h+5)])
	draw_colored_polygon(rim,Color("683b28"))
	rim.append(rim[0])
	draw_polyline(rim,Color("180f19"),4,true)
	draw_polyline(rim,Color("daa555"),1.6,true)
	draw_line(Vector2(-28,-4),Vector2(right-2,-4),Color("ffe99c"),1.5,true)
	draw_line(Vector2(right-2,-4),Vector2(right-2,h+6),Color("ffe790"),2,true)
	draw_line(Vector2(right-2,h+6),Vector2(right-8,h+3),GOLD,1.5,true)

func _health_bar(pos:Vector2,w:float,h:float,bar:HealthTrail,maximum:float,small:=false) -> void:
	var fill:=clampf(bar.value/maximum,0,1)*w
	var tail:=clampf(bar.edge()/maximum,0,1)*w
	var pad:=2 if small else 3
	var rect:=Rect2(0,0,w,h)
	var frame:=rect.grow(pad)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,BAR_DOWN,pos))
	if not small:_health_frame(w,h)
	draw_rect(frame.grow(1),Color("0a1315e8"))
	draw_rect(frame,Color("21161e"))
	draw_rect(frame,Color("b19a70") if small else GOLD,false,1)
	draw_rect(rect,Color("37212c"))
	draw_rect(Rect2(0,1,w,h*.24),Color("79536552"))
	if tail>fill:
		var trail:=Rect2(fill,0,tail-fill,h)
		draw_rect(trail,Color("e0c5a8") if reduced else Color("ffe1b6"))
		draw_rect(Rect2(fill,0,tail-fill,h*.48),Color("efdeca") if reduced else Color("fff9ed"))
		if not reduced and not small:
			_spot(trail.get_center(),trail.size.x+24,h+20,Color("ffdda65a"))
	if fill>0:
		var top:=Color("fa3446")
		var foot:=Color("a20d25")
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(fill,0),Vector2(fill,h),Vector2(0,h)]),
			PackedColorArray([top,top,foot,foot]))
		draw_rect(Rect2(0,0,fill,h*.24),Color("ffb89b32"))
		draw_rect(Rect2(0,h*.82,fill,h*.18),Color("ff64482b"))
		draw_rect(Rect2(0,0,fill,1),Color("ffab9d"))
		draw_rect(Rect2(0,h-1,fill,1),Color("790f2d"))
		draw_rect(Rect2(maxf(0,fill-1),0,minf(fill,1),h),Color("ffada894"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if bar.loss<1. or bar.age>=HealthTrail.DURATION:return
	var progress:=smoothstep(0.,HealthTrail.DURATION,bar.age)
	var alpha:=1.-smoothstep(.34,HealthTrail.DURATION,bar.age)
	var rise:=0. if reduced else 8.*progress
	var point:=pos+Vector2(fill+w*bar.loss/maximum*.5,-18-rise)
	point.x=clampf(point.x,24 if small else 154,1256)
	point.y=maxf(15,point.y)
	_label(point,"-%d"%roundi(bar.loss),20 if small else 24,Color(Color("fff8e9"),alpha),damage_font,1,5)

func _meter(x:float,y:float,w:float,h:float,pct:float,low:Color,high:Color) -> void:
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,BAR_DOWN,Vector2(x,y)))
	var rim:=Rect2(-20,-3,w+23,h+6)
	draw_rect(rim,Color("091613ec"))
	draw_rect(rim,Color("af945d"),false,1)
	if pct>0:
		var end:=maxf(1,w*pct)
		var points:=PackedVector2Array([Vector2.ZERO,Vector2(end,0),Vector2(end,h),Vector2(0,h)])
		draw_polygon(points,PackedColorArray([low.lightened(.17),low.lightened(.17),low.darkened(.2),low.darkened(.2)]))
		draw_rect(Rect2(0,0,end,2),high)
		draw_rect(Rect2(end-1,0,1,h),PAPER)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _live() -> void:
	_spot(Vector2(211,85),626,185,Color("03100ec6"))
	_meter(142,95,227,8,d.stamina/100,Color("48ae76"),Color("b2f2a8"))
	if d.imbue>0: _meter(142,112,149,5,d.imbue/7,HOT,HONEY)
	_health_bar(Vector2(143,61),274,25,player_bar,100.)
	_label(Vector2(275,73),"%d / 100"%roundi(d.hp),17,Color("fff8de"),damage_font,1,4)
	for i in 2:
		_label(_slot(i).get_center(),["F1  招式","Esc  暂停"][i],16,FADE,regular,1,4)
	if d.perfect>0 and not d.outcome:
		var prompt:="完美闪避    J 反击" if d.dodge_riposte else "完美格挡    J 反击"
		_label(Vector2(640,637),prompt,32,MINT if d.dodge_riposte else HONEY,book,1,5)
	elif d.pstate=="stun":
		_label(Vector2(640,637),"架 势 崩 解",28,Color("ff8662"),book,1,4)
	elif not d.engaged:
		_label(Vector2(640,633),"按 D 向右接敌",24,PAPER,book,1,4)
		_label(Vector2(640,676),"A / D   移动       空格   跳跃       J   连斩       L   格挡       K   闪避",18,FADE)
	elif d.parries+d.perfect_dodges==0 and d.elapsed<14 and not d.outcome:
		_label(Vector2(640,650),"即将被击中时按 L 格挡或 K 闪避，再按 J 反击",21,PAPER,regular,1,3)

# The shock shader refracts the world only. Vitals stay legible at full impact.
func _enemy_vitals() -> void:
	var center:=(d.e-camera).round()
	if center.x<0 or center.x>640:return
	var pos:=Vector2(clampf(center.x,39,601)-33,center.y-94)
	_health_bar(pos*2+Vector2(-2,-2),140,11,enemy_bar,Duel.EMAX,true)
	if d.posture>0 and d.enemy_hp>0:
		draw_set_transform(Vector2.ZERO,0,Vector2(2,2))
		draw_rect(Rect2(pos+Vector2(1,7),Vector2(64,2)),Color("281916"))
		var bar:=roundf(d.posture*0.32)
		draw_rect(Rect2(pos+Vector2(33-bar,7),Vector2(2*bar,2)),HONEY)
		_gem(pos+Vector2(33,8),2,4 if d.estate!="stun" else 7,PAPER)
	draw_set_transform(Vector2.ZERO)

const HOT:=Color("ee8b34")
func _draw() -> void:
	if not d:return
	if d.seen and enemy_bar.edge()>0: _enemy_vitals()
	match mode:
		"title":_title()
		"live":_live()
		"pause":_pause()
		"guide":_guide()
		"end","watched":_result()
	if toast_t>0:
		_spot(Vector2(640,67),372,85,Color("09211ed7"))
		_label(Vector2(640,67),toast,18,PAPER,regular,1,3)
