# Miko’s Mailboat

Little paws, big adventures. An offline Windows desktop game about an orange cat, a mailboat, and a string of island post offices.

## Play

Download and unzip [Godot 4.8 stable for Windows](https://godotengine.org/download/archive/4.8-stable/), using the standard GDScript editor. Import `project.godot` in the Project Manager and press **F6** on the main scene or **F5** to run the project. If you have the native release build, launch `MikosMailboat.exe` directly.

From Seashell Bay, open **Fishing** and cast. Hook the bite when the float dips. Hold and release **Space** or the reel button to build catch progress while keeping tension below the top of the meter. Sell fish from **Inventory**, upgrade your rod in **Shop**, then accept the first letter in **Mail** and use **Go ashore** to reach Pip.

Open **Workshop** to buy boat finishes and furniture, then use **Deck layout** to apply a finish or select furniture and place it on an open square. Drag placed furniture to move it. Use **Rotate** to turn a piece, or **Stow** to return it to the locker. With keyboard focus on the deck, the arrow keys move the cursor and Enter selects or places a piece. Hull upgrades expand the deck. The sail, cargo hold, mail locker, fishing rig, and chart table affect sailing, storage, parcels, automatic fishing, and permit prices.

After going ashore, open **Villager** and talk to the island resident. The residents offer gifts of their own through gathering, fishing, and parcel quests. **Quests** tracks requests and shows where to hand them in. Fishing quests count fresh catches from the named island after you accept, including offline catches. Villager gifts and completed requests build trust and unlock personal stories.

| Control | Action |
| --- | --- |
| A / D or ← / → | Steer on the open game screen. The left side offers deeper fishing water. |
| Space | Cast, hook, or hold to reel |
| I / F / M / J / B | Inventory, Fishing, Map, Mail, or Collection |
| U / Q / V | Workshop, Quests, or Villager |
| F11 | Toggle fullscreen |
| F12 | Toggle the desktop companion |
| Esc | Close the journal, open Settings, or restore full game from the companion |

The companion’s **Move boat** handle drags the window. **Actions** opens fishing and sailing controls. Choose **Full game**, click Miko’s Windows notification-area icon, or focus the companion and press **Esc** or **F12** to restore the normal window. Always-on-top, click-through, window size, boat opacity, and companion audio are in **Settings**. If the OS reports transparency unavailable, the companion opens as an opaque window with the same restore controls.

## Progress and saves

The game saves after confirmed transactions, periodically, and on normal exit. Use **Settings → Save voyage** for a manual save. Windows saves live under `%APPDATA%\MikosMailboat\mailboat`. The game alternates two checksum-verified save slots and can recover the previous valid slot if the latest one is damaged. Phase 1 saves migrate automatically on first launch.

Minimized play uses a lower frame cap and elapsed-time updates. When the game is closed, automatic fishing and eligible voyages advance on the next launch, up to eight hours of absence. An enabled fishing rod still needs room in its creel. Enable **Finish voyages while closed** in the map for an in-progress route to complete offline. A clock set back below the last processed time resumes elapsed rewards when it catches up.

## Build and test

Run these commands in PowerShell from the project directory. Point `$godot` to the console executable bundled with the editor.

```powershell
$godot = 'C:\tools\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --editor --path . --import --quit
& $godot --headless --path . res://tests/phase1.tscn -- --test-save
& $godot --path . res://tests/phase1.tscn -- --test-save
```

The suite covers both phases, including migration, decor placement and drag-and-drop, resident trust, quest rewards, and offline catch objectives. The last command opens Windows display tests and writes preview captures into the ignored `build` directory. Test saves live in a separate directory.

For a release export, install the Godot 4.8 export templates from **Editor → Manage Export Templates**. The preset builds a single Windows x64 executable with the game data embedded.

```powershell
New-Item -ItemType Directory -Path build -Force | Out-Null
& $godot --headless --path . --export-release 'Windows Desktop' 'build/MikosMailboat.exe'
```

The original music and effects are already included. To regenerate them from source, run `py tools/generate_audio.py` with Python 3.

## Current scope

The playable foundation includes the fishing loop, a creel and market, three rod upgrades, letters, postcards, petting and friendship, local and accelerated clocks, weather, original procedural scenery and sound, live English and Indonesian localization, the companion window, and local/offline progress. Five island routes have resident stories and resources, and the collection book tracks 30 species and your best weights. Phase 2 adds a persistent workshop with 15 decorations and six upgradeable boat components, five residents with contextual conversations and trust, and ten villager quests.

The companion is a prototype for Windows. Its frame rate and transparency behavior depend on the system, and scaling and recovery on multi-monitor setups still need broader testing. Clothing, Miko’s friendship reward track, the six dedicated minigames, and packaging for installers and storefronts are future development work.

## Project map

| Path | Contents |
| --- | --- |
| `scripts/core/` | Game state, atomic local saves, procedural audio playback |
| `scripts/world/` | Original environment, boat, and Miko rendering |
| `scripts/ui/` | Main interface, journal, and companion window controls |
| `data/world.json` | Islands, fish, equipment and decor prices, deliveries, residents, and villager quests |
| `localization/messages.json` | English and Indonesian Godot translation messages |
| `tests/` | Automated gameplay and Windows display tests |
