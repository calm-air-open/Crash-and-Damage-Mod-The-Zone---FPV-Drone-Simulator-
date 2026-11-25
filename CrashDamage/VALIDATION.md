# 0.1.1 immediate prop-audio cut · 26 November 2026

User flight found intermittent sound during the previous fade. This patch replaces per-frame volume attenuation with a dedicated, source-only muted route. Static cuts prop audio immediately and keeps it cut despite native volume/RPM updates, pause and replay transitions. Reset/disable restores routing without overwriting current volume. Shared spatial/pilot audio cooperates with the route and mutes its delayed pilot output; shared exports also cut the processed pilot track before other sources are mixed. Recordings with no crash-audio events bypass PCM processing.

Focused patch validation: 55 product/native audio/export checks, 32 existing crash/recovery checks and 24 existing GPU shared audio/export checks pass (111 native assertions), plus 21 installer tests. The audio checks include actual captured mixer samples under repeated volume writes, sustained silence, restoration, routing ownership, delayed pilot audio, exported PCM and replay seeks. The older encoded-export fixture stalled waiting for frame_post_draw while its window was occluded; explicitly drawing offscreen frames makes its full 24-check suite pass. This fixture change is confined to tests.

Windows/Linux and clean Steam-install acceptance remain unverified. Physical listening/flight acceptance of this patch is still required. No new all-platform compatibility claim is made. The prior 0.1.0 fade-specific checks below are historical and superseded by this patch.

---

# Validation · 26 November 2026

This is a **0.1.0 beta**, ready for testing by owners of The Zone.

## Verified locally

170 selected native assertions pass on macOS with the locally copied Godot 4.7.2 game engine, plus 21 installer tests (191 total, without counting superseded/repeated runs):

- 48 slider/settings/audio/replay/rendered-export checks: Off and maximum endpoints, monotonic sensitivity, pending changes, calibrated input adapter, source-only fade/restoration, independent visual/audio metadata, native recording/file reload/trim, saved PNG static boundaries, native WAV silence/reset, shared audio export integration, settings pause and visible Back.
- 10 actual-autoload/native-player/Plaza checks: required interfaces, contact reporting, prop source, crash freeze, native respawn, pending sensitivity and pause restoration.
- 26 existing/expanded manager/menu/phone/pause checks, including configuration while the module is disabled.
- 30 existing durability and 32 crash/recovery/ownership checks.
- 24 existing native GPU spatial/replay audio checks.
- 21 installer checks on temporary fixtures: Windows/macOS/Linux layouts (including embedded Linux executable), paths with spaces/Unicode, round-trip removal, preserved existing settings/autoloads, conservative conflicts, edited files, changed ownership blocks/backups and symbolic links. Shell wrappers pass shell syntax checks. Windows CMD execution was not tested on Windows.

Rendered settings and exported crash frames were inspected. Sound verification examines synthesized/exported PCM, not a microphone recording or subjective listening acceptance. The engine's existing missing race_medium_2 node diagnostic is reproduced by the native Plaza fixture and is the sole explicitly allowed map diagnostic; it is not caused or repaired by the mod.

All native tests use disposable runtime copies, separate counters and a separate native user directory. The offline test harness is not part of this pack. Native game files are referenced only from the recipient's own installation. The standalone loader preserves native Steam services; clean Steam startup was not exercised here.

## Still requires platform testing

- Windows and Linux execution, permissions, rendering, actual controllers and install/uninstall on those systems.
- A clean normal Steam installation on each OS, including macOS bundle/security behaviour. The installer does not sign or patch the game or bypass security prompts.
- Physical controller flight across representative aircraft/maps and normal game updates. Exact game build compatibility is not established beyond the local native interfaces tested here.
- Listening acceptance for the fade and pilot-position propagation/reverb tails. No simulated motor spin-down, component damage, wreck tumbling or calibrated material/airframe fracture is claimed.
- The new collision-only export path is verified through the native PNG+WAV backend. The native encoder/format options are unchanged; a new collision-only H.264 container was not independently decoded in this pass.

The mod scripts are shared across platforms; Python 3.9+ is required only for the installer. Installation does not auto-detect a Steam library and conservatively refuses an existing ZoneMods loader. Do not label Windows/Linux as runtime-verified based on fixture layout tests.
