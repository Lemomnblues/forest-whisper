extends Node2D
## The portrait and vine have a separate canvas so the finished wreath stays cached.
const ART:=preload("res://whisper/golden_portrait.png")
const INK:=Color("18211d")
const ROOT:=Color("133127")
const GOLD:=Color("fada86")
const DELAY:=.16
const GROW:=1.34
const OPEN:=.24
# Location on the stem, leaf direction in degrees, length. Alternate between the rim and the forest.
const LEAVES:=[
	[.02,4,15],[.06,70,14],[.105,121,11],[.14,31,15],[.19,166,15],
	[.26,107,12],[.3,194,15],[.36,151,18],[.405,86,12],[.45,212,15],
	[.5,145,18],[.54,244,13],[.61,195,17],[.67,291,13],[.72,229,16],
	[.79,187,12],[.825,267,17],[.88,337,12],[.91,254,11],[.95,313,15]
]
var growth:=0.

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func show_at(elapsed:float,reduced:bool) -> void:
	var t:=1.+OPEN/GROW if reduced else clampf((elapsed-DELAY)/GROW,0.,1.+OPEN/GROW)
	if t<1.:t-=.36*sin(t*TAU)/TAU
	if growth!=t:
		growth=t
		queue_redraw()

func _draw() -> void:
	draw_circle(Vector2(0,2),54,Color("071411cf"),true,-1,true)
	draw_circle(Vector2.ZERO,53,Color("281921"),true,-1,true)
	draw_circle(Vector2.ZERO,51,Color("9b6239"),true,-1,true)
	draw_arc(Vector2.ZERO,50,1.9,5.95,60,GOLD,2,true)
	draw_circle(Vector2.ZERO,48,Color("342128"),true,-1,true)
	draw_circle(Vector2.ZERO,46,Color("204b40"),true,-1,true)
	# Clip the shoulders along the bottom arc only. Keep the original hair and curl above it.
	var contour:=PackedVector2Array([Vector2(-62,-80),Vector2(62,-80),Vector2(62,-18)])
	for i in 49:
		contour.append(Vector2.from_angle(i*PI/48)*47)
	contour.append(Vector2(-62,-18))
	var uv:=PackedVector2Array()
	for p in contour:uv.append((p+Vector2(79,80))/158.)
	draw_polygon(contour,PackedColorArray([Color.WHITE]),uv,ART)
	draw_arc(Vector2.ZERO,47,0,PI,60,Color("41222a"),2,true)
	draw_arc(Vector2.ZERO,48,.04,PI-.04,60,GOLD,1.5,true)
	draw_arc(Vector2.ZERO,51,.38,1.78,32,Color("ffd488"),1.5,true)
	if growth>0:_vine()

func _stem(t:float) -> Vector2:
	# A little radial variation lets the shoot cross the rim rather than trace a perfect ring.
	return Vector2.from_angle(.56+4.10*t)*(52.+2.5*sin(20*t)+1.8*sin(34*t))

func _vine() -> void:
	var tip:=minf(growth,1.)
	var path:=PackedVector2Array()
	for i in 97:
		path.append(_stem(minf(tip,i/96.)))
		if i>=96.*tip:break
	draw_polyline(path,ROOT,6,true)
	draw_polyline(path,Color("638739"),3.5,true)
	draw_polyline(path,Color("cfce67"),1.2,true)
	# Small spiral offshoots unfurl behind the growing tip.
	for at in [.31,.65]:
		var k:=smoothstep(at,at+.2,growth)
		if k==0:continue
		var base:=_stem(at)
		var center:=base+base.normalized()*7.
		var curl:=PackedVector2Array()
		for i in 25:
			var t:=i*k/24.
			curl.append(center+(base-center).rotated(-t*TAU*1.1)*(1.-.8*t))
		draw_polyline(curl,ROOT,3,true)
		draw_polyline(curl,Color("c3d169"),1.4,true)
	for i in LEAVES.size():
		var leaf:Array=LEAVES[i]
		var k:=smoothstep(leaf[0],leaf[0]+OPEN/GROW,growth)
		if k<.04:continue
		var angle:=deg_to_rad(leaf[1])+.45*(1-k)
		_leaf(_stem(leaf[0]),Vector2.from_angle(angle)*leaf[2]*k,i)
	for at in [.135,.42,.755,.985]:
		var k:=smoothstep(at,at+OPEN/GROW,growth)
		if k<.04:continue
		var p:=_stem(at)
		var r:=k*(5.1 if at==.42 else 3.7)
		draw_circle(p,r+1.2,INK,true,-1,true)
		for i in 5:
			draw_circle(p+Vector2.from_angle(i*TAU/5)*r*.65,r*.45,Color("fff6c7"),true,-1,true)
		draw_circle(p,r*.43,Color("e89934"),true,-1,true)
	if tip<1:
		draw_circle(path[-1],2.4,GOLD,true,-1,true)

func _leaf(p:Vector2,v:Vector2,i:int) -> void:
	var n:=v.orthogonal()*(.31 if i%2==0 else -.31)
	var mid:=p+v*.54
	var edge:=PackedVector2Array([p,p+v*.23+n*.78,mid+n,p+v,p+v*.68-n*.68,p+v*.32-n*.72,p])
	draw_colored_polygon(edge,Color("347051") if i%3 else Color("588637"))
	draw_colored_polygon(PackedVector2Array([p,edge[1],edge[2],p+v,mid-n*.07]),
		Color("94cf79") if i%3 else Color("c3db69"))
	draw_polyline(edge,ROOT,1.45,true)
	draw_line(p,mid+v*.16,Color("f2ee95"),.95,true)
