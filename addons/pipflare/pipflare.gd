extends Sprite2D
## One independently owned sprite and voice per play. No autoload or plugin.
## const Fx = preload("res://addons/pipflare/pipflare.gd")
## Fx.spawn(self, Vector2(120, 80), Fx.NOVA, 2.0)
##
## Use a Node2D parent already in the scene tree. Positions are parent-local.
## For a fixed world impact, pass the level as parent and level.to_local(hit).
## Preloads keep both sounds and both textures in exported builds.

const NOVA := &"nova"
const HEART := &"heart"
const PAIRS := {
	NOVA: [preload("nova.png"), preload("nova.wav")],
	HEART: [preload("heart.png"), preload("heart.wav")],
}

var _voice := AudioStreamPlayer.new()
var _clock := 0.0
var _length := 0.0
var _watch := 0.0

static func spawn(parent: Node2D, at: Vector2, effect: StringName = NOVA,
		magnification: float = 1.0, gain_db: float = -12.0,
		bus: StringName = &"Master") -> Sprite2D:
	if not PAIRS.has(effect):
		push_error("Pipflare: Unknown effect '%s'. Try NOVA, HEART or spawn_pair()." % effect)
		return null
	var pair: Array = PAIRS[effect]
	return spawn_pair(parent, at, pair[0], pair[1], magnification, gain_db, bus)

## For your own horizontal strips of square frames and one-shot audio.
## The audio duration sets the frame rate, even for nonstandard strip lengths.
static func spawn_pair(parent: Node2D, at: Vector2, strip: Texture2D,
		sound: AudioStream, magnification: float = 1.0, gain_db: float = -12.0,
		bus: StringName = &"Master") -> Sprite2D:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		push_error("Pipflare: Pass a Node2D that has entered the scene tree.")
		return null
	if not strip or not sound or sound.get_length() <= 0.0 or strip.get_height() <= 0:
		push_error("Pipflare: Pass a texture and a finite, nonempty sound.")
		return null
	if strip.get_width() < strip.get_height() or strip.get_width() % strip.get_height() != 0:
		push_error("Pipflare: Expected one horizontal row of square frames.")
		return null
	var fx = new()
	fx.position = at
	fx.scale = Vector2.ONE * maxf(0.01, magnification)
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.texture = strip
	fx.hframes = int(float(strip.get_width()) / strip.get_height())
	fx.frame = 0
	fx._length = sound.get_length()
	fx._voice.stream = sound
	fx._voice.bus = bus
	fx._voice.volume_db = clampf(gain_db, -80.0, 0.0)
	fx.add_child(fx._voice)
	parent.add_child(fx)
	fx._voice.play()
	return fx

func _process(delta: float) -> void:
	# Read the mix clock rather than counting rendered frames. Independent
	# voices remain in time during frame drops and changes to Engine.time_scale.
	_watch += delta / maxf(Engine.time_scale, 0.0001)
	if not _voice.playing or _watch >= _length + 0.25:
		queue_free()
		return
	var playhead := _voice.get_playback_position()
	if playhead > 0.0:
		_clock = maxf(_clock, playhead + AudioServer.get_time_since_last_mix())
	else:
		_clock = _watch
	frame = mini(hframes - 1, int(hframes * _clock / _length))
