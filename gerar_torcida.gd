# Executar com godot --headless --script gerar_torcida.gd para recriar os sons.
extends SceneTree

const RATE := 22050
var rng := RandomNumberGenerator.new()

func _initialize():
	rng.seed = 4712
	render("arquibancada",10,false)
	render("comemoracao",4,true)
	quit()

func render(title: String, duration: int, goal: bool):
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.stereo = true
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var n := RATE*duration
	var data := PackedByteArray()
	data.resize(n*4)
	for channel in 2:
		var mix := PackedFloat32Array()
		mix.resize(n)
		# Ruído ressonante nas faixas das vogais e do fundo do estádio.
		for band in [[195,105,0.46],[355,135,0.6],[610,200,0.74],[1020,265,0.65],[1650,510,0.36],[2750,640,0.29],[4700,1400,0.16]]:
			var r := exp(-PI*band[1]/RATE)
			var a := 2*r*cos(TAU*band[0]/RATE)
			var gain: float = band[2]*sqrt(1-r*r)*sin(TAU*band[0]/RATE)
			var y := 0.0
			var prev := 0.0
			for j in n:
				var val := a*y-r*r*prev+gain*rng.randf_range(-1,1)
				prev = y
				y = val
				mix[j] += val*0.48
		# Gritos sobrepostos com entonações e durações diferentes.
		for voice in (290 if goal else 390):
			var start := rng.randi_range(0,n-1)
			var length := rng.randi_range(6000,34000)
			var pitch := rng.randf_range(165,470) if goal else rng.randf_range(120,350)
			var amp := rng.randf_range(0.04,0.16)
			var phase := 0.0
			var rise := rng.randf_range(0.08,0.55)
			for j in length:
				var x := float(j)/length
				var env := sin(PI*x)
				phase += TAU*pitch/RATE*(1+rise*env-0.15*x+0.014*sin(x*42)+rng.randf_range(-0.035,0.035))
				mix[(start+j)%n] += amp*env*(sin(phase)+0.75*sin(2*phase)+0.5*sin(3*phase)+0.18*sin(5*phase))
		if goal:
			# Vozes longas em primeiro plano no momento do gol.
			for voice in 34:
				var phase := 0.0
				var pitch := rng.randf_range(185,425)
				var start := rng.randi_range(0,11000)
				var length := rng.randi_range(28000,64000)
				for j in length:
					var x := float(j)/length
					var glide := 0.8+0.6*smoothstep(0,0.21,x)-0.36*x+0.025*sin(x*40)
					phase += TAU*pitch/RATE*glide
					mix[start+j] += 0.25*(sin(phase)+0.48*sin(phase*2)+0.22*sin(phase*3))*(1-smoothstep(0.5,1,x))*smoothstep(0,0.08,x)
		for clap in (340 if goal else 230):
			var start := rng.randi_range(0,n-1)
			var level := rng.randf_range(0.1,0.65)
			for j in 1200:
				mix[(start+j)%n] += level*rng.randf_range(-1,1)*exp(-j/230.0)
		for j in n:
			var t := float(j)/RATE
			var volume := 0.68+0.16*sin(TAU*t*0.3)+0.11*sin(TAU*t*0.7)
			if goal: volume = smoothstep(0,0.13,t)*(1-smoothstep(1.2,4,t))
			data.encode_s16(4*j+2*channel,int(30000*tanh(mix[j]*0.39)*volume))
	stream.data = data
	if not goal:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = n
	print(title," ",ResourceSaver.save(stream,"res://"+title+".res"))