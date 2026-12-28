<div align="center">

# Safety First Mobile

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Android target](https://img.shields.io/badge/Android-target-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com/)
[![pnpm 10.25](https://img.shields.io/badge/pnpm-10.25-F69220?style=for-the-badge&logo=pnpm&logoColor=white)](https://pnpm.io/)

</div>

[About](#about) · [Local development](#local-development) · [Configuration](#configuration) · [Testing](#testing) · [Repository layout](#repository-layout) · [Deployment](#deployment) · [Contributing](#contributing)

## About

Safety First Mobile is the Android app for scenario-based construction safety learning. The student account feature branch includes account scenes, GDScript and branding. The first playable scene is an offline hot-work tutorial for assessing a hazard and selecting a protective measure. Android export, durable saves and API sync are planned.

| Area | Stack |
| --- | --- |
| Engine and renderer | Godot 4.7, Compatibility |
| Gameplay scripting | GDScript |
| Distribution | Android APK when configured |
| Import checks and Git hooks | GitHub Actions, pnpm, Husky and Commitlint |

## Local development

Install [Godot 4.7](https://godotengine.org/download/), [Node.js 24](https://nodejs.org/) and [Git](https://git-scm.com/). Install pnpm for Git hooks with `npm install --global pnpm@10.25.0`. Put the Godot executable on your PATH or substitute its full path.

```sh
git clone https://github.com/ligtas-labs/safety-first-mobile.git
cd safety-first-mobile
pnpm install --frozen-lockfile
python scripts/install_godot_addons.py
godot --editor --path .
```

Import `project.godot` from the Godot Project Manager if using the GUI. To run the tutorial, open `content/cases/hot_work/hirac_tutorial.tscn` and press F6. Equip the camera from the bottom-center slots. Use the lower-left joystick to walk around the workshop and drag the view to look. Center a hazard in the aiming brackets, then tap **Take photo** on the middle right. Photograph the workbench and the trailing cable to add their tabs to the worksheet. Movement stops while the worksheet is open. Close it to resume walking and aiming, or use the worksheet icon in the bottom-center control group to reopen your draft. The workbench has two supplied photos to browse. The cable has one.

In the landscape worksheet, select the hazard and possible harm and check any exposed groups under **Identification**. Select the existing control in **Analysis** or **Control**. The selected protective measure determines the available reasons in **Control**. Fields can stay unanswered. Switching hazards or reopening the sheet during the demo restores each hazard's draft.

The bottom-center slots switch between empty hands and the camera. The demo starts with empty hands, with both hands visible. Select the camera slot to show the aim brackets and shutter and hide the hands. The worksheet button remains available in either mode.

Edit `ui/shared/hirac/hazard_camera_hud.tscn` to change the camera HUD and item selector layout, icons, and button styles. The hot-work tutorial instances this scene as `CameraLayer`. Its script handles selection and UI signals, while the tutorial coordinates the player and worksheet.

Worksheet icons: [File by Magnific](https://www.flaticon.com/free-icon/file_1011288) and [Document by Magnific](https://www.flaticon.com/free-icon/document_9208045), via Flaticon. Attribution is required under the Flaticon license.

## Case 1 voice credits

The site officer's Filipino lines are AI-generated offline with [QnVoice and VoxCPM2](https://huggingface.co/CholoAsis/qnvoice-filipino-voxcpm2-gguf) using QnSub Software Solutions' synthetic reference. See the [recording and caption notes](assets/audio/README.md) to edit them in Godot.

Asis, O. P. (2026). *Offline Filipino Speech on iOS with Quantized VoxCPM2* [Preprint]. Zenodo. [https://doi.org/10.5281/zenodo.24022272](https://doi.org/10.5281/zenodo.24022272)

## Configuration

The foundation needs no environment file or API URL. For Android export, install matching Godot export templates and configure the Android SDK and JDK in Godot. Keep signing keys and passwords outside Git. The Android device range and online API settings are pending.

## Testing

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/test_hirac_tutorial.gd
godot --headless --path . --script res://tests/test_hirac_movement.gd
godot --headless --path . --script res://tests/test_hirac_priority.gd
```

The import command matches the current CI check. Existing headless tests cover browser handoff and student account behavior. The HIRAC checks use the synthetic `hot_work_v5` and `alternate_hirac_v2` fixtures. They cover camera shots, photo order, risk mapping, draft restoration, Phase 2 dropdowns, exposed groups, and measure-dependent reasons. Landscape checks at 844 × 390, 640 × 360, and 568 × 320 exercise the new controls and scrolling. Verify touch on a target Android device when an export is available. Record the engine version, build, device, Android version and applicable observed results. Follow [the test-first workflow](CONTRIBUTING.md#test-driven-development) for shared rules, saves and sync.

The movement integration test exercises walking, collision blocking, multi-touch aiming and capture, worksheet input suspension, and resuming without held touches. It also runs the original `gyms/controls_test.tscn` and checks its Inspect feedback. The hot-work scene uses layer 1 for solid scenery and layer 2 for photo targets. The player walks against solid scenery, while the capture ray checks both layers and excludes the player.

## Repository layout

Building a new inspection level? Follow the [Case 1 contributor walkthrough](docs/NEW_CASE.md) from scene setup through both HIRAC submissions and Android verification.

| Path | Purpose |
| --- | --- |
| `project.godot`, `icon.svg`, `icon.svg.import` | Engine settings and icon resources |
| `app/` | Main scene and startup script |
| `ui/account/`, `ui/shared/` | Student account, auth flow, shared theme and branding |
| `systems/account/` | Browser handoff state |
| `addons/android_auth/` | Native Android auth plugin |
| `content/cases/hot_work/` | Tutorial scene, case data and photos |
| `ui/shared/hirac/` | Reusable worksheet, camera HUD, icons and theme |
| `systems/assessment/` | Risk calculation and per-hazard drafts |
| `tests/` | Headless browser handoff, student account and tutorial acceptance checks |
| `.github/workflows/godot.yml` | Headless import check |
| `docs/` | Product requirements and technical design |

See the [target modular layout](docs/DESIGN.md#target-modular-layout) and [Godot file protections](docs/DESIGN.md#files-and-identifiers-to-protect).

## Deployment

When an Android debug preset exists, export from the Godot editor or use `godot --headless --path . --export-debug "<preset>" "<path-to-apk>"`. Install the APK on a physical Android device and record the preset and device details. Android distribution has its own release track. Online flows will use the HTTPS API.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) for the Linear issue workflow, testing expectations and PR checklist. For agent-assisted work, use [AGENTS.md](AGENTS.md) and the [optional skills instructions](CONTRIBUTING.md#optional-agent-skills).

## Project links

[Web](https://github.com/ligtas-labs/safety-first-web) · [API](https://github.com/ligtas-labs/safety-first-api) · [Mobile](https://github.com/ligtas-labs/safety-first-mobile) · [Linear handbook](https://linear.app/ligtas-labs/document/developer-handbook-mobile-097df6bc3a0b)

[Product requirements](docs/PRD.md) · [Technical design](docs/DESIGN.md) · [Contributing](CONTRIBUTING.md) · [Agent instructions](AGENTS.md)

## Android auth debug build

The Android Auth Debug preset targets the isolated Neon auth branch. It uses the existing Safety First web origin for browser sign-in and the Android return link. Its HTTPS API must point to a deployment configured for the same Neon branch and public Android OAuth client.

Copy `auth-client.example.json` to the Git-ignored `auth-client.local.json` and fill in the public auth URL, OAuth client ID, API origin and web origin for the target environment. Alternatively set `SAFETY_FIRST_AUTH_URL`, `SAFETY_FIRST_CLIENT_ID`, `SAFETY_FIRST_API_ORIGIN` and `SAFETY_FIRST_WEB_ORIGIN` in the build environment. Each environment variable overrides its corresponding file value. The bridge build embeds only these four public values and uses the same web origin for Android App Links and recovery. Keep provider secrets and private API keys on the backend. Rebuild the AAR whenever the settings change. Upgrading from the previous session format or changing environments requires signing in again.

From PowerShell, build the native bridge first, then export with Godot 4.7 and its matching Android templates. Supply the installed JDK and Android SDK paths.

```powershell
./addons/android_auth/native/build.ps1 -JavaHome $env:JAVA_HOME -AndroidJar "$env:ANDROID_HOME/platforms/android-36/android.jar"
godot --headless --path . --install-android-build-template --export-debug "Android Auth Debug" "$env:TEMP/safety-first-auth-debug.apk"
adb install -r "$env:TEMP/safety-first-auth-debug.apk"
```

The Android package is dev.ligtas.safetyfirst.authdebug. Serve the corresponding package and approved signing certificate fingerprint as a Digital Asset Links statement at /.well-known/assetlinks.json on the configured web origin. Use apksigner verify --print-certs to read the fingerprint of the APK to be tested. Confirm the domain reports verified with adb shell pm get-app-links dev.ligtas.safetyfirst.authdebug.

### Add-ons and regression tests

Install Python 3, then run the pinned add-on installer from the repository root before importing the project or exporting Android. The installer verifies SHA-256 checksums. Run it again on a fresh checkout.

```powershell
python scripts/install_godot_addons.py
godot --headless --path . --import
godot --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/gdunit --ignoreHeadlessMode
```

The gdUnit4 suites cover Case 1 emergency response, bottom navigation and SQLite persistence using synthetic data. To use the gdUnit4 panel, enable it under **Project Settings > Plugins** after installing it. Test code and gdUnit4 are excluded from exports. Godot-SQLite ships as a native GDExtension and automatically registers after import. Writable database files belong under `user://`. After a successful online student sign-in, SQLite caches the verified profile and organization. Opening My Classes online also caches active enrollments, request statuses and archived classes from the API. The cache is scoped to the verified student and app environment. Android keeps the refresh token in encrypted storage.

To smoke-test the fallback, sign in and open My Classes while online. Close the app, disable connectivity and reopen it. After the connection check, the app shows the cached profile and classes with an offline indicator. Restore connectivity and choose **Reconnect** from the avatar menu to revalidate the session and refresh the records. Signing out clears the account cache. Offline viewing starts after the first successful sync. Name edits and enrollment requests require a connection.

Run the handoff state test with godot --headless --path . --script tests/browser_handoff_test.gd. On device, test browser cancellation, sign-in, return to the app, restart, and sign-out. A fresh offline install stays at sign-in. Previously verified students see their offline account state when the network is unavailable. Playable downloaded cases and attempt sync require the gameplay and sync features.

Students can enter a teacher's join code from **My classes**. Enrollment requests show their status separately from approved classes. Approved students can expand class details to see the instructor, course and stub codes, and dates. Archived classes remain read-only. Teachers manage courses, classes, and approval on Web.

Run `godot --headless --path . --script tests/student_account_test.gd` for the fresh launch, onboarding, rejected profile, offline and expired session, eligible student, and sign-out gates. It uses synthetic API responses. Verify the browser handoff and provider email separately with an exported build and a synthetic mailbox.

## Android orientation

Auth, onboarding, Classes, and Account follow device rotation on Android. The hot-work tutorial uses sensor-based landscape orientation and restores sensor rotation when it leaves the scene tree. Re-entering the student account scene also restores sensor rotation.

## Build an Android APK in GitHub Actions

The **Build Android APK** workflow exports an ARM64 APK using the `Android Auth Debug` preset (`dev.ligtas.safetyfirst.authdebug`; ARM32 is disabled because the pinned SQLite extension ships ARM64 only). It reads the base version from `project.godot` (`application/config/version`, editable in Godot under **Project Settings → Application → Config → Version**), sets Android `version/code` to the GitHub Actions run number, and sets `version/name` to `<version>` on release builds or `<version>-dev.<run>+<sha>` on dev builds.

- **Merges to `development`:** Automatically builds a **dev** distribution APK (`--export-debug`, `OS.is_debug_build() == true`) signed with the approved dev keystore and uploads it to Google Drive.
- **Merges to `main`:** Automatically builds a **release** distribution APK (`--export-release`, `OS.is_debug_build() == false` — dev mode disabled) signed with the approved release keystore and uploads it to Google Drive.
- **Pull requests into `development` or `main`:** Always builds in packaging-only mode using `auth-client.example.json` (example endpoints) and a temporary signing key, uploading the APK artifact (`android-dev-apk` or `android-release-apk`) for verification only. PR builds never publish to Google Drive (neither automatically nor manually).
- **Manual run (`Actions → Build Android APK → Run workflow`):** Optionally specify a `ref` (branch, tag, or commit SHA), choose `build_mode` (`auto`, `dev`, or `release`), toggle `upload_to_drive`, add tester `changes`, or enable `smoke_test`. Non-smoke manual distribution runs must target `development` or `main` at its workflow commit and use the configured endpoints and approved signing key. Explicit `smoke_test` runs (required for other refs) always use `auth-client.example.json` and a temporary signing key and never publish to Google Drive.

### Required GitHub configuration

1. **Auth endpoints (Repository Variables under Settings → Secrets and variables → Actions → Variables):**
   - Set `SAFETY_FIRST_AUTH_URL`, `SAFETY_FIRST_CLIENT_ID`, `SAFETY_FIRST_API_ORIGIN`, and `SAFETY_FIRST_WEB_ORIGIN` (the same four public values from `auth-client.local.json`).
   - Optionally set `SAFETY_FIRST_PROD_AUTH_URL`, `SAFETY_FIRST_PROD_CLIENT_ID`, `SAFETY_FIRST_PROD_API_ORIGIN`, and `SAFETY_FIRST_PROD_WEB_ORIGIN` if `release` builds should point to separate production endpoints. Never store private credentials in variables.
2. **Distribution signing keystores and certificate fingerprints (Required for distribution builds):**
   - **`dev` distribution builds:**
	 - **Repository Secrets** (`Settings → Secrets and variables → Actions → Secrets`): `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_ALIAS`, and `ANDROID_KEYSTORE_PASSWORD`.
	 - **Repository Variable** (`Settings → Secrets and variables → Actions → Variables`): `ANDROID_CERT_SHA256` matching the 64-hex-character SHA-256 certificate fingerprint (colons optional) of the `dev` keystore.
   - **`release` distribution builds:**
	 - **Repository Secrets**: `ANDROID_RELEASE_KEYSTORE_BASE64`, `ANDROID_RELEASE_KEYSTORE_ALIAS`, and `ANDROID_RELEASE_KEYSTORE_PASSWORD`.
	 - **Repository Variable**: `ANDROID_RELEASE_CERT_SHA256` matching the 64-hex-character SHA-256 certificate fingerprint (colons optional) of the `release` keystore.
   - Distribution builds fail if the required keystore secrets or matching certificate fingerprint variable are missing or do not match the signed APK; they never fall back to a temporary key. Keep keystore files, base64 payloads, and passwords out of Git, CI logs, and repository variables.
   - **Shared package recommendation:** Both `dev` and `release` builds currently export the same Android package (`dev.ligtas.safetyfirst.authdebug`). Configure the same approved signing key (and matching SHA-256 fingerprint) for both the `ANDROID_*` and `ANDROID_RELEASE_*` entries if `dev` and `release` builds should update each other in place without uninstalling. Using separate keys prevents in-place updates between tracks and requires listing both fingerprints in `/.well-known/assetlinks.json` when both share the same web origin.

## Publish Android artifacts to Drive

Each build stores `build-metadata.json` beside `Safety-First.apk` with the selected ref, checked-out commit, build mode, and signing/provenance metadata used to gate publishing.

The **Publish Android build to Drive** workflow copies an eligible APK artifact to the Safety First Mobile Builds folder at `YYYY-MM-DD/branch/commit-run-id/Safety-First.apk` alongside `CHANGES.md`.

1. In GitHub, configure the `mobile-builds` environment (ensure `development` and `main`, plus any branches used for manual runs, are allowed by its deployment branch policy). Set `MOBILE_BUILDS_DRIVE_FOLDER_ID` to `1o1EyweDwl9Pg5BQXYbg-sWBbaIrjQEJ9` and add `MOBILE_BUILDS_RCLONE_CONFIG` as an environment secret with an rclone remote named `drive`. Keep the config out of Git and CI logs.
2. Merges to `development` and `main` (and non-smoke manual builds with `upload_to_drive` checked) invoke this workflow automatically after the APK build succeeds.
3. To manually publish an eligible previous distribution build, open **Actions → Publish Android build to Drive → Run workflow**, paste the numeric `build_run_id` from the build summary (leaving `artifact_name` blank auto-detects the single APK artifact), and optionally enter a tester summary in `changes`.
4. **Publishing guardrails:** Manual publish requires current `build-metadata.json` and rejects artifacts with old or missing metadata, pull request builds, and temporary-key builds (including `smoke_test` runs). Rebuild from a distribution branch or non-smoke manual run before publishing.

### One-time migration from temporary-key builds, App Links setup, and APK verification

The prior published APK from GitHub Actions run `52132026455` was signed with a temporary key. Because Android rejects in-place upgrades when an APK for `dev.ligtas.safetyfirst.authdebug` is signed with a different certificate, devices with run `52132026455` (or any earlier temporary-key build) require a one-time clean reinstall to move onto the approved signing key.

> **Data preservation warning:** Uninstalling `dev.ligtas.safetyfirst.authdebug` permanently deletes local app data on the device—including cached profile/class records, local SQLite and `user://` save files, and encrypted auth tokens. Before uninstalling, have testers and students finish or sync any online work, note that unsynced local data will be lost, and expect to sign in again after reinstalling.

1. **One-time device migration:**
   - Confirm any important online activity is synced before removing the old build.
   - Uninstall the existing **Safety First** app (`dev.ligtas.safetyfirst.authdebug`) from Android Settings or with `adb uninstall dev.ligtas.safetyfirst.authdebug`.
   - Install the new APK signed with the approved persistent keystore and sign in again. Subsequent builds signed with the same approved key will update in place.
2. **Digital Asset Links (App Links) setup:**
   - Serve `/.well-known/assetlinks.json` over HTTPS on the configured web origin (`SAFETY_FIRST_WEB_ORIGIN`, and `SAFETY_FIRST_PROD_WEB_ORIGIN` if separate) with `package_name` set to `dev.ligtas.safetyfirst.authdebug` and the SHA-256 certificate fingerprint(s) matching `ANDROID_CERT_SHA256` (and `ANDROID_RELEASE_CERT_SHA256` if using a distinct release key).
   - Return HTTP 200 with JSON and no redirect. Use relation `delegate_permission/common.handle_all_urls` and target namespace `android_app`. On Android 11, inspect `adb shell dumpsys package domain-preferred-apps` instead of `pm get-app-links`. A status of `ask` does not establish verification.
   - On Android 12 or newer, after installing the approved APK on an Android device, confirm domain verification with `adb shell pm get-app-links dev.ligtas.safetyfirst.authdebug` (the configured web origin must report `verified`) and test the browser sign-in return flow.
3. **Two APK verification checks:**
   - **Signing certificate check:** Run `apksigner verify --print-certs Safety-First.apk` on both APKs under test and confirm verification succeeds, both report the same `Signer #1 certificate SHA-256 digest`, and that digest matches the configured `ANDROID_CERT_SHA256` / `ANDROID_RELEASE_CERT_SHA256` variable and `/.well-known/assetlinks.json`.
   - **Two-APK in-place upgrade check:** Install the first approved-key APK on a device (after the one-time uninstall if run `52132026455` or another temporary-key build was installed), verify App Links (`adb shell pm get-app-links dev.ligtas.safetyfirst.authdebug`), and sign in to establish local state. Then install a second approved-key APK with a higher `version/code` over it (`adb install -r <second-apk>`) without uninstalling, and confirm the upgrade succeeds and preserves the session and local data.

The General tab above the hazard tabs compares identified hazards. Rated hazards default to descending likelihood × severity score; equal scores keep discovery order. Chevron buttons select a manual order, and Use rating order restores automatic sorting. Incomplete hazards remain visible with Enter ratings. Ranking is held by the current session independently of hazard discovery order. New eligible hazards append in manual mode; changes to complete ratings preserve the chosen manual order.

### Initial submission and reassessment (LIG-80)

In the hot-work tutorial, the document buttons in the centered bottom controls open the initial and reassessment worksheets directly. The reassessment button appears after the conditions change; the initial worksheet then opens read-only. The top-right **Submit** button starts validation and confirmation for the current assessment. camera captures still open the photographed hazard directly. Submission and original-answer review live in this panel, leaving the worksheet header and field area free of extra action rows. **Submit assessment** checks the recorded hazards for applicable answers, including exposed groups and a measure-dependent reason. A missing answer identifies the hazard and field without losing drafts; the student can open the worksheet to correct it. Unidentified configured hazards are recorded as omissions rather than completion gaps.

After validation, the panel asks for confirmation before locking answers; **Keep editing** cancels without submitting. Confirming locks the initial worksheet and activates the box in the walkway. A changed-conditions notice stays in the panel until **Continue activity** returns to gameplay. The box changes the existing walkway hazard rather than creating another hazard. Reassessment starts empty, even if the cable was identified initially: close the sheet, equip the camera, and photograph the changed walkway again. The box must be in the center of the photo; it opens the same hazard ID with fresh answers and a synthetic changed-condition illustration. A photo aimed at the unchanged cable alone does not start reassessment. If a case supplies no updated hazard photo, the original hazard photo is used as a fallback. Repeat photos reuse its draft and tab. Initial missed identifications remain recorded. A future level can show its changed conditions in a cutscene before this fresh-photo step. The first document button opens the submitted worksheet with answer and priority controls disabled; navigation and photo browsing remain available. The top-right **Submit** action also locks the second worksheet after confirmation. Closing either worksheet returns to gameplay. Resume remains reachable while the panel’s content scrolls on small screens.

`systems/assessment/hirac_attempt.gd` owns the in-memory attempt ID and detached evidence snapshots. The tutorial's `attempt_evidence()` returns both submissions, fixture versions, identified and missed hazard IDs, drafts, priority order, and ranking mode. LIG-85 still owns durable saving and its integration agreement; LIG-133 owns correctness scoring.

```sh
godot --headless --path . --script res://tests/test_hirac_reassessment.gd
godot --headless --path . --script res://tests/test_hirac_missed_cable.gd
godot --headless --path . --script res://tests/test_submit_action.gd
# Render the scene and capture verification screenshots under .godot/:
godot --path . --script res://tests/test_submit_action.gd -- --screenshots
```

The synthetic `hot_work_v5` / `hot_work_reassessment_v3` check covers empty and incomplete submissions, every required field, initial omissions, fresh photography required for previously identified hazards, locked original answers, actual camera capture of the changed walkway, repeat-photo deduplication, original-photo preservation, and both worksheets under one attempt. Godot 4.7 desktop screenshots were inspected at 844 × 390, 568 × 320, and 400 × 700. Android touch and the full networking-disabled acceptance walkthrough remain pending.

The submission check covers empty and incomplete notices, confirmation cancellation, locking only after confirmation, the transition, and the separate worksheet buttons. Current submission validation is unchanged; optional-field policy remains a separate product decision.

The missed-cable end-to-end check uses `hot_work_v5` and `hot_work_reassessment_v3`: the camera identifies only the workbench initially, records the cable as missed, photographs the changed box in reassessment, submits new cable answers, and reviews the locked original answers and both original photos. It verifies both snapshots share one in-memory attempt. It does not verify durable saving or an Android device.
