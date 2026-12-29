extends RefCounted
## The demonstration is staged in-engine. Time keys in seconds were taken from
## the 30 fps clip. Each move holds its contact pose between the two middle keys.
const PLAYER := [
	[0,258,253],[0.18,296,284],[0.68,407,284],[1.11,415,284],[1.36,415,284],
	[1.6,405,284],[1.72,414,284],[1.93,509,284],[2.42,512,284],[2.58,535,284],
	[2.71,535,284],[2.87,516,284],[3.05,493,284],[3.17,462,284],[3.25,462,284],
	[3.43,388,284],[3.66,388,284],[3.91,411,284],[4.08,411,284],[4.21,400,284],
	[4.42,412,284],[4.57,418,284],[4.68,447,284],[4.93,447,284],[5.13,482,284],[5.35,482,284],
	[5.56,508,284],[5.74,508,284],[5.93,492,284],[6.27,492,284],[6.34,492,284],
	[6.49,390,284],[6.65,406,284],[7.04,464,284],[7.15,464,284],[7.24,450,284],
	[7.44,441,284],[7.52,441,284],[7.68,357,284],[7.85,357,284],[8.19,372,284],
	[8.44,372,284],[8.65,358,284],[8.83,368,284],[8.98,425,284],[9.44,425,284],
	[9.49,451,284],[9.75,451,284],[9.94,430,284],[11.67,432,284]]
const FOE := [
	[0,682,284],[2.17,682,284],[2.48,627,284],[2.6,590,284],[2.73,590,284],
	[2.93,570,284],[3.07,562,284],[3.17,518,284],[3.69,518,284],[3.96,464,284],[4.08,464,284],
	[4.27,529,284],[4.46,529,284],[4.69,508,284],[5,518,284],[5.23,551,284],
	[5.58,567,284],[5.87,573,284],[6.12,573,284],[6.23,546,284],[6.32,546,284],
	[6.5,518,284],[6.92,529,284],[7.10,519,284],[7.29,531,284],[7.45,497,284],[7.91,470,284],
	[8.18,421,284],[8.44,421,284],[8.67,504,284],[9.09,503,284],[9.45,504,284],
	[9.6,517,284],[9.76,517,284],[10.15,563,284],[11.67,563,284]]
const HERO_ANIM := [
	[0.0,"fall",0.18],[0.18,"land",0.27],[0.27,"run",0.72],[0.92,"guard",1.10],
	[1.1,"parry",1.49,1.13,1.32],[1.49,"enchant",2.045],[2.30,"slash2",2.76,2.50,2.63],
	[2.76,"slash1",3.07,2.86,2.92],[3.07,"guard",3.17],[3.17,"parry",3.48,3.19,3.26],
	[3.7,"run",3.93],[3.93,"guard",4.0],[4.0,"parry",4.31,4.0,4.11],
	[4.45,"slash1",4.98,139.0/30,4.711],[4.98,"slash2",5.41,154.0/30,5.21],
	[5.41,"slash3",6.05,5.60,5.65],[6.06,"guard",6.22],[6.22,"parry",6.5,6.23,6.32],
	[6.57,"run",6.95],[6.96,"guard",7.09],[7.09,"parry",7.34,7.1,7.15],[7.34,"guard",7.44],
	[7.44,"parry",7.74,7.45,7.52],[7.93,"run",8.10],[8.10,"guard",8.2],
	[8.2,"parry",8.58,8.21,8.45],[8.58,"counter",9.37,268.0/30,9.17],
	[9.37,"slash2",10.11,284.0/30,9.76]]
const RIVAL_ANIM := [
	[0.49,"shoot",1.19,0.76,0.84],[2.16,"chop",2.86,2.80,2.86],
	[2.86,"hurt",3.01],[3.01,"chop",3.57,3.19,3.26],
	[3.67,"thrust",4.12,4.0,4.09],[4.12,"hurt",4.36],[4.67,"hurt",4.98],
	[4.98,"guard",6.02],[6.02,"thrust",6.50,6.23,6.32],[6.50,"run",6.78],[6.78,"chop",7.28,7.1,7.16],
	[7.28,"sweep",7.78,7.45,7.52],[7.88,"thrust",8.43,8.21,8.42],
	[8.43,"hurt",8.93],[9.01,"stun",9.58],[9.58,"dead",10.44,10.08,10.09]]
const EVENTS := [
	[0.18,"land"],[0.38,"step"],[0.60,"step"],[0.72,"swing",1],[1.12,"perfect"],
	[1.69,"counter"],[2.25,"rush"],[2.44,"swing",2],[2.56,"cut",1,11],[2.80,"swing",1],[2.86,"cut",0,9],
	[3.19,"block",1],[3.8,"step"],[4.0,"block",2],[4.54,"swing",1],[140.0/30.0,"cut",0,17],
	[5.06,"swing",2],[155.0/30,"guard",1],[5.50,"swing",3],[5.63,"guard",2],
	[6.23,"block",5],[6.77,"step"],[7.1,"block",1],[7.45,"block",2],
	[8.0,"step"],[8.21,"perfect"],[8.86,"counter"],[9.0,"cut",3,49],[9.47,"swing",2],
	[9.58,"cut",1,90],[10.28,"death"]]
var cursor := 0

func _point(track:Array,t:float) -> Vector2:
	var a:Array = track[0]
	for b:Array in track:
		if b[0]>t:
			return Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),inverse_lerp(a[0],b[0],t))
		a=b
	return Vector2(a[1],a[2])

func _pose(track:Array,t:float) -> Array:
	for row:Array in track:
		if row[0]>t: break
		if row[2]<=t: continue
		if row[1]=="enchant":
			if t<1.71: return ["enchant",0.44*inverse_lerp(1.49,1.71,t)]
			if t<1.8: return ["enchant",lerpf(0.44,0.65,inverse_lerp(1.71,1.8,t))]
			if t<1.91: return ["enchant",lerpf(0.65,0.736,inverse_lerp(1.8,1.91,t))]
			return ["enchant",lerpf(0.736,1.0,inverse_lerp(1.91,2.045,t))]
		if row.size()==3: return [row[1],inverse_lerp(row[0],row[2],t)]
		if t+.00001<row[3]: return [row[1],0.45*inverse_lerp(row[0],row[3],t)]
		if t<=row[4]: return [row[1],0.45]
		return [row[1],lerpf(0.45,1.0,inverse_lerp(row[4],row[2],t))]
	return ["idle",0.0]

func advance(d, t:float) -> void:
	d.p=_point(PLAYER,t)
	d.e=_point(FOE,t)
	d.camera.x=224*smoothstep(0.0,1.57,t)-45*smoothstep(7.66,8.68,t)
	d.bolt_speed=-417 if t>=0.76 and t<1.12 else 0
	d.bolt=Vector2(lerpf(615,439,inverse_lerp(0.76,1.12,t)),250)
	d.seen=t>=2.56
	while cursor<EVENTS.size() and EVENTS[cursor][0]<=t+0.0001:
		var ev:Array=EVENTS[cursor]
		cursor+=1
		match ev[1]:
			"perfect": d.defend(true)
			"block": d.defend(false,ev[2]==5,ev[2])
			"cut":
				if ev[2]==3:
					d.cue.emit("break",0)
					d.effect.emit("break",d.e-Vector2(12,46),1,0.82)
				d.cut(ev[2],false,ev[3])
			"guard": d.cut(ev[2],true,2)
			"rush":
				d.effect.emit("dust",d.e,1,0.91)
				d.cue.emit("step",2)
			"land","step":
				d.cue.emit(ev[1],0)
				d.effect.emit("dust",d.p,-1,0.7)
			_: d.cue.emit(ev[1],ev[2] if ev.size()>2 else 0)
	var act:=_pose(HERO_ANIM,t)
	var foe:=_pose(RIVAL_ANIM,t)
	d.pstate=act[0]
	d.phase=act[1]
	d.estate="dead" if t>10.44 else foe[0]
	d.ep=1 if t>10.44 else foe[1]
	d.dash_speed=-432 if d.estate=="run" else 0
	d.glint=maxf(0,1-absf(foe[1]-0.31)*10) if foe[0] in d.MOVES else 0
	d.posture=clampf(16*(t-2.56),0,100)
