extends Node2D
## 林间旧驿。所有静态景片共用一套像素坐标，在第一帧绘制并缓存。
## 横向和纵向的视差由调用方传入的相机决定，光和落叶跟随游戏时钟。
const ORIGIN := Vector2(-48, -80)
const W := 968
const H := 488
var _rng := RandomNumberGenerator.new()
var _img: Image
static var _layers: Array[Texture2D] = []
var _camera := Vector2.ZERO
var _t := 0.0
static var _firelight: Texture2D

func _int(a:int, b:int) -> int:
	return _rng.randi_range(a,b)

func _roll(p:float) -> bool:
	return _rng.randf() < p

func _new():
	_img = Image.create(W,H,false,Image.FORMAT_RGBA8)

func _save():
	_layers.append(ImageTexture.create_from_image(_img))
	_img = null

func _box(x:int,y:int,w:int,h:int,c:Color):
	var l := maxi(0, x+48)
	var r := mini(W, x+48+w)
	var u := maxi(0, y+80)
	var d := mini(H, y+80+h)
	if r>l and d>u:
		_img.fill_rect(Rect2i(l,u,r-l,d-u),c)

func _line(x:int,y:int,x1:int,y1:int,c:Color,w:=1):
	var n := maxi(absi(x-x1),absi(y-y1))
	if not n:
		_box(x,y,w,w,c)
		return
	for i in n+1:
		var f := float(i)/n
		_box(roundi(lerpf(x,x1,f)),roundi(lerpf(y,y1,f)),w,w,c)

func _oval(x:int,y:int,w:int,h:int,c:Color):
	for i in range(-h,h+1):
		var dx := roundi(w*sqrt(maxf(0.0,1.0-pow(float(i)/(h+0.4),2))))
		_box(x-dx,y+i,dx*2+1,1,c)

func _palette(a:Array) -> PackedColorArray:
	var p:=PackedColorArray()
	for s in a:
		p.append(Color(s))
	return p

# Distinct overlapping clumps. Inner shadow, broken edge, upper ledge, sun flecks.
func _sprig(x:int,y:int,c:Color,dir:int,n:int):
	_box(x,y,n+1,2,c)
	_box(x+dir,y-1,n,1,c)
	if n>2:
		_box(x+2*dir,y-2,n-1,1,c)
		_box(x-dir+1,y+2,n-2,1,c)

func _spray(x:int,y:int,r:int,c:Color):
	var h:=maxi(2,roundi(r*0.69))
	_oval(x,y,r,h,c)
	for i in range(r+3):
		var a:=_rng.randf()*TAU
		var u:=x+roundi(cos(a)*r)
		var v:=y+roundi(sin(a)*h)
		_sprig(u,v,c,1 if cos(a)>0 else -1,_int(1,4))
		if _roll(0.25):
			_box(u+_int(-4,5),v+_int(-4,3),_int(1,2),1,c)

func _bough(x:int,y:int,w:int,h:int,p:PackedColorArray,dir:=1):
	_oval(x,y,w,h,p[0])
	for j in 14:
		var a:=j*PI/7
		var dx:=cos(a)*w + sin(j*7.1)*4
		var dy:=sin(a)*h + cos(j*7.1)*5
		_spray(x+roundi(dx),y+roundi(dy),_int(6,13),p[0])
	for j in range(22):
		var f:=_rng.randf_range(-0.95,0.9)
		var edge:=sqrt(1-f*f)
		var u:=x+roundi(w*f)
		var v:=y+roundi(h*edge*_rng.randf_range(-1.06,0.37))
		var s:=_int(8,16)
		_spray(u,v,s,p[1])
		if j%3==0:
			_sprig(u+dir*s,v+5,p[0],-dir,4)
			_sprig(u+dir*(s-5),v+7,p[0],-dir,3)
			_sprig(u+dir*(s-8),v-2,p[0],-dir,2)
		if _roll(0.52+dir*f*0.29) and v<=y+7:
			_spray(u+dir*3,v-_int(3,6),s-4,p[2])
			_sprig(u,v-3,p[1],dir,4)
			_sprig(u-5*dir,v-7,p[1],dir,2)
			if _roll(0.44):
				_spray(u+dir*6,v-_int(6,9),_int(2,6),p[3])
			for k in _int(2,6):
				_sprig(u+_int(-s,s),v+_int(-14,-3),p[_int(2,3)],dir,_int(1,3))

func _trunk(x:int,b:int,w:int,step_x:int,p:PackedColorArray,dir:int,rough:=false):
	var phase:=_rng.randf()*TAU
	var bark: Array = []
	for j in int(w/3)+1:
		bark.append([_rng.randf_range(-0.97,0.98), _int(-90,b-10), _int(22,144), p[_int(0,2)]])
	for y in range(-80,b):
		var f:=float(y+80)/(b+80)
		var cx:=x+roundi((1-f)*step_x+sin(y*0.024+phase)*w*0.18+cos(y*0.057)*w*0.038)
		var r:=maxi(2,int(w*(0.62+f*0.38+0.64*pow(f,10))) + roundi(0.6*sin(phase+y*0.17)))
		_box(cx-r,y,2*r,1,p[0])
		_box(cx-r+roundi(r*0.3*(dir+1)),y,roundi(1.38*r),1,p[1])
		for stripe in bark:
			if y>=stripe[1] and y<stripe[1]+stripe[2]:
				var amount:float=float(y-stripe[1])/stripe[2]
				var dx:=roundi(stripe[0]*r+sin(y*0.089)*1.2)
				_box(cx+dx,y,maxi(1,int(r*0.19*sin(amount*PI))),1,stripe[3])
		var lit:=sin(phase+y*0.039)+0.4*sin(y*0.12)+0.12
		if lit> -0.87:
			var thickness:=maxi(1,roundi(r*(0.1+lit*0.068)))
			_box(cx+dir*r-(thickness if dir>0 else 0),y,thickness,1,p[3] if lit>0.5 else p[2])
		if rough and _roll(0.048):
			var u:=cx+dir*r
			_line(u,y,u+_int(1,6)*dir,y-_int(2,11),p[1],2)

func _branch(x:int,y:int,end_x:int,end_y:int,size:int,p:PackedColorArray):
	var n:=absi(x-end_x)
	var dir:=1 if end_x>x else -1
	for i in range(n):
		var f:=float(i)/n
		var y0:=roundi(lerpf(y,end_y,pow(f,1.33))+sin(f*9)*size*0.23+sin(i*0.19))
		var s:=maxi(2,int(size*(1.03-f)))
		_box(x+i*dir,y0,1,s,p[0])
		_box(x+i*dir,y0,1,maxi(1,roundi(s*0.59)),p[1])
		if _roll(0.85):
			_box(x+i*dir,y0,1,maxi(1,roundi(s*0.13)),p[2])

func _vine(x:int,y:int,length:int,p:PackedColorArray):
	var phase:=_rng.randf()*TAU
	for j in length:
		var u:=x+roundi(1.3*sin(j*0.11+phase)+2.8*cos(j*0.054))
		_box(u,y+j,1,1,p[0])
		if _roll(0.23):
			var side:=1 if _roll(0.5) else -1
			_sprig(u+side*2-1,y+j,p[_int(1,2)],-side,_int(1,3))

func _distance():
	_new()
	for y in range(-80,408):
		var f:=smoothstep(-30,247,y)
		var c:=Color("60694e").lerp(Color("a7ad77"),f)
		_box(-48,y,W,1,c)
	var haze:=_palette(["778360","858e65","919970","a3a673"])
	for x in range(-20,860,22):
		_trunk(x+_int(-9,9),310,_int(4,10),_int(-46,46),haze,1)
	var back:=_palette(["465240","4e5946","586342","6e7852"])
	for x in range(-20,860,42):
		var u:=x+_int(-15,14)
		_trunk(u,293,_int(6,19),_int(-24,24),back,1 if x<382 else -1)
		var y:=_int(45,127)
		_branch(u,y,u+_int(36,99),y-_int(33,102),_int(5,14),back)
		_branch(u,y-35,u-_int(35,94),y-_int(71,140),8,back)
	_save()
	_new()
	var far:=_palette(["33483b","465940","536846","65744d"])
	for x in range(-22,843,47):
		_bough(x,_int(219,254),_int(30,60),_int(37,60),far)
	var tree:=_palette(["26362e","303c30","484f36","656344"])
	for a in [[-6,23,22],[64,21,-34],[108,9,11],[162,29,-11],[204,8,23],[269,17,-12],[338,11,-15],[447,30,26],[506,10,-12],[574,33,22],[661,13,35],[743,23,-10],[820,28,43]]:
		var x:int=a[0]
		var d:=1 if x<390 else -1
		var y:=_int(72,152)
		_branch(x+roundi(a[2]*0.5),y-16,x+_int(53,111)*d,y-_int(57,134),a[1],tree)
		_trunk(x,303,a[1],a[2],tree,d)
	for i in 12:
		_vine(_int(0,842),11,_int(70,171),far)
	for x in range(-32,862,62):
		_bough(x,_int(-7,46),_int(46,75),_int(48,74),far,-1 if x>470 else 1)
	_save()

func _framing():
	_new()
	var wood:=_palette(["1f2926","2b3228","484633","766740"])
	var shadow:=_palette(["192e28","243e30","385134","547038"])
	var leaf:=_palette(["234030","365334","54713f","7f9655"])
	var summer:=_palette(["395539","587542","80984d","b4c16c"])
	for x in range(-18,882,55):
		_bough(x,_int(242,269),_int(39,68),_int(37,61),shadow)
	_branch(320,181,454,18,36,wood)
	_branch(299,164,191,76,19,wood)
	_branch(701,187,522,40,29,wood)
	_trunk(67,309,44,-33,wood,1,true)
	_trunk(294,306,38,34,wood,1,true)
	_trunk(725,306,62,-29,wood,-1,true)
	for a in [[95,25,118],[91,20,128],[207,13,147],[267,44,116],[364,45,117],[405,31,67],[583,23,100],[596,25,119],[634,14,166],[745,90,84],[779,54,133]]:
		_vine(a[0],a[1],a[2],leaf)
	for x in range(-20,920,53):
		_bough(x,_int(266,298),_int(36,59),_int(34,55),shadow)
	for a in [[32,215,48,44],[108,216,40,33],[135,255,56,48],[249,238,62,31],[292,209,36,43],[334,233,48,23],[460,250,39,24],[529,221,42,34],[608,191,71,37],[686,170,37,38],[777,163,73,54],[849,204,49,43]]:
		_bough(a[0],a[1],a[2],a[3],leaf,1 if a[0]<360 else -1)
	for x in range(-20,950,65):
		_bough(x,_int(-49,-12),_int(53,81),_int(45,66),shadow)
	for a in [[-10,59,63,52],[89,26,79,36],[166,77,45,28],[229,40,69,46],[291,83,56,51],[336,121,28,30],[355,68,50,29],[402,22,42,28],[556,20,50,36],[630,56,74,48],[703,80,57,38],[791,36,68,59],[863,58,56,45]]:
		_bough(a[0],a[1],a[2],a[3],leaf,1 if a[0]<461 else -1)
	for a in [[215,27],[289,50],[339,106],[358,59],[396,28],[436,-2],[549,-8],[581,34],[654,65],[724,69]]:
		_bough(a[0],a[1],35,23,summer,1 if a[0]<461 else -1)
	_save()

func _light():
	_new()
	# Broken canopy slits. The brightest column is feathered at both edges.
	var slits: Array = [
		[110,0.64,29,0.13],[165,0.65,14,0.11],[210,0.65,28,0.087],[232,0.65,4,0.055],
		[403,0.58,18,0.065],[436,0.59,4,0.059],[455,0.58,24,0.13],
		[477,0.63,38,0.37],[498,0.62,12,0.17],[523,0.56,8,0.19],
		[548,0.56,3,0.091],[580,0.55,21,0.093],[731,0.51,35,0.12]]
	for y in range(-80,300):
		var fade:=1.0-smoothstep(25,320,y)*0.98
		var brightness:=PackedFloat32Array()
		brightness.resize(W)
		for s in slits:
			var cx:=48+float(s[0])-float(s[1])*y
			var w:=float(s[2])*(1.0+maxf(0.0,y*0.002))
			for x in range(maxi(0,int(cx-w*2)),mini(W,int(cx+w*2)+1)):
				var f:=(x-cx)/w
				brightness[x]+=float(s[3])*exp(-f*f)
		for x in range(W):
			var glow:=0.38*exp(-pow((x-532.0+y*0.49)/116.0,2)-pow((y-3.0)/100,2))
			var a:=minf(0.94,glow+brightness[x]*fade)
			if a>0.004:
				_img.set_pixel(x,y+80,Color(1.0,0.97,0.72,a))
	_save()
	_img=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			_img.set_pixel(x,y,Color(1.0,0.53,0.08,0.5*pow(maxf(0.0,1.0-Vector2(x-32,y-32).length()/32),2)))
	_firelight=ImageTexture.create_from_image(_img)
	_img=null

func _stake(x:int,y:int,h:int):
	_box(x,y,7,h,Color("221f1b"))
	_box(x+1,y-2,4,h,Color("543f2b"))
	_box(x+4,y+1,1,h-3,Color("83603a"))
	for i in int(h*0.24):
		_box(x+_int(1,5),_int(y,y+h-7),1,_int(2,8),Color("3d3023"))
	for i in [5,6,9,10]:
		_line(x-1,y+i,x+7,y+i-1,Color("927847") if i%2==1 else Color("6d4f32"))

func _rock(x:int,y:int,w:int,h:int):
	var p:=_palette(["192626","29362f","3f4939","66704b"])
	var tilt:=_rng.randf_range(-0.31,0.31)
	for i in h:
		var r:=maxf(0.0,1.0-float(i)/h)
		var dx:=roundi(w*(1.0-pow(r,3)*0.51))
		var l:=x-dx+roundi(i*tilt)
		_box(l-1,y-i,2*dx+2,1,p[0])
		_box(l+1,y-i,roundi(dx*(1.0+r*0.42)),1,p[1])
		_box(l+1,y-i,roundi(dx*0.64),1,p[2])
		if r>0.78:
			_box(l+1,y-i,dx+_int(-1,2),1,p[3])

func _ruins():
	_new()
	for a in [[80,286,25,21],[53,285,17,28],[115,284,13,11],[304,286,13,9],[541,285,13,8],[697,284,19,25],[670,284,12,14],[782,211,20,19],[813,209,12,13]]:
		_rock(a[0],a[1],a[2],a[3])
	for a in [[337,218,359,239],[337,257,362,226],[86,239,154,187],[142,211,111,184]]:
		_line(a[0],a[1]+1,a[2],a[3]+1,Color("241f19"),5)
		_line(a[0],a[1],a[2],a[3],Color("695032"),3)
		_line(a[0],a[1],a[2],a[3],Color("83643b"))
	_stake(334,211,80)
	_stake(357,201,89)
	_stake(143,182,111)
	_stake(69,225,68)
	_stake(92,219,71)
	_box(44,249,68,4,Color("3c3025"))
	_box(42,247,72,2,Color("70573a"))
	_box(18,183,142,5,Color("2e241e"))
	var x:=18
	while x<165:
		var l:=mini(166-x,_int(10,24))
		var y:=_int(179,181)
		_box(x,y,l,6,Color("32251f"))
		_box(x+1,y,l-2,4,Color("785639"))
		_box(x+1,y,l-2,1,Color("b09356"))
		_box(x+_int(1,4),y+2,_int(2,8),1,Color("4d3528"))
		x+=l
	for k in 13:
		_sprig(_int(28,120),_int(176,180),Color("657533"),1,3)
	var c:=_palette(["26432e","436634","759339","b2bc57"])
	for a in [[39,178,64],[43,179,36],[124,186,27],[133,188,34],[336,210,32],[357,202,19]]:
		_vine(a[0],a[1],a[2],c)
	# Low, iron-bound brazier at the foot of the bank.
	for side in [-1,1]:
		_line(620+side*9,274,620+side*12,283,Color("281f1b"),4)
		_line(621+side*10,275,621+side*12,282,Color("996038"))
	_oval(620,271,14,8,Color("262323"))
	_oval(620,270,12,6,Color("503931"))
	_oval(620,269,8,7,Color("392e2b"))
	_oval(620,266,16,3,Color("261f21"))
	_oval(620,266,14,1,Color("dc672b"))
	_box(605,268,31,2,Color("90683b"))
	_box(609,275,23,1,Color("785438"))
	_box(607,268,5,1,Color("ffb648"))
	_save()

func _grass(x:int, y:int, h:int, color:Color, tip:Color):
	var angle:=_rng.randf_range(-0.52,0.65)
	for i in h:
		var p:=float(i)/h
		var u:=x+roundi(h*(p*angle*0.5+p*p*angle*0.5))
		var w:=1+int((1-p)*3.1)
		_box(u,y-i,w,1,tip if p>0.68 else color)

func _flower(x:int,y:int):
	var h:=_int(5,13)
	var d:=_int(-3,3)
	_line(x,y,x+d,y-h,Color("83a64b"))
	_box(x+d-1,y-h-1,3,3,Color("cb8a3e"))
	_box(x+d-1,y-h-2,2,2,Color("ffefac"))
	_box(x+d+1,y-h-1,1,2,Color("fff8df"))

func _soil(l:int,r:int,y:int):
	var soil:=_palette(["0e1719","142020","192b25","293931","384133"])
	var green:=_palette(["172b24","254630","416736","648535","93ad43","c8d361"])
	_box(l,y,r-l,406-y,soil[0])
	for i in int((r-l)*0.60):
		var x:=_int(l,r)
		var rad:=_int(4,21)
		var d:=_int(12,47)
		_oval(x,y+d,rad,_int(4,14),soil[1] if d>29 else soil[2])
	for i in range(l,r,3):
		var depth:=_int(5,20)
		_line(i,y+2,i-_int(0,5),y+depth,soil[_int(2,4)],_int(1,3))
		if _roll(0.19):
			var a:=i
			for n in _int(3,7):
				var b:=a+_int(-7,2)
				_line(a,y+depth,b,y+depth+6,soil[1] if depth>42 else soil[_int(2,3)],2 if n<2 else 1)
				a=b
				depth+=6
	for i in range(l,r):
		if _roll(0.55):
			_grass(i,y+2,_int(5,15),green[1],green[_int(1,3)])
	for i in range(3):
		for x in range(l,r):
			if _roll(0.78):
				var b:=_int(0,1)+i
				var d:=_int(0,6)+11-5*i+roundi(sin(x*0.11))
				_grass(x,y+d,_int(4,11),green[b],green[b+1])
	for i in range(l,r,2):
		if _roll(0.8):
			var a:=_int(3,4)
			_box(i,y+_int(-1,2),_int(1,4),1,green[a])
		if _roll(0.12):
			_box(i,y-1,2,1,green[5])

func _terrain():
	_new()
	_soil(-48,920,284)
	_soil(-48,28,176)
	_soil(722,920,209)
	var ivy:=_palette(["1f3728","3e6235","658735","9cae45"])
	for a in [[28,176,108,1],[722,209,75,-1]]:
		var dir:int=a[3]
		for j in range(3,a[2],5):
			var x:int=a[0]+dir*_int(-3,3)
			var y:int=a[1]+j
			_box(x-6,y,12,8,Color("1a2a23"))
			_sprig(x-3,y,ivy[_int(0,1)],-dir,4)
			_sprig(x+dir*3-1,y-1,ivy[_int(1,2)],-dir,3)
		_vine(a[0]+dir*7,a[1],a[2]-15,ivy)
	for a in [[57,284],[198,284],[236,284],[310,284],[374,284],[562,284],[664,284],[744,209],[819,209]]:
		for k in _int(2,5):
			_flower(a[0]+_int(-9,9),a[1])
	for x in range(-48,920):
		var d:=roundi(2.0*sin(0.087*x)+2.8*cos(0.033*x)+cos(0.8*x))
		var y:=284 if x>27 and x<722 else (176 if x<=27 else 209)
		var end:=y+21+d+_int(-2,3)
		_line(x,end,x-5,end+9,Color("111d1c"),2)
		_box(x,end+8,1,408-end-8,Color("0f1718"))
	for x in [28,722]:
		for n in 29:
			var y:=_int(278,310)
			_sprig(x+_int(-6,6),y,Color("17241e"),1,4)
	for j in [-6,175,401,695,883]:
		for i in 30:
			var x:=_int(j-48,j+48)
			_grass(x,373,_int(16,36),Color("0b1214"),Color("0d1918"))
	_save()

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	if not _layers.is_empty():
		return
	_rng.seed=129031
	_distance()
	_framing()
	_light()
	_ruins()
	_terrain()

func show_frame(camera:Vector2,t:float):
	_camera=camera
	_t=t
	queue_redraw()

func _draw():
	if _layers.is_empty():
		return
	var depths:=[0.14,0.34,0.65,0.59,1.0,1.0]
	for i in _layers.size():
		var parallax:=(_camera*(1.0-float(depths[i]))).round()
		var opacity:=0.945+0.05*sin(_t*0.76) if i==3 else 1.0
		draw_texture(_layers[i],ORIGIN+parallax,Color(1,1,1,opacity))
	draw_texture(_firelight,Vector2(588,232),Color(1,1,1,0.87+sin(_t*11)*0.12))
	for j in 9:
		var f:=fposmod(_t*(2.1+0.13*j)+j*0.37,1)
		var x:=620+roundi(sin(j*9.3)*9+f*3*sin(_t*6+j))
		var y:=265-roundi(f*(7+4*sin(j*3.6)))
		draw_rect(Rect2(x,y,3-2*f,267-y),Color(1,0.38+f*0.45,0.12,1-f*0.92))
	for i in 58:
		var p:=Vector2(fposmod(i*381.72+_t*5.1+sin(i+0.79*_t)*9,940)-35,fposmod(i*199.28-_t*3.9+sin(i+0.61*_t)*8,347)-61)
		var a:=0.30+0.28*cos(_t*1.7+i)
		var size:=2 if i%7==0 else 1
		draw_rect(Rect2(p.round(),Vector2.ONE*size),Color(1,0.96,0.66,a))
	for i in 10:
		var f:=fposmod(i*0.371+_t*(0.049+0.006*(i%5)),1)
		var x:=roundi(fposmod(i*561.37+f*94+sin(24*f+i)*14,920)-30)
		var y:=roundi(f*352-64+5*sin(i+40*f))
		var s:=roundi(cos(f*37+i)*2)
		var c:=Color("a1be4f") if i%3==0 else Color("7b993c")
		c.a=minf(0.87,4.0-4.0*f)
		draw_rect(Rect2(x,y,4,1),c)
		draw_rect(Rect2(x+2,y+signi(s),3,1),c)
		draw_rect(Rect2(x+4,y+s,2,1),c)
