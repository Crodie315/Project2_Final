# Burning Empire State Building

**Research Project 2** · Yifan Wang
Godot 4.7 game, with Maya for art and the animation pipeline · [Original proposal](PROPOSAL.md) · [Progress log](PROGRESS.md)

**Gameplay video (2:55):** [youtu.be/eUBy87-Z-zU](https://youtu.be/eUBy87-Z-zU)

King Kong climbs a burning Empire State Building in third person, on a dark, realistic disaster night. The fire chases him up the tower, people trapped on all four sides cry for help, and firefighting aircraft spray water and CO₂ that hit Kong too. If he reaches the top, he faces the rooftop boss, Professor Isaac. The whole game is a tribute to the King Kong films.

## Goals

**Where I started:** I came into this project as a beginner in animation who had never built a third-person camera, timer-driven gameplay or a Maya → game-engine pipeline. My earlier work was mainly 3D modeling.

From the [proposal](PROPOSAL.md):

- **Make a complete, playable game** around one core loop: stay ahead of the fire, follow the cries for help, dodge the sprays, and save people before they fall.
- **Learn things I had never built before:**
  - a third-person camera that follows a character around all four sides of a building;
  - gameplay that runs on pressure and timers;
  - on-screen prompts that guide the player to targets they can't see.
- **Connect Maya to a game engine:** build a Maya → FBX → Godot pipeline for Kong's rig and animations.
- **Balance several pressures at once** (rising fire, rescue timers, sprays) so the game stays tense but fair. The proposal named this as the riskiest part.

---

## How to run

1. Get the project: on this repository's page click **Code → Download ZIP** and unzip it, or run `git clone https://github.com/Crodie315/Project2_Final.git`.
2. Install [Godot 4.7](https://godotengine.org/download) (the standard version; the game uses GDScript only, not C#).
3. In Godot's Project Manager, click **Import** and pick `project.godot` from the project folder. The first import takes a minute while Godot processes the audio files.
4. Press **F5**, then **Start** on the title screen (or press Enter).
5. To tune the game, select the **Tuning** node in `main.tscn` and change values in the Inspector. Turn on **Start At Boss** to jump straight to the rooftop fight.

Tested on Windows 11 in Godot 4.7, on a laptop with an RTX 4060. If it runs slowly, turn off **Volumetric Smoke** on the Tuning node.

### Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Climb / walk | WASD / arrow keys | D-pad |
| Leap up the wall / jump on the rooftop | Space | A |
| Skip a cutscene | Space | A |
| Attack (rooftop) | E | X |
| Dash (rooftop) | E twice quickly | |
| Throw explosive (rooftop) | F | Y |
| Start / play again | Enter or click | A |
| Restart | Hold R (tap R on the end screen) | Hold Start |

---

## How it plays

### 1. Opening

Professor Isaac flies up to Kong in a black helicopter, tells him he'll be waiting on the rooftop, then flies off to the top. Space skips this, and so does restarting.

### 2. The climb

**The fire and the heat**
- The fire starts at the street, wraps the 5-storey base, then **spreads up the tower after Kong**. The further ahead he gets, the faster it climbs, so it always stays close behind. When he stops, it closes in.
- **Heat zone:** within 5 floors above the flames, Kong loses health and climbs up to 50% slower. The closer he is, the worse it gets. His fur glows orange and "TOO HOT! CLIMB!" appears.
- **Inside the flames** he burns, loses health fast and is slowed the most until he climbs out.
- The HUD shows how far below Kong the fire is.

**Rescues**

"HELP!" arrows on the screen edge point to trapped people Kong can't see. Climb onto someone's cell to save them. Each type gives a different reward:

| Person | Reward |
|---|---|
| **Child** (pink) | +35 health |
| **Firefighter** (orange, helmet) | 10 s shield: sprays can't touch Kong |
| **Spotter** (green, radio) | The fire stalls for 6 s |

If the fire reaches someone, or they lose their grip, before Kong gets there, he loses health.

**Cries for help.** Trapped people shout and scream "Help!" with child, woman or man voices. The sound comes from where they are, so you can hear which side of the building they're on. They get more frantic as their time runs out, and falling people scream. For real recorded voices instead of the synthesized ones, double-click `tools/Record Help Voices.bat`, which uses Windows' built-in speech voices.

**Falling people.** Every so often someone above Kong loses their grip. A flashing red strip marks their column on the wall, and a banner and an arrow appear on screen. A couple of seconds later they drop. If Kong is in that column when they pass him, he catches them and gets their reward.

**Firefighting aircraft**
- **Helicopters** fly in and light up an area of the wall for about 1.5 seconds, then spray it. Climb out of the area!
  - **Blue = water:** Kong is washed 3 floors (7.5 m) down the wall and loses health. The slide stops just above the flames.
  - **White = CO₂:** Kong is frozen for 1.5 seconds.
- **Water-bomber planes** fly in pairs across Kong's whole side of the building. A flashing blue band marks each plane's path first. Climb out of both bands, or go round the corner.

**It gets harder with height.** Near the top the fire rises faster, helicopters come more often, people hold on for less time, and more of them need help.

### 3. Rooftop boss (Easter egg)

At the top, the game fades to the 102nd-floor observatory. It's a large round glass-walled deck around the mast, much bigger than the real one so there's room to fight, with brass rails, coin-operated viewers and Art Deco elevator doors. The heroine is locked in a metal cage.

**Pre-fight cutscene (Space skips it).** **Professor Isaac** (lab coat, bow tie, round glasses, wild white hair) tells Kong that if he wants the heroine back, he'll have to defeat him. Then he injects himself with his serum and mutates into **Mutant Isaac**. The mutant keeps the same head, glasses and bow tie, on a hulking body with glowing veins, a mechanical arm and a serum tank on his back.

**Isaac's attacks**
- He throws **serum flasks**, and a red circle shows where each will land.
- He **charges** down a red lane marked on the floor.
- Every so often he runs to his console for a **booster dose**. While it fills, hit him to stop it. If it finishes, he heals and is enraged for a while.

**Kong's moves**
- **E:** attack with fists or a weapon.
- **Double-tap E:** dash. A yellow path appears on the deck, then Kong charges down it and hits Isaac if he's at the end.
- **F:** throw an **explosive** (picked up from the deck) at the orange circle on the floor, for 55 damage.
- **Weapons** on the deck:
  - a **steel girder** for big hits;
  - a **fire extinguisher** that sprays CO₂ and freezes Isaac, a nod to the helicopters.
- **Health potions** (glowing pink bottles) pop up at random spots during the fight. Walk into one for +30 health.

**Victory cutscene.** Defeating Isaac frees the heroine. Kong rips the cage door off, lifts her onto his shoulder, climbs the mast to the very top of the Empire State Building and beats his chest while 1930s biplanes circle, a tribute to the original film.

### Health and score

- **Kong's health** (150) shows in a bar above his head throughout the climb and the fight. It turns from green to yellow to red, and pulses when low.
- **Score:** points for height and for each rescue (depending on the person), a 1000-point bonus for reaching the top and 2000 more for defeating Isaac, minus 50 points for each person lost. The best score is kept until you close the game.

---

## Art direction: a dark, realistic disaster night

- **Empire State Building at real height:** 25 m base, a climbable shaft to about 320 m, setbacks, and a lit crown up to the 102nd floor (about 373 m). The mast and antenna reach about 450 m. Floodlights light the facade from below.
- **Manhattan at night:** a procedural city with dark facades, glowing windows and sodium streetlights. Fire trucks and police cars flash at the base, and the helicopters' searchlights pick out Kong through the smoke.
- **Atmosphere:** a sky with stars and the moon, moonlight, volumetric smoke, ACES colour grading with bloom, a vignette, and ash and embers in the air.
- **Kong** is a silverback gorilla built from shapes for now. He has:
  - a barrel chest, huge shoulders, thick arms and a silver saddle on his back;
  - a squarish head with rounded edges;
  - a black face with small deep-set eyes, a flat nose, cheek pads and a heavy lip.

  When climbing, his hands grip the wall and his feet brace against it. On the rooftop he knuckle-walks.

---

## What I made

| Part | File |
|---|---|
| **Climbing:** a grid wrapped around the tower (side 0–3, column, row). Corners are the step from the last column of one side to the first of the next. | `scripts/tower_grid.gd`, `scripts/kong.gd` |
| **Camera:** third person, aimed by the side Kong is on. It blends around corners, follows his height and shakes on hits. | `scripts/camera_rig.gd` |
| **Fire:** chases Kong up the tower, with a heat zone that hurts and slows him. Particle flames, smoke, embers and flickering light. | `scripts/main.gd`, `scripts/fire_fx.gd` |
| **Trapped people:** three types, with fall timers, rewards and cries for help | `scripts/trapped_person.gd` |
| **Falling people:** warning strip and banner, then a drop down one column; Kong can catch them | `scripts/falling_person.gd` |
| **Helicopters:** fly in → warn → spray → leave; water slide and CO₂ freeze | `scripts/helicopter.gd` |
| **Water-bomber planes** | `scripts/water_bomber.gd` |
| **Kong:** silverback gorilla model, fur tinting, breathing, climbing and rooftop poses | `scripts/kong.gd` |
| **HUD:** title and end screens, status, off-screen HELP arrows (`Camera3D.unproject_position`), health and boss bars, cutscene letterbox and subtitles | `scripts/hud.gd`, `scripts/main.gd` |
| **Empire State Building** | `scripts/empire_state.gd` |
| **City** (MultiMesh, world-space window texture) | `scripts/city.gd` |
| **Emergency vehicles** | `scripts/emergency.gd` |
| **Night look:** sky shader, lighting, fog, grading, ash and embers | `scripts/main.gd`, `scripts/hud.gd` |
| **Opening cutscene:** Isaac's helicopter | `scripts/opening.gd` |
| **Rooftop boss arena:** observatory deck, cage, serum console, weapons, explosives, dash, potions, pre-fight and victory cutscenes | `scripts/boss_arena.gd` |
| **Professor Isaac:** AI (flasks, charges, booster runs), professor and mutant models | `scripts/isaac_boss.gd` |
| **The heroine** | `scripts/heroine.gd` |
| **Sound and voices:** synthesized placeholders, generated by `tools/make_sounds.py` and `tools/make_voices.py`; optional real voices from `tools/Record Help Voices.bat` | `audio/`, `scripts/sfx.gd` |
| **Tuning:** every value in one script, editable in the Inspector | `scripts/tuning.gd` |
| **Maya → FBX → Godot pipeline test:** a box skinned to 3 joints, 2 clips, exported as FBX | `maya_tools/pipeline_test.py` |

---

## Changes from the proposal

- **Planes became helicopters.** They can hover beside the tower and aim, which suits a spray attack better. Water-bomber planes came back later as a second, wider attack.
- **The Spotter stalls the fire** instead of revealing everyone. The HELP arrows already show every trapped person, so revealing them added nothing.
- **The fire chases Kong** instead of rising at a fixed speed. At a fixed speed, a fast climber left it far behind and it stopped being a threat.
- **A rooftop boss fight was added** as an Easter egg ending.
- **Kong, the building, the aircraft and the characters are built from simple shapes in code instead of Maya models.** I planned to model them in Maya, but once the game grew to include a full city, a boss fight and cutscenes, placeholder art built in code let me change the design in seconds while playtesting. Maya is still part of the project: `maya_tools/pipeline_test.py` builds a box skinned to 3 joints with 2 animation clips and exports it as FBX, both as one file with two takes and as one file per clip. The exported files are then checked in Godot's import settings. This is the route the final Maya Kong will take.
- **The climbing has no physics, as Isaac suggested.** Kong moves cell to cell on the grid, which made corners and the camera reliable.

## What I learned

- **A grid makes 3D climbing manageable.** Treating the tower as four 2D grids joined at the corners meant every position was just a side, column and row. Rescues, sprays, falling people and the fire could all be checked with simple comparisons instead of physics. The cost is that Kong can only move cell to cell, so the climbing feels more like a board game than free climbing. Animation has to hide that.
- **The camera matters as much as the character.** A camera that snapped to a new side at each corner was disorienting. Blending it between angles, following Kong's height and adding a small shake on hits made the climb feel continuous and physical.
- **Add pressures one at a time.** The fire, the heat, rescue timers, helicopters, water bombers and falling people each work alone, but together they can be unfair. Keeping every number in one tuning script and switching systems on one by one made it possible to see which one was causing a problem.
- **A threat has to stay in view to feel like a threat.** At first the fire rose at a fixed speed, and a fast player left it hundreds of metres behind, so it stopped mattering. Making it chase Kong, faster the further ahead he gets, plus a heat zone that slows him, kept the pressure constant without making it impossible.
- **Playtesting with the real game changes the design.** Many changes came from watching the game rather than from the plan: holding R to restart (tapping it caused accidental restarts), toning down the floodlights, Kong's eye size and head shape, and his feet bracing on the wall.
- **Maya to Godot needs to be tested early.** Units (Maya works in centimetres, Godot in metres), the skeleton's scale and how animation clips are split in the FBX all have to line up. A tiny rigged box is a much cheaper way to find those problems than a full Kong model.

## What doesn't work yet

- Kong is a placeholder made of shapes, with pose swaps instead of real climbing animation.
- There's no grab animation: a rescue happens when Kong reaches the person's cell.
- The sounds and voices are simple synthesized placeholders.
- The best score resets when the game is closed.

## Next steps

- Swap in the Maya Kong, with its rig and climb, corner, slide and stunned clips, plus Maya models of the helicopter and the building.
- Add a grab animation, and have Kong carry rescued people to the roof.
- Save the best score to disk.
