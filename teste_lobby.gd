extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var menus := []
	for i in 4:
		var menu = preload("res://menu.tscn").instantiate()
		root.add_child(menu)
		menus.append(menu)
		menu.mode = 2
		menu.skin = 1 if i==0 else 0
		menu.nickname = "Teste%d" % i
		menu.connect_room(i==0,"" if i==0 else menus[0].room.invite,false)
	var host = menus[0]
	var invite = host.room.invite
	await create_timer(0.35).timeout
	assert(host.room.total==4 and not host.launch.disabled)
	host.team_fields[0].text = "Falcões"
	host.team_fields[1].text = "Meteoros"
	host.save_names()
	host.skin_picker.select(0)
	host.skin_picker.item_selected.emit(0)
	await create_timer(0.15).timeout
	for m in menus: assert(m.room.skin==0 and m.preview.skin==0)
	host.skin_picker.select(1)
	host.skin_picker.item_selected.emit(1)
	var visitor = menus[1]
	var slot = visitor.room.my_slot
	visitor.nick_field.text = "Zeca"
	visitor.model_picker.select(7)
	visitor.room.profile(visitor.nick_field.text,visitor.side_picker.selected,visitor.model_picker.selected)
	await create_timer(0.2).timeout
	assert(host.room.nicks[slot]=="Zeca" and host.room.visuals[slot]==7)
	host.launch.pressed.emit()
	await create_timer(0.4).timeout
	assert(visitor.game.team_names[0]=="Falcões")
	host.game.goal(1)
	await create_timer(0.2).timeout
	assert(visitor.game.return_button.visible)
	visitor.game.return_button.pressed.emit()
	await create_timer(0.35).timeout
	for m in menus:
		assert(m.game==null and not m.room.playing)
		assert(m.room.total==4 and m.room.nicks[slot]=="Zeca")
	assert(host.room.invite==invite)
	host.launch.pressed.emit()
	await create_timer(0.4).timeout
	for m in menus:
		assert(m.game.score==[0,0] and not m.game.return_button.visible)
		assert(m.game.skin==1)
	host.home()
	await create_timer(0.35).timeout
	assert(host.bridges.size()==1 and host.bridges[0].expires>Time.get_ticks_msec()+179000)
	var others := menus.slice(1)
	for m in others: assert(m.game==null and m.room.nominee>0)
	var picked := others.filter(func(m): return m.accept_button.visible)
	assert(picked.size()==1)
	picked[0].pass_turn()
	await create_timer(0.2).timeout
	var next := others.filter(func(m): return m.accept_button.visible)
	assert(next.size()==1 and next[0]!=picked[0])
	var owner = next[0]
	owner.accept_turn()
	await create_timer(0.6).timeout
	assert(owner.room.host and owner.room.invite!=invite and owner.room.total==3)
	for m in others:
		assert(m.room.nicks==owner.room.nicks and m.room.skin==1)
		assert(m.room.team_names[0]=="Falcões")
	host.connect_room(false,invite)
	await create_timer(0.45).timeout
	assert(host.room.total==4 and host.room.endpoint==owner.room.invite.split("#")[0])
	host.bridges[0].expires = Time.get_ticks_msec()-1
	await create_timer(0.15).timeout
	assert(host.bridges.is_empty() and owner.room.total==4)
	owner.launch.pressed.emit()
	await create_timer(0.4).timeout
	for m in menus:
		assert(m.game!=null and m.game.skin==1)
		m.queue_free()
	await create_timer(0.4).timeout
	print("OK: lobby com 4 menus, personalização, retorno pelo convidado e nova partida, sorteio, transferência e expiração")
	quit()
