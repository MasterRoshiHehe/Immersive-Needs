# Immersive Needs

Hunger and thirst for the story mode of **Leonida**. She needs to eat and drink, you see it on her when she hasn't, and the game's own food
and drinks are what helps.

> **This is vibecoded.** All of the code was written by Claude (Anthropic's AI). MasterRoshiHehe decided what it should do
> and tried it in the game. No human has reviewed it line by line.

> **Not affiliated with the rightful copyright owners.** Unofficial, free fan project. The names and content of Leonida belong
> to their owners, who reserve all rights to them. No game files are included. Offline story mode only.

## What it does

- **Follows the game's clock.** From full to empty takes 46 game hours for hunger and 23 for thirst while she takes it easy. Running,
  sprinting and swimming cost more. Eight hours of sleep cost 10 % hunger and 20 % thirst.
- **The game's own food counts, bite by bite.** Half a burger is half a meal. The game's food and drinks are sorted into kinds: a snack
  gives little, a menu a lot, one drink fills her thirst.
- **Two bars** in the style of the game's own, right under health, stamina and focus. They come up with the game's bars on a tap of D-pad
  down, and when a need turns bad. Otherwise they stay away.
- **Below 33 %** she is out of breath sooner and recovers slower. Standing still for a while, she looks worn out.
- **Her stomach growls** when she is hungry.
- **Below 10 %** she looks ill.
- **Empty**, she slowly loses health and can die: after 23 game hours without food, or 7.7 without water.
- Move and she leaves the pose by herself. Her upper body can carry it on for a moment while she walks. Any button ends that.
- Everything waits during story missions. There are no messages on the screen.

Only hunger and thirst are in it so far.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | played on **1.2.1** |

Don't run it together with another hunger or thirst mod. While Faim et soif is loaded, this one waits and does nothing.

## Install

1. Close the game.
2. Download the zip from this page's **Releases** and copy its `scripts` folder into your VISE folder (the folder with `vise_core.dll` in it).

To remove it, delete `scripts\immersive_needs.luau`, the folder `scripts\immersive_needs` and the two `immersive_needs_` files in
`scripts\lib`.

## Settings

All of them are in `scripts\lib\immersive_needs_settings.luau`, with an explanation at each line. Save the file and the mod reloads at once.
You can switch off each need, the poses, the weak breath, the health loss or only the dying, change the hours, and move the bars.

**Stomach sound:** it is `scripts\immersive_needs\stomach.wav`. Swap in your own short one if you like, one channel is best. `stomach_volume` sets
how loud it is, `stomach_sound = false` turns it off. The game's own volume settings don't change it.

**End** keeps the bars on the screen, and End again lets them go.

## For other mods

```lua
local needs = vise.exports.call("immersive_needs.get")   -- { hunger = 80, thirst = 55, version = "0.1.9" }, or nil while it is off
vise.exports.call("immersive_needs.add", 20, 0)          -- hunger, thirst; shows the bars
local busy = vise.exports.call("immersive_needs.posing") -- true while she is in one of its poses
```

Wrap the calls in `pcall`, so your mod also works without this one.

## Good to know

- **State:** the bars, the drinking and the poses work in game, and the log of a long run shows hunger and thirst falling at the set speed.
  Dying of it is not confirmed in play.
- If a weather or time mod makes the clock run faster at night, she also gets hungry faster at night.
- Now and then the game doesn't let her out of a pose by itself. After 4 seconds the mod ends it.
- It writes what it does to `vise.log`, on lines with `immersive_needs:`. A food it doesn't know is written there with its code.

## Tests

`tests/` runs in VISE's own mod tester, outside the game. `tools/gen_food.py` makes the food list.

## Settings for mods by others

The version is the one it is played with. Others may work too. Close the game before you change an `.ini`.

| Mod | What happens | Settings |
|---|---|---|
| [Dynamic Weather & Seasons](https://github.com/kGierek/dynamic-weather-seasons) (0.9.2) | Hunger and thirst follow the game's clock. If a weather or time mod makes the nights run faster, she gets hungry faster at night. | If it is too fast, raise `hunger_hours` and `thirst_hours` in `scripts\lib\immersive_needs_settings.luau` |
| Faim et soif and other hunger mods | They do the same job. | **Take them out** |

## Works together with

- **[Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port)**: The hunger and thirst bars stay away while the menu is open. Optional.
- **[Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate)**: She does not stop for a hungry or tired pose while she is on the board. Optional.
- **[Immersive OStim](https://github.com/MasterRoshiHehe/Immersive-OStimLeonida)**: OStim's bars line up below the ones for hunger and thirst. Optional.

## My other Leonida mods

- [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies): CBBE bodies with physics, soft breasts, muscles that grow and body presets
- [Immersive Clothing](https://github.com/MasterRoshiHehe/Immersive-Clothing): keeps clothes out of her body and out of each other
- [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port): a character editor and outfit menu
- [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots): more places to save outfits, on the phone
- [Immersive Keep Outfit](https://github.com/MasterRoshiHehe/Immersive-Keep-Outfit): she keeps her outfit after loading and after missions
- [Immersive Hair Growth](https://github.com/MasterRoshiHehe/Immersive-Hair-Growth): hair that grows with time
- [Immersive Gym Training](https://github.com/MasterRoshiHehe/Immersive-Gym-Training): each exercise trains its own muscles
- [Immersive Showers](https://github.com/MasterRoshiHehe/Immersive-Showers): a free camera in the shower, her own spoken lines, and a towel afterwards
- [Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress): clothes off and on in layers from the wheel, with animations
- [Immersive Shop Hours](https://github.com/MasterRoshiHehe/Immersive-Shop-Hours): shops close at night
- [Immersive Mod Wheel](https://github.com/MasterRoshiHehe/Immersive-Mod-Wheel): a MODS tab in the game's own wheel
- [Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate): Skate 3 skateboarding, with the board as a weapon too
- [Immersive OStim](https://github.com/MasterRoshiHehe/Immersive-OStimLeonida): OStimGTA with the game's own look and controls (adults only)

## Credits

- **Stomach sound**: an open-source sound effect by someone else, trimmed to one channel. It is not covered by the MIT licence below.
- **letilav0**: [VISE](https://github.com/letilav0/VISE).
- **shyncf-source**: [gta6-runtime-hashes](https://github.com/shyncf-source/gta6-runtime-hashes), the codes and names of the food and drinks.
- **Faim et soif**: the counting of bites and sips and the way low needs drain stamina follow its code. Its author is not known to us and
  has not been asked. If it is yours, open an issue and those parts come out.
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code, icons and text.

## Licence

The parts that follow Faim et soif belong to its author, and no licence is given for them: `HELD`, `look_at_hand`, `follow_eating` and
`follow_stamina` in `scripts/immersive_needs.luau`. The sound `stomach.wav` is not under MIT either. Everything else is MIT, see [LICENSE](LICENSE).
