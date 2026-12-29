extends RefCounted
## 刀和残像使用同一条路径。每行是一张高速挥刀的关键姿态，单位为场景像素。
## 刀尖 x/y，手腕 x/y，以及刃面在侧视图内缘的 x/y。坐标均相对双脚。
## 刀身朝镜头转动时，缩短投影，保持刀柄和手重合。最后一段留给收腕。
const LEVEL := [
	[-44,-3, -15,-27, -44,-3],[-20,-3, -7,-28, -20,-4],[9,-5, 5,-28, 9,-7],
	[35,-9, 15,-27, 33,-12],[56,-16, 24,-28, 51,-22],[69,-25, 29,-29, 57,-29],
	[73,-34, 31,-31, 55,-34],[67,-44, 28,-33, 50,-38],[53,-53, 18,-34, 43,-40],
	[32,-58, 11,-34, 28,-42],[8,-60, 6,-35, 9,-44],[-12,-59, 3,-35, -10,-43],
	[-29,-55, 0,-35, -24,-42],[-44,-47, -4,-34, -42,-43]]
const OVER := [
	[-55,-30, -17,-33, -55,-30],[-42,-48, -16,-40, -42,-49],[-25,-66, -11,-44, -24,-66],
	[-5,-81, -3,-46, -4,-79],[16,-90, 7,-49, 14,-82],[35,-89, 16,-51, 24,-77],
	[53,-81, 23,-51, 33,-70],[66,-68, 29,-48, 37,-60],[72,-51, 31,-42, 38,-49],
	[70,-33, 28,-35, 34,-39],[62,-18, 22,-29, 27,-31],[47,-7, 9,-24, 13,-25],
	[30,-3, -6,-22, -5,-22]]
const FINISH := [
	[-35,-3, -17,-27, -35,-3],[-12,-3, -8,-28, -12,-4],[13,-5, 4,-28, 12,-7],
	[40,-9, 15,-27, 38,-12],[62,-16, 25,-27, 54,-22],[75,-26, 34,-28, 60,-29],
	[78,-35, 36,-30, 59,-33],[72,-44, 32,-32, 54,-36],[57,-52, 21,-34, 44,-39],
	[36,-56, 13,-34, 31,-40],[13,-57, 8,-34, 13,-41],[-11,-56, 4,-34, -9,-41],
	[-28,-52, 0,-34, -23,-40],[-40,-45, -3,-34, -38,-41]]
const TURN := [
	[-45,-57, -12,-33, -45,-57],[-55,-47, -16,-32, -54,-47],[-60,-34, -18,-31, -59,-34],
	[-58,-23, -17,-30, -57,-24],[-49,-14, -13,-29, -47,-16],[-31,-8, -7,-28, -30,-12],
	[-8,-5, 0,-27, -7,-11],[17,-5, 9,-27, 15,-12],[41,-9, 19,-28, 36,-17],
	[61,-17, 27,-29, 48,-25],[73,-29, 31,-30, 52,-32],[74,-41, 33,-33, 52,-37],
	[66,-53, 29,-35, 47,-43],[51,-62, 19,-36, 37,-48],[31,-68, 11,-37, 24,-52],
	[10,-70, 4,-34, 9,-55],[-8,-67, -3,-31, -6,-57],[-23,-60, -9,-29, -21,-58]]
const PATHS := {"slash1":LEVEL,"slash2":OVER,"slash3":FINISH,"counter":TURN,"enchant":TURN}
const BEGIN := {"slash1":.315,"slash2":.295,"slash3":.33,"counter":.276,"enchant":.45}

static func end_phase(kind:String) -> float:
	return .65 if kind=="enchant" else .45

static func fraction(kind:String,u:float) -> float:
	return clampf(inverse_lerp(BEGIN[kind],end_phase(kind),u),0,1)

static func point(key:Array,f:float,k:int) -> Vector2:
	var x:=f*(key.size()-1)
	var j:=mini(int(x),key.size()-2)
	var a:Array=key[maxi(0,j-1)]
	var b:Array=key[j]
	var c:Array=key[j+1]
	var d:Array=key[mini(key.size()-1,j+2)]
	return Vector2(b[k],b[k+1]).cubic_interpolate(Vector2(c[k],c[k+1]),Vector2(a[k],a[k+1]),Vector2(d[k],d[k+1]),x-j)

static func pose(p:Array,kind:String,u:float) -> void:
	if not PATHS.has(kind):return
	var start:float=BEGIN[kind]
	var end:=end_phase(kind)
	var weight:=smoothstep(start-.066,start,u)*(1.0-smoothstep(end,end+.115,u))
	if weight<=0:return
	var curve:Array=PATHS[kind]
	var f:=fraction(kind,u)
	var h:=point(curve,f,2)
	var blade:=point(curve,f,0)-h
	p[4]=lerpf(p[4],h.x,weight)
	p[5]=lerpf(p[5],h.y,weight)
	p[6]+=wrapf(rad_to_deg(blade.angle())-p[6],-180,180)*weight
	p[11]=lerpf(p[11],blade.length()/43.0,weight)

static func blur(kind:String,u:float) -> float:
	if not PATHS.has(kind):return 0
	var end:=end_phase(kind)
	return (.55*smoothstep(.04,.26,fraction(kind,u))+.45*smoothstep(.62,.90,fraction(kind,u)))*(1-smoothstep(end+.01,end+.137,u))
