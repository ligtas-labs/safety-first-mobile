# Safety First Mobile technical design

## Current checkout

Godot starts at `app/main.tscn`. Its `main.gd` script instantiates the student account scene in `ui/account/`. The account workspace instances `auth_flow.tscn` for sign-in, browser handoff, session checks and retry, alongside separate account and class screens. The account theme lives in `ui/account/`, shared branding in `ui/shared/branding/`, and browser handoff state in `systems/account/`. The native Android auth bridge is a registered editor plugin in `addons/android_auth/`.

The hot-work tutorial in `content/cases/hot_work/` hosts the shared worksheet from `ui/shared/hirac/` in a canvas layer. The worksheet renders Identification, Analysis and Control from local case data. Each level creates a HIRAC session from `systems/assessment/` to keep one in-memory draft per hazard.

## Target modular layout

The broader architecture work is tracked in the [mobile architecture issue](https://linear.app/ligtas-labs/issue/LIG-143/refactormobile-adopt-gdquest-modular-godot-architecture). Placeholder README.txt files describe planned folders.

```text
project.godot
app/                          # Entry scene, navigation and dependency wiring
addons/                       # Independent, game-agnostic libraries and Godot plugins
systems/
  account/                    # Session behavior and account integration
  assessment/                 # Reusable assessment rules
  attempts/                   # Attempt lifecycle, local storage and recovery
  sync/                       # Submission retries and server acknowledgment
ui/
  account/                    # Account screens and presentation scripts
  shared/                     # Shared controls, themes and branding
content/
  cases/<case>/               # Case scene, local script, data, art and audio
gyms/                         # Optional prototypes excluded from Android exports
```

- `app/` is the composition root. It assembles screens and systems and handles app-wide navigation. The student account coordinator currently also handles account behavior and presentation binding.
- `ui/` renders supplied state and emits intent signals. The app or case coordinator handles intents through public system methods. Keep scoring, persistence and network retries in systems.
- `content/` owns case-specific behavior and resources. A case may compose shared UI and call public system methods. Pass versioned scenario and rubric data into systems.
- `systems/` may use other systems and independent libraries in `addons/`. Keep system code independent of the app, UI and concrete case files. Keep addons independent of Safety First code.
- Keep production dependencies out of `gyms/`. The Android preset excludes this folder. Verify the exclusion in an exported build when adding prototypes.

This adapts the four layers described in the [GDQuest modular architecture guide](https://www.gdquest.com/library/modular_game_architecture/).

The worksheet accepts a case dictionary with rating options, a matrix indexed by likelihood then severity, and a configured hazard list. Each hazard supplies a stable ID, context, an optional ordered list of local `photos` (or a single `photo` for older cases), and control options with stable IDs. The level opens the worksheet with the session's current draft and identified IDs in discovery order. The session starts empty and creates a draft on first identification. Ratings and control selections can remain unanswered while the player works.

Cases can supply `hazard_options`, `possible_harm_options`, `existing_control_options`, and `exposed_group_options` as arrays of choices with stable IDs and labels. A control option can supply its own `reasons` in the same format. Reuse a reason ID across measures when it applies to both. The draft stores the measure and reason IDs separately, and stores exposed group IDs independently of hazard identification. Older fixtures can keep supplying read-only hazard, harm, and existing-control text.

See also [Godot project organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html).

## LIG-76 HIRAC migration

The migration covers the HIRAC assessment scripts, worksheet, and hot-work tutorial resources introduced on the local LIG-76 branch at `a4a5618`.

Account screens, the student account coordinator, startup wiring, browser handoff, and Android auth are outside the scope of this refactor.

The tutorial connects `draft_changed` to the session, handles hazard selection and restores focus on close. The worksheet calls the read-only `RiskAssessment.evaluate()` to display the result. The alternate case in `tests/fixtures/` exercises the same worksheet with a different matrix.

Run these commands from the mobile repository, using a clean checkout for the final import. Inspect the output for missing resources and script errors. The current CI workflow runs only the import.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/test_hirac_tutorial.gd
```

Open `content/cases/hot_work/hirac_tutorial.tscn` with F6. Check the empty worksheet, aim and capture both hazards, and try a shot at a non-hazard object. A capture ray checks the first collider under the camera center. Only a configured hazard ID registers, and the worksheet displays case-supplied images. Repeat a capture to verify the draft is reused. Assessment can compare `identified_hazard_ids()` with the configured case IDs to find omissions. On an available Android device, verify touch capture and photo browsing using the tutorial entry in a test build.

## Files and identifiers to protect

| Path or identifier | Handling |
| --- | --- |
| `project.godot`, `icon.svg`, `icon.svg.import`, `export_presets.cfg` once present | Preserve engine and export settings during moves. Update affected main-scene, icon and other resource paths when their source files move. |
| `.tscn`, `.tres`, `.uid`, `.import`, `res://` references | Do not hand-edit UIDs or generated import metadata for a move. Use the Godot editor to move referenced resources with their sidecars, then check scene references and headless import. |
| `.godot/`, generated `android/` | Leave generated output out of version control. |
| `user://` saves, attempt IDs, scenario and rubric IDs and versions | Preserve across folder moves. Validate backward compatibility before making a schema change. Never commit device saves or signing credentials. |

## Planned integration

Use versioned reviewed content separate from save state. Verify a Godot-compatible Android SQLite extension before committing to its binding. Save evidence and pending state durably, retry with a stable ID and acknowledge only confirmed API results. Keep Android export presets independent of VPS deployments.

See the [PRD](PRD.md) for stable requirement IDs, the proposed cross-app workflow and unresolved contracts. Add planned folders with their first implementation.

## Verification

Move Godot resources with their metadata; verify affected references and headless import. For gameplay changes record scene/APK, device, engine, network state, save/restart and retry results. See the [README](../README.md) for current commands and the [PRD](PRD.md) for acceptance checks.

### General priority sheet

The case coordinator supplies `session.priority_state()` as the optional fourth argument to `worksheet.open(case_data, draft, identified_ids, priority_state)`. Each open replaces the complete General presentation; omitting it clears previous ranking rows. `worksheet.update_general(state)` refreshes the detached snapshot after changes. General emits `general_requested`, `priority_move_requested(id, direction)`, and `rating_order_requested`; the coordinator changes the session and sends back refreshed state. Shared UI never owns or mutates a live assessment session.
