# Site audio

See the [audio manifest](MANIFEST.md) for the 53 updated files and the [field recording credits](RECORDINGS.md) for sources. The game plays these files locally. No speech service or network connection is needed.

## Swap a sound in Godot

1. Copy your file into `assets/audio/` or another imported folder inside the project. Give it a new filename so the original stays available.
2. Open `systems/audio/audio_manager.tscn`. Pick the player named for the sound, such as `click`, `step`, `splash` or `rain`.
3. Drag the file from FileSystem onto **Stream** in the Inspector. Leave the player name and bus alone. Adjust **Volume dB** and **Pitch Scale** on that same node.
4. Save and rerun the scene. In Game Test Sandbox, walk across dry ground and through the water or press a toolbar button. Drag back the original stream to undo. Re-export to test the change on Android.

Use short mono WAV files with looping off for clicks and steps. Both the player and workers use `step` with a little pitch variation. Use seamless Ogg Vorbis with Loop enabled in Import for `rain`, `site`, `fire`, `spray` and `quake`. Keep those loops separate from one-shot clips. Spatial players under `Spatial` are playback slots, so leave their streams empty.

The noisy equipment has its own spatial player. Open `content/shared/hazards/exposure/exposure2.tscn` and replace **Motor → Stream** with a looping mono Ogg Vorbis file. **Unit Size** and **Max Distance** control the audible range. It uses the Effects bus. The included six-second motor recording is synthesized from harmonics, a pulsing mechanical rattle and filtered noise.

## Nearby voices and hazards

Open `systems/audio/site_voices.tscn` and select **Voices**. Drag mono WAV files into the officer, worker, shift, fire, earthquake or cough arrays. The player follows the speaker. The room inside the site office uses the indoor actor. In the sandbox, approach the Safety Officer in the crew row. Increase **Greeting Chance** to 1 for quick auditions and restore 0.09 before saving. The first roll is after six seconds.

The usual range is 4.5 m. Greetings have a 40–65 second global cooldown and an 85–140 second cooldown per person. A worker within 7 m of the player may call out while evacuating. At most two workers speak per event, one after another. Calls wait through cinematics and shaking. The player and crew near a visible dust plume have independent 8–15 second cough cooldowns.

For electrical audio, open `content/shared/hazards/electric_spark.tscn`. Replace **HazardSound** with a hum loop or **Zap** with a short arc. For hot work use `content/shared/hazards/flame_crackle.tscn`. Hazard loops stop when hidden or outside the listening radius.

## Site officer

Open `ui/gameplay/cinematic_bar.tscn` and select its root. Expand a sequence and select a line. Each entry follows one camera shot. Edit the two captions, assign a voice file and adjust the gain, minimum screen time and pause after playback. Use **Preview line** with either caption language. The game defaults to English captions. Both languages use the same Filipino recording.

Export speech as mono 24 kHz 16-bit PCM WAV with looping and import normalization off. Leave some room at both ends for quiet consonants. Listen with the alarm and rumble playing. The Dialogue bus automatically lowers Effects and Ambience during speech.

## Production credits

These are AI-generated performances made offline with [QnVoice](https://huggingface.co/CholoAsis/qnvoice-filipino-voxcpm2-gguf) weights for OpenBMB’s VoxCPM2. Only rendered audio ships in the game.

Asis, O. P. (2026). *Offline Filipino Speech on iOS with Quantized VoxCPM2* [Preprint]. Zenodo. [https://doi.org/10.5281/zenodo.24022272](https://doi.org/10.5281/zenodo.24022272)

For retakes, verify the two QnVoice model files against the published checksums and use the [pinned voxcpm2-cli](https://github.com/tc-mb/llama.cpp-omni/tree/e0eca9d8f57ac8f5a5ad6191a8007b93436c1e71/tools/omni/voxcpm2). Use the Filipino captions as the scripts. Audition for stress, omitted words and changes in speaker before replacing a file. Listen again after import on a small speaker.

Use male Filipino voices for the entire cast. The site officer gives a clear orientation, speaks more quietly in the office and projects over the emergency sounds. For “bossing”, hold the first vowel and keep the final syllable short. The crew alternates between casual greetings and calls across the yard. The different voices use synthetic performances only. We selected individual takes for pronunciation, delivery and pacing. For new takes, start from the manifest script and use a short direction in parentheses before the line. For the introduction, use seed 9284, five diffusion steps, guidance 2.1 and a mature Filipino baritone speaking conversational Tagalog. Omit the bundled reference. Render at 48 kHz, check the full phrase, roll off below 72 Hz, resample to 24 kHz and check peaks again after editing.
