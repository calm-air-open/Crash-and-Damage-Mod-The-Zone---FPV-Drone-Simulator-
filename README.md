# Crash & Damage · 0.2.0 beta

Impact damage and FPV signal loss for **The Zone**. Requires your own licensed game. This package contains only add-on scripts and an installer; no game, engine, fonts, maps, music or account data.

**Platform targets: Windows, macOS and Linux.** This is a testing beta. Local native macOS engine checks are recorded in CrashDamage/VALIDATION.md; Windows/Linux gameplay and clean Steam-install acceptance still require testers. This is not an official game feature.

[Download 0.2.0 beta](CrashDamage-0.2.0-beta.zip) · [Changelog](CHANGELOG.md)

## Install

1. Install **Python 3.9 or newer** if needed. The mod itself does not require Python while playing.
2. Extract this entire folder somewhere outside the game. Close The Zone.
3. Open Install-Windows.cmd, Install-macOS.command, or run `sh Install-Linux.sh` in a terminal.
4. Choose Install and paste the full game folder/executable path. On Mac choose The Zone.app. Steam's Browse local files can help locate it. Paths containing spaces are supported.
5. Start the game normally through Steam. Open **Crash & Damage** on the main menu, or press **F10**.

With the supported **zonemods** loader already installed, the installer adds only a `CrashDamage` folder. It leaves the existing override.cfg, loader, other mod folders and settings byte-for-byte unchanged. With no loader installed, it adds its own marked startup entry and backs up the previous override bytes. Other override entries and native Steam services are preserved.

The installer does not find the game automatically, change executables or packed assets, sign applications, change Steam launch options or bypass macOS security checks. If your Mac refuses the modified bundle, stop and report it; clean-install macOS acceptance is still pending.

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

Use **R** or your normal native controller reset. Without the other author's prop/battery mods, the on-screen **Reset drone** button and optional stick-movement reset are also available. Escape opens the normal pause menu. Optional stick recovery follows calibrated logical controls after a half-second guard and is off by default.

When **prop_damage** or **battery_sag** is active through zonemods, use **native R/controller reset after resuming the game**. Our custom reset button and stick reset are disabled so those mods can observe the same reset. Their prop-repair and battery-refill settings remain authoritative. We do not disarm the drone or pause their battery simulation: their configured drain can continue while a crashed drone remains armed.

## Replays and exports

New recordings retain crash/static and failed-prop audio timing, including saved/trimmed replays. Replay seeking restores the appropriate sound. Export's **Include crash static** switch controls the picture only; disabled motors remain silent even when static is excluded. Native audio-off and image-only formats retain their normal behaviour. Older recordings have no recoverable crash history and remain unchanged.

The standalone pack does not include Vision, Hunt, spatial audio or imported maps. It requires the native player/replay interfaces found in the tested local The Zone build. Report game updates, unusual aircraft or conflicting add-ons that change those interfaces. No online/multiplayer compatibility claim is made.

## Preferences and removal

Preferences are in the game's writable `user://mods/crash_damage/settings.cfg` location, separate from native settings. F10/settings pause the scene and restore its previous pause state on close.

Uninstall removes only the verified owned scripts/autoload and preserves preferences and native saves. If mod files or its override block were edited, uninstall stops for manual review. Changes to unrelated override sections are retained. Keep the install-state.json and override-before.bin files until uninstall. Moving an installed game requires uninstall/reinstall so its absolute loader path stays valid.

No network access or downloads are performed by this add-on or installer. The native game continues its own normal Steam/network behaviour.

## Using the other author's mods

This beta adds coexistence support for the supplied The-Zone-FPV-mods collection. It does not include or install any of that author's files. Install their loader/mods using their own instructions, then run our installer normally.

- **Automatic discovery:** with `[zonemods] mods=""` (the default), their loader discovers our `zonemod.cfg`. Installing ours first also includes this manifest, so their later default loader can discover it if it replaces override.cfg.
- **Custom selection list:** if `mods` explicitly lists chosen folders, our installer stops without changing anything until **you add `CrashDamage` to that list yourself**, keeping the existing entries/order. It never edits their selection for you. This also applies when their loader is installed after ours.
- **Separate settings:** use our main-menu button or **F10**. Their F9 remains theirs. If their configured shortcut is F10, ours falls back to F11 (or F12 if needed). The effective shortcut is printed in the game log. Our optional `[interface] hotkey="F10"` preference belongs in our own user settings file. Text-entry fields are left alone.
- **Independent damage:** our sensitivity slider controls only Crash & Damage. Setting it to Off does not disable their prop wear, battery simulation or other effects. Our fatal-crash overlay covers their picture/OSD until reset; their effects return afterward.
- **Audio:** the failed pilot's voice is paused without adding/removing buses or changing their gain, pitch, filters or routing. This preserves cached bus indices even when pilot_audio is enabled/disabled during static. Replay Sound-off and pause are respected when seeking out of a crash.
- **Removal/update:** uninstall removes our verified folder and, in standalone mode, our marked startup entry only. Their files/settings stay intact. If you manually listed CrashDamage, remove its name from that list yourself after uninstall. Uninstall the old version before installing an update; our user preferences are kept.

A later mod install may replace override.cfg. Our manifest supports their discovery loader, but we cannot preserve startup entries another installer deletes or force inclusion in a custom list. An unknown/different loader is refused safely. If any files have been added to our installed folder (including settings created by another tool), uninstall stops for manual review and leaves them intact.

## Current limits

This is a compatibility **beta**, not a full-collection certification. Local tests cover unmodified prop/battery/pilot-audio helpers, native-player R reset, audio mixing and replay exports, plus installer preservation fixtures. The complete collection's generated player/shader override packs, combined physical controller flight and clean Steam startup have not been exercised. Windows/Linux runtime behaviour and macOS collection installation still need acceptance testing. If you encounter a problem, please report your game version, operating system, installed mods and steps to reproduce it. See CrashDamage/VALIDATION.md.

## 0.2.0 changes

Adds the zonemods manifest and installation mode, changes the default shortcut to F10 with collision detection, respects typing focus, coordinates recovery through native controls when prop/battery mods are active, and replaces the old muted audio bus with a voice-only pause that preserves other mods' audio routing. Standalone crash sensitivity and replay/export features remain available. Close and restart the game after updating.
