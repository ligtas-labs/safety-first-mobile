<div align="center">

# Safety First Mobile

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Android target](https://img.shields.io/badge/Android-target-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://developer.android.com/)
[![pnpm 10.25](https://img.shields.io/badge/pnpm-10.25-F69220?style=for-the-badge&logo=pnpm&logoColor=white)](https://pnpm.io/)

</div>

[About](#about) · [Local development](#local-development) · [Configuration](#configuration) · [Testing](#testing) · [Repository layout](#repository-layout) · [Deployment](#deployment) · [Contributing](#contributing)

## About

Safety First Mobile is the Android app for scenario-based construction safety learning. The first playable scene is an offline hot-work tutorial for assessing a hazard and selecting a protective measure. Android export, durable saves and API sync are planned.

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
godot --editor --path .
```

Import `project.godot` from the Godot Project Manager if using the GUI. Press F5 to run the tutorial, or open `scenes/cases/hot_work/hirac_tutorial.tscn` and press F6. Select the worksheet icon in the upper-right corner and switch between the spark and cable hazards. **Assess spark hazard** at the workbench opens the spark hazard directly.

The worksheet icon is [Survey by Dewi Sari on Flaticon](https://www.flaticon.com/free-icon/survey_10266430).

## Configuration

The foundation needs no environment file or API URL. For Android export, install matching Godot export templates and configure the Android SDK and JDK in Godot. Keep signing keys and passwords outside Git. The Android device range and online API settings are pending.

## Testing

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/test_hirac_tutorial.gd
```

The import command matches the current CI check. The worksheet checks for LIG-76 and LIG-78 use the synthetic `hot_work_v2` and `alternate_hirac_v1` fixtures. They cover risk mapping, protective measure selection, navigation with unanswered fields, draft restoration, isolation across hazards and cases, and landscape and portrait layouts. Verify touch on a target Android device when an export is available. Record the engine version, build, device, Android version and applicable observed results. Follow [the test-first workflow](CONTRIBUTING.md#test-driven-development) for shared rules, saves and sync.

## Repository layout

| Path | Purpose |
| --- | --- |
| `project.godot`, `icon.svg`, `icon.svg.import` | Engine settings and icon resources |
| `scenes/`, `scripts/` | Tutorial, shared worksheet and assessment logic |
| `tests/` | Headless tutorial acceptance check |
| `assets/`, `audio/` | Shared asset placeholders |
| `.github/workflows/godot.yml` | Headless import check |
| `docs/` | Product requirements and technical design |

See the [planned simulation layout](docs/DESIGN.md#planned-simulation-layout) and [Godot file protections](docs/DESIGN.md#files-and-identifiers-to-protect).

## Deployment

When an Android debug preset exists, export from the Godot editor or use `godot --headless --path . --export-debug "<preset>" "<path-to-apk>"`. Install the APK on a physical Android device and record the preset and device details. Android distribution has its own release track. Online flows will use the HTTPS API.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) for the Linear issue workflow, testing expectations and PR checklist. For agent-assisted work, use [AGENTS.md](AGENTS.md) and the [optional skills instructions](CONTRIBUTING.md#optional-agent-skills).

## Project links

[Web](https://github.com/ligtas-labs/safety-first-web) · [API](https://github.com/ligtas-labs/safety-first-api) · [Mobile](https://github.com/ligtas-labs/safety-first-mobile) · [Linear handbook](https://linear.app/ligtas-labs/document/developer-handbook-mobile-097df6bc3a0b)

[Product requirements](docs/PRD.md) · [Technical design](docs/DESIGN.md) · [Contributing](CONTRIBUTING.md) · [Agent instructions](AGENTS.md)
