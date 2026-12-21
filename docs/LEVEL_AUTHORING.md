# Level Authoring & Configuration Guide

**Starting another level?** Read the [new case walkthrough](NEW_CASE.md) first. It covers the shared controller, saved attempts, event rotation and Modules integration.

This guide explains where to edit **NPC walk/evacuation paths**, **hazard count**, **hazard types & spawn locations**, **Site Office documents**, **equippable items**, **special events**, and **day-time / weather conditions** — and how to reuse the modular classes when creating new cases.

---

## 1. Reusable Core Classes

| Class | File | Responsibility |
| --- | --- | --- |
| `LevelDefinition` | `systems/levels/level_definition.gd` | Per-case `.tres` definition (hazard count, pool, variants, required PPE, documents, equippables, conditions). |
| `Marker3D` | `systems/hazards/inspection_spawn.gd` | Editable point and allowed variant keys in a level scene. |
| `HazardSpawnConfig` | `systems/hazards/hazard_spawn_config.gd` | Typed hazard group + candidate spawn positions resource. |
| `HazardManager` | `systems/hazards/hazard_manager.gd` | Pooled dynamic hazards: rainy (`slippery_floor`, `wet_wiring`) + special events (`event_fire`, `quake_debris`). |
| `SiteDocument` | `systems/levels/site_document.gd` | Office compliance file page (code, title, compliance checklist, sheet texture, reassessment update). |
| `EquippableItem` / `EquippableManager` | `systems/levels/equippable_item.gd`, `equippable_manager.gd` | Hotbar tools (`hands`, `camera`, `documents`, `extinguisher`, or custom items per case). |
| `ConditionsManager` / `SiteConditionConfig` | `systems/events/conditions_manager.gd`, `site_condition_config.gd` | Time of day (`morning`, `afternoon`, `evening`) + weather (`rainy`). Applies lighting and weather presets. |
| `EventsManager` | `systems/events/events_manager.gd` | Handles fire and earthquake responses. `changing_hazards.gd` schedules the reassessment event. |
| `TaskManager` | `systems/levels/task_manager.gd` | Checklist progression, Site Office task unlock, urgent event overrides, and 3D floor task guide target. |
| `CinematicCameraManager` | `systems/cinematics/cinematic_camera_manager.gd` | Skippable level-intro (new attempts only), fire alarm cut-in, and earthquake cut-in cameras. |
| `ObjectPool` | `systems/levels/object_pool.gd` | Reusable 3D node pooling for puddles, wet sparks, fire, and quake debris. |
| `NpcPath3D` | `content/shared/construction/npc_path.gd` | `@tool` `Path3D` with visible 3D line + directional chevrons in Godot Editor and Dev Debugger. |

---

## 2. Editing NPC Walk & Evacuation Paths

### Where to edit
Open **`content/cases/work_at_height/work_at_height.tscn`** in Godot and expand **`Site/NpcPaths`**:
- `YardPatrolPath` — Ground-yard patrolling worker route (cyan line).
- `YardPatrolEvacPath` — Ground-yard evacuation route through `Exit B` to Assembly Point (orange line).
- `FloorPatrolPath` — Upper-deck patrolling worker route (cyan line).
- `CrewEvacPath` — Center-yard crew evacuation route through `Main Gate` to Assembly Point (orange line).

### How to edit
1. Select any `NpcPath3D` node under `Site/NpcPaths` in Godot's Scene tree.
2. Use the **Path3D toolbar** at the top of the 3D viewport (**Select Points**, **Add Point**, **Delete Point**) to drag waypoints around obstacles.
3. The visible 3D line & directional arrows update immediately in the editor (`@tool`).
4. To attach a path to any worker or patrol NPC, select the NPC (`Site/YardPatrol`, `Site/FloorPatrol`, `Site/Crew`, etc.) and set its **`Patrol Path`** or **`Evacuation Path`** property in the Inspector.
5. **In-game preview:** Open the bottom-center **Debug** menu (development builds only) and tap **`Show NPC Paths`** to toggle the 3D walk/evacuation lines live on phone or desktop.

---

## 3. Editing Hazard Count, Hazard Types & Possible Locations

### A. Static / Randomized Case Hazards
Open `content/cases/work_at_height/work_at_height.tscn` and select its root. The scene's **Hazard Count** is currently 4, including the three fixed groups for equipment, platform and activity. Increase it to draw more groups per attempt.

1. Expand **Site → HazardSpawns** and move a marker in the 3D view. Duplicate a marker to add another candidate location. Keep the parent at the origin and give each point its own space.
2. In the marker Inspector, edit **Allowed Variants**. Use the exact keys in the level resource's **Variants** dictionary. For example, use just `exposure2` for the noise variant or add `exposure1` to allow dust there too. An empty list disables the point.
3. Save the scene and start a fresh practice. Saved attempts retain the original choices. Each group and point can be selected once. Required groups and the group needed for the condition change must all fit. If a case cannot start, check the count and allowed lists.
4. For another level, set **Spawn Scene** on its LevelDefinition to its own scene path. Keep the markers as direct children of `Site/HazardSpawns`. Existing levels with an empty path use the coordinates in `hazard_pool`.
5. Configure **Required PPE** for all attempts and **Variant PPE** for additions tied to a selected variant. The keys `Earplugs` and `Mask` refer to the earmuffs and respirator in the locker.

- **Adding a new hazard type:**
  1. Create a `.tscn` + `.tres` (`HazardVariant`) under `content/shared/hazards/<category>/`.
  2. Register it in `work_at_height.tres` under `variants` and add its group entry to `hazard_pool` and `hazards`.
  3. Add its variant keys to the allowed lists at suitable points.

### B. Rainy Weather Hazards & Special Event Hazards
These positions are shared. For a different layout, supply case-specific positions before changing the defaults in `systems/hazards/hazard_manager.gd`.
- `SLIPPERY_SPOTS` — World positions where pooled slippery wet-floor puddles (`slippery_floor`) spawn in `rainy` weather.
- `WET_WIRING_SPOTS` — World positions where pooled sparking wet outlets/cables (`wet_wiring`) spawn in `rainy` weather.
- `DEBRIS_SPOTS` — World positions where fallen concrete rubble (`quake_debris`) spawns during an Earthquake event.
- `EventsManager.FIRE_POS` (`systems/events/events_manager.gd`) — World position where the flammable wood planks + solvent fire (`event_fire`) ignites during a Fire event.

---

## 4. Editing Site Office Documents (Flip-Page Binder)

- Start outside the gate. Collect the files, equip required PPE, enter and inspect. Return to the office window for the first HIRAC submission, inspect the changed conditions and resubmit there.
- Documents are collected at the **Site Office window** (`Site/Office/OfficeWindow`) instead of signboards, unlocking tasks and adding the **Site Files** equippable to the bottom hotbar.
- Assign `SiteDocument` `.tres` resources in **`LevelDefinition.documents`**.
- Each `SiteDocument` defines `record_id`, `doc_code`, `title`, `category`, `summary`, `compliance_notes`, `attachment_texture`, and optional `reassessment_texture` / `reassessment_note` for shift updates.

---

## 5. Editing Special Events & Day-Time / Weather Conditions

- **Event rotation** lives in [changing_hazards.gd](../systems/hazards/changing_hazards.gd). Set `LevelDefinition.event_order` to select one change per new attempt. The first committed HIRAC decision activates it. A linked retry keeps the same event.
- **Incident response** uses [events_manager.gd](../systems/events/events_manager.gd) for fire and earthquake. Rain changes the weather and requires evidence for both slippery ground and wet wiring. A weather preset and the scheduled event are separate settings.
- **Day-Time / Weather Presets (`systems/events/conditions_manager.gd`):**
  - Built-in presets: `morning`, `afternoon`, `evening` (night/dusk with floodlights), and `rainy` (rain particles + wet paving + slippery/spark hazards, `allow_special_events = false`).
  - Add or override presets by passing `SiteConditionConfig` resources into `ConditionsManager.register_preset()`.
