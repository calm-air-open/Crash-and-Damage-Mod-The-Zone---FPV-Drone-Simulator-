# Crash & Damage · 0.1.1 beta

Impact damage and FPV signal loss for **The Zone**. Requires your own licensed game. This package contains only add-on scripts and an installer; no game, engine, fonts, maps, music or account data.

**Platform targets: Windows, macOS and Linux.** This is a testing beta. Local native macOS engine checks are recorded in VALIDATION.md; Windows/Linux gameplay and clean Steam-install acceptance still require testers. This is not an official game feature.

## Install

1. Install **Python 3.9 or newer** if needed. The mod itself does not require Python while playing.
2. Extract this entire folder somewhere outside the game. Close The Zone.
3. Open Install-Windows.cmd, Install-macOS.command, or run `sh Install-Linux.sh` in a terminal.
4. Choose Install and paste the full game folder/executable path. On Mac choose The Zone.app. Steam's Browse local files can help locate it. Paths containing spaces are supported.
5. Start the game normally through Steam. Open **Crash & Damage** on the main menu, or press **F9**.

The installer adds its own autoload to override.cfg, backs up the previous bytes, and leaves native Steam services intact. It refuses existing ZoneMods/CrashDamage loaders rather than risk two collision managers. Other override entries are preserved. It does not find the game automatically, change executables or packed assets, sign applications, change Steam launch options or bypass macOS security checks. If your Mac refuses the modified bundle, stop and report it; clean-install macOS acceptance is still pending.

For command-line use: `python3 installer.py install --game "/path/to/game" --game-closed` (Windows: `py -3` instead of `python3`). `status` and `uninstall` are also available. Run the installer again and choose Uninstall to remove this version before upgrading. Keep the game closed for either operation. Administrative access is not requested automatically; your chosen game folder must be writable.

## Crash sensitivity

One 0–100 slider controls how easily impacts disable the drone:

- **0 · Off:** normal game collisions continue, with no added damage or crash static.
- **1–49:** more forgiving than the default; stronger impacts can be survived.
- **50 · Balanced:** the original damage tuning; soft upright landings and light brushes survive, while hard or repeated impacts can disable the drone.
- **51–99:** more sensitive than the default; lower impact resistance and less capacity for repeated damage.
- **100 · Any impact:** the first detected contact after takeoff causes failure.

Sensitivity saves immediately and takes effect on the **next drone reset**. Changing it does not repair damage or dismiss an existing crash. The normal spawn/takeoff guard remains at every setting. Damage has no automatic regeneration; reset starts a fresh drone. The model uses game-tuned contact severity and accumulated stress, not measured component fracture or RF-link physics. Aircraft are not individually calibrated.

## After a crash

The drone freezes, the FPV picture shows **CONNECTION LOST**, and its prop sound cuts to silence immediately. Music, UI sounds and other aircraft are unaffected. This is a full audio cut, not simulated motor spin-down. Physical wreck tumbling is not implemented.

Use **R**, your normal native reset control, or the on-screen **Reset drone** button. Escape opens the normal pause menu. The reset button can be hidden in settings; it remains available while paused. Optional fresh throttle/yaw movement recovery follows the selected controller's calibrated logical controls after a half-second guard. It is off by default so another stick movement does not accidentally dismiss a crash.

## Replays and exports

New recordings retain crash/static and failed-prop audio timing, including saved/trimmed replays. Replay seeking restores the appropriate sound. Export's **Include crash static** switch controls the picture only; disabled motors remain silent even when static is excluded. Native audio-off and image-only formats retain their normal behaviour. Older recordings have no recoverable crash history and remain unchanged.

The standalone pack does not include Vision, Hunt, spatial audio or imported maps. It requires the native player/replay interfaces found in the tested local The Zone build. Report game updates, unusual aircraft or conflicting add-ons that change those interfaces. No online/multiplayer compatibility claim is made.

## Preferences and removal

Preferences are in the game's writable `user://mods/crash_damage/settings.cfg` location, separate from native settings. F9/settings pause the scene and restore its previous pause state on close.

Uninstall removes only the verified owned scripts/autoload and preserves preferences and native saves. If mod files or its override block were edited, uninstall stops for manual review. Changes to unrelated override sections are retained. Keep the install-state.json and override-before.bin files until uninstall. Moving an installed game requires uninstall/reinstall so its absolute loader path stays valid.

No network access or downloads are performed by this add-on or installer. The native game continues its own normal Steam/network behaviour.

## 0.1.1 change

Prop audio now cuts immediately when crash static starts. A dedicated source mute prevents native volume updates from bringing it back intermittently. The previous fade is removed. Close and restart the game after updating.
