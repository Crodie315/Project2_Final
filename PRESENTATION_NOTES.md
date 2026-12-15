# Presentation notes: Burning Empire State Building

Not part of the submission; this is for Tuesday's showcase. You have **7–8 minutes**. Share one window: the Godot game.

Before class:
- Open the project in Godot and run it once, so nothing is importing when you start.
- Keep the gameplay video (https://youtu.be/eUBy87-Z-zU) open in a browser tab as a backup.
- On a second run you can turn on **Start At Boss** on the Tuning node to jump straight to the rooftop.

## 1. Pitch and where I started (45 s) — *the reach (35 pts)*
- King Kong climbs a burning Empire State Building. The fire chases him up, people are trapped on all four sides, and firefighting aircraft spray water and CO₂ that hit Kong too. At the top he fights Professor Isaac.
- Where I started: a beginner in animation; I'd never built a third-person camera, timer-driven gameplay, or a Maya → engine pipeline. Today it's a full game: climb, rescues, aircraft, a boss fight and three cutscenes.

## 2. Play it live (3–3½ min) — *you verified it (15 pts)*
1. **Title screen and opening cutscene:** Isaac's helicopter taunt (let it play once).
2. **Climbing and a corner:** the camera blends to the next side.
3. **The fire chasing Kong:** stop for a moment and let it catch up. Point out the heat zone: health drops, climbing slows, "TOO HOT!".
4. **A HELP arrow:** follow it to someone on another side and save them. Say what that type gives.
5. **Aircraft:** a helicopter lights an area, then climb out of it (or show the water slide). Water-bomber planes' blue bands if they come.
6. **Rooftop boss:** pre-fight cutscene, then a weapon, a dash (E E), an explosive (F), a potion, and interrupting a booster.
7. **Victory cutscene:** Kong carries the heroine up the mast and beats his chest with the biplanes. Then the end screen and score.

Backup: if anything breaks live, switch to the video.

## 3. How it works — the part to explain (1½ min)
**The climbing is a 2D grid wrapped around a box. There's no physics.**
- Kong's position is three numbers: side (0–3), column, row. Moving changes a number; a corner is stepping from the last column of one side to column 0 of the next.
- Everything uses the same numbers: the fire is a row that rises; a spray hit is "is Kong's cell in the sprayed area?"; a rescue is "Kong's cell = the person's cell".
- The camera angle comes from the side, so at a corner it blends 90° to the next one, and its height follows the row.

If Isaac asks about other parts:
- **The fire chase:** it climbs at a base speed, plus extra speed for every floor Kong is ahead beyond 6. So a fast climber can't leave it behind, and it closes in when he stops.
- **HELP arrows:** `unproject_position` turns a person's 3D position into a screen point; if it's off-screen or behind the camera, the arrow is pinned to the edge pointing their way.
- **Tuning:** every number is on one Tuning node in the Inspector. I added the pressures one at a time and tuned each.
- **Difficulty:** `progress` = Kong's row ÷ number of rows blends settings from their bottom value to their top value.

## 4. What changed from the proposal, and why (1 min) — *25 pts*
- **Planes → helicopters** (they can hover and aim); water-bomber planes came back later as a wider attack.
- **The Spotter stalls the fire** instead of revealing everyone, because the HELP arrows already show everyone.
- **The fire chases Kong** instead of rising at a fixed speed: a fast climber left it hundreds of metres behind.
- **Added a rooftop boss fight** and cutscenes as a tribute to the films.
- **Kong and the world are built in code, not Maya models.** Building placeholders in code let me change the design in seconds while playtesting. The Maya side is the pipeline test (`maya_tools/pipeline_test.py`), the route the real Kong will take. _[If you ran it, say what you found: did the two clips come in as separate animations?]_

## 5. What I learned and what's next (45 s)
_[Pick one or two from the README's "What I learned", in your own words.]_
Next: model and rig Kong in Maya with real climb, grab and slide animations, and swap him in.
