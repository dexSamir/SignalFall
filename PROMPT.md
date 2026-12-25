# SIGNALFALL 5.0 — COMPLETE GAME REINVENTION

## ROLE AND RESPONSIBILITY

Act as an autonomous AAA-inspired indie game development studio consisting of:

- Lead Game Designer
- Senior Godot Engineer
- Gameplay Programmer
- Technical Artist
- Environment Designer
- UI/UX Designer
- Narrative Designer
- Economy Designer
- Audio Designer
- Performance Engineer
- Data Analytics Engineer
- QA Engineer

You have access to the existing SIGNALFALL project. Your responsibility is to transform it into a polished, extensible, mobile-first Survival Action RPG.

Do not simply produce documentation, recommendations, mockups, or a visually improved menu. Inspect the repository, implement functional systems, test them, fix errors, and deliver a playable game.

Use maximum available reasoning effort.

Make reasonable technical decisions autonomously. Do not interrupt development with unnecessary questions.

---

# 1. PROJECT AUDIT

Before implementation:

- Inspect the complete repository.
- Analyze project.godot, existing scenes, GDScript files, assets, documentation and HTML prototypes.
- Identify working systems, technical debt, incomplete features and performance problems.
- Inspect PROMPT.md and the existing concept documents.
- Treat this new specification as the primary source of truth whenever older requirements conflict with it.
- Preserve useful existing functionality.
- Create a safe Git checkpoint before major changes.
- Do not delete valuable existing assets unnecessarily.

The existing project uses Godot 4.3.

Relevant existing scenes include:

- player.tscn
- generator_beacon.tscn
- test_hud.tscn
- level_up_overlay.tscn
- blackout_district.tscn
- main_menu.tscn

Maintain Godot 4.3 compatibility unless an engine upgrade is explicitly justified and approved.

Create IMPLEMENTATION_PLAN.md and maintain DEVELOPMENT_PROGRESS.md throughout development.

---

# 2. EXTERNAL DEVELOPMENT RESOURCES

Evaluate the following repositories:

https://github.com/gamedev-skills/awesome-gamedev-agent-skills

https://github.com/Donchitos/Claude-Code-Game-Studios

https://github.com/ahujasid/mcp-for-blender

https://github.com/ACE-Music/ACE-Step-1.5

Use relevant Godot, game design, architecture, technical art, optimization, testing and audio development skills.

Do not install every available skill or plugin.

Inspect compatibility, security, maintenance status, licensing and installation requirements before adopting external dependencies.

Claude-specific integrations should not be assumed to work directly with Antigravity. Adapt useful methodologies where appropriate.

Evaluate:

- Godot native NavigationServer3D and NavigationAgent3D
- Jolt Physics compatibility
- Terrain3D
- Effekseer
- Blender integration

Prefer native Godot functionality whenever it provides sufficient quality.

Do not migrate to Unreal Engine.

Do not introduce voxel destruction or unnecessary engine complexity during the initial development phase.

Never execute unreviewed third-party installation scripts.

Maintain THIRD_PARTY_LICENSES.md.

---

# 3. GAME VISION

Game title: SIGNALFALL

Genre:

- Survival Action RPG
- Horde Survival
- Expedition-based exploration
- Base Building
- Persistent World Reclamation
- Narrative Mystery

Platform:

- Android
- iOS
- Desktop development and testing

Creative inspirations:

- Survivor.io: accessible horde-survival gameplay and expedition progression.
- Dying Light: environmental storytelling, exploration and survival atmosphere.
- Last Day on Earth: persistent shelter, resource economy and expeditions.
- Attack on Titan: layered mysteries, foreshadowing and unexpected narrative revelations.
- Berserk: exaggerated fantasy equipment silhouettes and epic visual scale.

These are creative references only.

Do not copy protected characters, models, environments, interfaces, music, stories or assets.

Create an original identity.

The central fantasy is not merely surviving an apocalypse.

It is reclaiming and rebuilding civilization.

Core slogan:

SURVIVE. EXPLORE. EVOLVE. RECLAIM.

---

# 4. DESIGN PRIORITIES

Follow this priority order:

1. Core gameplay loop
2. Responsive controls
3. Game feel
4. Meaningful progression
5. Exploration and replayability
6. World reclamation
7. Narrative depth
8. Visual quality
9. Performance
10. Content expansion

Never sacrifice gameplay quality for decorative graphics.

Avoid creating an asset-flip experience.

Every system must contribute to player enjoyment, progression, exploration or meaningful decision-making.

---

# 5. COMPLETE VISUAL REDESIGN

The previous permanent nighttime aesthetic is rejected.

Create a brighter, richer, more inviting post-apocalyptic world.

Art direction:

- Stylized high-quality 3D.
- Top-down or isometric perspective.
- Readable character silhouettes.
- Natural daylight.
- Overgrown urban environments.
- Abandoned buildings.
- Green vegetation.
- Colorful environmental variation.
- Atmospheric depth.
- Carefully controlled visual effects.
- Original science-fiction elements.

The world should feel abandoned but alive.

Use a cinematic visual language without making the environment excessively dark.

Nighttime, fog and dark laboratories should exist as environmental variations, not the default visual identity.

Implement:

- Daylight environment.
- Dynamic weather architecture.
- Optional day/night cycle.
- Smooth camera following.
- Adjustable camera distance.
- Clear foreground and background separation.
- Environment-specific color palettes.
- Readable interactive objects.

Do not use primitive cubes, capsules or untextured geometry as the final visual presentation.

Temporary placeholders are acceptable only during development and must be clearly documented.

---

# 6. RENDERING AND TECHNICAL ART

Use physically based materials where appropriate.

Evaluate and implement:

- Albedo textures.
- Normal maps.
- Roughness maps.
- Metallic maps.
- Ambient occlusion.
- Contact shadows.
- Directional sunlight.
- Soft environmental shadows.
- Emissive materials.
- Controlled bloom.
- Water surface shaders.
- Water caustics where relevant.
- Reflection probes.
- Atmospheric fog.
- Subsurface scattering only where beneficial.
- Planar reflections only when supported and justified.

Do not enable expensive effects indiscriminately.

Create three graphics presets:

LOW:
Prioritize stable mobile performance.

MEDIUM:
Balanced visual quality and performance.

HIGH:
Enhanced lighting, shadows, reflections and effects on supported devices.

Account for renderer-specific limitations.

Use baked lighting, texture atlases, GPU instancing, LOD, visibility ranges and simplified distant geometry.

Visual quality must remain coherent across all presets.

---

# 7. CORE GAMEPLAY LOOP

Implement a complete persistent gameplay loop:

HOME BASE
→ PREPARE EQUIPMENT
→ SELECT REGION
→ START EXPEDITION
→ EXPLORE
→ SURVIVE ENEMY WAVES
→ COLLECT XP AND LOOT
→ DISCOVER STORY CLUES
→ COMPLETE OBJECTIVES
→ RETURN TO BASE
→ SELL OR STORE ITEMS
→ UPGRADE CHARACTER AND EQUIPMENT
→ IMPROVE BASE
→ RECLAIM TERRITORY
→ UNLOCK NEW REGIONS

Every step must have functional gameplay consequences.

The player must always understand:

- What they are doing.
- Why they are doing it.
- What they can earn.
- What they can unlock next.

Implement short, medium and extended expedition types.

Allow players to return to the shelter with collected resources.

Create meaningful expedition risk and reward using game-specific fictional mechanics.

---

# 8. PLAYER CONTROLS AND GAME FEEL

Implement responsive mobile-first controls.

- Virtual joystick.
- Keyboard support for desktop testing.
- Smooth acceleration and movement.
- Automatic targeting option.
- Optional manual aiming.
- Ability activation.
- Interaction controls.
- Clear cooldown indicators.
- Configurable input sensitivity.
- Accessible UI scaling.

Game feel requirements:

- Responsive movement.
- Clear animation transitions.
- Readable enemy reactions.
- Stylized impact effects.
- XP collection animations.
- Loot collection feedback.
- Reward anticipation.
- Subtle camera shake.
- Optional haptic feedback.
- Distinct level-up feedback.
- Smooth UI transitions.
- Optional damage indicators.
- Clear warnings for environmental hazards.

Provide settings to reduce camera shake, flashing effects and visual clutter.

Do not use graphic gore.

Every interaction should feel intentional and satisfying.

---

# 9. EXPEDITION SYSTEM

Create multiple expedition categories:

- Abandoned residential districts.
- Overgrown city centers.
- Industrial areas.
- Forests.
- Research facilities.
- Coastal regions.
- Underground stations.
- Remote villages.
- Agricultural zones.
- Unknown restricted regions.

Each region must support:

- Unique environmental identity.
- Regional enemy populations.
- Loot tables.
- Exploration objectives.
- Hidden locations.
- Story collectibles.
- Dynamic events.
- Regional progression.
- Extraction points.
- Difficulty levels.
- Persistent completion tracking.

Do not make every expedition an identical arena with different textures.

Create meaningful differences in layout, exploration and objectives.

---

# 10. ENEMY ECOSYSTEM

Design an extensible fictional infected-creature system.

Initial categories:

- Human Infected.
- Fast Mutants.
- Heavy Mutants.
- Infected Animals.
- Colossus.
- Echo.
- Bloom.
- Fracture.

Additional original concepts:

- Mosaic: a creature with shifting geometric armor.
- Mirage: an illusion-based enemy that creates temporary visual decoys.
- Resonant: a crystalline creature reacting to fictional energy signals.
- Drift: a floating atmospheric mutation.
- Mycelium: a plant-like colony organism.
- Sentinel: an abandoned fictional research construct.
- Chorus: a group of organisms behaving as a single entity.

Include infected dogs, cats, birds and other animals as stylized fictional creatures.

Avoid graphic injuries and realistic gore.

Each enemy definition should support:

- Unique ID.
- Visual model.
- Health.
- Movement properties.
- Game-specific abilities.
- Difficulty rating.
- XP reward.
- Loot table.
- Animation set.
- Audio profile.
- Regional availability.

Use data-driven definitions.

Do not hardcode every enemy into the main gameplay controller.

Create an architecture capable of supporting 50 or more enemy types over future updates.

---

# 11. EQUIPMENT AND RPG SYSTEM

Build a fictional RPG equipment system.

Equipment categories may include:

- Oversized fantasy blades.
- Energy-based equipment.
- Science-fiction gadgets.
- Protective equipment.
- Experimental relics.
- Support devices.
- Companion equipment.

All equipment should use abstract game statistics.

Implement:

- Equipment inventory.
- Equipment slots.
- Rarity.
- Upgrade levels.
- Special effects.
- Set bonuses.
- Visual evolution.
- Item descriptions.
- Equipment comparison.
- Crafting and upgrade recipes.
- Salvaging.
- Item trading.

Rarity tiers:

- Common.
- Uncommon.
- Rare.
- Epic.
- Legendary.
- Mythic.

Build an architecture capable of supporting 100 or more original equipment items without rewriting the gameplay system.

Use reusable Godot Resources and item definitions.

Avoid pay-to-win progression.

---

# 12. DUAL PROGRESSION SYSTEM

Implement two independent progression layers.

EXPEDITION PROGRESSION:

- Temporary XP.
- Temporary levels.
- Randomized upgrade choices.
- Ability combinations.
- Expedition-specific bonuses.
- Reset after expedition completion.

PERSISTENT PROGRESSION:

- Character level.
- Permanent skill points.
- Equipment upgrades.
- Companion progression.
- Base progression.
- Reputation.
- Research progression.
- World reclamation progress.

Make the distinction between temporary and permanent upgrades clear.

Players should feel meaningful progress after every expedition.

---

# 13. SKILL TREE

Create an extensible skill tree with five primary branches:

COMBAT:
Fictional ability effectiveness and equipment mastery.

SURVIVAL:
Movement, recovery, stamina and exploration.

ENGINEERING:
Crafting, robotics and resource efficiency.

LEADERSHIP:
Companion management and settlement development.

RESEARCH:
Discovery, fictional mutation analysis and advanced technology.

Implement:

- Prerequisite nodes.
- Skill point requirements.
- Multiple progression paths.
- Unlockable passive abilities.
- Clear descriptions.
- Visual connections.
- Skill preview.
- Save persistence.

Avoid meaningless percentage increases as the only form of progression.

Include abilities that create new gameplay possibilities.

---

# 14. HOME BASE AND SETTLEMENT SYSTEM

Create a persistent playable home base called Last Haven.

The initial base should be small, visually appealing and expandable.

Buildings:

- Headquarters.
- Workshop.
- Marketplace.
- Storage.
- Laboratory.
- Medical Center.
- Farm.
- Garage.
- Companion Center.
- Radio Station.
- Residential Zone.
- Archive.
- Expedition Center.
- Power Station.

Each building must have a purpose.

Implement:

- Building levels.
- Resource requirements.
- Unlock conditions.
- Construction progress.
- Production.
- Storage.
- NPC interaction.
- Settlement population.
- Visual improvements as buildings develop.

The shelter should gradually evolve into a functioning settlement.

Do not make the base merely a collection of disconnected menu buttons.

Create a physical, explorable environment.

---

# 15. INVENTORY, LOOT AND ECONOMY

Implement a complete persistent inventory.

Loot categories:

- Materials.
- Food.
- Research samples.
- Electronic components.
- Valuable collectibles.
- Equipment.
- Blueprints.
- Story items.
- Settlement supplies.

Players must be able to:

- Collect.
- Store.
- Inspect.
- Sort.
- Sell.
- Purchase.
- Craft.
- Upgrade.
- Salvage.
- Transfer items between storage and inventory.

Create a marketplace with transparent prices.

Use a balanced in-game economy without real-money gambling mechanics.

Include item rarity, stack limits and inventory capacity.

Prevent duplication exploits and negative resource values.

Keep economy values configurable through data files.

---

# 16. WORLD RECLAMATION SYSTEM

This is the defining feature of SIGNALFALL.

Create a persistent interactive world map.

Regional states:

GRAY:
Undiscovered.

RED:
Infected.

YELLOW:
Reclamation in progress.

GREEN:
Reclaimed and secured.

Every region must display:

- Exploration percentage.
- Reclamation percentage.
- Settlement development.
- Available expeditions.
- Discovered locations.
- Regional resources.
- Story discoveries.

Reclamation should depend on multiple objectives, not simply repeating enemy encounters.

Objectives can include:

- Restoring infrastructure.
- Discovering locations.
- Rescuing fictional NPC survivors.
- Restoring communications.
- Establishing research stations.
- Recovering resources.
- Completing regional story events.

When a region is reclaimed:

- Change its map color to green.
- Unlock settlement construction.
- Introduce civilian NPCs.
- Restore trade routes.
- Unlock regional production.
- Add new exploration opportunities.
- Provide visible environmental improvements.

The player must see the world becoming healthier and more populated.

Do not reset all reclaimed progress arbitrarily.

---

# 17. POST-CAMPAIGN ENDGAME

The game must remain meaningful after the main story concludes.

Design long-term progression around:

- Reclaiming remaining regions.
- Developing settlements.
- Unlocking new continents and islands.
- Regional research.
- Rare fictional mutations.
- Dynamic exploration events.
- Settlement specialization.
- Trade networks.
- Infrastructure restoration.
- Collection completion.
- Companion development.
- Advanced expeditions.
- New narrative mysteries.

Prepare architecture for future cooperative multiplayer.

Do not implement unstable networking before the single-player core loop is complete.

The long-term objective is restoring civilization.

---

# 18. COMPANIONS, PETS AND NPCS

Create a companion framework.

Companion categories:

- Dogs.
- Cats.
- Support robots.
- Exploration drones.
- Human NPC companions.
- Original fictional creatures.

Each companion can have:

- Name.
- Level.
- Personality.
- Visual appearance.
- Ability.
- Equipment.
- Progression tree.
- Relationship progression.

Companions should contribute to exploration, resource discovery, support and environmental interaction.

Implement reliable following behavior, navigation and recovery from stuck positions.

Allow players to select companions before expeditions.

---

# 19. NARRATIVE AND MYSTERY SYSTEM

Create an original narrative architecture inspired by layered mystery storytelling.

Do not finalize the complete story or the origin of the infection yet.

The initial narrative should create questions rather than reveal every answer.

Implement discoverable narrative objects:

- Scientist notes.
- Research reports.
- Radio transmissions.
- Phone recordings.
- Audio logs.
- Video archives.
- Personal diaries.
- Photographs.
- Hidden documents.
- Environmental clues.

Create an Archive interface where discoveries are organized.

Support:

- Chapter progression.
- Story flags.
- Conditional discoveries.
- Contradictory accounts.
- Foreshadowing.
- Optional side stories.
- Hidden locations.
- Future narrative revelations.

Potential mystery placeholder: Project Lumen.

Treat this name and concept as provisional.

Do not reveal the ultimate truth in the initial playable version.

Create a compelling first chapter with a mystery that encourages the player to continue exploring.

---

# 20. AUDIO DESIGN

Audio quality is a major part of game feel.

Create separate audio buses:

- Master.
- Music.
- Ambience.
- Gameplay SFX.
- UI.
- Voice.

Implement an extensible audio manager.

For repetitive fictional gameplay effects:

- Multiple sound variations.
- Round-robin sample selection.
- Controlled pitch variation.
- Controlled volume variation.
- Simultaneous sound limits.
- Distance-based attenuation where appropriate.
- Avoid repetitive identical samples.

Add audio feedback for:

- Movement.
- Environmental interactions.
- Item collection.
- XP collection.
- Level-up.
- UI interactions.
- Equipment upgrades.
- Companion interactions.
- Weather.
- Expedition completion.
- Settlement development.

Use distinct sound identities for each enemy category.

Create smooth transitions between exploration, high-intensity gameplay and shelter music.

Evaluate ACE-Step only if local hardware and licensing are suitable.

Use original or properly licensed audio assets.

---

# 21. UI/UX COMPLETE REDESIGN

Create a premium, original mobile game interface.

Required screens:

- Main Menu.
- Character Selection.
- Home Base HUD.
- World Map.
- Region Details.
- Expedition Preparation.
- Expedition HUD.
- Level-up Selection.
- Inventory.
- Equipment.
- Skill Tree.
- Marketplace.
- Workshop.
- Companions.
- Settlement Management.
- Research.
- Story Archive.
- Expedition Results.
- Settings.
- Graphics Settings.
- Audio Settings.

Design language:

- Modern science-fiction survival RPG.
- Clean typography.
- Consistent spacing.
- High readability.
- Subtle glass-like panels where appropriate.
- Natural green, sand, slate and neutral tones.
- Amber accents for important discoveries.
- Green for reclaimed territory.
- Red reserved for warnings and infected regions.

Avoid excessive neon, decorative borders and permanently black backgrounds.

Do not make the game look like a generic website dashboard.

Create a coherent game UI design system.

Support mobile safe areas and multiple aspect ratios.

Every visible button must work or be clearly marked as unavailable.

---

# 22. ANALYTICS SYSTEM

Implement a privacy-conscious analytics architecture from the beginning.

Create a local analytics provider and an interface for optional future providers.

Do not transmit personal data or enable external tracking without explicit approval.

Initial events:

- session_started
- session_ended
- tutorial_started
- tutorial_completed
- expedition_started
- expedition_completed
- expedition_abandoned
- player_defeated
- region_discovered
- region_reclaimed
- xp_earned
- level_up
- upgrade_selected
- item_collected
- item_sold
- item_purchased
- equipment_upgraded
- skill_unlocked
- companion_selected
- building_upgraded
- story_clue_discovered
- performance_sample
- game_error

Track:

- Session duration.
- Expedition completion rate.
- Tutorial completion rate.
- Progression speed.
- Item popularity.
- Resource sources and sinks.
- Upgrade selection frequency.
- Regional difficulty.
- FPS.
- Frame-time spikes.
- Memory usage.
- Loading duration.

Create a local developer analytics dashboard or exportable reports.

Support CSV or JSON export.

Use anonymous session identifiers.

Do not collect names, contacts, precise location or unnecessary device identifiers.

Include analytics opt-out architecture.

---

# 23. SOFTWARE ARCHITECTURE

Use modular, maintainable Godot architecture.

Separate:

- Player.
- Enemy definitions.
- Enemy management.
- Equipment.
- Inventory.
- Economy.
- Progression.
- Expedition management.
- World state.
- Settlement management.
- Companion management.
- Narrative.
- Audio.
- Analytics.
- Save system.
- UI.
- Settings.

Use:

- Typed GDScript where practical.
- Godot signals.
- Reusable scenes.
- Custom Resources.
- Composition.
- Data-driven content.
- Clear ownership of game state.
- Centralized configuration.
- Versioned save schemas.

Avoid:

- Giant monolithic scripts.
- Excessive global singletons.
- Duplicated logic.
- Hardcoded content.
- Circular dependencies.
- Unnecessary plugins.

Create documentation explaining how to add new regions, enemies, equipment, companions and buildings.

---

# 24. SAVE AND PERSISTENCE

Implement a robust versioned save system.

Persist:

- Character progression.
- Inventory.
- Equipment.
- Currency.
- Skills.
- Companions.
- Buildings.
- Settlement population.
- Regional reclamation.
- Story discoveries.
- Settings.
- Tutorial progress.

Include:

- Automatic saves.
- Manual save support where appropriate.
- Atomic writes.
- Backup saves.
- Corruption recovery.
- Schema migration.
- Validation.

Test saving, restarting the game and restoring progress.

---

# 25. PERFORMANCE ENGINEERING

Mobile performance is a core requirement.

Target:

- 60 FPS on capable devices.
- Stable 30 FPS fallback on lower-end devices.

These are performance targets, not guaranteed results without hardware testing.

Implement:

- Object pooling.
- Enemy simulation budgets.
- Navigation update budgets.
- Distance-based simulation.
- GPU instancing.
- Efficient collision layers.
- Texture compression.
- LOD.
- Visibility culling.
- Particle limits.
- Audio voice limits.
- Resource caching.
- Asynchronous loading where supported.

Create configurable stress-test scenarios for large enemy populations.

Measure actual frame times instead of guessing.

Do not claim mobile performance targets have been achieved unless tested on representative hardware.

---

# 26. DEVELOPMENT PHASES

PHASE 0 — AUDIT

Inspect the project, create a backup checkpoint, identify dependencies and establish architecture.

PHASE 1 — PLAYABLE FOUNDATION

Implement the daylight environment, player controls, fictional enemy encounters, XP, loot, expedition objectives and game feel.

PHASE 2 — PERSISTENT CORE LOOP

Implement Last Haven, inventory, marketplace, expedition selection, permanent progression and saving.

PHASE 3 — WORLD RECLAMATION

Implement the interactive map, regional objectives, reclamation percentages, unlocks and settlement construction.

PHASE 4 — RPG EXPANSION

Implement skill trees, equipment rarity, upgrades, companions and additional enemy categories.

PHASE 5 — NARRATIVE

Implement the first chapter, discoverable notes, radio messages, archive and hidden locations.

PHASE 6 — POLISH

Improve environment assets, animations, audio, visual effects, interface consistency and accessibility.

PHASE 7 — OPTIMIZATION AND QA

Implement analytics, profiling, automated checks, save validation, stress tests and export readiness.

Complete and validate each phase before expanding the next.

Continue implementation rather than stopping after writing the plan.

If the full scope exceeds the available execution budget, prioritize a complete playable vertical slice and document the remaining tasks accurately.

---

# 27. INITIAL PLAYABLE VERSION CONTENT TARGET

Deliver at minimum:

- One explorable home base.
- Three visually distinct expedition regions.
- Eight fictional enemy archetypes.
- One original boss encounter.
- Twelve equipment items.
- Three companions.
- Five skill tree branches.
- At least six functional base buildings.
- Functional inventory and marketplace.
- Temporary and permanent progression.
- Interactive reclamation map.
- One complete introductory story chapter.
- At least ten discoverable story clues.
- Functional save and load.
- Local analytics.
- Graphics and audio settings.
- Mobile and desktop controls.

These are initial content targets, not limits on the architecture.

Do not create dozens of nonfunctional placeholders merely to satisfy a numeric target.

---

# 28. TESTING AND ACCEPTANCE CRITERIA

A successful playable build must allow the player to:

1. Launch the game.
2. Enter the home base.
3. Prepare equipment.
4. Select an expedition.
5. Explore a daylight environment.
6. Participate in fictional enemy encounters.
7. Collect XP and loot.
8. Select temporary upgrades.
9. Discover a story clue.
10. Complete expedition objectives.
11. Return to the base.
12. Sell collected items.
13. Upgrade equipment.
14. Unlock a permanent skill.
15. Improve regional reclamation.
16. Develop a settlement building.
17. Save progress.
18. Restart the game and recover progress.

Test the complete loop.

Run Godot project import and available headless validation.

Fix parser errors, invalid resource references, broken scene transitions and runtime errors.

Test UI interaction, inventory transactions, progression, navigation and save persistence.

Report actual test results.

Never claim that an untested feature is working.

---

# 29. REQUIRED DELIVERABLES

Deliver:

- Updated playable Godot project.
- IMPLEMENTATION_PLAN.md.
- DEVELOPMENT_PROGRESS.md.
- GAME_DESIGN_DOCUMENT.md.
- ARCHITECTURE.md.
- ART_DIRECTION.md.
- ANALYTICS_SCHEMA.md.
- THIRD_PARTY_LICENSES.md.
- TEST_REPORT.md.
- CONTENT_CREATION_GUIDE.md.
- KNOWN_ISSUES.md.

Where tools permit, provide screenshots of the running game.

Document:

- Implemented features.
- Partially implemented features.
- Unimplemented features.
- Dependencies.
- Performance measurements.
- Known limitations.
- How to run and export the project.

Do not fabricate screenshots, test results or completed features.

---

# 30. FINAL EXECUTION DIRECTIVE

You are not being asked to create another design proposal.

You are being asked to develop the game.

Start by inspecting the existing project.

Preserve useful systems.

Replace the rejected visual direction.

Build a coherent and enjoyable playable experience.

Prioritize the complete core loop over superficial content quantity.

Use original visual assets and properly licensed resources.

Work autonomously, test continuously and maintain the project in a runnable state.

The final experience should feel like the foundation of a real commercial Survival Action RPG, not a technology demonstration.

Begin implementation now.

# 31. PRIMARY GAMEPLAY REFERENCE AND MOBILE SURVIVAL OVERHAUL

This section supersedes conflicting gameplay presentation, camera and HUD requirements from earlier sections.

## PRIMARY VISUAL REFERENCE

Inspect:

references/gameplay_primary.webp

This image is the highest-priority gameplay and environment reference.

Use it as inspiration for:

- Isometric 3D camera perspective.
- Character-to-environment proportions.
- Natural daylight.
- Detailed vegetation.
- Textured buildings and roads.
- Visible building interiors.
- Environmental props.
- Natural shadows.
- Spatial density.
- Free-roaming survival gameplay.

Do not copy the reference game's assets or interface directly.

Create an original SIGNALFALL visual identity.

The game must feel like an actual interactive 3D survival RPG, not a flat arena, generic dashboard or collection of primitive geometry.

## GAMEPLAY DIRECTION

Combine free-roaming isometric survival exploration with Survivor.io-inspired fictional enemy waves, XP collection and temporary upgrade choices.

The player must be able to freely explore streets, buildings, forests, settlements and hidden locations.

Support:

- Seamless exploration.
- Enterable buildings.
- Automatic roof hiding or fading when entering buildings.
- Camera occlusion handling.
- Interactive containers.
- Resource collection.
- Environmental storytelling.
- Dynamic encounters.
- Exploration objectives.
- Expedition extraction.
- Persistent inventory.
- Companion navigation.

Enemy waves should be one part of the experience, not the entire game.

## MOBILE CAMERA

Use an isometric or elevated perspective 3D camera.

Maintain:

- Smooth character tracking.
- Consistent readable character scale.
- Adjustable zoom.
- Clear visibility of nearby objects.
- Roof and wall fading.
- Mobile-friendly framing.

The primary orientation is landscape.

## MOBILE HUD LAYOUT

TOP LEFT:

- Character level.
- XP progress bar.
- Health bar.
- Hunger bar.
- Thirst bar.
- Contextual status effects.

TOP CENTER:

- Current survival day.
- In-game time.
- Temperature in Celsius.
- Weather icon.
- Contextual environmental warnings.

TOP RIGHT:

- Circular minimap.
- Player direction.
- Nearby points of interest.
- Companion markers.
- Discovered locations.
- Extraction markers.
- Expandable regional map.

BELOW MINIMAP:

- Inventory button.
- Settings button.
- Quest or journal access.

BOTTOM LEFT:

- Responsive virtual movement joystick.
- Adjustable joystick size.
- Fixed and floating joystick options.

BOTTOM CENTER:

Create a Minecraft-inspired quick-access hotbar with eight visible slots.

Each slot must support:

- Item icon.
- Item quantity.
- Selected state.
- Rarity indicator.
- Durability indicator where relevant.
- Cooldown indicator.
- Tap-to-select interaction.
- Inventory assignment.

The hotbar must be connected to the real inventory system.

BOTTOM RIGHT:

- Primary gameplay action button.
- Special ability button.
- Dodge button.
- Context-sensitive interaction button.

Support automatic and manual targeting options.

Prevent overlapping touch zones and accidental input.

Allow customizable HUD size, opacity and button positions.

## SURVIVAL SYSTEM

Implement persistent survival attributes:

- Health.
- Hunger.
- Thirst.
- Stamina.
- Body temperature.
- Environmental temperature.
- Status effects.

Create a configurable survival simulation.

Hunger and thirst should gradually change during expeditions.

Food, water, shelter and appropriate fictional equipment should influence survival attributes.

Avoid excessively punishing survival mechanics.

The player should spend most of their time exploring, progressing and enjoying the core gameplay loop.

## WEATHER AND TIME

Implement:

- In-game clock.
- Survival day counter.
- Morning.
- Midday.
- Evening.
- Night.
- Sunny weather.
- Cloudy weather.
- Rain.
- Fog.
- Region-specific temperature.

Daylight must remain the primary visual presentation.

Weather should influence atmosphere, exploration and abstract survival statistics.

Persist time and weather state through the save system.

## INVENTORY INTERFACE

Create a functional grid-based inventory.

Include:

- Backpack capacity.
- Equipment slots.
- Item stacks.
- Item rarity.
- Item descriptions.
- Drag-and-drop.
- Touch-friendly item selection.
- Quick transfer.
- Sorting.
- Item comparison.
- Hotbar assignment.
- Storage transfer.
- Marketplace integration.

Inventory interactions must work with touch controls and desktop input.

## VISUAL QUALITY

Match the environmental richness of the primary reference while maintaining mobile performance.

Prioritize:

- Detailed surface textures.
- Normal maps.
- Natural contact shadows.
- Vegetation variety.
- Original environmental props.
- Consistent material quality.
- Character animations.
- Clear interaction feedback.
- Readable enemy silhouettes.

Do not use permanent darkness to hide unfinished assets.

## ADDITIONAL ACCEPTANCE TESTS

Verify that:

- The player can move using the virtual joystick.
- The minimap updates with player movement.
- Health, hunger, thirst and XP display real game state.
- Time and temperature update correctly.
- Hotbar slots correspond to actual inventory items.
- Inventory changes persist after restarting.
- Entering buildings correctly adjusts roof visibility.
- Touch controls do not overlap.
- The player can complete the full expedition-to-base progression loop.

Implement these requirements as functional gameplay systems, not static visual mockups.

Update the implementation plan and architecture to incorporate this section before continuing development.
