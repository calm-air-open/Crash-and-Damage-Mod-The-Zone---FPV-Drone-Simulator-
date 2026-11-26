# Validation · 0.2.0 compatibility beta · 26 November 2026

**51 focused native assertions and 27 installer checks pass locally.** Windows, Linux, clean Steam startup and the complete third-party collection remain unverified.

## What was checked

Checks ran in isolated macOS test environments with separate test settings and counters. The supplied collection was read without altering its source or settings. None of its scripts/assets is redistributed.

- **39 compatibility/audio/export assertions:** standalone recovery; one active controller when startup entries overlap; an inert duplicate remains valid for another loader's settings page; public ZoneMods detection; native-reset-only recovery with prop/battery helpers; same-position resets; R and radio-reset observation by the unmodified helpers; their no-repair, never-refill and disarmed-refill policies; paused recovery; input focus; F9/F10 conflict handling without settings writes; settings pause restoration; unmodified pilot_audio routing/cached indices through mute, reset and enable/disable during static; already-paused source restoration; paused replay and native Sound-off on backward seek; native WAV silence; actual captured mixer silence despite repeated gain/pitch writes; actual resumed sound; native PNG+WAV export and saved static/reset frame timing.
- **12 native-player assertions:** real autoload startup, actual Plaza scene and shipped player interfaces, source discovery, calibrated recovery adapter, freeze, pending sensitivity/reset, damage clearing and settings pause restoration; actual viewport R input causes exactly one native teleport and clears our failure while the unmodified third-party prop/battery helpers refresh.
- **27 installer fixtures:** Windows/macOS/Linux folder layouts, embedded Linux executable, both install orders, default discovery and explicit-selection handling, unchanged third-party override/loader/preferences, later third-party settings/loader changes, standalone round trip, preserving subsequent unrelated autoloads/sections, old-version removal, conservative handling of unknown loaders, missing/edited/extra files and symbolic links. Platform folder fixtures do not establish execution on those platforms.

## Loader and full-stack limits

Full startup through zonemods has not been verified. The integrated installer is tested against temporary copies of the supplied loader/configuration, and runtime coordination is exercised through its public `get_mod`/`get_mods` interface.

The collection's generated player/shader replacement packs (including flight_controller, mode_3d and video effects) were not generated, installed or run. Combined controller flight, aircraft tuning, contact behaviour across custom bodies, remote aircraft and all render/export combinations still require testing in a normally functioning installation of that collection. No multiplayer compatibility claim is made.

With prop_damage or battery_sag active, only native R/controller recovery is supported after resuming. Custom buttons/stick recovery are deliberately unavailable. Their battery can keep draining while the crashed drone is armed, following its existing policy. Our slider never controls their damage or battery behaviour. The audio cut preserves their effects/routing rather than deleting or resetting those effects.

Standalone sensitivity/recording features retain the previously tested implementation; this pass concentrates on changed coexistence, audio and startup paths. Collision-only export uses the native PNG+WAV backend; a newly encoded video container was not independently decoded in this pass. Windows/Linux execution, clean Steam installs on every OS, macOS bundle/security behaviour and full-collection acceptance remain tester requirements. Treat this as a compatibility beta.

Please report issues with your game version, operating system, installed mods and reproduction steps.
