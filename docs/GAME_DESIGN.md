# MoonCleaner: game design

## Product promise
A calm but tactile 3D lunar work simulator. The player arrives at a remote Moon outpost, restores abandoned landing zones, collects regolith, maintains equipment, and gradually turns a quiet patch of the Moon into a functioning cleanup base.

The game is fully offline and single-player. No ads, paid boosts, subscriptions, energy gates, loot boxes, or mandatory online account.

## Visual identity
- Low-poly realism: readable silhouettes, layered regolith, rocks, crater rims, industrial modules.
- Palette: graphite and blue-black sky, cold steel, warm grey lunar dust, cyan instrument lights, restrained amber warning lights.
- Lighting: one strong low-angle sun, long shadows, soft ambient fill, sparse stars, occasional Earth view.
- UI: compact mission-console panels, translucent dark surfaces, thin cyan borders, large touch targets, clear Russian labels.
- Performance target: Compatibility renderer, limited real-time lights, simple materials, pooled props, no expensive screen-space effects by default.

## Core gameplay loop
1. Choose a work order at the outpost terminal.
2. Drive or walk to the marked sector.
3. Scan the surface and identify dust-covered work areas.
4. Use a brush, vacuum, or collector to clear regolith. The cleaned ground remains visibly different.
5. Collect and unload lunar material at a storage module.
6. Earn credits, research data, and reputation.
7. Upgrade tools, storage, vehicles, and scanning equipment.
8. Unlock new sectors, complete contracts, discover secrets, and restore the whole site.

## First playable milestone
- One compact landing-zone sector with a small outpost, rocks, crater rims, and a star field.
- Third-person operator, follow camera, touch movement controls.
- Cleanable terrain cells that visibly change from dusty to clean.
- Dust and credit counters, sector progress, local save file.
- Android debug export workflow.

## Planned progression
### Tools
- Hand brush: starter tool, small working radius.
- Portable vacuum: faster collection and larger capacity.
- Regolith sweeper: wide cleaning path for open areas.
- Survey scanner: reveals hidden deposits and optional objectives.
- Heavy collector: late-game tool for large industrial sectors.

### Upgrades
- Cleaning width and efficiency.
- Storage capacity and transfer speed.
- Battery runtime, recharge speed, and tool durability.
- Scanner range and rare-material detection.
- Vehicle traction, cargo volume, and handling.

### Vehicles
- Starter utility rover.
- Cargo rover with larger storage.
- Autonomous support cart unlocked through research.
- Heavy surface sweeper for late-game contracts.

### Exploration zones
1. Landing Pad: tutorial and first cleanup contracts.
2. Crater Rim: uneven terrain, rock fields, and hidden caches.
3. Research Ridge: delicate equipment and precision cleaning.
4. Far-Side Relay: long-distance logistics and signal restoration.
5. Ancient Survey Site: final restoration area and endgame secrets.

## Completion and replay goals
- Main contracts and optional work orders.
- Sector restoration percentage.
- Equipment and vehicle collection.
- Discoverable logs, abandoned probes, and hidden lunar caches.
- Achievement set covering exploration, careful work, upgrades, and full restoration.
- Statistics page: total area cleaned, material collected, distance travelled, contracts completed, secrets found.
- A clear 100% checklist. No progress item should depend on real-world time or online events.

## Controls
- Landscape orientation.
- Left-side directional pad / virtual stick for movement.
- Right-side contextual action button for cleaning and interaction.
- Camera drag on the right side of the screen.
- Adjustable sensitivity and UI scale.
- Optional auto-clean toggle for accessibility.

## Save design
- Local save only.
- Versioned JSON save schema with migration defaults.
- Autosave after work orders, purchases, discoveries, and sector milestones.
- Separate settings for audio, sensitivity, graphics quality, and UI scale.
- No network permission required.

## Quality gates before calling a build playable
- Godot headless project import succeeds.
- Android export succeeds in GitHub Actions.
- Install and launch on a physical Android device.
- Verify touch controls, landscape layout, save/load, and resume after app restart.
- Verify sustained performance and heat on the target phone.
- Check that all progression can be completed offline.
