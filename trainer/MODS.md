# Using the Trainer's mods in game

Turn mods on in the Trainer's **Mods** tab and press **Play** (or **Install / update enabled**). Larp's own keys stay as
they are: **F10** settings menu, **F9** FPS counter, **F7** first / third person.

| Mod | Keyboard | Controller |
|---|---|---|
| ViceMenu (the trainer) | F4 | RB + D-pad Right (PlayStation: R1 + Right) |
| Vice Living: phone | Up arrow | D-pad Up |
| Vice Living: use things in the world | E (hold for the second action) | D-pad Right |
| Persistent Cars | F2 | none (keyboard only) |
| Weather and seasons | F12 | hold RB + D-pad Left |
| Simple Camera | F1 | LB + D-pad Right (the Trainer's build; the mod's own is RB, which ViceMenu has) |
| Leonida Undead (Zombie mode) | F4 | none listed (keyboard) |

## Story mode's own mods (SqueeGTA VI launcher, Mods tab)

Modded cars and real logos (Cars tab; the logos go on every vehicle left on Default), Wheelies (Twelve O'Clock), Custom radio (kunaiss: links, your own songs, Spotify), Dashboard
(Valenza.dev), Emotes (VI Emotes), Homestead (seven), Extended shops (iMex6K), Better GPS (Alexr03), Real Florida (ZBGC), Knee Down
(mrbobmac: a rider's view on motorcycles in first person, F7; download its zip yourself first) and, on the Controls tab, Truekeys (FiveNine), each off until you switch it on. Off is the
normal game again. The game's archives are not changed, and your saves are copied to `launcher\save-backups` before each
session with a mod on (the newest five are kept). Wheelies: left stick back with the gas (Ctrl + W); F12, or D-pad down
then L1, for its settings; D-pad right then L1 calls the crew. These are not in the Trainer or Wasteland.

## ViceMenu (always on with the Trainer)

The trainer menu. **F4** or **RB + D-pad Right** opens it. The D-pad (or arrows) moves and changes options, **A**
selects, **B** goes back (PlayStation: Cross, Circle).

- Player: heal, wanted level, freeze, change character, save looks, weapons and loadouts.
- Vehicles: repair, wash, boost, flip, fix tyres, doors, lights, sirens, fly, auto-drive; paint and parts; save a car in
  Garage and recall it later.
- Spawn: vehicles, people, animals, bodyguards, objects (search, recent, favourites); move and save prop sets.
- Travel and time: waypoint, saved positions, no-clip; hour, time presets, weather.
- **Lua mods > Squeegeeta**: spawn ahead, pit stop (repair and wash), road book (saved spots: stop before jumping;
  Undo reverses the last jump), 0-60 timer, drive recording (switch it off to save `last-drive.csv`).
- The Trainer tab's startup settings apply at Play. Spawned things stay after the menu closes; passing a mission from
  the Story page changes your progress (use a spare trainer save).

## Vice Living

Homes, garages, businesses, cars, clothes and pets, bought from the game's phone.

- **Phone:** D-pad Up / Up arrow. The seven Vice Living apps are on the phone's **last home page**. In an app: D-pad or
  arrows to move, **A** / **Enter** to choose, **B** / **R** to go back.
  - Real Estate (homes and about 140 garages: buy, fixer-uppers, rent out, sell), Cars (buy and have it delivered, bring
    or sell your vehicles, insurance, Mod Shop), Furniture, Rearrange House (a Sims-style camera over your home),
    Businesses (daily income, upgrades, restock runs, prices, manager), Boutique (every piece of clothing), Pets.
- **In the world:** look at something and a prompt appears. **E** or **D-pad Right** uses it; **hold** for the second
  action. Your home's doors open for you; fridge, cooker, shower, gym, mirror, wardrobes with saved outfits, a bed to
  wake up in. Garage doors open as you drive up: drive in and press E to park, E on foot takes a car out. At your
  businesses, E at a door locks or opens it; hold E for a delivery shift.
- Cars you buy are kept by Vice Living itself, in its own Cars app: bring one to you from there. Persistent Cars is a
  separate mod and not needed for it.
- About 40 seconds after the game starts, Vice Living checks its own setup and says on screen if anything is missing.
- If an app stays dark: your antivirus may have stopped `ViceLivingPhone.exe` (Check my PC > Antivirus exceptions), or
  WebView2 is missing (the Trainer offers it at setup).

## Persistent Cars

Keep up to 12 cars and bikes; each comes back to its own parking slot at your safehouse every time you load.

1. Park your cars at the safehouse, stand among them, press **F2** and choose **Set parking slots here**.
2. Sit in each car you want and press **F2** > **Keep this car**.

In the menu: Up / Down moves, Left / Right switches between the CARS and MY CARS cards, Enter chooses. Don't store the
same car in two garages (Vice Living's garages included). Keys can be changed in `PersistentCars\PersistentCars.ini`.

## Weather and seasons

Dynamic weather and seasons with their own menu: **F12**, or hold **RB** and press **D-pad Left**. A new weather choice
comes in with the next weather change; a new season arrives overnight or behind a loading screen. The menu also has
themes, a clock and when seasons change. PlayStation pads may not open it on every setup; the keyboard always works.

**Before you turn it on:** Trainer tab > World > turn off **Keep this weather** (the Trainer won't start with both).

## Simple Camera

A free camera for screenshots and video. **F1** or **LB + D-pad Right** opens its menu.

- Fly with W A S D (left stick), roll with Q / E (LB / RB), zoom with + / - (D-pad Up / Down), **F** freezes the world.
- Camera sequences: K adds a keyframe, P plays or pauses, O stops, N jumps to the next keyframe.
- While the menu is open, the D-pad, A, B and the arrows don't reach the game.

## Leonida Undead (Zombie mode)

Waves of zombies in a zone you hold; every kill pays, spend it in the shop or the mystery box.

- Turn **Zombie mode** on in the Mods tab: it runs as its own session with its own save copy and pauses the other mods
  and ViceMenu (both use F4). Turn it off to get your trainer character and mods back.
- In game: **F4** opens its menu. Type a nickname the first time, pick a zone in **Map**, then **Start**. Up / Down
  moves, Enter or Right confirms. In solo play the menu and the box pause the zombies.
- Co-op (up to 4): F4 > Lobby settings > Create lobby gives an invite code; friends use Join lobby. It needs UDP port
  27420 open (UPnP, or open it in your router).

## Wasteland (our own launcher)

Wasteland has its own launcher, **SqueeGTA VI Wasteland** (trainer\Wasteland.ps1; its first run puts the shortcut on
the desktop beside the Trainer's). It uses the Trainer's mods and data, on its own copy of your save and with its own
settings. The Trainer itself no longer has Zombie mode or Wasteland.

- **Its tabs:** Wasteland (it opens on it; the start button is called Wasteland), Mods, Trainer, Engine. **Wasteland:** zombies at once, toughness, voices,
  calm and horde lengths, supply crates, time (dusk held or the clock running), weather (rotate, heavy fog, lighter
  gloom), dog, starting kit, stats start over for the next launch. **Mods:** the ones to use in Wasteland (as the Trainer's Mods tab).
  New features get their settings here.
- **Its Trainer tab** is the Trainer's (F4 ViceMenu works in Wasteland: spawn vehicles, weapons, props), with the
  mode's own settings at the end: where a session starts (where the save left you, or safehouse 1), your safehouses
  (listed, and cleared for a fresh start), start invincible.
- **The Story run** (the default): you start with a bat. The radio tells it: arm yourself at a shop close by (a
  pistol and a machete), find wheels at a service station (a bike or quad waiting, dry; hold to fuel it; two jerry
  cans), call for help at a radio mast further out (a long hold, a big push; a shotgun), bring medicine to the
  survivors (an SMG, full health), then the evacuation's last stand. Crates follow the same curve: melee and the odd
  pistol early, rifles late.
- **A Free run** (or Endless survival, both on the Wasteland tab): pick a start (Vice Beach, Hamlet, Belville, Port
  Gellhorn, Grassrivers, Kalaga, or random), 2 to 6 goals and the distance between them (short, medium, long) on the
  Wasteland tab; the evacuation is one leg past the last goal (4 goals at medium: about 2-3 km). Up to 7 supply crates
  are kept ahead of you toward the goal, 3 more wait about each goal, and about one zombie in eight drops a bag. The panel at the top left has the goal, its distance and an arrow to it, a bar while
  you hold it, the horde clock, kills and fuel; at the goal, props say what it is (a crate at a shop, jerry
  cans by the waiting vehicle, a radio mast, a first-aid station, floodlights and flares at the evacuation) with a soft
  glow, and in the area a bar at the bottom shows what you're doing and how long is left (red if you step out). You are taken to the start, which becomes
  your first safehouse. Only the current goal is on your map (gold): siphon fuel at a gas station, scavenge supplies at
  a shop, hold out and signal at a point of interest, clear and hold a building. Do it by holding your ground there
  until its clock runs out (25 to 75 s; stepping away pauses it) while the noise brings a horde. Each goal done heals
  and resupplies you and makes them worse: more at once, more runners, shorter calms. Then the evacuation shows
  (green): the last stand, 3 minutes against everything. Each session is a new run, like an extraction shooter: die or
  quit and it's lost, reach the evacuation and you're out. Stats (days, kills, hordes) are the run's own.
- **Starting loadout** (The run section): a kit (Survivor, Scavenger, Soldier, Rampage), ammo (the kit's, full, or
  infinite) and a vehicle beside you (dirt bike, quad, rusty pickup, off-roader, Wastelander), given when a run starts.
- **Rewards at goals:** each goal done leaves a vehicle beside you (marked light blue for 90 s) and a weapon, rarer as
  the run goes on: dirt bikes and quads, then buggies and off-roaders, then armoured vans (police riot van, security
  stockade) and the zombie bobber, and at the last goal a military APC or a hypercar; pistol, shotgun, SMG, rifle.
- **The empty city** is set at the engine: crowds and traffic 0, so the game makes no people or cars, at no cost a
  frame. Parked cars may go with the traffic too. The graphics are the Trainer's lighter mods profile.
- Fog all session, rotating with a lighter gloom; police, trains and boats off; never wanted. Dynamic Weather pauses.
- Packs of 4 to 7 lurk about the city in the fog (55 to 160 m out, calm or horde; up to 10, 16 or 24 lurkers by the
  Zombies setting): they come for you when you get within 20 m or hurt one, and any shot of yours wakes every pack
  within 120 m and pushes the spawner for 20 s. Zombies have a pace: shamblers, joggers and runners (more runners at
  dusk and night, in hordes, later in a run, and at a goal you're holding, where they also come from 25-40 m, twice as
  fast). Service-station goals have a vehicle waiting, dry: hold the goal and it's fuelled and yours. Walkers move with the game's own injured
  gait.
- The dead come out of the fog 40 to 65 m away, groan, yell up close, shamble. Calm (supply crates on the map: yellow
  ammo, green medical; E or A to search), a 30-second siren, a horde. Safehouses (where you start, and up to 2 more):
  no spawns within 70 m, you heal inside, safe in a calm; a horde can break in.
- In a run the dog waits for you at the first goal (in Endless survival it starts with you); it follows you, rides
  along in cars, fights for you, and can't be hurt. Free aim (no lock-on, also when firing without aiming) unless
  the Wasteland tab says otherwise. Wasteland has its own mod choices (Persistent Cars off at first). Jason (or Lucia) won't come when phoned.
- **Fuel:** most found cars are empty (they won't start), some have a few per cent, a rare one 15-25 %; your starting vehicle
  and goal rewards come full. Fuel shows on screen while you drive. Jerry cans (2 at the start, 2 from each fuel goal,
  sometimes in ammo crates) add 40 %: F3 > Loadout > Use a jerry can.
- **The game's own scenes** (a traffic stop, an argument) bring people with them; Wasteland clears anyone who isn't
  you or its own within 400 m (with the car they're in), so no one is left to arm the dead. Bicycles need no fuel.
- **Car alarms:** get into a car whose alarm goes off and every pack within 150 m comes, with a horde's worth more
  for 45 s.
- Your criminal profile is held: killing zombies won't make you a psycho.
- **F3, LB + RB + d-pad down, or hold View: the Wasteland menu.** The game pauses (timers too). Tabs (Q/E or LB/RB): Run (where you are going, the threat, a new run), Loadout,
  Vehicle, Character, Dog, World, Safehouses (claim, go to one, give one up), Stats. Up/down, left/right, Enter or A,
  Backspace, B or F3 to resume.
- Top centre: the horde clock, day, kills, zombies near you, and SAFE in a safehouse.

## Graphics with mods (Trainer)

On the Mods tab: **With mods on: Lighter** (the default) takes back some of the work the mods add, for that session
only: upscaler Quality instead of Ultra quality, crowds and traffic at most 70 %, game detail Lighter. **Story-mode
settings** keeps yours. With the trainer alone and no mods, your story-mode settings always.
