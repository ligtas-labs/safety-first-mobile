# Character, Hand, and Eyewear Asset Licenses

The site crew, patrols, relief crew, inspection subjects and PPE fitting room share one Blender 5.3 rig. The rig uses the existing project glasses, ear protectors, mask and harness. Earlier standalone characters remain available for compatibility.

| Asset | Source | Author | License | Notes |
| --- | --- | --- | --- | --- |
| `assets/hands/arms_rig.glb` | Original procedural mesh + preserved project `ArmsRig` armature & animations | Safety First team (generated via `scripts/blender/build_arms_rig.py`) | Project license | Replaces legacy `ArmsMesh`, adds skinned `GlovesMesh` |
| `content/cases/work_at_height/models/Worker.glb` | Original skinned character with nine actions | Safety First team (`scripts/blender/build_characters.py`) | Project license | Profile-controlled faces, hair, uniforms and removable gear |
| `content/shared/construction/models/Visitor{Helmet,Vest,Boots,Gloves}.glb` | Matching standalone PPE meshes | Safety First team (`scripts/blender/build_characters.py`) | Project license | Inspection and display assets |
| `content/shared/construction/models/Visitor{Glasses,Earplugs,Mask,Harness}.glb` | Existing project PPE | Safety First team | Project license | Input meshes for the shared rig |
| `Relief.glb`, `Walker.glb`, `WalkerAlt.glb`, `VisitorBase.glb` | Earlier procedural characters | Safety First team | Project license | Legacy standalone versions |
| `content/shared/ppe/eyewear/SafetyGlassesClear.glb` | Original procedural eyewear | Safety First team | Project license | Reusable clear safety glasses |
| `content/shared/ppe/eyewear/SafetyGogglesClear.glb` | Original procedural eyewear | Safety First team | Project license | Reusable clear splash/impact goggles |
| `content/shared/ppe/eyewear/SafetyGlassesTinted.glb` | Original procedural eyewear | Safety First team | Project license | Reusable tinted outdoor safety eyewear |

No third-party or copyrighted external meshes/textures were added.

## Rebuilding the crew

Run from the mobile repository root with Blender 5.3 and Godot 4.7 on the path.

```sh
blender -b --factory-startup --python-exit-code 1 -P scripts/blender/build_characters.py
godot --headless --path . --import
godot --headless --path . -s res://tests/character_variation_test.gd
godot --headless --path . -s res://tests/crew_response_test.gd
godot --headless --path . -s res://tests/ppe_station_test.gd
```

The generator also writes an editable `.godot/SiteCrew.blend`. Save manual edits elsewhere before rebuilding. The post-import script exposes each skinned part at the scene root and loops the actions. Movement is in place, with local +Z forward. Match `Walk` to 1.3 m/s and `EvacRun`, `Fire` and `Rain` to 2.4 m/s at playback speed 1. The other actions are `Survey`, `Worried`, `DuckCover`, `Rest` and `Carry`.

In the work-at-height case, change the weather after entering the yard to see the outdoor workers leave. The upper-floor route follows `Response/UpperExit`. The office engineer stays indoors. Rain during check-in starts the outdoor crew under cover beyond the closed gates. Clear weather restores the original work positions.
