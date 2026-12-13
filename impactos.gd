extends Node

const RATE := 24000
var kick := AudioStreamPlayer.new()
var frame := AudioStreamPlayer.new()

func _ready():
	add_child(kick)
	add_child(frame)
	kick.stream = synthesize(false)
	frame.stream = synthesize(true)

func shoot(power: float):
	kick.volume_db = lerpf(-11,-2,power)
	kick.pitch_scale = lerpf(1.14,0.94,power)*randf_range(0.97,1.03)
	kick.play()

func hit_frame(speed: float, crossbar: bool):
	if speed<0.8: return
	frame.volume_db = lerpf(-15,-2,clampf(speed/25,0,1))
	frame.pitch_scale = (0.89 if crossbar else 1.0)*randf_range(0.98,1.02)
	frame.play()

func synthesize(metal: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 941
	var samples := PackedByteArray()
	var count := int(RATE*(0.9 if metal else 0.24))
	samples.resize(count*2)
	var low := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.29)
		# Estalo inicial e ressonância grave da bola perdendo energia.
		phase += TAU*(93+109*exp(-t*65))/RATE
		var sample := (0.88*sin(phase)+0.38*sin(phase*1.74))*exp(-t*28)
		sample += 1.6*low*exp(-t*49)+0.65*noise*exp(-t*175)
		if metal:
			sample *= 0.65
			sample += 0.53*sin(TAU*434*t)*exp(-t*6.5)
			sample += 0.38*sin(TAU*733*t)*exp(-t*9)
			sample += 0.36*sin(TAU*1285*t)*exp(-t*13)
			sample += 0.26*sin(TAU*2197*t)*exp(-t*25)
			sample += 0.18*sin(TAU*3573*t)*exp(-t*42)
		var fade := smoothstep(0,0.001,t)*(1-smoothstep(count-300,count,i))
		samples.encode_s16(2*i,int(31700*tanh(sample)*fade))
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = samples
	return sound