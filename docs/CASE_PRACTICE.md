# Android practice levels

Case 1 uses synthetic practice content based on Chapters 1-3 Table 6 and Chapter 4 page 44. The scenario, answers, controls and feedback still need expert review. The local decision does not award credit. No classroom submission or network sync occurs.

## Assemble another level

1. Duplicate the Case 1 scene and level resource into a new case folder. Give it a unique level ID and pin a new revision whenever evidence or hazard meanings change. Keep the player, HUD, capture ray and worksheet layers together. Replace the Case 1 record text, objectives and spawn with your own case controller extending the shared HIRAC bridge.
2. Drag construction scenes from `content/shared/construction` into the level. Put a stable `hazard_id` on each collider. Add `record` and the inspectable group only for documents. Check camera visibility from an accessible standing position. Normal inspection reaches 2.5 m, camera evidence reaches 10 m.
3. Add each hazard to the definition with an authored image, choices and exposed groups. Use the worksheet IDs from the shared HIRAC contract. Artwork should match what the viewfinder can see. Do not store viewport captures or learner images.
4. Define one or more changes. Each entry supplies an affected ID, before/after description and replacement worksheet fields. Give the added scene root a zero-based variant number and the same hazard ID. A fresh run rotates variants. A linked retry keeps its parent variant. The generator and changing_hazards are independent of the map.
5. Save after each meaningful action. Persist the transition before applying the changed scene. Keep the initial worksheet read-only. Submit in the level means finish a local assessment stage. Coordinate any future upload with LIG-85 and use the same durable attempt ID.
6. Add a Modules entry only after the case is playable. Update catalog routing and make the repository query use the new level ID. Test traversal, occlusion, both worksheets, resume and same-condition retry.

## Verification

Run Godot 4.7 headless import and run `tests/case_site_test.gd` and `tests/case_practice_test.gd` with --headless --path . --script. Check the real Compatibility renderer and Android orientation separately. F6 on Case 1 is an ephemeral scene preview. Enter through Modules for SQLite persistence.

## Asset register

The GLBs are original models built for this project with Blender and trimesh. Worker, Facade and Barangay were modeled in Blender 5.3. The JPG evidence photos are Godot renders. Existing hands, UI and HIRAC assets retain their original provenance.

The yard shader blends two Poly Haven CC0 diffuse textures at 1K resolution. The concrete also tiles across the deck and walls.

- [Concrete Floor 02](https://polyhaven.com/a/concrete_floor_02)
- [Brown Mud Dry](https://polyhaven.com/a/brown_mud_dry)
- [Asset license](https://polyhaven.com/license)

## Student entry and site route

Use the Android Auth Debug preset and the existing main scene. Open Modules in the student account and choose Work at height. Practice history is scoped to that account. The older standalone fixture uses a separate Android sandbox and has no matching student identity.

Collect the files at the Site Office window outside the gate. Use the blue locker to equip the hard hat, boots, vest and any extra items marked for this attempt. After entering, take the right stairs up to the inspection deck. Cross to the opposite end and turn toward the building to reach the second flight. Turn right on the landing to explore floor 2. The second floor is optional. At the first landing turn left to the ladder and tap Climb ladder. Descend at the same end of the scaffold. The suspended platform remains inspection-only. Review the log, unit plate and permit in Site Files. Submit the completed HIRAC at the Site Office window, reassess the changed conditions and return there for final submission.


## Variant library

The practice_v3 layout backs up and migrates earlier history when needed and starts fresh when the saved revision is incompatible. The scene currently selects four hazards. Equipment, platform and activity are fixed. Additional hazards come from distinct groups under `content/shared/hazards`. An access change reserves one of those slots. PPE entry is a separate activity.

Each group has three Blender GLBs with editable scene, evidence image and worksheet resource. Use the group ID as collider metadata, add the resource to the level variants dictionary and list its key under hazard_pool. Set the scene hazard count and edit allowed variants under Site/HazardSpawns as described in [Level authoring](LEVEL_AUTHORING.md). Set required_hazards, required_ppe and variant_ppe on the level resource. The saved selection stores resolved keys and positions. Linked retries reuse these values while starting outside without equipment.

The scaffold, ladder, gate notices, crane and hazard meshes were made for this project. Notices use original artwork informed by [Department Order 13, Section 9](https://elibrary.judiciary.gov.ph/thebookshelf/showdocs/10/43886). These illustrative boards and simulated equipment requirements are pending subject-matter review. They do not certify site compliance.

Run tests/hazard_visibility_test.gd alongside the case tests. It verifies each variant in isolation against the site camera. The seed test checks selection coverage, not every possible combination of geometry.
