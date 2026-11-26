# Changelog

## 0.2.0 beta — Mod compatibility update

- Added support for the zonemods loader without replacing its files or changing other mods’ settings.
- Crash audio now cuts without disturbing pilot_audio routing, volume or pitch.
- Settings now use F10, with an automatic fallback if another mod uses that key. Typing in text fields no longer triggers our shortcuts.
- Recovery respects prop_damage and battery_sag repair/refill settings. Our sensitivity slider affects only Crash & Damage.

**Updating:** Close the game, uninstall the previous Crash & Damage version using its installer, then install this version. Saved preferences are kept. Restart the game afterward.

**Using other mods:** If zonemods uses a custom mod list, add `CrashDamage` yourself while keeping the existing entries. With prop_damage or battery_sag active, resume the game and use native R/controller reset; our reset button and stick reset are disabled.

Compatibility beta: please report problems with your game version, OS, installed mods and reproduction steps. Full-collection and Windows/Linux gameplay testing remain pending.
