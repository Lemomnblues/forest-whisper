extends "res://whisper/hero_art.gd"
## 金发星披肩沿用主角的关节、披肩风力、遮挡顺序和实时持剑点。
## 头部来自「金发星披肩.aseprite」的后发、脸和前发，按颈部原点对齐。
const HEADS := preload("res://whisper/golden_heads.png")
const CELL := Vector2(72,64)
const ORIGIN := Vector2(48,36)
const LINE := Color("1c1426")
const STAR := [".....o.....","....owo....","....oyo....","ooowwyyyooo",".owwwyyygo.","..oyyyggo..","...oyggo...","..oygoygo..","..ogo.ogo..","..oo...oo.."]
const EDGE := [".o..",".yo.",".yo.",".wo.",".wyo","gyyo","gyo.","oyo.","ogo.",".o.."]
const AMBER := {"o":Color("4c2036"),"w":Color("fffdd5"),"y":Color("ffdb25"),"g":Color("f4840f")}

func _init() -> void:
	_sleeve_shades=[Color("e1a473"),Color("ad7254"),Color("fff1cb"),Color("eac19a"),Color("844235"),Color("ce7844")]
	_pleat_shades=[Color("ebbb88"),Color("ffe4b6"),Color("ca875e"),Color("fff3d6"),Color("cc8657"),Color("fff7de"),Color("482837")]

func _head(anchor:Transform2D,nod:float,view:int,blink:bool,action:String,clock:float,behind:bool) -> void:
	var col:=int(blink)
	var lean:=nod-deg_to_rad(4*.28)
	if view==2:
		col=26
		lean=nod-deg_to_rad(10*.28)
	elif action=="run":
		# 23 帧跟随原步频，发梢只偏一格。停帧、暂停和镜头震动都不推进帧号。
		col=2+roundi(fposmod(clock*2.62,1.)*23)%23
		lean=0.
	elif view==1:
		col=27 if blink else 25
		lean=nod-deg_to_rad(14*.28)
	_b.draw_set_transform_matrix(anchor*Transform2D(lean,Vector2.ZERO))
	var src:=Rect2(Vector2(col,0 if behind else 1)*CELL,CELL)
	# 素材已包含原有的亮度增益，抵消着色器对它的二次增亮。
	_b.draw_texture_rect_region(HEADS,Rect2(-ORIGIN,CELL),src,Color(1./1.09,1./1.06,1./1.04))

func _leg(root:Vector2,foot:Vector2,near:bool) -> void:
	var heel:=foot-Vector2(1,3)
	var knee:=root.lerp(heel,.54)+Vector2(2,-2)
	var boot:=knee.lerp(heel,.33)
	var shade:=Color("653338") if near else Color("4c2932")
	var leather:=Color("ad5c37") if near else Color("874039")
	var mid:=Color("dc8c50") if near else Color("bf7145")
	var rim:=Color("ffc079") if near else Color("ed9b60")
	_stroke(root,knee,7,LINE)
	_stroke(root,boot,5,Color("cb7955") if near else Color("a45a48"))
	_stroke(root+Vector2(1,0),boot+Vector2(1,0),3,Color("ffdaa6") if near else Color("efad78"))
	_stroke(boot.lerp(heel,.20),heel,7,LINE)
	_stroke(boot,heel,5,leather)
	_stroke(boot+Vector2(1,0),heel+Vector2(1,0),2,mid)
	_box(boot.x-4,boot.y-3,9,5,LINE)
	_box(boot.x-3,boot.y+1,7,2,shade)
	_box(boot.x-3,boot.y-2,7,4,shade)
	_box(boot.x-3,boot.y-2,7,3,mid)
	_box(boot.x-1,boot.y-2,4,2,rim)
	_box(boot.x,boot.y-2,2,1,Color("ffe0a0") if near else rim)
	_box(boot.x-2,boot.y+1,4,1,leather)
	_box(boot.x-2,boot.y-2,1,1,rim)
	_box(boot.x+3,boot.y,1,1,leather)
	_box(boot.x-1,boot.y+2,2,1,mid)
	_box(heel.x-3,heel.y-2,9,5,LINE)
	_box(heel.x-3,heel.y-3,7,2,LINE)
	_box(heel.x-2,heel.y-3,6,5,shade)
	_box(heel.x,heel.y-3,2,1,leather)
	_box(heel.x-2,heel.y-2,7,3,leather)
	_box(heel.x-1,heel.y-2,5,2,mid)
	_box(heel.x,heel.y-2,3,1,rim)

func _outfit(neck:Vector2,front:Vector2,rear:Vector2,wind:float,spin:float,t:float,dead:float,view:int) -> void:
	_stroke(neck,Vector2.ZERO,14,LINE)
	_stroke(neck,Vector2.ZERO,12,Color("753d36"))
	if view!=2:
		var x:=roundf(neck.x*.53)+(5 if view==1 else 2)
		_box(x-3,-14,6,11,Color("c48960"))
		_box(x-2,-13,4,10,Color("fff0c4"))
		_box(x-1,-12,1,8,Color("e9ad71"))
		_box(x-3,-7,7,1,Color("ffebbf"))
	var stride:=clampf(absf(front.x-rear.x)/39.,0,1)
	var radius:=12+roundi(3*stride+3*spin)
	var hem:=clampf(maxf(front.y,rear.y)-16.5,3,7)-.75*spin
	var lift:=clampf(-absf(front.y-rear.y)*.105,-1.6,0)
	_pleats(radius,hem,lift,front.x+rear.x,wind,t,dead,8)
	_belt(view)

func _belt(view:int) -> void:
	var bag:=7 if view==0 else (-3 if view==1 else 5)
	var buckle:=1 if view==0 else 5
	for x in range(-7,8):
		var y:=roundf(-3.5+x*.14)
		_box(x,y-1,1,4,Color("532837"))
		_box(x,y,1,2,Color("ae603a"))
		_box(x,y,1,1,Color("eba459"))
	if view!=2:
		_box(buckle-2,-4,4,4,Color("673133"))
		_box(buckle-2,-4,4,3,Color("ffc157"))
		_box(buckle-1,-3,2,1,Color("864233"))
	_box(bag-3,-3,7,6,Color("412333"))
	_box(bag-2,3,5,1,Color("412333"))
	_box(bag-2,-2,5,5,Color("905039"))
	_box(bag-2,-2,5,3,Color("c97843"))
	_box(bag-2,-2,4,1,Color("efa057"))
	_box(bag,0,1,2,Color("ffcd59"))

func _cape(neck:Vector2,hip:Vector2,wind:float,spin:float,t:float,view:int) -> void:
	var tail:=roundi(14+wind*6+spin*2)
	var lead:=roundi(12+spin*2)
	var center:=neck.lerp(hip,.38)
	var pin:=3 if view==0 else 8
	for x in range(-tail,lead+1):
		var k:=x/float(tail if x<0 else lead)
		var u:=absf(k)
		var drag:=maxf(0,-k)*wind
		var flutter:=sin(6.6*t+4*k)*.75+sin(9*t-5*k)*.44
		var top:=neck.y-2+7.*pow(u,2.15)-drag*3
		var y:=neck.y+12.8+u*.55-3.7*u*u+flutter*u+sin(4.5*k+t*3)*.42
		y-=drag*4+spin*u*2.2
		if view!=2:
			var gap:=(pin-x)/float(tail+pin if x<pin else lead-pin)
			y=lerpf(neck.y+4.8,y,smoothstep(0,.85,absf(gap)))
		var px:=roundf(center.x)+x
		top=roundf(top)
		y=roundf(maxf(top+2,y))
		var col:=Color("88739c")
		var fold:=sin(k*8+wind+sin(t*2)*.23)
		if fold<-.6:col=Color("725e8b")
		if k<-.72:col=Color("675581")
		if k>.69:col=Color("857098")
		_box(px,top-1,1,y-top+2,Color("34263f"))
		_box(px,top,1,y-top,col)
		_box(px,top,1,1,Color("cdc2dd"))
		if fold>.35:_box(px,top+1,1,(y-top)*(.34+.33*fold),Color("b6a3c8"))
		if k<-.58:_box(px,top+1,1,(y-top)*.47,Color("9079ac"))
		if k<.05:_box(px,y-4,1,1,Color("ad99c2"))
		_box(px,y-2,1,1,Color("cfc5e5"))
		_box(px,y-1,1,1,Color("65517d"))
	if view==2:return
	var q:=Vector2(roundf(center.x)+(3 if view==0 else 10),roundf(neck.y)+5)
	var rows:=EDGE if view==1 else STAR
	for y in rows.size():
		for x in rows[y].length():
			var key:String=rows[y][x]
			if AMBER.has(key):
				_box(q.x+x-floorf(rows[y].length()*.5),q.y+y-4,1,1,AMBER[key])
