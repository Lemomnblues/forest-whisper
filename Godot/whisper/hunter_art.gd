extends RefCounted
## Feet-relative, facing right. The grip closest to the blade is the pose key.
## The other palm can slide on the shaft as it passes over the head.

const INK := Color("151419")
const BOOT := Color("1b1b21")
const COAT := Color("27262a")
const SLATE := Color("393638")
const HIDE := Color("502b27")
const RUSSET := Color("834335")
const SKIN := Color("a8553c")
const LIGHT := Color("c87550")
const PALETTE := {
	"x":INK, "b":BOOT, "c":COAT, "s":SLATE, "g":Color("514841"),
	"h":HIDE, "r":RUSSET, "m":SKIN, "l":LIGHT, "p":Color("e19b6a"),
	"w":Color("ffefcf"), "d":Color("635668"), "v":Color("8d8b9e"),
	"a":Color("c5c4d8"), "f":Color("fcffff")
}
# Shaved crown, knotted band, ear, one lit eye and a short beard.
const HEAD := [
	"       xxxxxxx       ",
	"     xxhrrmmmhxx     ",
	"    xhrrmlllllmhx    ",
	"   xhrrmmllppplmhx   ",
	"   xhrrmmmmmllmmrx   ",
	"  xxcccbbxxxxxxhhx   ",
	" xbcsgssccccbbxxxxxx ",
	"xxcccbbbbbccccsssccxx",
	"xxbbxxxxxxxxxxxxxbbb ",
	" xbxhrrhxrrrrhhhxxx  ",
	"  xhmlrmxrhhxxhhhhx  ",
	"  xrmhrmmrmhhwwwxhx  ",
	"   hrhrrrmmmhwwwxhx  ",
	"    xhhrrmmmlrmmrlmx ",
	"    xhhrrmllllmmrllx ",
	"     xhrrrmmmmmmhhh  ",
	"     xhhrrrmrrhhhhx  ",
	"      xhhrrrmmmmmrx  ",
	"       xhhhhhrmrrh   ",
	"        xxxxhhhhx    ",
	"           xbxx      ",
	"           xxx       "
]
const VEST := [
	"     xxxxhhhhhhhxx      ",
	"   xxbbcxhrrrrrrhxx     ",
	"  xxbbcccxhrrmmrhscx    ",
	" xxxbbcccxhrmmmrxssx    ",
	" xxxbbcccxhrrmmmxsscx   ",
	" xxxbbcccxhrrrmrxsscx   ",
	" xxxbbcccsxrrrrrxcssx   ",
	" xxxbbcccsxrrrrrhccsx   ",
	"  xxbcccbsxhrrmrhccsx   ",
	"  xxbbccbsxhrrmrhcccx   ",
	"  xxbbccbsxhrrmrhcccx   ",
	"  xxbbccbsxhrrmrhcccx   ",
	"  xxbbccbsxhrrmrhcccx   ",
	"  xxxbccbsxhrrmrrhccx   ",
	"  xxxbcccsxhrrrrrhccx   ",
	"  xxbbcccsxhrrrrrhccx   ",
	"  xxbbccssxhrrrrrhccx   ",
	" xxxbbccssxhrrmrrhccx   ",
	" xxxbbccssxhrrmrrhccbx  ",
	" xxxbbccssxhrrmrrhxcbx  ",
	" xxxbbccssxhrrmrrhxcbbx ",
	" xxxbbccssxhrrrrrhxcbbx ",
	" xxbbcccscxhhhhhhxxcbbx ",
	" xxbbcccscxxxxxxxxxcbbx ",
	" xxxxxxxbbbbbgggxxxxxxx ",
	" xhhhrrrrhhhhgxghhhhhhx ",
	" xhhhhhhhhhhhggghhhhhxx ",
	" xxxxxxxxxxxxxxxxxxxxx  ",
	"  xbcbbccccccccbbbxxx   ",
	"   xbbcccccccbbbbxxx    ",
	"    xxxbbbbbbbbxxxx     ",
	"       xxxxxxxxx        "
]
const FIST := [
	"   hhhh   ",
	"  hmllrhh ",
	" hmlpmlmrh",
	"hrmlmrlmrh",
	"hrmmrmmrrh",
	"hrmrhrrhh ",
	" hrrrrhh  ",
	"  hhhh    "
]
const BLADE := [
	"                       fff",
	"                 aaffffff ",
	"            vaaafffffff   ",
	"     dvvvaaaffffaaavv     ",
	" dddvvvvvvaaaavvvd        ",
	" dddvvvvvvvvvddd          ",
	"  dddvvvvddd              ",
	"    dddd                  "
]

var _body:Node2D
var _base:Transform2D
var _head:Texture2D
var _vest:Texture2D
var _knuckle:Texture2D
var _edge:Texture2D

static func _pixels(pattern:Array) -> Texture2D:
	var width:int = pattern[0].length()
	var sheet:=Image.create_empty(width,pattern.size(),false,Image.FORMAT_RGBA8)
	for y in pattern.size():
		var row:String = pattern[y]
		for x in mini(width,row.length()):
			if row[x] != " ":
				sheet.set_pixel(x,y,PALETTE[row[x]])
	return ImageTexture.create_from_image(sheet)

func _init() -> void:
	_head = _pixels(HEAD)
	_vest = _pixels(VEST)
	_knuckle = _pixels(FIST)
	_edge = _pixels(BLADE)

func _line(a:Vector2,b:Vector2,width:float,color:Color) -> void:
	if a.distance_squared_to(b) > .5:
		_body.draw_line(a.round(),b.round(),color,width)

func _box(x:float,y:float,w:float,h:float,color:Color) -> void:
	_body.draw_rect(Rect2(x,y,w,h),color)

func _leg(hip:Vector2,foot:Vector2,front:bool,fall:float) -> void:
	var ankle:=foot-Vector2(1,4.7)
	var axis:=ankle-hip
	var bend:=sqrt(maxf(0,14.5*14.5-.25*axis.length_squared()))
	var knee:=hip.lerp(ankle,.52)+axis.orthogonal().normalized()*bend
	knee=knee.lerp(Vector2(lerpf(hip.x,foot.x,.51),minf(hip.y,ankle.y)-(9 if front else 5)),fall)
	knee.y=minf(-9,knee.y)
	if not front: knee.x-=4*(1-fall)
	var fabric:=SLATE if front else COAT
	_line(hip,knee,13,INK)
	_line(knee,ankle,10,INK)
	_body.draw_circle(knee.round(),5.8,INK)
	_line(hip,knee,10,fabric)
	_line(knee,ankle,8,BOOT)
	_body.draw_circle(knee.round(),4.7,fabric)
	_line(hip+Vector2(-3,1),knee+Vector2(-2,0),3,COAT if front else BOOT)
	_line(knee+Vector2(1,1),knee.lerp(ankle,.49),7,COAT)
	_line(knee+Vector2(3,-2),knee+Vector2(-1,2),1,Color("494142") if front else SLATE)
	_line(ankle.lerp(knee,.12),ankle.lerp(knee,.36),8,Color("6c5950") if front else Color("4d413d"))
	_body.draw_set_transform_matrix(_base*Transform2D(-.83*fall,(foot-Vector2(0,3*fall)).round()))
	_box(-4,-5,10,5,INK)
	_box(2,-4,7,4,INK)
	_box(8,-3,3,3,INK)
	_box(-3,-5,7,3,BOOT)
	_box(1,-4,6,2,COAT)
	_box(5,-3,4,1,SLATE)
	_body.draw_set_transform_matrix(_base)

func _arm(shoulder:Vector2,grip:Vector2,near:bool,fall:float) -> void:
	# Continuous two-link bend. When the staff sweeps through a shoulder,
	# cross-fade to the tucked elbow before the projected arm changes sides.
	var line:=grip-shoulder
	var amount:=sqrt(maxf(0,16*16-line.length_squared()*.25))
	var bend:=-line.orthogonal().normalized()
	var tucked:=Vector2(-.93,.38) if near else Vector2(-.33,.91)
	var folding:=tucked.lerp(bend,smoothstep(2,15,line.length()))
	if near:
		# A trailing elbow lowers as the shaft returns to the belt.
		folding=folding.lerp(Vector2(-1,-.05),smoothstep(2,15,line.y)*smoothstep(1,16,-line.x))
	else:
		folding.x*=1.0-.86*smoothstep(9,23,line.y)
	var elbow:=shoulder.lerp(grip,.53)+amount*folding
	elbow.y=minf(elbow.y,-5)
	elbow.y=lerpf(elbow.y,minf(-5,elbow.y+6),fall)
	var shade:=RUSSET if near else HIDE
	var flesh:=SKIN if near else RUSSET
	var glint:=LIGHT if near else SKIN
	_line(shoulder,elbow,10,HIDE)
	_line(elbow,grip,8,HIDE)
	_body.draw_circle(shoulder.round(),5.5,HIDE)
	_body.draw_circle(elbow.round(),4.4,HIDE)
	_line(shoulder,elbow,8,flesh)
	_line(elbow,grip,6,flesh)
	_body.draw_circle(shoulder.round(),4.6,flesh)
	_body.draw_circle(elbow.round(),3.6,flesh)
	var upper:=elbow-shoulder
	var lower:=grip-elbow
	var normal:=upper.orthogonal().normalized()
	var fore:=lower.orthogonal().normalized()
	_line(shoulder,shoulder+upper*.72,7,flesh)
	_line(shoulder+Vector2(-1,-2),shoulder+upper*.62+Vector2(-1,-2),3,glint)
	_line(shoulder+upper*.39,shoulder+upper*.68,4,glint)
	_line(shoulder+upper*.18+normal*3.2,shoulder+upper*.54+normal*3.2,1,shade)
	_line(elbow-upper*.14,elbow+lower*.11,4,flesh)
	_line(elbow+lower*.12+Vector2(0,-1),elbow+lower*.66+Vector2(0,-1),3,glint)
	_line(elbow+lower*.28+fore*2,elbow+lower*.56+fore*2,1,shade)
	if near:
		_box(roundf(shoulder.x)-2,roundf(shoulder.y)-4,3,1,Color("d4885c"))
		_box(roundf(elbow.x)-2,roundf(elbow.y)+1,3,1,shade)
	_line(elbow.lerp(grip,.73),elbow.lerp(grip,.9),7,shade)
	_line(elbow.lerp(grip,.76),elbow.lerp(grip,.84),7,HIDE)

func _pole(hand:Vector2,angle:float,scale:float,tail:float) -> void:
	var anchor:=_base*Transform2D(angle,hand)
	_body.draw_set_transform_matrix(anchor)
	# When checked, slide the shaft through the fist. The steel stays full size.
	var edge_scale:=minf(1,scale*2) if _body.rebound>0 or _body._action=="thrust" else scale
	var slide:=58*(edge_scale-scale)
	tail+=slide
	_box(-tail,-2,tail+35*edge_scale-slide,4,Color("0e0d11"))
	_box(-tail,-2,tail+35*edge_scale-slide,1,Color("352620"))
	_box(-tail,-2,3,4,Color("493430"))
	_box(-tail+3,-2,1,4,Color("161316"))
	_body.draw_set_transform_matrix(anchor.translated_local(Vector2(-slide,0)).scaled_local(Vector2(edge_scale,1)))
	_box(21,-2,2,4,Color("a39b90"))
	_box(24,-2,2,4,Color("413e40"))
	_box(29,-2,4,4,Color("696571"))
	_box(32,-3,2,6,Color("aaa7b2"))
	_body.draw_texture(_edge,Vector2(32,-4))
	_box(34,-2,3,1,Color("dbd4c1"))
	_body.draw_set_transform_matrix(_base)

func _face(neck:Vector2,angle:float,action:String,clock:float,gust:float,heat:float) -> void:
	var at:=neck+Vector2(2,-9).rotated(angle)
	at.y=minf(at.y,-10)
	_body.draw_set_transform_matrix(_base*Transform2D(angle,at.round()))
	var tail:=Vector2(-13-gust*3,1+roundf(2*sin(clock*8))-gust*4)
	if action=="dead": tail=Vector2(-6,2)
	_line(Vector2(-7,-2),tail,3,INK)
	_line(tail,tail+Vector2(-4,-2+sin(clock*9)),2,COAT)
	_box(-11,-5,5,5,INK)
	_body.draw_texture(_head,Vector2(-10,-11))
	if action=="dead" or action=="stun":
		_box(3,0,4,2,HIDE)
		_box(3,1,4,1,INK)
	elif heat > .2:
		_box(3,0,3,2,Color(1,.96,.72,.85))
	_body.draw_set_transform_matrix(_base)

func paint(body:Node2D,pose:Array,face:int,action:String,phase:float,clock:float,gust:float,heat:float) -> void:
	_body=body
	_base=Transform2D.IDENTITY.scaled(Vector2(face,1))
	_body.draw_set_transform_matrix(_base)
	var hip:=Vector2(pose[1],pose[2])
	var tilt:=deg_to_rad(pose[3])
	var fall:=smoothstep(.12,.68,phase) if action=="dead" else 0.0
	var hand:=Vector2(pose[4],pose[5])
	var angle:=deg_to_rad(pose[6])
	var ratio:float = pose[11] if pose.size()>11 else 1.0
	if "_length" in body:
		ratio=body.get("_length")
	var ray:=Vector2.from_angle(angle)
	if ray.y>.01:
		ratio=minf(ratio,(-hand.y-2)/(58*ray.y))
	var tail:=51.0
	if ray.y<-.01:
		tail=minf(tail,(-hand.y-2)/(-ray.y))
	var spine:=Transform2D(tilt,hip)
	var front:=spine*Vector2(8,-21)
	var rear:=spine*Vector2(-7,-21)
	rear.y=minf(rear.y,-6.0)
	var to_grip:=hand-rear
	var cross:=to_grip.cross(ray)
	var span:=lerpf(34,29,smoothstep(46,68,-hand.y))
	span=lerpf(span,27,body.rebound)
	var reach:=to_grip.dot(ray)+sqrt(maxf(0,span*span-cross*cross))
	var space:=lerpf(33.0,19.0,absf(ray.y))
	var other:=hand-ray*clampf(minf(space,reach),minf(tail,9),tail)
	var overhead:=hand.y < -50 and ray.x < -.10
	var grounded:=fall > .85
	if grounded: _pole(hand,angle,ratio,tail)
	_leg(hip+Vector2(-5,0),Vector2(pose[9],pose[10]),false,fall)
	_leg(hip+Vector2(4,0),Vector2(pose[7],pose[8]),true,fall)
	_arm(front,hand,false,fall)
	_body.draw_set_transform_matrix(_base*spine)
	_body.draw_texture(_vest,Vector2(-12,-26))
	if overhead:
		_pole(hand,angle,ratio,tail)
		_body.draw_texture(_knuckle,hand.round()-Vector2(5,4),Color(.87,.85,.83))
	var nod:=tilt*lerpf(.29,1.0,fall)
	if action=="stun": nod+=.27
	_face(spine*Vector2(4,-25),nod,action,clock,gust,heat)
	_arm(rear,other,true,fall)
	if not overhead and not grounded: _pole(hand,angle,ratio,tail)
	if not overhead: _body.draw_texture(_knuckle,hand.round()-Vector2(5,4),Color(.87,.85,.83))
	_body.draw_texture(_knuckle,other.round()-Vector2(5,4))
	_body.draw_set_transform_matrix(Transform2D.IDENTITY)
	_body=null
