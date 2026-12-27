# Build a playable case using the Case 1 flow

Start with [Work at Height](../content/cases/work_at_height/work_at_height.tscn) in Godot 4.7. Get a renamed copy through **both submissions** before changing the geometry. Then replace one part at a time. Use the Compatibility renderer and keep the existing case playable throughout.

**Two different milestones** — F6 proves that a scene runs. Modules proves that a student can start, save, resume and retry the correct case. There is no automatic case registration. The current controller also expects several Case 1 node paths and world positions.

For individual Inspector edits see [Level authoring](LEVEL_AUTHORING.md). For the reference assets and practice scope see [Case 1 notes](CASE_PRACTICE.md). Use approved content and scoring rules. These examples describe the game, not a site safety certification.

## 1. Define the player journey and tests first

Write down the starting objective, required documents, PPE, hazard groups, evidence targets and what changes after submission. For each change, specify where the player should stand, what the camera should capture, what action unlocks the next step and what should remain visible after reload.

```text
New attempt -> office window -> PPE locker -> enter site
  -> review records, photograph hazards and complete the initial HIRAC
  -> return to office -> confirm decision
  -> save initial effects and one scheduled change -> reassessment
  -> complete any emergency response -> review updated records
  -> photograph and assess changed hazards -> return to office
  -> confirm final decision -> save final effects -> complete
```

| Checkpoint | What to prove |
| --- | --- |
| Check-in | The player can collect files before equipping PPE. The locker blocks incomplete equipment and the gate becomes traversable after check-in. |
| Inspection | Every selected hazard is visible from a reachable position. Its photo opens the correct worksheet. The progress indicator advances by milestones. |
| First decision | An unfinished response, missing records or an unready report blocks submission. The office check uses a distance under 2.6 world units from `Site/Office/OfficeWindow`. Inspect more returns to the inspection. |
| Reassessment | The initial assessment is preserved. Record review resets. The event occurs once. Every required changed ID has both identification and a new `reassessment/<id>` photo. |
| Completion | The second decision saves the final effects without starting another event. History shows the correct case and attempt. |

Trace the gates in [inspection_level.gd](../systems/levels/inspection_level.gd) using `_visit_office`, `_open_locker`, `_submit_stage`, `_has_changed_evidence` and `_persist`. Check [task_manager.gd](../systems/levels/task_manager.gd) and [case_progress.gd](../systems/levels/case_progress.gd) if the next task or guide points to the old case.

## 2. Create an independent case

Example folder name: `lifting_operations`. Substitute your approved case ID throughout.

1. In Godot's FileSystem dock, create `content/cases/lifting_operations/`. Save independent copies of the reference scene, [level definition](../content/cases/work_at_height/work_at_height.tres) and [case controller](../content/cases/work_at_height/level.gd) as `lifting_operations.tscn`, `lifting_operations.tres` and `level.gd`. Give new files their own UIDs. Do not copy an existing UID or edit the imported cache.
2. Attach the **new** script to the new root. Assign its **Level Setup → Level Definition** to the new resource. Change the script's `LEVEL` preload and the resource's `spawn_scene` to their respective new paths. A copied scene can still point at the original resource even after renaming.
3. Set a unique `level_id` and initial `revision`. Keep IDs stable once attempts exist. Review revision and migration handling before changing the meaning of evidence, answers or variant IDs.
4. Keep shared resources shared. Save independent copies of any response scene, document, material, variant or route that needs different content. Inspect external dependencies before editing them. Keep layouts in editable scenes, configuration in resources and behavior in scripts.
5. Run the new scene with F6. Check the office, locker and gate before moving any buildings. Confirm the original case still opens with its original definition.

### Keep these connections intact

| Starting point | What depends on it |
| --- | --- |
| [inspection_level.gd](../systems/levels/inspection_level.gd) | Abstract controller for the full inspection loop. Keep its inheritance chain to the HIRAC bridge. Implement all four hooks below. |
| [simulation.tscn](../systems/levels/simulation.tscn) and the root's `Simulation` instance | Manager wiring for tasks, equipment, conditions, events and hazards. Preserve the node paths used by the controller. |
| `Player`, `HUD`, `CameraLayer`, `WorksheetLayer`, `Practice`, `CinematicCamera` | Movement, capture ray, worksheets, overlays and shots. Check the exported cinematic camera path after renaming. |
| `Site/Office/OfficeWindow`, `Site/Locker`, `Site/Gate`, `Site/Response` | Document collection, PPE, entry and evacuation. Keep collision, visual props, prompts and guide targets aligned. |
| `Sky`, `Sun`, `Atmosphere`, `Neighborhood` | Graphics toggles, weather, lighting and Android-specific optimization. A desktop preview skips some Android paths. |

The table is a starting point. Search for `$Site/`, `get_node(`, `@onready` and `Vector3(` in both controllers before deleting nodes. Check [Case 1's response scene](../content/cases/work_at_height/response.tscn) and the simulation instance as well.

| Case hook | Adapt for the new layout |
| --- | --- |
| `_prepare_site()` | Workshop audio, split fence materials and props that shake. |
| `_optimize_backdrop()` | Static batching, mobile lights, shadow exclusions and the sky. Replace old mesh and floodlight paths. |
| `_sync_plate(changed)` | Initial and replacement evidence textures. Replace Case 1's plate assets and condition. |
| `_place_hazards_for_case()` | Spawn the saved selection under Site, preserve IDs and positions, and handle any special actors. Review the old scaffold position migration before reusing it. |

**Before changing the map**, audit the shared controller's entry proximity, reassessment reset position `Vector3(0, 1.02, 8)`, ladders, response routes, briefing text and risk matrix preload from Hot Work. Move differing values into case resources or scene markers and retain Case 1 defaults. Changing a shared constant for one map affects every case.

## 3. Configure selection, equipment and evidence

Use [LevelDefinition](../systems/levels/level_definition.gd) and [HazardGenerator](../systems/hazards/hazard_generator.gd) side by side.

| Field | Authoring rule |
| --- | --- |
| Root `hazard_count` | A positive value overrides the resource. Zero inherits the resource count. Case 1 overrides the default six with four. Pooled weather and event hazards are additional. |
| `hazards`, `required_hazards`, `hazard_pool`, `variants` | Keep logical worksheet IDs separate from visual variant keys. Case 1 requires equipment, platform and activity. Leave room for the affected group in every event. |
| `spawn_scene` | Use direct Marker3D children of `Site/HazardSpawns` with [inspection_spawn.gd](../systems/hazards/inspection_spawn.gd). Keep the parent transform at identity. The generator reads saved local positions and allowed keys from the packed scene. Empty lists and duplicate positions are skipped. |
| `required_ppe`, `variant_ppe`, `equippables` | Case 1 starts with Helmet, Boots and Vest. Additional PPE keys must match locker button names. Hotbar tools are configured separately. |
| `documents` | Give each [SiteDocument](../systems/levels/site_document.gd) a stable record ID, readable sheet and any revised sheet or note. Check the binder and review status in both stages. |
| `patrol_count`, `conditions`, `default_condition`, `enabled_conditions` | The count controls zero to two optional patrols, not the entire crew. Start with an enabled preset. An empty enabled list permits all authored buttons. |
| `event_order`, `changes`, `outcomes`, `replacement_outcomes` | Configure and test each transition as described below. An empty event order falls back to equipment. |

### Worked example: a dust exposure location

1. Inspect [exposure1.tres](../content/shared/hazards/exposure/exposure1.tres). Its scene, worksheet fields and evidence image belong together. Use the same resource if the learning objective is identical.
2. Register the key `exposure1` in `variants`, include it in the `exposure` pool group and allow it on a reachable marker. Match the collider's `hazard_id` to the logical group used by the worksheet.
3. Map `exposure1` to `Mask` in `variant_ppe`. The displayed name is Respirator. In comparison, `exposure2` uses `Earplugs` for earmuffs.
4. For a deterministic test, require the exposure group in a test fixture and allow only the dust variant for that group. Ensure enough other slots remain. Start a fresh attempt and verify PPE, camera targeting, the image and worksheet. A retry reuses its previous selection.

## 4. Author the changed conditions and visible outcomes

[ChangingHazards](../systems/hazards/changing_hazards.gd) schedules one event when the attempt is created. The first committed decision activates it. Fresh attempts rotate using case history. Linked retries keep the parent event and selection. F6 starts with empty history, so repeated F6 launches cannot demonstrate rotation.

| Event ID | Case 1 dependency |
| --- | --- |
| `equipment` | `changes[0]`, Replacement, hazard ID `equipment` |
| `delivery` | `changes[1]`, Delivery, hazard ID `access` |
| `activity` | `changes[2]`, NewCrew, hazard ID `activity`. Supported but absent from the default rotation. |
| `earthquake` | `quake_debris`, response sequence and reachable muster zone |
| `fire` | `event_fire`, extinguisher interaction, T-PASS and evacuation |
| `rain` | Switch to `rainy`. Both `slippery_floor` and `wet_wiring` need evidence. |

**Keep the indexed change entries valid.** The generator reads `changes[variant].affected` even for incidents, which currently use index 0. Reordering `event_order` does not reorder these indices. For a replacement, match the changed object's `variant` metadata and `hazard_id` to the entry and its replacement worksheet. A new event ID needs implementation beyond the Inspector.

[SiteControls](../systems/hazards/site_controls.gd) looks up each identified hazard by ID, then matches `control_option_id/control_reason_id` with a `control_option_id/*` fallback. Unmatched choices leave the hazard unchanged. Defer for review records `restrict`. Replacement reassessments use the replacement table. Check that the visual effect is supported by `project()` and survives a reload. Save the decision before changing the world.

For a different layout, check pooled spawn positions in [hazard_manager.gd](../systems/hazards/hazard_manager.gd), fire location in [events_manager.gd](../systems/events/events_manager.gd), and [crew_response.gd](../systems/events/crew_response.gd). Walk the entire route from each floor. Align `Site/Response/Muster/Bounds` with the painted boundary, keep the area clear, and check that NPC paths end inside it.

## 5. Connect the case to Modules

[The catalog](../ui/modules/catalog.gd) currently binds `MAP`, `DefaultLevel`, `Level` and `HEIGHT_BG` to Case 1. Add a selectable case entry to [catalog.tscn](../ui/modules/catalog.tscn) and route by selected case. Replacing those constants globally breaks Case 1.

- Resolve the selected map and definition together with `Generator.scene_definition`. Use `scene_hazard_count` for new, restart and retry paths. Keep the tutorial preview separate.
- Update the card, title, artwork, overview, progress, history, play and return paths. Load history with the selected `level_id`. Clear stale selection state when switching cases. Respect the existing revision check.
- For Continue, pass the saved run unchanged. For New, pass the current case history to `Generator.start`. For a linked retry, pass its parent. Handle an empty result before launch.
- In `_launch` and `_finish_launch`, preserve loading, warm-up, orientation and host restoration. Assign `repository` and `run` and connect `leave` **before** adding the scene to the tree. Check `_return` for Case 1 paths on retry or new attempts.
- Test with [AttemptRepository](../systems/attempts/attempt_repository.gd) through Modules. Save in each stage, restart the app, and confirm position, photos, controls, documents and event state. Switch to Case 1 and verify its history is untouched.

## 6. Verify before review

Run from the mobile repository root with Godot 4.7 on PATH. These commands exercise the existing reference case. Add tests that load the new map and definition too.

```powershell
godot --headless --path . --import
godot --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/gdunit --ignoreHeadlessMode
godot --headless --path . --fixed-fps 60 -s res://tests/level_hazard_count_test.gd
godot --headless --path . --fixed-fps 60 -s res://tests/case_practice_test.gd
godot --headless --path . --fixed-fps 60 -s res://tests/case_site_test.gd
godot --headless --path . --fixed-fps 60 -s res://tests/ppe_station_test.gd
godot --headless --path . --fixed-fps 60 -s res://tests/crew_response_test.gd
```

- **Automated** — Start with [transition tests](../tests/gdunit/transition_test.gd) and [the site walkthrough](../tests/case_site_test.gd). Cover every configured event, incompatible markers, a save failure, resumed reassessment, same-condition retry and another case's history. Assert behavior rather than just scene loading.
- **Editor and Android** — Check collision, sightlines, sign reading, PPE labels, camera capture, worksheet scrolling and both submissions. Verify landscape layout at 844 × 390 and 568 × 320. Test a real Android export because F6 can hide layout and lighting differences.
- **Performance** — Compare the same route and settings on the same phone. Include rain, dust, evening, a crowded view and both overlays. Record sustained FPS and frame spikes against the 30 FPS target. Only group fixed, repeated meshes with [static batching](../content/shared/construction/static_batch.gd). Keep interactive hazards and moving actors independent.
- **PR evidence** — Include the case ID and revision, tested event IDs, launch paths, device and build type, results, screenshots and remaining review needs. Use synthetic attempts only.

## Troubleshooting

| Symptom | Check first |
| --- | --- |
| F6 works but Modules opens Case 1 | Selected map, fallback resource, launch and retry paths in the catalog |
| No attempt starts | Required groups plus affected group exceed the count, an invalid change index, or too few distinct compatible markers |
| Moving a marker has no effect | Saved selection, wrong spawn scene, duplicate position or a transformed marker parent |
| Reassessment cannot finish | Pending emergency, unread records, missing changed ID or missing reassessment photo |
| Player appears inside geometry after submission | Shared reassessment reset position and the case-specific saved-position migration |
| Android alone fails | Hardcoded paths in the backdrop hook, exported dependencies and mobile graphics overrides |
