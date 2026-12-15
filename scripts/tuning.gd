class_name Tuning
extends Node
## Every tuning number in the game lives here.
## Select the "Tuning" node in main.tscn and change values in the Inspector, no code needed.
## Add the pressures one at a time: turn rescues off and check the fire alone is fun first.

@export_group("Building")
@export var columns_per_side: int = 8
@export var rows: int = 118 ## climbable floors (2.5 m each): shaft top at ~320 m like the real 86th floor
@export var cell_size: float = 2.5 ## meters between grid cells
@export var podium_height: float = 25.0 ## the wide 5-storey base (~25 m, as on the real building); Kong starts on its roof
@export var podium_width: float = 42.0

@export_group("City")
@export var city_enabled: bool = true
@export var city_seed: int = 7 ## change for a different skyline
@export var city_radius: float = 450.0 ## streets with sidewalks out to here
@export var skyline_radius: float = 1100.0 ## simpler distant blocks out to here (the horizon)
@export var city_block_size: float = 30.0
@export var city_street_width: float = 10.0
@export var city_max_height: float = 90.0 ## typical tall building in midtown
@export_range(0.0, 1.0) var city_tower_chance: float = 0.12 ## share of lots that get a skyscraper
@export var city_tower_max_height: float = 160.0 ## keep below the ESB (about 450 m to the antenna tip) so it stays the tallest
@export var fog_density: float = 0.003 ## distance haze; lower = see farther

@export_group("Night look")
@export var exposure: float = 1.7 ## overall brightness
@export var moon_energy: float = 1.0 ## cold moonlight
@export var volumetric_smoke: bool = true ## smoke in the air lit by fire and searchlights (turn off if slow)
@export var ash_particles: bool = true ## falling ash and drifting embers around the camera
@export var vignette_strength: float = 0.3
@export var facade_floodlight: float = 0.12 ## the Empire State Building glows as if floodlit (0 = off)
@export var kong_light: float = 3.5 ## light on Kong and the wall around him, from the camera side
@export var emergency_vehicles: bool = true ## fire trucks and police cars with flashing lights at the base

@export_group("Fire look")
@export var flame_amount: int = 350 ## particles per side
@export var smoke_amount: int = 120
@export var ember_amount: int = 70

@export_group("Kong")
@export var max_health: int = 150
@export var move_time: float = 0.18 ## seconds to climb one cell
@export var corner_time_scale: float = 1.6 ## corners take this many times longer than a normal step
@export var leap_rows: int = 4 ## Space while climbing: leap up this many floors (10 m)
@export var leap_cooldown: float = 0.8
@export var jump_velocity: float = 17.0 ## Space on the rooftop: launch speed (about 6 m high)
@export var jump_gravity: float = 24.0 ## lower = floatier, longer jumps

@export_group("Fire")
@export var fire_enabled: bool = true
@export var fire_start_row: float = -6.0 ## starts below ground so the player gets a head start
@export var fire_rows_per_second: float = 0.2
@export var fire_acceleration: float = 0.0015 ## added to the speed every second
@export var fire_catch_up_gap: float = 6.0 ## floors: if Kong gets further ahead than this, the fire races up after him
@export var fire_catch_up_strength: float = 0.6 ## extra floors per second for every floor beyond the gap (higher = fire keeps closer)
@export var heat_rows: float = 5.0 ## within this many floors above the flames, Kong feels the heat
@export var heat_damage_per_second: float = 10.0 ## at the edge of the flames (less further away)
@export_range(0.0, 0.9) var heat_slowdown: float = 0.5 ## climbing gets up to this much slower in the heat
@export var fire_instant_death: bool = false ## true = touching the fire ends the game at once
@export var burn_damage_per_second: float = 30.0 ## when not instant: health lost per second while in the flames

@export_group("Rescues")
@export var rescues_enabled: bool = true
@export var max_trapped: int = 3
@export var first_spawn_delay: float = 2.0
@export var spawn_interval: float = 6.0
@export var fall_time: float = 22.0 ## seconds before a trapped person falls
@export var spawn_rows_above_min: int = 2
@export var spawn_rows_above_max: int = 8
@export var fall_damage: int = 6 ## health Kong loses when someone falls (was 15: too punishing)
@export var rescue_heal: int = 8 ## small heal for every rescue, on top of the type reward

@export_group("Person types and rewards")
@export var child_weight: float = 0.45 ## how often each type appears (relative)
@export var firefighter_weight: float = 0.3
@export var spotter_weight: float = 0.25
@export var child_heal: int = 35 ## CHILD: restores this much health
@export var shield_time: float = 10.0 ## FIREFIGHTER: sprays can't touch Kong for this long
@export var fire_stall_time: float = 6.0 ## SPOTTER: the fire stops rising for this long

@export_group("Opening and water bombers")
@export var kong_health_bar: bool = true ## health bar and number above Kong's head
@export var opening_enabled: bool = true ## Isaac's helicopter cutscene before the climb (skipped on restart)
@export var bombers_enabled: bool = true ## pairs of water-bomber planes during the climb
@export var first_bomber_delay: float = 30.0
@export var bomber_interval: float = 26.0 ## time between pairs of planes near the bottom
@export var bomber_interval_at_top: float = 16.0
@export var bomber_warning_time: float = 2.2 ## the blue band flashes this long before the spray
@export var bomber_band_rows: int = 3 ## height of each sprayed band
@export var bomber_second_offset: int = 4 ## the second plane's band is this many floors from the first
@export var bomber_speed: float = 45.0
@export var bomber_distance: float = 9.0 ## how far off the wall the planes fly

@export_group("Falling people")
@export var fallers_enabled: bool = true
@export var first_faller_delay: float = 20.0
@export var faller_interval: float = 14.0 ## time between falling people near the bottom
@export var faller_interval_at_top: float = 9.0
@export var faller_warning_time: float = 2.5 ## warning on screen before they drop
@export var faller_rows_above: int = 12 ## how far above Kong they start falling
@export var faller_max_columns_away: int = 3 ## how far sideways from Kong they can be
@export var faller_fall_speed: float = 9.0 ## rows per second
@export var faller_miss_damage: int = 0 ## health lost if Kong doesn't catch them (0 = no penalty)

@export_group("Difficulty (rises with height)")
@export var fire_speedup_at_top: float = 0.4 ## 1.0 = fire rises twice as fast when Kong is near the top
@export var spray_interval_at_top: float = 3.5 ## gap between helicopters near the top (bottom uses spray_interval)
@export var fall_time_at_top: float = 14.0 ## trapped people hold on for less time up high
@export var spawn_interval_at_top: float = 4.0

@export_group("Rooftop boss (Easter egg)")
@export var boss_enabled: bool = true ## reaching the top starts the boss fight instead of ending the game
@export var start_at_boss: bool = false ## for testing and demos: skip the climb, start on the rooftop
@export var boss_min_health: int = 90 ## Kong catches his breath: health is topped up to at least this
@export var deck_radius: float = 26.0 ## the observatory, enlarged for the fight (the real one is much smaller)
@export var observatory_wall_height: float = 10.0 ## height of the glass walls around the deck
@export var kong_walk_speed: float = 8.5
@export var boss_camera_distance: float = 12.0
@export var boss_camera_height: float = 7.5
@export var isaac_hp: float = 100.0 ## before the serum (only seen in the cutscene)
@export var cyborg_hp: float = 200.0 ## Mutant Isaac's health (he mutates in the cutscene)
@export var isaac_speed: float = 4.0
@export var serum_attempt_interval: float = 12.0 ## how often he runs to his console for a booster dose
@export var serum_inject_time: float = 5.0 ## seconds at the console to fill the booster bar (hit him to stop it)
@export var booster_heal: float = 50.0 ## health he gets back if a booster dose finishes
@export var enrage_time: float = 8.0 ## after a booster he moves and throws faster for this long
@export var flask_interval: float = 2.8
@export var flask_interval_cyborg: float = 1.7
@export var flask_radius: float = 1.8
@export var flask_damage: int = 10
@export var charge_interval: float = 6.0 ## cyborg only
@export var charge_damage: int = 16
@export var fist_damage: float = 8.0
@export var girder_damage: float = 18.0
@export var girder_uses: int = 5
@export var extinguisher_damage: float = 4.0
@export var extinguisher_stun: float = 2.0 ## a tribute to the CO2 helicopters
@export var extinguisher_uses: int = 4
@export var extinguisher_range: float = 9.0
@export var bomb_damage: float = 55.0 ## explosives: F throws one at the marker on the ground (was 28)
@export var bomb_radius: float = 5.0
@export var bomb_throw_distance: float = 11.0
@export var bombs_per_pickup: int = 2
@export var max_bombs: int = 4
@export var dash_damage: float = 30.0 ## double-tap E: dash along the path shown on the ground
@export var dash_length: float = 13.0
@export var dash_hit_radius: float = 3.2 ## hits Isaac if he's this close to the end of the dash
@export var dash_tap_window: float = 0.3 ## seconds between the two E presses
@export var dash_cooldown: float = 1.5
@export var potion_interval: float = 14.0 ## about how often a health potion appears in the fight
@export var potion_heal: int = 30
@export var max_potions: int = 2 ## on the deck at once
@export var potion_lifetime: float = 18.0 ## seconds before an untouched potion disappears
@export var weapon_respawn_time: float = 12.0
@export var boss_bonus: int = 2000

@export_group("Score")
@export var points_per_row: int = 10
@export var points_child: int = 100
@export var points_firefighter: int = 150
@export var points_spotter: int = 150
@export var win_bonus: int = 1000
@export var lost_penalty: int = 50

@export_group("Helicopter sprays")
@export var sprays_enabled: bool = true
@export var first_spray_delay: float = 12.0
@export var spray_interval: float = 7.0 ## pause after one helicopter leaves before the next comes
@export_range(0.0, 1.0) var co2_chance: float = 0.35 ## the rest are water
@export var heli_arrive_time: float = 2.5
@export var heli_distance: float = 12.0 ## how far off the wall it hovers
@export var heli_height_above_kong: float = 5.0
@export var spray_warning_time: float = 1.4 ## time to dodge after the area lights up
@export var spray_duration: float = 1.2
@export var spray_zone_columns: int = 2
@export var spray_zone_rows: int = 4
@export var water_slide_rows: int = 3 ## how far a water hit pushes Kong down
@export var water_slide_time: float = 0.8
@export var water_can_push_into_fire: bool = false ## if false, the slide stops just above the flames
@export var water_damage: int = 5
@export var co2_stun_time: float = 1.5

@export_group("Camera")
@export var camera_distance: float = 16.0
@export var camera_height_offset: float = 4.0
@export var camera_look_up: float = 1.0
@export var camera_turn_speed: float = 4.0 ## how fast the angle blends to the next side
@export var camera_follow_speed: float = 6.0
