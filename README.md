# Spud Kit for Brotato

Spud Kit adds a solo menu for Materials, items and weapons, Steam achievements, and an FPS overlay. It uses Brotato's built-in Godot Mod Loader. Tested with the Steam build of Brotato 1.2.0.6.

## Launch on Windows

Get the Windows ZIP from [GitHub Releases](https://github.com/Manixpcshot/brotato-spud-kit/releases/latest).

1. Extract the Windows ZIP into a folder.
2. With Steam open and Brotato closed, double-click **Launch-SpudKit.cmd**. Keep the included ZIP and PowerShell file next to the CMD.
3. In Brotato, use **F5** or **F8** to open and close the menu. **Esc** also closes it. Use **Ctrl+Tab** and **Ctrl+Shift+Tab** to move between tabs.

The launcher finds Brotato through Steam's library folders. For a manually selected installation, pass its game folder as the first argument to the CMD.

Steam's Brotato build loads subscribed Workshop mods by default. The launcher creates a separate local resource pack for Spud Kit in **%LOCALAPPDATA%\SpudKit**, which takes about 282 MB. The special launch uses local mods. Starting Brotato normally through Steam uses its original game pack and your Workshop mods. Both launches use the normal Brotato save location.

## Menu

| Tab | Features |
|---|---|
| Materials | See the current balance, add presets up to 99,999, add or set a custom amount, or apply a gain multiplier from ×1 to ×100. The multiplier resets when starting or restarting a run. |
| Items | Hover to preview the game's own item descriptions, bonuses, penalties, and weapon stats. Select an entry to keep its description visible. The selected entry is the one you grant in the solo shop. Character slot limits and item limits apply. |
| Achievements | Browse Steam achievements, search names and descriptions, and filter locked entries. Confirm **Unlock selected** or **Unlock all** by pressing the same button again within ten seconds. Unlock all includes entries outside the filter. |
| Display | Switch between the Aurora and Workshop themes. Toggle illustrations and animation or adjust FPS HUD visibility and position. |
| Stats | Set 16 base stats during solo waves and in the shop. Use −10, +10, or +50 to adjust the draft before pressing **Set stat**. The effective value includes bonuses and applicable game caps. Changes apply to the current run. |
| Characters | Browse the roster, review character traits, and filter locked entries. Confirm **Unlock selected** or **Unlock all** by pressing the same button again within ten seconds. Unlocks apply to available content in the current Brotato profile. Reopen character selection to see the updated roster. |

Each tab has its own illustration. See [ARTWORK.md](ARTWORK.md) for the artwork and prompts.

## Local co-op bot

On the title screen, open **Display** and choose **Start a new run with bot**. If the profile has a saved run, press the button again to back it up and start co-op in the same slot. The first player uses the keyboard and mouse. Both players start as Well-Rounded with a Stick at Danger 0.

The previous run is copied next to its save file with a .spud-<timestamp>.bak suffix. To restore it, close the game and copy the backup over the run file with the same base name.

The bot occupies the second local co-op slot. It moves around the first player at a distance, steers away from nearby enemies and walls, and attacks with the game's automatic weapons. It starts with boosted health, damage, movement speed, and armor. In **Display**, choose a shopping style and orbit distance before or during a run. The default **Random** style picks a preference at the start of each run. These settings carry over between sessions. The bot handles its own upgrade prompts, can buy up to three affordable shop offers, and readies up in the shop. Bot control lasts for the active session.

## Build from source

Run **Build-SpudKit.ps1** to create the mod ZIP and Windows bundle in **dist**. The build uses Windows PowerShell and the .NET ZIP library. It does not redistribute Brotato's game files.

## راهنمای فارسی

فایل ویندوز را کامل استخراج کن و با استیم باز و بازی بسته، **Launch-SpudKit.cmd** را اجرا کن. با **F5** یا **F8** منوی مود باز می‌شود. آیتم و اسلحه را در فروشگاه بین موج‌ها بگیر. برای باز کردن تکی یا گروهی دستاوردها، همان دکمه را ظرف ده ثانیه دوباره بزن. برای استفاده از مودهای Workshop، بازی را از خود استیم اجرا کن.
