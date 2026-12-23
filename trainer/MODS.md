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

## Wasteland (our own)

Your story world, emptied and overrun. Turn **Wasteland** on in the Mods tab (Zombie mode off) and press Play: the game
loads straight into it, on its own copy of your save. Turn it off to get your normal world and settings back.

- Heavy fog for 12 minutes, then 8 of a lighter gloom (mist, fog or drizzle) where the skyline shows, round again; no traffic, no people, no police, trains or boats; you are never wanted. Parked cars
  stay. Dynamic Weather pauses for the session.
- The clock is held at dusk (19:00): sunset light through the fog. Zombies come at you from the fog, 40 to 65 m out.
  Let the clock run (menu > Time) for day, dusk and night: few by day, more at dusk, most and fastest at night. Shots
  to the head put them down fastest; they don't fall over from body shots.
- A dog follows you, rides along in your car (out of sight) and gets out with you, and goes for zombies that get
  within 14 m of you. It can't be hurt; menu > Call your pet brings it back if it's lost.
- Top centre: days survived (30 minutes alive at dusk, or each dawn with the clock running), kills, zombies near you.
- The dead groan, and yell when they're on you; walkers shamble. A siren sounds 30 seconds before a horde.
- **F3, or hold View on a pad: the Wasteland menu.** The game pauses (the horde and weather timers too). Tabs (Q/E or
  LB/RB): Loadout (kits: Survivor, Scavenger, Soldier, Rampage; refill ammo; infinite ammo; single weapons), Vehicle
  (rusty pickup, off-roader, SUV, jeep, ambulance, fire truck, dirt bikes: brought to you, you at the wheel; repair),
  Character (heal, invincible), Dog (breed, call), World (weather, time, zombie numbers, zombies on, skip to the horde),
  Safehouses (claim, go to one, give one up), Stats. Up/down picks a row, left/right changes it, Enter or A does it,
  Backspace, B or F3 resumes.
- **F4 > Lua mods > Wasteland:** pick your dog, call it back, dusk held or the clock running, the weather (rotate, heavy fog only, lighter only), zombie numbers (Low, Normal, High), zombies off, the
  counter on or off, reset days and kills.
- Cars with anyone in them (out to 1,500 m) and people (out to 500 m) are cleared from the moment you load and all the
  time after; parked cars stay as wrecks. Phone Jason (or Lucia) and they won't come: the other lead is kept away.
