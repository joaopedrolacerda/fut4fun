extends Node

signal changed
signal failed(reason: String)
signal started(total: int, seat: int, limit: int)
signal received(seat: int, values: PackedFloat32Array)
signal interrupted

const PROTOCOL := "N"
const MAX_PLAYERS := 8
const CLOUDFLARED_URL := "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe"
var skin := 0
var skin_count := preload("res://arena.gd").SKINS.size()
var bump := 0
var listener := TCPServer.new()
var visual_count := preload("res://arena.gd").ROSTER.size()
var visual := 0
var visuals := []
var guests: Array[WebSocketPeer] = []
var waiting := {}
var client: WebSocketPeer
var host := false
var playing := false
var total := 1
var limit := 5
var invite := ""
var secret := ""
var tunnel := -1
var logfile := ""
var deadline := 0
var sent := false
var endpoint := ""
var retry_at := 0
var joined := false
var registered := 0
var port := 0
var check_time := 0
var last_ping := 0
var downloading_tunnel := false
var tunnel_fetcher: HTTPRequest

static func private_address(ip: String) -> bool:
	if not ip.is_valid_ip_address() or ":" in ip: return false
	var octets := ip.split(".")
	if octets.size()!=4: return false
	return ip.begins_with("192.168.") or ip.begins_with("10.") or (octets[0]=="172" and octets[1].to_int()>=16 and octets[1].to_int()<=31)

func open_room(goals: int, online := true, bind_ip := "127.0.0.1"):
	host = true
	teams = [0]
	nicks = [clean(nick,"P1")]
	visuals = [visual]
	limit = goals
	secret = Crypto.new().generate_random_bytes(16).hex_encode()
	if online or (bind_ip!="127.0.0.1" and not private_address(bind_ip)): bind_ip = "127.0.0.1"
	if listener.listen(0,bind_ip)!=OK:
		failed.emit("Não foi possível abrir a sala local.")
		return
	port = listener.get_local_port()
	if not online:
		invite = "ws://%s:%d#%s" % [bind_ip,port,secret]
		return
	var exe := find_cloudflared()
	if exe!="":
		start_tunnel(exe)
	else:
		download_cloudflared()

static func find_cloudflared() -> String:
	var local := ProjectSettings.globalize_path("user://cloudflared.exe")
	if FileAccess.file_exists(local): return local
	var bundled := OS.get_executable_path().get_base_dir().path_join("cloudflared.exe")
	if FileAccess.file_exists(bundled): return bundled
	for folder in ["ProgramFiles(x86)","ProgramFiles","LOCALAPPDATA"]:
		var path := OS.get_environment(folder).path_join("cloudflared/cloudflared.exe")
		if FileAccess.file_exists(path): return path
	if OS.execute("where",["cloudflared"])==0: return "cloudflared"
	return ""

func start_tunnel(exe: String):
	logfile = ProjectSettings.globalize_path("user://sala-%s.log" % Time.get_ticks_usec())
	tunnel = OS.create_process(exe,["tunnel","--no-autoupdate","--logfile",logfile,"--url","http://127.0.0.1:%d" % port],false)
	deadline = Time.get_ticks_msec()+45000
	if tunnel<=0: failed.emit("Não foi possível iniciar o cloudflared.")

func download_cloudflared():
	downloading_tunnel = true
	var tmp := ProjectSettings.globalize_path("user://cloudflared.exe.tmp")
	var final := ProjectSettings.globalize_path("user://cloudflared.exe")
	if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	tunnel_fetcher = HTTPRequest.new()
	tunnel_fetcher.timeout = 90.0
	tunnel_fetcher.max_redirects = 5
	tunnel_fetcher.use_threads = true
	tunnel_fetcher.download_file = tmp
	add_child(tunnel_fetcher)
	tunnel_fetcher.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray):
		downloading_tunnel = false
		if is_instance_valid(tunnel_fetcher):
			tunnel_fetcher.queue_free()
			tunnel_fetcher = null
		var ok := result==HTTPRequest.RESULT_SUCCESS and code==200 and FileAccess.file_exists(tmp)
		if ok:
			var f := FileAccess.open(tmp,FileAccess.READ)
			ok = f!=null and f.get_length()>=5000000
		if ok and DirAccess.rename_absolute(tmp,final)==OK:
			changed.emit()
			start_tunnel(final)
		else:
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
			failed.emit("Não foi possível baixar o cloudflared. Verifique sua conexão."))
	changed.emit()
	if tunnel_fetcher.request(CLOUDFLARED_URL,PackedStringArray(["User-Agent: Fut4Fun"]))!=OK:
		downloading_tunnel = false
		tunnel_fetcher.queue_free()
		tunnel_fetcher = null
		if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
		failed.emit("Não foi possível iniciar o download do cloudflared.")

func read_tunnel():
	if tunnel<=0 or Time.get_ticks_msec()<check_time: return
	check_time = Time.get_ticks_msec()+500
	if not OS.is_process_running(tunnel):
		tunnel = -1
		failed.emit("O túnel encerrou. Verifique o cloudflared e a conexão.")
		return
	if not invite.is_empty(): return
	if Time.get_ticks_msec()>deadline:
		failed.emit("O túnel demorou demais. Tente criar a sala de novo.")
		return
	if not FileAccess.file_exists(logfile): return
	var log_text := FileAccess.get_file_as_string(logfile)
	var pattern := RegEx.new()
	pattern.compile("https://([a-z0-9-]+[.]trycloudflare[.]com)")
	var found := pattern.search(log_text)
	if found and "Registered tunnel connection" in log_text:
		if registered==0: registered = Time.get_ticks_msec()
		if Time.get_ticks_msec()-registered<3500: return
		invite = "wss://"+found.get_string(1)+"#"+secret
		changed.emit()

const INVITE_PATTERN := "^(wss://[a-z0-9-]+[.]trycloudflare[.]com|ws://[0-9.]{7,15}:[0-9]{1,5})#([a-f0-9]{32})$"

func join_room(code: String):
	var pattern := RegEx.new()
	pattern.compile(INVITE_PATTERN)
	var parts := pattern.search(code.strip_edges())
	if not parts:
		failed.emit("Convite inválido. Cole o convite inteiro do Fut4Fun.")
		return
	secret = parts.get_string(2)
	endpoint = parts.get_string(1)
	if endpoint.begins_with("ws://"):
		var address := endpoint.trim_prefix("ws://").split(":")
		if (address[0]!="127.0.0.1" and not private_address(address[0])) or address[1].to_int()<1 or address[1].to_int()>65535:
			failed.emit("Endereço local inválido.")
			return
	deadline = Time.get_ticks_msec()+20000
	dial()

func dial():
	sent = false
	retry_at = 0
	client = socket()
	if client.connect_to_url(endpoint)!=OK:
		failed.emit("Não foi possível conectar à sala.")

func socket() -> WebSocketPeer:
	var peer := WebSocketPeer.new()
	peer.inbound_buffer_size = 32768
	peer.outbound_buffer_size = 32768
	peer.max_queued_packets = 64
	peer.heartbeat_interval = 5
	return peer

var my_slot := 0
var nick := ""
var nicks := []
var teams := []
var team_names := ["Azul","Coral"]
var ended := false

static func clean(text: String, fallback: String) -> String:
	var filtered := ""
	for ch in text.strip_edges():
		if ch.unicode_at(0)>=32 and ch.unicode_at(0)<0x2000:
			filtered += ch
	return fallback if filtered.strip_edges()=="" else filtered.left(14)

func balanced() -> bool:
	return total>=2 and teams.count(0)>=1 and teams.count(0)<=4 and teams.count(1)>=1 and teams.count(1)<=4

# A sala antiga só encaminha convites durante a troca de anfitrião.
const GRACE_MS := 180000
signal redirected(code: String)
var expires := 0
var nominee := -1
var candidate: WebSocketPeer
var declined := {}
var reply_until := 0
var destination := ""
var restore_side := -1

func retire():
	playing = false
	ended = false
	expires = Time.get_ticks_msec()+GRACE_MS
	failed.connect(func(_reason): queue_free())
	lobby()

func elect():
	if candidate and guests.has(candidate): return
	candidate = null
	var pool := guests.filter(func(peer): return not declined.has(peer))
	if not pool.is_empty():
		candidate = pool.pick_random()
		reply_until = Time.get_ticks_msec()+30000
	nominee = guests.find(candidate)+1 if candidate else 0

func can_redirect(code: String) -> bool:
	var source := invite if host else endpoint
	if source.begins_with("wss://"):
		return code.begins_with("wss://")
	if source.begins_with("ws://127.0.0.1:"):
		return code.begins_with("ws://127.0.0.1:")
	return code.begins_with("ws://") and not code.begins_with("ws://127.")

func transfer_request(msg: Array, slot: int):
	if guests[slot-1]!=candidate or destination!="" or msg.is_empty(): return
	match msg[0]:
		"pass":
			declined[candidate] = true
			candidate = null
			lobby()
		"accept":
			reply_until = Time.get_ticks_msec()+55000
		"ready":
			if msg.size()!=2 or not msg[1] is String or not can_redirect(msg[1]): return
			var pattern := RegEx.new()
			pattern.compile(INVITE_PATTERN)
			if not pattern.search(msg[1]) or msg[1]==invite: return
			destination = msg[1]
			send_lobby()

func send_lobby():
	if expires and destination=="":
		elect()
		nominee = guests.find(candidate)+1 if candidate else 0
	for i in guests.size():
		if guests[i].get_ready_state()!=WebSocketPeer.STATE_OPEN: continue
		if destination!="":
			guests[i].send_text(JSON.stringify(["redirect",destination]))
			continue
		var packet := [("play" if playing else "room"),i+1,limit,team_names,teams,nicks,visuals,skin,nominee,bump]
		guests[i].send_text(JSON.stringify(packet))

func lobby():
	total = guests.size()+1
	send_lobby()
	changed.emit()

func profile(text: String, side: int, model: int):
	if playing or side not in [0,1] or model<0 or model>=visual_count: return
	nick = clean(text,"P%d" % (my_slot+1))
	visual = model
	if host:
		nicks[0] = nick
		teams[0] = side
		visuals[0] = model
		lobby()
	elif joined:
		client.send_text(JSON.stringify(["edit",nick,side,model]))

func rename_teams(blue: String, coral: String):
	if not host or playing: return
	team_names = [clean(blue,"Azul"),clean(coral,"Coral")]
	lobby()

func set_bump(mode_id: int):
	if not host or playing or mode_id not in [0,1,2]: return
	bump = mode_id
	lobby()

func set_skin(skin_id: int):
	if not host or playing or skin_id<0 or skin_id>=skin_count: return
	skin = skin_id
	lobby()

func start_game():
	if not host or playing or not balanced(): return
	playing = true
	ended = false
	send_lobby()
	started.emit(total,0,limit)

func back_to_lobby():
	if not playing or not ended: return
	if not host:
		client.send_text("return")
		return
	playing = false
	ended = false
	interrupted.emit()
	lobby()

func control_packet(text: String, slot: int):
	if text=="ping": return
	if host and text=="return":
		back_to_lobby()
		return
	var msg = JSON.parse_string(text)
	if not msg is Array: return
	if host and expires:
		transfer_request(msg,slot)
		return
	if not host and msg.size()==2 and msg[0]=="redirect" and msg[1] is String:
		if can_redirect(msg[1]): redirected.emit(msg[1])
		return
	if host:
		if playing or msg.size()!=4 or msg[0]!="edit" or not msg[1] is String: return
		if not msg[2] is float or not msg[3] is float: return
		if msg[2] not in [0.0,1.0] or msg[3]<0 or msg[3]>=visual_count: return
		nicks[slot] = clean(msg[1],"P%d" % (slot+1))
		teams[slot] = int(msg[2])
		visuals[slot] = int(msg[3])
		lobby()
		return
	if msg.size()!=10 or not msg[9] is float or msg[9] not in [0.0,1.0,2.0] or not msg[8] is float or msg[8]<-1 or msg[8]>=MAX_PLAYERS or not msg[7] is float or msg[7]<0 or msg[7]>=skin_count or msg[0] not in ["room","play"]: return
	for j in range(3,7):
		if not msg[j] is Array: return
	var count: int = msg[4].size()
	if count<2 or count>MAX_PLAYERS or msg[5].size()!=count or msg[6].size()!=count or msg[3].size()!=2: return
	if not msg[1] is float or msg[1]<1 or msg[1]>=count or msg[2] not in [1.0,3.0,5.0]: return
	for k in count:
		if msg[4][k] not in [0.0,1.0] or not msg[5][k] is String or not msg[6][k] is float: return
		if msg[6][k]<0 or msg[6][k]>=visual_count: return
	if not msg[3][0] is String or not msg[3][1] is String: return
	bump = int(msg[9])
	nominee = int(msg[8])
	skin = int(msg[7])
	my_slot = int(msg[1])
	total = count
	limit = int(msg[2])
	team_names = [clean(msg[3][0],"Azul"),clean(msg[3][1],"Coral")]
	teams = []
	nicks = []
	visuals = []
	for i in total:
		teams.append(int(msg[4][i]))
		nicks.append(clean(msg[5][i],"P%d" % (i+1)))
		visuals.append(int(msg[6][i]))
	if msg[0]=="play" and not playing:
		playing = true
		ended = false
		started.emit(total,my_slot,limit)
	elif msg[0]=="room":
		if restore_side>=0:
			profile(nick,restore_side,visual)
			restore_side = -1
		if playing:
			playing = false
			ended = false
			interrupted.emit()
		changed.emit()

func send_values(data: PackedFloat32Array):
	if not playing: return
	var packet := data.to_byte_array()
	if host:
		for peer in guests:
			if peer.get_current_outbound_buffered_amount()<8192: peer.put_packet(packet)
	elif client and client.get_ready_state()==WebSocketPeer.STATE_OPEN:
		client.put_packet(packet)

func accept_guests():
	if listener.is_connection_available():
		var tcp := listener.take_connection()
		if playing or guests.size()>=MAX_PLAYERS-1 or waiting.size()>=8:
			tcp.disconnect_from_host()
		else:
			tcp.set_no_delay(true)
			var peer := socket()
			if peer.accept_stream(tcp)==OK: waiting[peer] = Time.get_ticks_msec()+8000
	for peer in waiting.keys():
		peer.poll()
		if peer.get_ready_state()==WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec()>waiting[peer]:
			waiting.erase(peer)
		elif peer.get_available_packet_count()>0:
			var auth: PackedByteArray = peer.get_packet()
			waiting.erase(peer)
			if not playing and guests.size()<MAX_PLAYERS-1 and auth.size()>=35 and auth.size()<=100 and auth[34]==PROTOCOL.unicode_at(0) and auth.slice(0,32)==secret.to_utf8_buffer():
				var id := auth.slice(32,34).get_string_from_ascii().to_int()
				visuals.append(clampi(id,0,visual_count-1))
				nicks.append(clean(auth.slice(35).get_string_from_utf8(),"P%d" % (total+1)))
				teams.append(1 if teams.count(0)>teams.count(1) else 0)
				guests.append(peer)
				lobby()
			else:
				peer.close()

func poll_peer(peer: WebSocketPeer, seat: int):
	peer.poll()
	if peer.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not host and not sent:
		peer.send_text(secret+("%02d" % visual)+PROTOCOL+nick)
		sent = true
	for j in mini(32,peer.get_available_packet_count()):
		var packet := peer.get_packet()
		if not host:
			joined = true
			deadline = Time.get_ticks_msec()+15000
		if peer.was_string_packet():
			if packet.size()<=1024: control_packet(packet.get_string_from_utf8(),seat)
		elif playing and packet.size()<=1024 and packet.size()%4==0:
			var values := packet.to_float32_array()
			var valid := true
			for value in values:
				if not is_finite(value) or absf(value)>10000: valid = false
			if valid: received.emit(seat,values)

func _process(_dt):
	if host:
		if expires:
			if Time.get_ticks_msec()>=expires:
				queue_free()
				return
			if candidate and destination=="" and Time.get_ticks_msec()>=reply_until:
				declined[candidate] = true
				candidate = null
				lobby()
		read_tunnel()
		if is_queued_for_deletion(): return
		accept_guests()
		for i in range(guests.size()-1,-1,-1):
			var peer := guests[i]
			poll_peer(peer,i+1)
			if peer.get_ready_state()>=WebSocketPeer.STATE_CLOSING:
				for values in [teams,nicks,visuals]: values.remove_at(i+1)
				declined.erase(peer)
				guests.remove_at(i)
				total = guests.size()+1
				if playing:
					playing = false
					interrupted.emit()
				lobby()
		if not playing and Time.get_ticks_msec()>last_ping+4000:
			last_ping = Time.get_ticks_msec()
			for peer in guests:
				if peer.get_ready_state()==WebSocketPeer.STATE_OPEN: peer.send_text("ping")
	elif client:
		poll_peer(client,0)
		if not joined and client.get_ready_state()>=WebSocketPeer.STATE_CLOSING and Time.get_ticks_msec()<deadline:
			if retry_at==0: retry_at = Time.get_ticks_msec()+1800
			if Time.get_ticks_msec()>=retry_at: dial()
			return
		if client.get_ready_state()>=WebSocketPeer.STATE_CLOSING or Time.get_ticks_msec()>deadline:
			failed.emit("Confira a versão dos jogadores, o convite e as vagas da sala.")

func _exit_tree():
	if is_instance_valid(tunnel_fetcher): tunnel_fetcher.cancel_request()
	listener.stop()
	for peer in guests: peer.close()
	if client: client.close()
	if tunnel>0 and OS.is_process_running(tunnel): OS.kill(tunnel)
	if logfile!="" and FileAccess.file_exists(logfile): DirAccess.remove_absolute(logfile)
