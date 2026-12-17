# Site audio

The original effects use 22.05 kHz mono audio. Short cues use WAV. Ambience, spray and rumble use crossfaded Ogg Vorbis loops.

## Swap a sound in Godot

1. Copy your file into `assets/audio/` or another imported folder inside the project. Give it a new filename so the original stays available.
2. Open `systems/audio/audio_manager.tscn`. Pick the player named for the sound, such as `click`, `step`, `splash` or `rain`.
3. Drag the file from FileSystem onto **Stream** in the Inspector. Leave the player name and bus alone. Adjust **Volume dB** and **Pitch Scale** on that same node.
4. Save and rerun the scene. In Game Test Sandbox, walk across dry ground and through the water or press a toolbar button. Drag back the original stream to undo. Re-export to test the change on Android.

Use short mono WAV files with looping off for clicks and steps. Both the player and workers use `step` with a little pitch variation. Use seamless Ogg Vorbis with Loop enabled in Import for `rain`, `site`, `fire`, `spray` and `quake`. Keep those loops separate from one-shot clips. Spatial players under `Spatial` are playback slots, so leave their streams empty.

The noisy equipment has its own spatial player. Open `content/shared/hazards/exposure/exposure2.tscn` and replace **Motor → Stream** with a looping mono Ogg Vorbis file. **Unit Size** and **Max Distance** control the audible range. It uses the Effects bus. The included six-second motor recording is synthesized from harmonics, a pulsing mechanical rattle and filtered noise.

## Site officer

Open `ui/gameplay/cinematic_bar.tscn` and select its root. Expand a sequence and select a line. Each entry follows one camera shot. Edit the two captions, assign a voice file and adjust the gain, minimum screen time and pause after playback. Use **Preview line** with either caption language. The game defaults to English captions. Both languages use the same Filipino recording.

Export speech as mono 24 kHz 16-bit PCM WAV with looping and import normalization off. Leave some room at both ends for quiet consonants. Listen with the alarm and rumble playing. The Dialogue bus automatically lowers Effects and Ambience during speech.

## Production credits

These are AI-generated performances made offline using [QnVoice](https://huggingface.co/CholoAsis/qnvoice-filipino-voxcpm2-gguf), OpenBMB's VoxCPM2 and the synthetic Tagalog reference supplied by QnSub Software Solutions. Only rendered audio ships in the game.

Asis, O. P. (2026). *Offline Filipino Speech on iOS with Quantized VoxCPM2* [Preprint]. Zenodo. [https://doi.org/10.5281/zenodo.24022272](https://doi.org/10.5281/zenodo.24022272)

For retakes, verify the three QnVoice files against the published checksums and use the [pinned voxcpm2-cli](https://github.com/tc-mb/llama.cpp-omni/tree/e0eca9d8f57ac8f5a5ad6191a8007b93436c1e71/tools/omni/voxcpm2). Use the Filipino captions as the scripts. Audition for stress, omitted words and changes in speaker before replacing a file. Listen again after import on a small speaker.

The selected takes use seed 1834, eight diffusion timesteps, guidance 2.0 and streaming synthesis. The emergency direction was “Urgent, alarmed Filipina woman shouting to a group of workers”. The introduction used “Calm Filipina site officer briefing a coworker, confident, conversational”. These prompts describe the intended delivery. The speaker is synthetic.

For example, from the folder containing the verified model files, render the first alert with the following command.

```sh
voxcpm2-cli --text "(Urgent, alarmed Filipina woman shouting to a group of workers)May sunog, lumabas na kayong lahat!" --reference voice-reference.wav --output fire1-take.wav --stream --steps 115 --timesteps 8 --seed 1834 --cfg 2 voice-language.gguf voice-acoustic.gguf
```

Keep the raw 48 kHz take outside the game. For these clips we combined two takes for the final briefing, trimmed pauses, rolled off frequencies below 72 Hz, matched spoken levels and faded the ends before exporting to mono PCM. A regenerated take may vary across machines.
