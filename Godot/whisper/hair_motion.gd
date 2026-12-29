extends RefCounted
## 只让后颈发梢偏一格。用脚下的实际位移，停帧和镜头震动不带动头发。
var stage:=0
var _feet:=Vector2.ZERO
var _clock:=-1.0
var _draft:=0.0

func step(pos:Vector2,face:int,t:float) -> void:
	var dt:=t-_clock
	var distance:=pos-_feet
	_feet=pos
	_clock=t
	if dt<0 or dt>.125 or distance.length_squared()>1600:
		stage=0
		_draft=0
		return
	if dt<.00001:return
	# 变向时先落回原轮廓。风只轻微改变同一列像素被带动的范围。
	var speed:=clampf(distance.x/(211.0*dt),-1,1)
	_draft=lerpf(_draft,speed,1-exp(-dt*17))
	var wind:=_draft*face*(.91+.14*sin(10.0*t)+.06*sin(4.7*t))
	# 分开进入和退出阈值，避免整数步幅造成轮廓闪烁。
	if stage==2 and wind<.79:stage=1
	elif stage==1 and wind>.91:stage=2
	elif stage==1 and wind<.19:stage=0
	elif stage==0 and wind>.37:stage=1
