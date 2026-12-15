# Progress Log

## Dec 1

**Project:** Burning Empire State Building (Godot + Maya)
**Milestone goal (from proposal):** a four-sided tower Kong can climb around, a rising fire line, trapped people with fall timers, and "Help!" prompts for people off-screen.

**Recording:** _[add link to 1-minute screen recording]_

---

### What works

Following the feedback on the proposal, the climbing uses **no physics**. Kong's position is just **side (0–3), column and row**, and he moves cell to cell.

- **Grid climbing with corners.** A corner is the step from the last column of one side to the first column of the next. On that step, Kong moves out to the corner and around it while turning 90°. (`scripts/tower_grid.gd`, `scripts/kong.gd`)
- **Rising fire.** The fire line is a row number that rises over time and speeds up slowly. If it reaches Kong, the game is over. If it reaches a trapped person, they fall. (`scripts/main.gd`)
- **Camera.** It's aimed by the side Kong is on, and it eases toward the next side when he rounds a corner (it blends, never snaps). Its height follows his row. (`scripts/camera_rig.gd`)
- **Trapped people.** They appear above Kong on random sides, each with a fall timer, and turn from yellow to red as their time runs out. Climbing onto a person's cell rescues them. When someone falls, Kong loses health. (`scripts/trapped_person.gd`)
- **Off-screen prompts.** For people Kong can't see, `Camera3D.unproject_position` and `is_position_behind` give their screen direction, and an arrow with "HELP!" is clamped to the screen edge. (`scripts/hud.gd`)
- **One tuning script.** Every number (grid size, climb speed, fire speed, fall timers, damage, camera, and the Dec 8 spray values) is an exported variable on the **Tuning** node, so I tune in the Inspector without touching code. The fire and the rescues can each be switched off, so I can test the pressures one at a time. (`scripts/tuning.gd`)

### Maya → Godot pipeline test

`maya_tools/pipeline_test.py` builds a box skinned to 3 joints with two clips (sway and bend). It keeps Maya in centimeters and exports one FBX containing both clips, plus one FBX per clip.

- Do multiple clips in one FBX import as separate animations? **_[yes / no — fill in after testing]_**
- Result / problems: _[fill in]_

### Next (by Dec 8)

- Planes making spray runs, with a warning on the wall before each one. Water slides Kong down and costs health; CO₂ stuns him for 2 seconds.
- Three person types, each with its own reward.
- The real Kong model and rig, with climb loop, corner turn, slide and stunned animations, plus a single grab pose.

### Problems / questions

- _[fill in anything that broke or felt wrong while playing]_

---

## Dec 5–8: after the progress review

After the progress review I worked on:
- **Helicopters** replaced the planned planes. Each one flies in beside the side Kong is on, lights up a 2×4 area of the wall for 1 second, then sprays and leaves. Water washes Kong 8 m down the wall (with splash, camera shake and "SPLASH!" text); CO₂ freezes him for 2 s.
- **Empire State Building:** a 5-storey base Kong starts on, a shaft with vertical piers between the window columns, stepped setbacks with a lit crown, the mooring mast and the antenna. It's now about 210 m tall.
- **City:** procedural Manhattan blocks with streets, sidewalks and buildings with lit windows, kept well below the Empire State Building, plus dusk haze.
- **Fire:** particle flames, smoke and embers on all four walls, a glowing burnt zone and flickering light, replacing the orange box.
- **Kong:** a gorilla-proportioned placeholder (big back and shoulders, long arms) that swaps arms on every step.

## Dec 14: final features

- **Three person types with rewards:** Child (+25 health), Firefighter (10 s spray shield), Spotter (fire stalls 6 s). Each is labelled in the world and on the HELP arrows.
- **Difficulty rises with height:** fire speed, time between helicopters, how long people can hold on, and how often new people appear.
- **Title screen** with how to play, and an **end screen** with height, rescues by type, people lost, time, score and best score.
- **Sound:** fire roar that gets louder as the flames get closer, helicopter rotors, spray warning, splash, CO₂ hiss, rescue chime, falling scream, shield clang, win and lose stings.
- README and presentation notes.
- **City:** taller (midtown up to 90 m, skyscrapers to 160 m), denser streets out to 450 m, and a skyline ring out to about 1.1 km so there's no empty edge.
- **Empire State Building, closer to the real one:** the shaft is twice as wide (20 m, 8 window columns per side), so it's no longer too slender. It has light limestone piers between continuous dark window bands, a 42 m wide base with the lit 34th Street entrance, two stepped setbacks, a lit octagonal Art Deco crown with ribs, a finned mooring mast with a dome, and a 40 m antenna. It's about 280 m tall, still the tallest building in the city. Kong and the camera scale with the wider climbing cells.

## Dec 14 (afternoon): playtest fixes

- **Too easy to lose, so it's more forgiving now:**
  - Kong has 150 health instead of 100.
  - Each person who falls costs 6 health instead of 15, and a water hit costs 5 instead of 10.
  - Touching the fire burns Kong over time instead of ending the game at once.
  - The fire starts lower and rises more slowly, and its speed-up near the top is smaller.
  - People hold on longer, and helicopters come less often and give more warning.
  - All of these are on the Tuning node, including a switch to bring back instant death in the fire.
- **Falling people:** someone drops from above down one column. Before they drop, a flashing red strip marks the column, a banner says "SOMEONE IS FALLING", and an arrow points to them if they're off screen. If Kong catches them, he gets that person type's reward.
- **Kong redesign:**
  - a sagittal crest, brow ridge, muzzle and glowing eyes
  - a huge trapezius hump and wide lats in lighter, greyer back fur, so his silhouette reads from behind
  - thick forearms, gripping hands with fingers, and braced feet
  - a noise-based fur texture with a bumpy normal map
  - slow breathing, and every few seconds he glances back over his shoulder at the camera

## Dec 14 (evening): voices, Kong, rooftop boss

- **Cries for help:** synthesized "Help!" voices (child, woman, man) that come from each trapped person's position and get more frequent as their time runs out. Falling people scream. You can replace any `help_*.wav` with real recordings of the same name.
- **Kong no longer looks like a beetle:**
  - his head is now clearly above the shoulders, with a tall pointed crest
  - the torso is a V (broad shoulders, narrow waist) instead of a round dome
  - his arms reach more vertically, and fur tufts break up the smooth outline
  - the silver saddle is smaller and lower on the back
- **Rooftop boss (Easter egg, a tribute to the King Kong films):**
  - Reaching the top fades to the 102nd-floor observatory, enlarged for the fight, where the heroine is locked in a cage.
  - Professor Isaac throws serum flasks and tries to inject himself at his console. Hitting him stops the injection; if the SERUM bar fills, he mutates into Cyborg Isaac.
  - Kong walks the deck and fights with his fists, a steel girder or a fire extinguisher.
  - Winning frees the heroine, and Kong beats his chest.
  - New boss sounds: laugh, roar, hits, breaking glass, mutation.

## Dec 14 (late): boss polish

- **Cries for help are shouted now:** the voices are higher, strained and overdriven, with a long "HEEEELP!" variant and screams when people panic. They're louder, carry farther around the building, and come more often.
- **A recognizable Professor Isaac:**
  - **The professor:** white lab coat with lapels and pens in the breast pocket, tweed vest, red bow tie, round glasses, a bald head with wild white hair, bushy eyebrows, mustache and goatee, and a clipboard.
  - **Mutant Isaac** keeps the same head, glasses and bow tie on a hulking green body with glowing veins, a mechanical claw arm, torn coat tails and a serum tank on his back.
- **Bigger arena:** the deck radius went from 16 m to 26 m, with more windows, viewers, lights and weapon pickups. The camera sits a bit higher and farther back.
- **Pre-fight cutscene:**
  - letterbox bars and subtitles, with Isaac's voice as gibberish syllables
  - an establishing shot, then Isaac's taunt, a shot of the caged heroine, the syringe, the injection and mutation, and "NOW... FIGHT ME, KONG!"
  - Space skips it
- **The fight is against Mutant Isaac.** His console now gives booster doses (heal and rage) instead of the mutation.

## Dec 14 (night): voices, chimp Kong, heroine, controls

- **"Help!" cries:**
  - The synthesized voices are rebuilt to clearly say the word: breath on the "h", a shouted "e", an "l" glide, and a "p" closure with a burst.
  - New `tools/Record Help Voices.bat` records real spoken "Help!" cries with Windows' built-in text-to-speech voices (male, female and child) and saves them over the synthesized ones.
- **Kong as a chimpanzee:** a lean body, very long arms, **big round ears**, a pale bare face with a heavy brow, a protruding muzzle and lips, deep-set eyes, near-black shaggy hair, long pale hands, and hand-like feet with an opposable big toe. No more gorilla crest.
- **Heroine:** her own script (`heroine.gd`). She's a 1930s screen star in a white satin floor-length gown with a silver sash, a platinum-blonde wavy bob, red lips, arched brows, long white opera gloves, a pearl necklace and earrings, and silver heels. While trapped she rattles the bars and covers her face in fear; once freed she waves and hops.
- **Controls:**
  - **Space** jumps. While climbing it leaps two floors up the wall; on the rooftop it's a jump that dodges flasks and Isaac's charge.
  - **E** attacks.

## Dec 14 (late night): silverback Kong, real height

- **Kong is a silverback gorilla** (replacing the chimp):
  - a massive barrel chest, enormous shoulders and a muscle hump behind a low head with a tall crest
  - black skin on the face, hands and feet, with a broad flat nose and deep-set eyes
  - arms only a little longer than the legs but very thick, and short sturdy legs
  - the silver saddle across the lower back
  - fur tufts now lie back and down instead of sticking up
  - on the rooftop he leans forward onto his knuckles
- **The Empire State Building is now its real height:**
  - a 25 m base
  - a climbable shaft to about 320 m (118 floors of 2.5 m, like the real 86th floor)
  - setbacks and the lit crown up to the 102nd-floor observatory at about 373 m
  - the mast, and an antenna tip at about 450 m (the real one is 443 m)
  - The HUD and end screen now show height above the street.
- **The boss-scene observatory sits at the real 102nd-floor height** and is much taller: 10 m glass walls with a transom, a stone header and a ceiling ring around the edge, taller brass elevator doors, and the mast rising 18 m above the deck.

## Dec 14 (final round)

- **Kong's head** is 45% bigger, with large glowing amber eyes, pupils and a catchlight, so his face reads on screen.
- **Opening cutscene:**
  - Professor Isaac flies in by black helicopter, leans out of the door and says "Kong! I'll be waiting for you on the rooftop!"
  - Kong roars back, and the helicopter climbs away to the roof.
  - It uses letterbox bars and subtitles. Space skips it, and restarting skips it too.
- **Water-bomber planes:** pairs of yellow firefighting planes sweep across Kong's side on two different bands. A flashing blue "WATER BOMBER!" band marks each path first, and a hit washes Kong down the wall.
- **Rooftop combat:**
  - **Explosives:** dynamite pickups on the deck. An orange circle on the floor shows where the next one will land, and F throws it. The explosion damages and staggers Isaac and interrupts his booster.
  - **Dash:** double-tap E. A yellow path flashes on the deck, then Kong charges to its end, hitting Isaac if he's there.
- New sounds: explosion, whoosh, plane engine.

## Dec 14 (last fixes)

- **Accidental restarts fixed:** R sits between E (attack) and F (throw), so one brush of it restarted the game mid-fight. During play you now have to **hold R for 1.5 s**, with a "Keep holding R to restart" bar. On the end screen a single tap still works.
- **Victory cutscene:**
  - Kong walks to the cage, rips the door off, and lifts the heroine onto his left shoulder ("Kong has rescued the heroine!").
  - He climbs the mast to the very top of the building, stands on the summit and beats his chest while she waves.
  - Three 1930s biplanes circle the summit as a tribute to the original film, and the camera slowly orbits.
  - Space skips it, and the end screen follows.

- **Health potions** in the rooftop fight: a glowing pink bottle appears at a random spot on the deck about every 14 s (two at most). Walk into it for +30 health. It blinks and disappears after 18 s if you leave it.
- **Health bar over Kong's head**, with "KONG 120 / 150". It's green, then yellow, then red, pulses when low, always faces the camera, and is hidden during cutscenes.
- **Explosives are stronger:** 55 damage instead of 28, with a slightly bigger blast (5 m).

## Dec 14: art direction, a dark realistic disaster night

One consistent look for the whole game:
- **Sky and light:** a night sky shader with stars, a moon with a halo and an orange glow on the horizon from the fires. Cold blue moonlight casts shadows, against the warm fire light.
- **Atmosphere:** volumetric smoke in the air, lit by the flames and by searchlights, plus darker distance haze.
- **Grading:** ACES tone mapping, strong bloom on lights, more contrast, slightly muted colours and a vignette.
- **Fire:** brighter, flickering fire light with longer reach, and thick dark smoke plumes that glow orange where they leave the flames. Falling ash and drifting embers fill the air around the camera.
- **City:** dark facades with glowing windows (warm, with a few cold fluorescent offices), and orange sodium streetlights along every block.
- **Street:** fire trucks and police cars at the base of the tower, with red, white and blue lights flashing.
- **Searchlights:** the helicopters keep a searchlight on Kong, with a visible beam in the smoke. The water bombers and Isaac's helicopter have bright lights too.
- **Kong:** a soft cool rim light from behind keeps his black fur readable in the dark.
- Everything is adjustable in the **Night look** group on the Tuning node. Turn off Volumetric Smoke if the frame rate drops.
- **Brightness pass,** because the first night version was too dark to read the climb:
  - exposure up to 1.7, moonlight up to 1.0, ambient light doubled
  - softer vignette and less contrast
  - **the Empire State Building is floodlit** like the real one at night: warm spotlights at its base aimed up each face, plus a gentle glow on the limestone and piers
  - Kong's fur is lighter, and a stronger light from the camera side lights him and the wall around him
  - New Tuning values: **Facade Floodlight** and **Kong Light**.
- **Fire pressure:**
  - The fire now chases Kong. Beyond 6 floors ahead, it gains 0.6 extra floors per second for every extra floor of lead. Even at full climbing speed it stays about 15 floors (37 m) behind, and closes in as soon as he stops.
  - Within 5 floors above the flames, Kong feels the heat: he loses health (up to 10 per second right at the edge), climbs up to 50% slower, his fur glows orange, and "TOO HOT! CLIMB!" appears.
- **Kong's face:**
  - small, deep-set amber eyes in dark sockets under the brow, with a faint glint instead of a glow
  - a broad flat nose with flared nostrils, cheek pads, a wide muzzle, a mouth line and a heavy lower lip
  - the head is slightly less oversized (1.3×)
- **Climbing pose:** his hands reach forward onto the wall and his legs swing forward so his feet brace against the building, on the tower and on the mast in the victory cutscene.
- The facade floodlighting is toned down, because the piers were overexposed.
