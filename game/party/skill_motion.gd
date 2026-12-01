extends RefCounted

# Transform relative to the character's feet. Game time owns every hit.
const POSES := {
	"lunge":[15.0,-1.0,.14,.08], "thrust":[21.0,0.0,.09,.04],
	"sweep":[10.0,-5.0,-.27,.02], "slam":[6.0,-13.0,.21,-.09],
	"lift":[0.0,-11.0,-.045,.06], "aim":[-6.0,-3.0,-.12,.025],
	"brace":[-3.0,2.0,.055,-.13], "pull":[-12.0,-3.0,-.15,-.04]
}
static func pose(actor:Dictionary,clock:float,base:Vector2) -> Transform2D:
	var dx:=0.0
	var dy:=0.0
	var rot:=0.0
	var scale_y:=1.0
	if actor.hp<=0:
		var collapse:=clampf((clock-actor.get("fall_time",clock))/.4,0,1)
		rot=-.9*collapse
		dy=7*collapse
	elif clock<actor.anim_until and actor.anim_pose==5:
		rot=-.14
	elif clock<actor.anim_until and POSES.has(actor.get("motion","")):
		var m:Array=POSES[actor.motion]
		var t:=clampf((clock-float(actor.motion_start))/maxf(.1,float(actor.anim_until)-float(actor.motion_start)),0,1)
		var pulse:float=sin(t*PI)
		dx=m[0]*pulse
		dy=m[1]*pulse
		rot=m[2]*pulse
		scale_y+=m[3]*pulse
	elif clock<actor.moving_until:
		rot=.045*sin(clock*14)
	else:
		scale_y+=.012*sin(clock*3.6+base.x)
	return Transform2D(rot,Vector2(1.0/scale_y,scale_y),0.0,base+Vector2(dx,dy))
