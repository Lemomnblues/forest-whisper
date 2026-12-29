extends RefCounted
## 兵刃相撞。不对称的火花分两拍，先沿武器接触面弹出亮刺，再分裂为小片。
## 所有方向都以防守方朝向为基准，第二刀和第三刀撞在枪杆上时向反侧飞散。
const CORE:=Color("fffee1")
const LIME:=Color("fff995")
const YELLOW:=Color("ffda53")
const HEAT:=Color("ff8b28")
const ASH:=Color("c54122")
# For each splinter, angle in degrees, reach and base width. Negative angles go up.
const BLOCK:=[
	[-132,58,3],[-126,42,1],[-95,27,3.3],[-56,33,1.5],[-24,19,2.6],
	[28,12,1.2],[67,37,1.3],[89,43,2.8],[142,24,1.6],[163,17,1],[-175,23,1.2]]
const PARRY:=[
	[-161,59,3.2],[-138,28,2.3],[-129,42,1.4],[-112,51,2.1],[-100,22,1.5],
	[-61,40,1.9],[-38,30,4.1],[-26,19,1.6],[19,24,1.6],[37,39,2.2],
	[74,29,1.9],[97,42,2.9],[107,24,1.3],[157,20,1.4]]
# 飞弹弹反时长火星向来路挑起，横扫则朝刃口上下两端弹开。
const BOLT:=[
	[-132,42,1.6],[-110,32,1.5],[-91,55,3.2],[-69,48,1.4],[-53,54,1.1],
	[-18,25,2.2],[12,20,1.2],[38,32,2.4],[55,43,1.2],[84,33,2.5],[157,13,1.5]]
const SWEEP:=[
	[-116,33,1.7],[-91,48,2.7],[-83,36,1],[-50,19,2.8],[-39,42,1],
	[27,31,2.7],[62,39,1],[90,48,2.6],[101,41,1.1],[135,29,2.6],[162,23,1.2]]
const BIND:=[
	[-161,22,2.2],[-131,16,1.0],[-103,28,1.5],[-83,18,2],[-52,39,1.5],
	[-23,24,1.8],[-5,27,1],[11,26,1.2],[27,33,1.2],[54,17,1.8],[117,21,1.4]]
const REBOUND:=[
	[-151,40,1.1],[-107,27,2],[-80,46,1.9],[-40,29,1.2],[-7,28,1.9],[9,17,1.2],
	[23,46,2.1],[33,55,1.1],[44,43,1.6],[81,32,2.4],[136,20,1.2],[175,19,1.4]]

static func _ray(c,p:Vector2,v:Vector2,span:float,width:float,alpha:float,t:float,seed:float) -> void:
	if alpha<=.015:return
	var opening:=.69+.31*smoothstep(0,.038,t)
	var lift:=smoothstep(.017+.032*seed,.124+.041*seed,t)
	var start:=p+v*lift*span*(.77+seed*.19)
	var tip:=p+v*span*(opening+lift*.31)
	var normal:=v.orthogonal()*width*(1-lift*.88)
	var middle:=start.lerp(tip,.19)
	var chipped:=seed<.58 or lift>.28
	var point:=start.lerp(tip,.56+seed*.15) if chipped else tip
	var trunk:=Color(HEAT.lerp(YELLOW,1-lift),alpha*.81)
	c.draw_colored_polygon(PackedVector2Array([start-normal*.43,middle+normal*1.24,point,middle-normal*.85]),trunk)
	if t<.105:
		c.draw_colored_polygon(PackedVector2Array([start,middle+normal*.72,point,middle-normal*.54]),Color(CORE,alpha))
	c.draw_line(start,point,Color(CORE.lerp(LIME,lift),alpha),1)
	if chipped:
		var a:=point.lerp(tip,.12+.32*lift)
		var along:=tip-a
		c.draw_line(a,a+along*.52,Color(LIME,alpha),1.6 if seed<.35 else 1.0)
		c.draw_line(tip-along*.32,tip,Color(CORE,alpha),1.0)
	# The longest shavings peel into two uneven streaks. Vary the width
	# along the ray so the outer edge breaks into little pixel steps.
	if span>34 and (seed<.62 or width<1.45):
		var fork:=start.lerp(tip,.26+seed*.22)
		var bend:=v.orthogonal()*(1 if seed<.5 else -1)*(1.6+2*seed+lift*2.5)
		var elbow:=fork.lerp(tip,.41)+bend*.76
		var end:=fork.lerp(tip,.82)+bend
		var split:=alpha*smoothstep(.004,.026,t)
		c.draw_line(fork,elbow,Color(LIME,split*.92),1.75)
		c.draw_line(elbow,end,Color(LIME,split*.8),1)
		c.draw_rect(Rect2((end+v*3).round(),Vector2(2,1)),Color(CORE,alpha))
		c.draw_line(fork,tip.lerp(fork,.17),Color(LIME,alpha*.83),maxf(1,width*(.87-.59*lift)))
	if lift>.15:
		var flake:=(tip+v*(2+7*seed)).round()
		c.draw_rect(Rect2(flake,Vector2.ONE*ceilf(width*.74)),Color(LIME,alpha))

static func _fan(c,pos:Vector2,dir:int,profile:Array,rate:float,power:float,opacity:float,seed:float,strong:bool) -> void:
	var count:=52 if strong else 28
	for i in count:
		var r:=fposmod(1.718*i+seed,1)
		var h:=fposmod(2.394*i+seed*.85,1)
		var u:=(rate-.008-.055*h)/(.14+.22*r)
		if u<0 or u>=1:continue
		var key:Array=profile[(i*7+3)%profile.size()]
		var v:=Vector2.from_angle(deg_to_rad(key[0]+21*r-10))*Vector2(dir,1)
		var reach:float=(key[1]+12)*power*(.42+.71*h)
		var drift:=v*reach*(1.0-pow(1-u,3))
		var q:=(pos+drift+Vector2(0,(28*r+9)*u*u)).round()
		var a:=opacity*(1-smoothstep(.44,1,u))
		var tint:=CORE.lerp(LIME,smoothstep(.04,.25,u)).lerp(HEAT,smoothstep(.29,.65,u)).lerp(ASH,smoothstep(.6,.89,u))
		if i%3==0:
			# C-shaped glowing shavings peel back as the point of contact opens.
			var radius:=(1.43+sin(PI*u)*2.76)*(.72+.55*h)
			for k in 5:
				var angle:=h*TAU+u*(4+6*r)+k*.69
				var chip:=(q+Vector2.from_angle(angle)*Vector2(dir,1)*radius).round()
				c.draw_rect(Rect2(chip,Vector2.ONE*(2.4 if k<3 and u<.65 else 1.4)),Color(tint,a*(1-k*.13)))
		else:
			var length:=.6+pow(1-u,4)*(.6+r)*7*power
			c.draw_line(q,q-v*length,Color(tint,a*minf(1,.76+r)),1 if h<.73 else 2)
			c.draw_rect(Rect2(q,Vector2.ONE*(1 if r<.5 else 2)),Color(tint,a))
		if i%4==0:c._light(q,16,14,Color(HEAT,a*.43))

# Wedges of hot metal split from the centre, with a yellow edge against the
# darker chips. Each has a short curved path and its own break-off time.
static func _fragments(c,p:Vector2,dir:int,t:float,scale:float,opacity:float,seed:float,heavy:bool) -> void:
	for j in (14 if heavy else 9):
		var h:=fposmod(7.17*j+seed,1.0)
		var k:=fposmod(2.387*j+seed,1.0)
		var u:=(t-h*.038)/(.127+.11*k)
		if u<=0 or u>=1:continue
		var a:=opacity*(1-smoothstep(.37,.97,u))
		var v:=Vector2.from_angle(-2.34+j*2.42+seed*.38)*Vector2(dir,1)
		var side:=v.orthogonal()
		var q:=p+v*(5+u*(46-18*u))*(.74+.51*h)*scale+side*(h-.5)*u*22
		var w:=(1+2.5*h)*(1-u*.72)*scale
		var length:=(1.5+k*11)*(1-u*.67)*scale
		var tint:=LIME.lerp(YELLOW,smoothstep(.10,.4,u)).lerp(HEAT,smoothstep(.4,.78,u))
		c.draw_colored_polygon(PackedVector2Array([q-v*w,q+side*w,q+v*length,q-side*w*.7]),Color(tint,a))
		c.draw_line(q,q+v*length*.64,Color(CORE,a),1.3)
		c.draw_rect(Rect2((q+side*3+v*length*.96).round(),Vector2.ONE*(1+roundf(k))),Color(tint,a*.93))

static func draw(c,pos:Vector2,dir:int,power:float,t:float,age:float,mode:String,seed:float,metal:=Vector2.ZERO) -> void:
	if t>.43:return
	var perfect:=mode=="perfect" or mode=="bolt"
	var heavy:=mode=="slash3"
	var meeting:=mode.begins_with("slash")
	var broken:=mode=="break"
	var profile:=PARRY if perfect else (REBOUND if heavy else (BIND if meeting else BLOCK))
	if mode=="bolt":profile=BOLT
	if mode in ["chop","sweep"]:profile=SWEEP
	var mirror:= -dir if meeting else dir
	var scale:=power*(.63 if meeting and not heavy else 1.0)
	if perfect:scale*=.82
	var opacity:=.38 if c.reduced else 1.0
	# The floor of the flash burns out first. The long leading sparks stay
	# bright while both blades are locked, then shear away on release.
	var life:=t*.70+age*.30
	if perfect:life=t*.86-age*.08
	if mode=="bolt":life=t*.77-age*.062
	if broken:life*=1.55
	var hot:=opacity*(1-smoothstep(.027,.108,maxf(life,age*.43)))
	var flash:=opacity*(1-smoothstep(.028,.19,life))
	var intensity:=.7 if broken else 1.0
	if life<.19:
		c._light(pos,117*scale,92*scale,Color(HEAT,hot*.71*intensity))
		c._light(pos,56*scale,51*scale,Color(YELLOW,flash*.69*intensity))
		if not broken and (not meeting or heavy):
			# Narrow gold reflection, brightest next to the blades.
			c._light(pos,295*scale,6,Color(YELLOW,flash*.74))
			c._light(pos,145*scale,2,Color(CORE,flash*.58))
		for i in profile.size():
			var key:Array=profile[i]
			var r:=fposmod(i*.414+seed,1)
			var pitch:float=key[0]+(seed-.5)*8
			var v:=Vector2.from_angle(deg_to_rad(pitch))*Vector2(mirror,1)
			var a:=opacity*(1-smoothstep(.020+.037*r,.101+.084*r,life))
			_ray(c,pos,v,key[1]*scale*(.88+.2*r),key[2]*pow(scale,.54),a,life,r)
	if hot>.01:
		# A chipped white-hot seam (not a round flash) follows the struck metal.
		var axis:Vector2=metal if metal!=Vector2.ZERO else Vector2(.26*mirror,.97)
		var side:=axis.orthogonal()
		var span:=(8+8*smoothstep(0,.04,life))*scale
		var along:=pos+axis*span*1.78
		c.draw_colored_polygon(PackedVector2Array([pos-axis*span,pos+side*5*scale,along,pos-side*3*scale]),Color(LIME,hot*.88))
		c.draw_line(pos-axis*span*.78,along,Color(CORE,hot),2.2*scale)
		for i in 11:
			var t0:=i*.2-1
			var start:=pos+axis*(t0*span)
			var k:=fposmod(seed+i*.671,1)
			var w:=(1-absf(t0))*(3.5+8*k)*scale
			c.draw_line(start-side*w,start+side*w*.73,Color(CORE if i%3!=1 else LIME,hot),2)
		c._light(pos,27*scale,28*scale,Color(CORE,hot))
	if not broken:_fragments(c,pos,mirror,life,scale,opacity,seed,perfect or heavy)
	if perfect and age<.18:
		# A second, returning arc on the parrying edge. The larger shock front
		# is supplied by the scene's refraction shader.
		var open:=smoothstep(0,.15,age)
		var center:=pos-Vector2(11*dir,0)
		c._crescent(center,dir,Vector2(10+open*16,16+open*24),-1.48,.89,7*(1-open)+.8,opacity*(1-open),YELLOW,CORE)
	_fan(c,pos,mirror,profile,life,scale,opacity,seed,perfect or heavy)
