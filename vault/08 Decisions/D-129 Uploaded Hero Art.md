---
type: decision
id: D-129
status: approved
date: 2026-12-17
tags: [decision, art, technical]
---
# D-129 Uploaded Hero Art

Earl approved uploading the hero picture sheets to the Roblox group as normal images. The game loads each sheet by its image ID. This replaces pictures packed inside scripts, which use a lot of memory and are blocked by default in published games.

- 26 sheets are uploaded to Cryptic Art Studios: 15 heroes and Grunt.
- The IDs are in `src/client/ArtImages.luau`. The source pictures are in `art/HeroSheets`.
- An uploaded image can't be replaced. To change a sheet, upload a new one and update its ID.
- Interface, battlefield, hub, summon and card pictures still use the old method, so D-117 still applies to them.

See [[Phase 0 Audit]] and [[Phase 0 Test Sheet]].
