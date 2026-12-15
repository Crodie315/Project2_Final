# Presentation notes: Burning Empire State Building

Not part of the submission; this is for Tuesday. Aim for about 5–7 minutes.

## 1. Pitch (30 s)
King Kong climbs a burning Empire State Building. The fire rises from below, people are trapped on all four sides, and firefighting helicopters spray water and CO₂ that hit Kong too. Get to the top and save who you can.

## 2. Play it live (2–3 min)
Show these, in this order:
1. **The title screen**: the rules in one screen.
1b. **The opening cutscene**: Isaac's helicopter taunt. Let it play once.
2. **Climbing and going around a corner**: the camera blends to the new side.
3. **Following a HELP arrow** to someone on another side, and saving them. Say what their reward is.
4. **A helicopter**: point at the lit-up area, then climb out of it. If you get hit by water, show the slide.
5. **Getting higher**: it speeds up.
6. **The rooftop Easter egg**: the boss fight against Professor Isaac (time it, or turn on *Start At Boss* to jump straight there). Let the cutscene play once (Isaac's taunt and mutation), then show a weapon pickup, jumping over a charge (Space), a dash (E E), throwing explosives (F), and interrupting a booster dose.
7. **The victory cutscene**: Kong carries the heroine to the top and beats his chest, with the biplanes.
8. **The end screen and score.**

Backup plan: have the recording open in case something breaks live.

## 3. How it works: the part to explain (1–2 min)
**The climbing is a 2D grid wrapped around a box. There's no physics.**
- Kong's position is just three numbers: side (0–3), column, row.
- Moving is changing a number. A **corner** is stepping right from the last column of one side onto column 0 of the next side.
- Everything else uses the same numbers. The fire is a row number that goes up; a helicopter hit checks "is Kong's cell inside the sprayed area?"; a rescue is "Kong's cell = the person's cell".
- The camera's angle comes from the side, so at a corner it blends 90° to the next side, and its height follows the row.

If Isaac asks about other parts:
- **HELP arrows:** `unproject_position` turns the person's 3D position into a screen point. If they're off-screen or behind the camera, the arrow is pinned to the screen edge, pointing their way.
- **Tuning:** every number is on one Tuning node in the Inspector. I added the pressures one at a time (fire, then rescues, then sprays) and tuned each.
- **Difficulty:** one value, `progress` = Kong's row ÷ the number of rows, blends every setting from its "bottom" value to its "top" value.

## 4. Maya side (30 s)
- The pipeline test: a box skinned to 3 joints with 2 clips, exported Maya → FBX → Godot. _[Say what you found: did several clips in one FBX come in as separate animations?]_
- _[Show your Maya Kong / helicopter / building, however far along they are.]_

## 5. What I learned / what's next (30 s)
_[Pick one or two from the README's "What I learned", in your own words.]_
Next: swap in the rigged Maya Kong and his animation clips, and add a grab animation.
