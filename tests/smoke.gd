extends SceneTree
## Run after the project's first import:
## godot --headless --path . --script res://tests/smoke.gd

const Fx = preload("res://addons/pipflare/pipflare.gd")
const Scene = preload("res://relay.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL  ", message)

func _run() -> void:
	var host := Node2D.new()
	root.add_child(host)
	host.position = Vector2(20, 30)
	var nova := Fx.spawn(host, Vector2(200, 70), Fx.NOVA)
	var heart := Fx.spawn(host, Vector2(80, 150), Fx.HEART, 2.0, -17.0)
	_check(nova != null and heart != null, "Both instances were created")
	if failures:
		quit(1)
		return
	var nova_voice := nova.get_child(0) as AudioStreamPlayer
	var heart_voice := heart.get_child(0) as AudioStreamPlayer
	_check(nova_voice != heart_voice and nova_voice.playing and heart_voice.playing, "Independent audio")
	_check(nova.texture != heart.texture and nova_voice.stream != heart_voice.stream, "Two distinct asset pairs")
	_check(heart.global_position == Vector2(100, 180), "Parent-local positioning")
	_check(heart.scale == Vector2.ONE * 2.0 and heart_voice.volume_db == -17, "Scale and gain")
	var duration := maxf(nova_voice.stream.get_length(), heart_voice.stream.get_length())
	for sprite in [nova, heart]:
		var stream := sprite.get_child(0).stream as AudioStreamWAV
		_check(sprite.hframes > 1 and sprite.frame == 0, "Strip begins at frame zero")
		_check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest-neighbor filtering")
		_check(stream.get_length() > 0.0 and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Finite one-shot")
		print(sprite.texture.resource_path, "  frames=", sprite.hframes, "  duration=", stream.get_length(),
			"  fps=", sprite.hframes / stream.get_length())
	var start := Time.get_ticks_msec()
	var seen := [{}, {}]
	var last := [-1, -1]
	var max_drift := 0.0
	var sprites := [nova, heart]
	while host.get_child_count() > 0 and Time.get_ticks_msec() - start < (duration + 1.0) * 1000:
		for i in range(sprites.size()):
			if not is_instance_valid(sprites[i]):
				continue
			var current := sprites[i] as Sprite2D
			var player := current.get_child(0) as AudioStreamPlayer
			_check(current.frame >= last[i] and current.frame < current.hframes, "Frames advance in order")
			last[i] = current.frame
			seen[i][current.frame] = true
			if player.playing:
				var clock := player.get_playback_position()
				var frame_seconds := player.stream.get_length() / current.hframes
				max_drift = maxf(max_drift, absf(current.frame * frame_seconds - clock))
		await process_frame
	var life := (Time.get_ticks_msec() - start) / 1000.0
	print("Overlapping playback: distinct frames ", seen[0].size(), " / ", seen[1].size(),
		"  max frame-start offset=", max_drift, " s  cleanup=", life, " s")
	_check(seen[0].size() >= 3 and seen[1].size() >= 3, "Both animations advanced")
	_check(max_drift <= 0.15, "Playback advances with audio")
	_check(life >= duration - 0.14 and life < duration + 0.4, "Cleanup follows sample length")
	_check(host.get_child_count() == 0, "No surviving sprites")
	_check(not is_instance_valid(nova_voice) and not is_instance_valid(heart_voice), "No surviving players")
	var strip: Texture2D = Fx.PAIRS[Fx.HEART][0]
	var sound: AudioStream = Fx.PAIRS[Fx.HEART][1]
	var custom := Fx.spawn_pair(host, Vector2.ZERO, strip, sound)
	_check(custom != null and custom.get_child_count() == 1, "Custom strip function")
	host.queue_free()
	await process_frame
	_check(not is_instance_valid(custom), "Removing parent also removes active cues")
	var match_scene = Scene.instantiate()
	root.add_child(match_scene)
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	match_scene._input(key)
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = Vector2(480.0, 220.0)
	match_scene._input(mouse)
	_check(match_scene.score == 50 and match_scene.hearts == 4, "Timing bonus and heart collection")
	_check(match_scene.bursts.get_child_count() == 2, "Game overlaps both effects")
	match_scene._toggle_audio()
	for burst in match_scene.bursts.get_children():
		_check(burst.get_child(0).volume_db <= -79, "Muted active voices")
	match_scene._pause()
	var frozen: float = match_scene.remaining
	await create_timer(0.10).timeout
	_check(match_scene.remaining == frozen, "Paused timer")
	match_scene._pause()
	match_scene.targets[0].y = 480.0
	match_scene.hearts = 1
	match_scene._process(0.01)
	_check(match_scene.state == match_scene.State.LOST, "Last shield lost")
	match_scene._fire(0)
	_check(match_scene.state == match_scene.State.RUNNING and match_scene.hearts == 3, "Restart after loss")
	match_scene.remaining = 0.001
	match_scene._process(0.02)
	_check(match_scene.state == match_scene.State.CLEAR, "Survived countdown")
	match_scene.queue_free()
	# Give the dummy audio driver time to drain pending buffers before shutdown.
	await create_timer(0.35).timeout
	if failures:
		printerr("FAIL  ", failures, " checks")
		quit(1)
	else:
		print("PASS  Two cues, simultaneous voices, cleanup, controls, scoring, pause, loss, restart and win")
		quit(0)
