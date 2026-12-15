# Burning Empire State Building

**Research Project 2 — Proposal**
Yifan Wang · Software: Autodesk Maya (art, rigging, animation) → Godot (game)

---

## 1. The project in one sentence

A third-person game in Godot where King Kong climbs a burning Empire State Building, staying ahead of fire that rises from below and rescuing trapped people, while firefighting planes spray water and CO₂ that hit him too. Kong, the building, the people and the planes are modeled and animated in Maya.

## 2. Why this one

I'm a beginner in animation, and this game depends on a full creature move set: climbing, turning corners, grabbing a person, sliding down after a water hit, and a stunned state. Afterward I'll be able to animate a character's moves in Maya and connect them to gameplay in a game engine. I'll also learn things I've never built before:

- a third-person camera that orbits a building as the character moves around it
- gameplay that runs on pressure and timers
- on-screen prompts that guide the player to targets they can't see

## 3. What I'll show

A playable game, played live in class, plus the Maya scenes for Kong's rig and animations.

**How it plays**

- **Rising fire.** Fire climbs the tower from below, so Kong has to keep moving up.
- **Rescues.** Trapped people are spread across all four sides of the building, and cries for help appear as on-screen prompts that point toward them. Each type of person gives a different reward:
  - *Child* restores health
  - *Firefighter* gives a short shield against sprays
  - *Spotter* briefly shows every trapped person
- **Failure costs.** If a trapped person falls before Kong reaches them, Kong loses health.
- **Aircraft sprays.** A warning appears on the wall before each spray lands.
  - **Water:** Kong slides down a set distance and loses health.
  - **CO₂:** Kong is stunned for 2 seconds.
- **Ending.** Reaching the top wins. When health hits zero, Kong falls and the run ends with a score of people saved and height reached.

## 4. The three weeks

| Date | What works |
|---|---|
| **Dec 1** | A blocked-out four-sided tower. A placeholder Kong climbs a grid that wraps all four sides, including corners, with an orbiting camera. A rising fire line forces him up. Trapped people have fall timers, and "Help!" prompts point to people off-screen. |
| **Dec 8** | Planes make spray runs with on-wall warnings. Water slides Kong down and costs health; CO₂ stuns him for 2 s. Rescues and fall penalties work, with three person types and rewards. The real Kong model and rig are in, with climb, slide and stunned animations. |
| **Dec 14** | Difficulty rises with height: the fire gets faster and planes spray more often. Win and lose conditions, final models, fire and spray effects, sound, a title screen, and the README and recording. |

## 5. The smallest version that still counts

If animation or effects run long, Kong snaps between grid positions using simple poses, there's only one person type, and the effects are basic particles. The core loop still works: stay ahead of the fire, follow the cries, dodge the sprays, and save people before they fall. That's what I'd show on Dec 15.

## 6. The riskiest part

**Balancing three pressures at once:** the rising fire, the rescue timers and the sprays. Too much and the player can't cope; too little and there's no tension.

Close behind it is **readability around four sides**: the player has to understand where a cry is coming from, and the camera has to follow Kong around corners without getting lost. I'll build the prompts and the corner camera in week one so I have time left to tune difficulty.

---

## Links

- [Progress log](PROGRESS.md)

