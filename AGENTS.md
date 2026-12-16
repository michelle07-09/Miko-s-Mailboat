# Miko's Mailboat

Use Godot 4.8 stable, GDScript, and the Compatibility renderer. The core game must run offline.

- Put persistent mutations in `scripts/core/game.gd` and keep the renderer and UI independent of save-file internals.
- Keep economic values, fish, islands, and deliveries in `data/world.json`. Add an English and Indonesian translation for every new player-facing key.
- Keep existing stable IDs when changing data. Bump the save schema and add migration coverage when changing the shape of saved state.
- Exercise the whole fishing-to-delivery loop and run the headless suite before committing gameplay changes. Test changes to window behavior on Windows.
- Track authored assets and Godot UIDs. Keep imported caches and Windows builds out of Git.
