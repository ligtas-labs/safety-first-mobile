# Android practice levels

Case 1 uses synthetic practice content based on Chapters 1-3 Table 6 and Chapter 4 page 44. The scenario, answers, controls and feedback still need expert review. The local decision does not award credit. No classroom submission or network sync occurs.

## Assemble another level

Follow [Build a playable case using the Case 1 flow](NEW_CASE.md) for the controller hooks, Inspector fields, hazard selection, reassessment, Modules routing and save checks. Use [Level authoring](LEVEL_AUTHORING.md) for individual edits to the existing scene.

## Verification

Run Godot 4.7 headless import and run `tests/case_site_test.gd` and `tests/case_practice_test.gd` with --headless --path . --script. Check the real Compatibility renderer and Android orientation separately. F6 on Case 1 is an ephemeral scene preview. Enter through Modules for SQLite persistence.

## Asset register

The GLBs are original models built for this project with Blender and trimesh. Worker, Facade and Barangay were modeled in Blender 5.3. The JPG evidence photos are Godot renders. Existing hands, UI and HIRAC assets retain their original provenance.

The yard shader blends two Poly Haven CC0 diffuse textures at 1K resolution. The Case 1 frame and stairs use albedo and normal maps from [Concrete_01 by yosoyfreeman](https://www.materialmaker.org/material?id=764) (CC0), exported with Material Maker 1.8 at 1024 pixels. Re-export the Godot 4 Standard profile and replace `cast_albedo.png` and `cast_normal.png` in the case textures folder. The `cast_wall.tres` and `aggregate.tres` materials control projection scale and brightness. The original concrete chip mesh is decorative and has no physics body.

- [Concrete Floor 02](https://polyhaven.com/a/concrete_floor_02)
- [Brown Mud Dry](https://polyhaven.com/a/brown_mud_dry)
- [Asset license](https://polyhaven.com/license)

## Student entry and site route

Use the Android Auth Debug preset and the existing main scene. Open Modules in the student account and choose Work at height. Practice history is scoped to that account. The older standalone fixture uses a separate Android sandbox and has no matching student identity.

Collect the files at the Site Office window outside the gate. Use the blue locker to equip the hard hat, boots, vest and any extra items marked for this attempt. After entering, climb the straight stairs on the right to the scaffold. Cross the deck to the left to reach the building’s switchback stairs. Use the flat landing to enter each floor. The ladder at the west end also connects the scaffold to the yard. Inspect the middle bay on the yard side of the scaffold and compare its rails with the adjacent bays. Review the log, unit plate and permit in Site Files. Submit the completed HIRAC at the Site Office window, reassess the changed conditions and return there for final submission.


## Variant library

The practice_v4 layout backs up and migrates earlier history when needed and starts fresh when the saved revision is incompatible. The scene selects six hazards per inspection. Equipment, scaffold edge and activity are fixed. The saved ID `platform` targets the missing midrail at `Site/BayGuard5`. The optional lanyard worker stands on the scaffold deck. New inspections and restarts prioritize unseen variants, then the least recently encountered ones. Resume and corrective retry retain the saved selection. One rotating slot covers an upper floor. Additional hazards come from distinct groups under `content/shared/hazards`. An access change reserves one of those slots. PPE entry is a separate activity.

Each group has three Blender GLBs with editable scene, evidence image and worksheet resource. Use the group ID as collider metadata, add the resource to the level variants dictionary and list its key under hazard_pool. Set the scene hazard count and edit allowed variants under Site/HazardSpawns as described in [Level authoring](LEVEL_AUTHORING.md). Set required_hazards, required_ppe and variant_ppe on the level resource. The saved selection stores resolved keys and positions. Linked retries reuse these values while starting outside without equipment.

The scaffold, ladder, gate notices, crane and hazard meshes were made for this project. Notices use original artwork informed by [Department Order 13, Section 9](https://elibrary.judiciary.gov.ph/thebookshelf/showdocs/10/43886). These illustrative boards and simulated equipment requirements are pending subject-matter review. They do not certify site compliance.

Run tests/hazard_visibility_test.gd alongside the case tests. It verifies each variant in isolation against the site camera. The seed test checks selection coverage, not every possible combination of geometry.

## Edit the Work at Height worksheet

Open `content/cases/work_at_height/work_at_height.tres` in the Godot Inspector. Expand **Hazards** and choose a key such as `activity`. For the second crew, open **Changes**, find the entry whose **affected** value is `activity`, and edit **replacement**. Pooled props use the linked resource under **Variants**, such as `content/shared/hazards/exposure/exposure2.tres` for noisy equipment.

1. In the dictionary, edit the visible **label** under `hazard_options`, `possible_harm_options` or `existing_control_options`. Keep each option ID stable. Set the matching `hazard`, `possible_harm` or `existing_control` field to the exact intended label. Each should occur once in its list.
2. Edit `control_options` and each option’s `reasons`. Set **Outcomes** for the first inspection or **Replacement Outcomes** for a changed prop. A key such as `choice_2/choice_1` pairs the control ID with the reason ID. A wildcard reason accepts every reason for that control. The supported effects are restrict, separate, secure, clear and isolate. Deferring the decision restricts work.
3. Start a fresh attempt. Submit both inspections and open **Attempt history → View attempt**. The saved practice feedback compares the three fields and shows the control effect. Risk estimates, priority and exposed groups remain learner judgments without a reviewed scoring key. Version 2 stores the feedback on completion. Version 3 also saves a local practice score using the development branch’s four-area calculator. Each match earns one point. Initial checks cover hazard identification, possible harm, existing controls and the selected control with its reason. Changed-condition checks count toward reassessment. A missed hazard earns zero for identification. Only applicable areas enter the mean. Earlier records retain their original results.
