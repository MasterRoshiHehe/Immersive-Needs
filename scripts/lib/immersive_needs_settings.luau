--!strict
-- Immersive Needs settings. Change them here.
-- Save this file and VISE reloads immersive_needs.luau at once.

return {
	-- NEEDS. Each one can be switched off by itself.

	-- She gets hungry
	hunger = true,
	-- She gets thirsty
	thirst = true,

	-- SPEED. Hours on the game's clock from full to empty while she takes it easy. Running and swimming cost more.

	hunger_hours = 46, -- 4 to 200
	thirst_hours = 23, -- 4 to 200
	-- What 8 hours of sleep or skipped time cost, in percent (never takes her below 15)
	sleep_hunger = 10, -- 0 to 100
	sleep_thirst = 20, -- 0 to 100

	-- WHAT IT DOES TO HER.

	-- She gets weak below this many percent
	low_below = 33, -- 5 to 60
	-- Weak: she runs out of breath faster and gets it back slower
	weak_stamina = true,
	-- Weak: standing still, she looks worn out, and ill when it gets very low
	show_in_body = true,
	-- Hungry: her stomach growls now and then. The sound is scripts/immersive_needs/stomach.wav, swap it for another if you like
	stomach_sound = true,
	-- How loud it is, in percent (the game's own volume settings don't change it)
	stomach_volume = 70, -- 0 to 200
	-- Empty: she slowly loses health
	lose_health = true,
	-- Empty: she can die of it (false: her health stops at 40 percent)
	can_die = true,
	-- Everything waits during story missions
	pause_in_missions = true,

	-- BARS. They come up with the map (D-pad down). End keeps them on the screen.

	-- Always on the screen
	bars_always = false,
	-- Seconds on the screen after D-pad down
	bars_seconds = 3, -- 1 to 15
	-- Moves the bars, in points of a 1080p screen
	bars_right = 0, -- -500 to 1700
	bars_down = 0, -- -200 to 900
}
