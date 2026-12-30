# Work at Height field practice

New field sessions use a stored assignment. Default sessions have six initial conditions. The generator reserves one upper bay, a second height inspection, one access or equipment check and one overhead exposure. The remaining groups rotate. Restoring a checkpoint keeps the same assignment. Earlier local practice saves stay local.

## Inspection

1. At the site office, compare the register, installed tag and permit. Select the requested value in each file. The first answer stays in the stage evidence, including an incorrect answer later corrected.
2. Inspect the upper scaffold and the work area below. The midrail can be present. A missing crew or a matching unit is not an outstanding finding.
3. Submit the worksheet and record the release decision. Recheck the records after the event. A replacement changes the plate to P-22. A weather change leaves the installed ID intact.
4. Complete the changed worksheet. Check the local practice score and the list of missed hazards. Start a new attempt to get another assignment.

## Synchronization and QA

- Signed-in practice uses the existing simulation-practice-v1.sqlite transaction. Format 5 uploads the two worksheets, variant IDs, event, document checks and release decisions. Photos remain local. Format 4 is never promoted.
- Require the same owner, client ID and a confirmed practice receipt with wah_field_1. The practice result is local. It does not populate graded dashboard metrics, establish a baseline or submit to a teacher.
- Deploy API PR 22 against the opted-in development database before installing a matching debug build. Check that Android and API point at the same Neon Auth branch. Do not replace an existing account configuration to test a different branch.
- Run the GdUnit suite, tests/test_field_case.gd, tests/case_practice_test.gd, tests/level_hazard_count_test.gd, tests/test_hirac_sync.gd and tests/case_site_test.gd. Verify a full signed-in attempt and airplane mode on the intended phone after deployment.
- Roll back the app only with a compatible signed build that preserves the SQLite files and session. The seven-area assessment requires separate review before release.
