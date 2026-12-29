extends RefCounted
## Bob, mantle and pleated skirt are drawn in the same 1px grid as the forest.
## All dynamic offsets are functions of the action and the simulation clock.
const INK := Color("101021")
const HEM := Color("eceaff")
const RED := Color("dd101a")
const WINE := Color("660f23")
const CREAM := Color("fff2d9")
const P := {
	"a":Color("101222"), "b":Color("171b33"), "c":Color("202744"),
	"d":Color("2a3054"), "e":Color("373d69"), "f":Color("50547f"),
	"g":Color("66698d"), "h":Color("8383a2"), "i":Color("15101c"),
	"u":Color("b35952"),"v":Color("ed9873"), "w":Color("ffd09a"),
	"x":Color("ffe1bd"),"y":Color("fff1e2"), "z":Color("772733"),
}
# The sweep of the fringe is broken up by small moonlit patches at the parting.
const CROWN := [
	"        aaaaaaaaa",
	"      aabbbbcccbbaa",
	"     abbbcccccccccbba",
	"    abbccccddddddcccbba",
	"   abbcccdddddddddcccba",
	"  abbcccddddddccddddccba",
	"  abcccddddcddccdddcccba",
	" abccdddddccddccdddcdccba",
	" abccddddeeceddcdeeceecba",
	" abcddeeffedeffdeffdefdca",
	"abccdeffgffeeffdfggdfgdca",
	"abccdeefeeededdceddceedca",
	"abbccddddccddcccddcddccba",
]
const STRANDS := [
	"abbcccccbbccbcbbcbacbcbba",
	"abbccbbbbbcbbabbaaubabbba",
	"abbccbbbbbbaavvuvwwxaabaa",
	"abbccbbcbbaaiiiyxxxxiiaba",
	"abbbbbbcbavxiyixxxxxiyia",
	"abbbbbbcbavxiiixxxxxiiia",
	"abbbbbbcbauviixxxxxxwxxa",
	"abbbabbcbaavvxxxxxxxwxa",
	" abbaabbbaaavwwxxxxxxva",
	" abaaabaaaauuuvvwwwwua",
	"  a  aa  a uzzuuuuuza",
]
const SIDE := [
	"abbcccccbbccbcbbcbacbcbba",
	"abbccbbbbccbbbabbbaabbbba",
	"abbccbbbbbcbbbaavwxxaabaa",
	"abbccbbbbbbbaavwxxxiiiaba",
	"abbccbbbbbbavxxvxxxiyixa",
	"abbbbbbcbbaavwxxxxxiiixa",
	"abbbbbbcbbaaavxxxxxixxxa",
	"aabbbbbcbbaaavxxxxxxxwa",
	" abbbabbbaaaavwwxxxxva",
	" abbaabbbaaaauuvvwwua",
	"  aa aaaa aauzzzuuua",
]
const BACK := [
	"abbccdddddddeddddeeeedcba",
	"abbcccddccdddddddddddccba",
	"abbcccddccccddccccdddccba",
	"abbccccccccccccccccccbcba",
	"abbbccccbcccbccccbccbbcba",
	"abbbcbccbbcbbccbbbcbbbbaa",
	"abbabbbcbbbcbbcbbbbbbabaa",
	" ababbabbabbbbbbabbbaabaa",
	" ababbabbaababbaabbaa aa",
	"  a ab ab aaa aa aaa",
	"    a  a  a",
]
var _faces:Array[ImageTexture]=[]
var _b:Node2D
# 共享动作、肘部投影与裙褶几何。颜色和搭配由各角色设置。
var _sleeve_shades:=[Color("a3a6c8"),Color("8184ac"),Color("f2f2ff"),Color("cbd2ee"),Color("653034"),Color("994a39")]
var _pleat_shades:=[Color("272947"),Color("333960"),Color("171b36"),Color("36395d"),Color("9196bf"),HEM,Color("171228")]
var hair:=preload("res://whisper/hair_motion.gd").new()

func _prepare_faces() -> void:
	for lower in [STRANDS,SIDE,BACK]:
		for blink in [false,true]:
			for stage in 3:
				_faces.append(ImageTexture.create_from_image(_face_image(lower,blink,stage)))

# 沿用原来的发型和明暗块。只平移后颈最外侧几行，脸、刘海和头顶完全不动。
# 左边多留一格透明边，防止跑动时裁掉原有的深色外轮廓。
func _face_image(lower:Array,blink:bool,stage:int) -> Image:
	var rows:Array=CROWN+lower
	var image:=Image.create(26,24,false,Image.FORMAT_RGBA8)
	var first:=24-stage*3
	for y in rows.size():
		for x in rows[y].length():
			var mark:String=rows[y][x]
			if blink and mark in ["i","y"]:
				mark="i" if y==18 else "x"
			if mark==" " and y>=20 and x>=2 and x<=9 and y<23:mark="a"
			if mark==" ":continue
			var move:bool=y>=first and x<=6
			image.set_pixel(x if move else x+1,y,P[mark])
			if move and x==6:image.set_pixel(x+1,y,P[mark])
	return image

func _box(x:float,y:float,w:float,h:float,c:Color) -> void:
	if h>0.4 and w>0.4:
		_b.draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),c)

func _stroke(a:Vector2,b:Vector2,w:float,c:Color) -> void:
	a=a.round()
	b=b.round()
	_b.draw_line(a,b,c,w)
	_b.draw_circle(a,w*.49,c)
	_b.draw_circle(b,w*.49,c)

func _leg(root:Vector2,foot:Vector2,near:bool) -> void:
	var heel:=foot-Vector2(1,3)
	var knee:=root.lerp(heel,.54)+Vector2(2,-2)
	var boot:=knee.lerp(heel,.22)
	var trim:=Color("784535") if near else Color("4b3032")
	_stroke(root,knee,6,INK)
	_stroke(knee,heel,6,INK)
	_stroke(boot,heel,4,Color("4e2e31") if near else Color("38252b"))
	_stroke(boot+Vector2(1,0),heel+Vector2(1,0),1,trim)
	_box(heel.x-3,heel.y-2,9,5,INK)
	_box(heel.x-2,heel.y-2,7,3,Color("502b2c") if near else Color("35212a"))
	_box(heel.x+1,heel.y-2,3,1,trim)

func _sleeve(a:Vector2,wrist:Vector2,near:bool,raised:=false) -> void:
	var d:=wrist-a
	var n:=Vector2(-d.y,d.x)/maxf(1,d.length())
	# Projection through the elbow's pole avoids flipping as the wrist crosses
	# the shoulder. The sleeve compresses naturally in the foreshortened view.
	var bend:=sqrt(maxf(0,106-d.length_squared()*.22))
	var pole:=Vector2(-.46,.92) if near else Vector2(.58,.84)
	var elbow:=a.lerp(wrist,.49)+pole.lerp(n*n.dot(pole),.65)*bend
	elbow.y=minf(elbow.y,-6)
	var dark:Color=_sleeve_shades[0 if near else 1]
	if not raised:
		_stroke(a,elbow,7,INK)
		_stroke(a,elbow,5,dark)
	var cuff:=wrist.lerp(elbow,.31)
	var lit:Color=_sleeve_shades[2 if near else 3]
	_stroke(elbow,wrist,7,INK)
	_stroke(elbow,cuff,7,dark)
	_stroke(elbow-Vector2(0,1),cuff-Vector2(0,1),5,lit)
	_stroke(cuff,wrist,4,_sleeve_shades[4])
	_stroke(cuff,wrist.lerp(cuff,.68),3,_sleeve_shades[5])

func _glove(w:Vector2,heat:float) -> void:
	_box(w.x-2,w.y-2,5,5,Color("431928"))
	_box(w.x-2,w.y-1,4,3,Color("b45b42"))
	_box(w.x-1,w.y-2,3,2,Color("f8b684").lerp(CREAM,heat*.6))
	_box(w.x+1,w.y+1,1,1,Color("e89558"))

func _skirt(front:Vector2,rear:Vector2,wind:float,spin:float,t:float,dead:float) -> void:
	var stride:=clampf(absf(front.x-rear.x)/39.0,0,1)
	var radius:=13+roundi(3*stride+3*spin)
	var hem:=clampf(maxf(front.y,rear.y)-5.5,6,17)-2*spin
	var lift:=clampf(-absf(front.y-rear.y)*.18,-3,0)
	_pleats(radius,hem,lift,front.x+rear.x,wind,t,dead,11)

func _pleats(radius:int,hem:float,lift:float,feet_x:float,wind:float,t:float,dead:float,rest_hem:int) -> void:
	var drift:=clampf(feet_x*.28-wind*3,-6,4)
	var n:=radius*2
	var edge:=PackedVector2Array()
	for i in range(0,n+1):
		var u:=i/float(n)
		var k:=u*2-1
		var x:=i-radius
		var v:=absf(k)
		var top:=-7+pow(v,2.9)*(hem+5)
		var fold:=cos(k*7+wind*.9+sin(t*5)*.24)
		var bottom:=hem+lift*v+sin(k*5+t*4)*.79+fold*.61-v*v*(2+wind*1.8)+wind*k*2
		bottom=lerpf(bottom,rest_hem-v*2,dead)
		var offset:=drift*smoothstep(-5,10,top)
		var px:=x+offset
		var py:=roundf(top)
		var height:=roundf(bottom-top)
		if height<1:continue
		var c:Color=_pleat_shades[0 if fold<.22 else 1]
		if k<-.51 or fold<-.73:c=_pleat_shades[2]
		if fold>.87 and k>0:c=_pleat_shades[3]
		var q:=Vector2(px,py)
		var end:=Vector2(x+drift,py+height).round()
		_b.draw_line(q,end,INK,2.6)
		_b.draw_line(q,end-Vector2(0,1),c,1.8)
		edge.append(end)
	# Do the needlework last so an adjacent sloped pleat can't obscure it.
	for end in edge:
		_box(end.x,end.y-2,2,1,_pleat_shades[4])
		_box(end.x,end.y-1,2,1,_pleat_shades[5])
		_box(end.x,end.y,2,1,_pleat_shades[6])

func _cape(neck:Vector2,hip:Vector2,wind:float,spin:float,t:float,view:int) -> void:
	var tail:=roundi(14+wind*6+spin*2)
	var lead:=roundi(12+spin*2)
	var center:=neck.lerp(hip,.38)
	# Each column connects a narrow collar to a scalloped continuous ivory hem.
	for x in range(-tail,lead+1):
		var k:=x/float(tail if x<0 else lead)
		var u:=absf(k)
		var drag:=maxf(0,-k)*wind
		var flutter:=sin(6.6*t+4*k)*.75+sin(9*t-5*k)*.44
		var top:=neck.y-2+8.0*pow(u,2.15)-drag*3
		var y:=neck.y+13.6+u*.55-3.7*u*u+flutter*u+sin(4.5*k+t*3)*.42
		y-=drag*4+spin*u*2.2
		var px:=roundf(center.x)+x
		top=roundf(top)
		y=roundf(maxf(top+3,y))
		var col:=RED
		var fold:=sin(k*8+wind+sin(t*2)*.23)
		if fold<-.6:col=Color("bd0c1e")
		if k<-.72:col=Color("b50c21")
		if k>.69:col=Color("c30c17")
		_box(px,top-1,1,y-top+2,WINE)
		_box(px,top,1,y-top,col)
		_box(px,top,1,1,Color("ed372b"))
		if fold>.35:_box(px,top+1,1,(y-top)*.55,Color("f32b26"))
		if k<-.58:_box(px,top+1,1,(y-top)*.47,Color("d21724"))
		_box(px,y-3,1,1,Color("ff8881"))
		_box(px,y-2,1,1,Color("fff6f2"))
		_box(px,y-1,1,1,Color("fa372f"))
	if view!=2:
		var q:=neck+Vector2(2,1)
		_box(q.x-6,q.y,12,3,WINE)
		_box(q.x-5,q.y,10,2,Color("ff5740"))
		_box(q.x-3,q.y,6,1,CREAM)
		_box(q.x-5,q.y+1,1,4,HEM)
		_box(q.x+4,q.y+1,1,3,HEM)
		_box(q.x-5,q.y+4,2,1,Color("ebb35c"))
		_box(q.x+4,q.y+4,1,1,Color("ebb35c"))

func _outfit(neck:Vector2,front:Vector2,rear:Vector2,wind:float,spin:float,t:float,dead:float,_view:int) -> void:
	_stroke(neck,Vector2.ZERO,14,INK)
	_stroke(neck,Vector2.ZERO,12,Color("212444"))
	_skirt(front,rear,wind,spin,t,dead)

func _head(anchor:Transform2D,nod:float,view:int,blink:bool,_action:String,_clock:float,behind:bool) -> void:
	if behind:return
	_b.draw_set_transform_matrix(anchor*Transform2D(nod,Vector2.ZERO))
	if _faces.is_empty():_prepare_faces()
	var frame:=_faces[(view*2+int(blink))*3+hair.stage]
	_b.draw_texture(frame,Vector2(-13,-23))

func paint(body:Node2D, pose:Array, face:int, action:String, phase:float, clock:float, gust:float, heat:float) -> void:
	_b=body
	var base:=Transform2D.IDENTITY.scaled(Vector2(face,1))
	var hip:=Vector2(pose[1],pose[2])
	var angle:=deg_to_rad(pose[6])
	var roll:=deg_to_rad(pose[3])
	var hand:=Vector2(pose[4],pose[5])
	var front:=Vector2(pose[7],pose[8])
	var rear:=Vector2(pose[9],pose[10])
	var dead:=smoothstep(.12,.72,phase) if action=="dead" else 0.0
	var pivot:=Transform2D(roll*dead,hip)
	var local:=base*pivot
	var tilt:=roll*(1-dead)
	var neck:=Vector2(0,-15.5).rotated(tilt)
	var wind:=clampf(gust,0,1)*(1-dead)
	var spin:=0.0
	var turn:=false
	if action in ["slash1","slash2","slash3","counter","enchant"]:
		var u:=phase-(.20 if action=="enchant" else 0.0)
		spin=smoothstep(.05,.30,u)*(1-smoothstep(.61,.86,u))
		match action:
			"slash1":turn=(u>.19 and u<.30) or (u>.52 and u<.88)
			"slash2":turn=u<.30
			"counter":turn=(u>.08 and u<.25) or (u>.58 and u<.70)
			_:turn=u>.19 and u<.31
	var profile:=action in ["run","dodge","counter","jump","land"] or absf(tilt)>.26 or spin>.36
	var view:=2 if turn else (1 if profile else 0)
	var shoulder:=pivot*(neck+Vector2(-2,4).rotated(tilt))
	var off:=pivot*(neck+Vector2(11,15).rotated(tilt))
	var grip_together:=action in ["guard","parry","counter"] or (action=="enchant" and phase<.4)
	if grip_together:
		off=hand-Vector2.from_angle(angle)*6
	elif action in ["slash1","slash2","slash3","enchant"]:
		off=pivot*(neck+Vector2(clampf((neck.x-(pivot.affine_inverse()*hand).x)*.75,-18,18),13+3*cos(phase*TAU)))
	elif action=="run":off+=Vector2(2*sin(clock*14),-4-2*sin(clock*14))
	var behind:=turn or (spin>.4 and hand.x<shoulder.x+3 and hand.y<-30) or (hand.y<shoulder.y-9 and hand.x<shoulder.x+4)
	var nod:=clampf(tilt*.28,-.18,.21)
	if action=="hurt":nod+=clampf(tilt*.28,-.15,.19)*(1-smoothstep(.34,.75,phase))
	if action=="stun":nod=.31
	var blink:=action in ["hurt","dead"] or fposmod(clock,4.21)>4.115
	var head:=local*Transform2D(0.,neck.round())
	_head(head,nod,view,blink,action,clock,true)
	_b.draw_set_transform_matrix(base)
	_leg(hip-Vector2(3,0),rear,false)
	_leg(hip+Vector2(3,0),front,true)
	_sleeve(pivot*(neck+Vector2(3,4)),off,false)
	_glove(off,0)
	if behind:
		_sleeve(shoulder,hand,true)
		_b.draw_set_transform_matrix(base*Transform2D(angle,hand).scaled_local(Vector2(body._length,1)))
		body._sword()
		_b.draw_set_transform_matrix(base)
		_glove(hand,heat)
	_b.draw_set_transform_matrix(local)
	_outfit(neck,pivot.affine_inverse()*front,pivot.affine_inverse()*rear,wind,spin,clock,dead,view)
	_b.draw_set_transform_matrix(base)
	if not behind:_sleeve(shoulder,hand,true)
	_b.draw_set_transform_matrix(local)
	_cape(neck,Vector2.ZERO,wind,spin,clock,view)
	# The forearm crosses the cape on the follow-through. Keep the sword
	# behind the head, but show the bent elbow and the gripping hand.
	var folded:=behind and not turn and spin>.42 and hand.y>=shoulder.y-7
	if folded or (not behind and hand.x>shoulder.x+5 and dead<.1):
		_b.draw_set_transform_matrix(base)
		_sleeve(shoulder,hand,true,true)
		if folded:_glove(hand,heat)
	_head(head,nod,view,blink,action,clock,false)
	if not behind:
		_b.draw_set_transform_matrix(base*Transform2D(angle,hand).scaled_local(Vector2(body._length,1)))
		body._sword()
		_b.draw_set_transform_matrix(base)
		_glove(hand,heat)
	_b.draw_set_transform_matrix(Transform2D.IDENTITY)
	_b=null
