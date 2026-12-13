extends Node2D

var origin := Vector2.ZERO
var target := Vector2.ZERO
var power := 0.0

func update_aim(start: Vector2, cursor: Vector2, strength: float):
	origin = start
	target = cursor
	power = strength
	show()
	queue_redraw()

func _draw():
	var ink := Color("09203dcc")
	var tint := Color("aeffff").lerp(Color("ffe153"),power)
	var axis := origin.direction_to(target)
	var span := origin.distance_to(target)
	if span>66:
		var start := origin+axis*30
		var tip := target-axis*28
		draw_dashed_line(start,tip,ink,7,11)
		draw_dashed_line(start,tip,tint,3,11)
		for signum in [-1,1]:
			var wing := tip-axis.rotated(signum*0.58)*13
			draw_line(wing,tip,ink,8,true)
			draw_line(wing,tip,tint,4,true)
	for width in [7,3]:
		var color := ink if width==7 else tint
		draw_arc(target,15,0,TAU,48,color,width,true)
		for axis_dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(target+axis_dir*10,target+axis_dir*22,color,width,true)
	draw_circle(target,3,Color.WHITE,true,-1,true)