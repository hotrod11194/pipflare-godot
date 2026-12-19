# Pipflare for Godot 4

Play a sprite sheet and its sound with one GDScript call. Overlapping hits each get their own voice, and the sprite removes itself when the cue finishes. Try it in **Pulse Relay**, a 40-second arcade game included in the project.

![Impact burst and heart pickup animated in parallel](docs/effects.gif)

[Download the Godot project](https://github.com/hotrod11194/pipflare-godot/releases/latest/download/Pipflare-Godot-Effects.zip) · [Read the player script](addons/pipflare/pipflare.gd) · [Try the browser editor](https://pipflare-studio.bloomy-jam-0752.chatgpt.site/?via=github)

## Fix hit sounds that stop when an enemy dies

[Download Spark Range for Godot 4](https://github.com/hotrod11194/pipflare-godot/releases/download/v1.0.0/Godot-Hit-Feedback.zip) and press **1–3** in quick succession. Press **B** to switch the parent of each effect. Compare a hit attached to a disappearing enemy with one that finishes on the level. [Read the short tutorial](https://pipflare-studio.bloomy-jam-0752.chatgpt.site/godot-pixel-effects/?via=github#overlap).

Both projects are free under MIT. You can use your own strips and WAVs, or [preview a sword parry](https://pipflare-studio.bloomy-jam-0752.chatgpt.site/?via=github&fx=parry#studio) from the optional [500-effect Studio pack for $2.50](https://hotrod5208.gumroad.com/l/pipflare?utm_source=godot_parry&utm_medium=referral&utm_campaign=studio).

## Add a hit or pickup to your game

Copy `addons/pipflare` into your project. There is no autoload or editor setup. From a `Node2D` in the scene tree, use the following code.

```gdscript
extends Node2D

const Fx = preload("res://addons/pipflare/pipflare.gd")

func _ready() -> void:
    Fx.spawn(self, Vector2(200, 120), Fx.NOVA, 2.0)
    Fx.spawn(self, Vector2(360, 120), Fx.HEART, 2.0)
```

The position is local to the parent. If an enemy disappears on impact, attach the effect to a level node that will survive it. Convert the hit position from world coordinates with `level.to_local(hit_position)`.

## Use your own art and audio

```gdscript
const SHEET = preload("res://fx/slash.png")
const SOUND = preload("res://fx/slash.wav")

func show_slash(at: Vector2) -> void:
    Fx.spawn_pair(self, at, SHEET, SOUND, 2.0, -12.0, &"Master")
```

Use a horizontal row of square frames and disable audio looping. Keep the source at its original resolution on import. Set the scale, gain in dB and bus with the last three arguments. The helper uses a non-positional audio player, so it works well for UI sounds and short arcade hits.

The playback position determines the frame. A 768 × 64 strip has 12 frames. With a 0.75-second clip, it plays at 16 fps. Substitute a 0.5-second clip and the same strip advances at 24 fps. Each call returns a separate sprite, so a second hit can play while the first is still ringing out.

## Play Pulse Relay

Extract the project, import `project.godot` in Godot 4 and press **F5**. Tap a lane or press **1–5** to fire. A drone is worth 10 points, or 40 in the teal stripe. Pink crates restore a shield. Survive 40 seconds. Use **P** or **Space** to pause and **M** to toggle sound.

![A pickup and impact playing at the same time in Pulse Relay](docs/relay.png)

## More effects

The two effects above and the whole sample project are free under the [MIT license](LICENSE). The separate [Pipflare browser editor](https://pipflare-studio.bloomy-jam-0752.chatgpt.site/?via=github) lets you export two other effects. You can also [preview the 500-effect library](https://pipflare-studio.bloomy-jam-0752.chatgpt.site/?via=github#library) with sound.

The optional [Pipflare Studio download costs $2.50](https://hotrod5208.gumroad.com/l/pipflare?utm_source=pulse_relay&utm_medium=referral&utm_campaign=studio). It includes a Godot gallery, an offline batch editor and six ready-made variations of each effect. The editor and its assets have their own license.

## Tests

Tested with Godot 4.5.1. Run these commands from the project root with Godot on your PATH.

```sh
godot --headless --import
godot --headless --script res://tests/smoke.gd --quit-after 700
```

The smoke test checks concurrent playback, frame progress, cleanup, controls, scoring, pause, restart and end states. The sample was made with AI assistance for GDScript, procedural sprites, synthesized sounds and documentation. It runs locally.

