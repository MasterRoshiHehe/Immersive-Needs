--!nonstrict
-- Immersive Needs 0.1.8 for VISE 1.2.1 (Leonida 1.0.2.1), stage 1: hunger and thirst.
-- Settings: lib/immersive_needs_settings.luau (or the phone). Food: lib/immersive_needs_food.luau.
-- HELD, look_at_hand, follow_eating and follow_stamina follow the code of the mod Faim et soif: not under MIT, see LICENSE.
-- NEVER call ENTITY::_GET_HELD_ITEM_USES: it closed the game.

local VERSION = "0.1.8" -- 0.1.8: her stomach growls when she is hungry
local S = require("immersive_needs_settings") :: any
local FOOD = require("immersive_needs_food") :: any

-- What eating or drinking one whole thing gives: hunger, thirst.
local WORTH = {
	snack = { 12, 0 }, sweet = { 15, 0 }, fruit = { 15, 8 }, bar = { 20, 0 },
	light = { 35, 0 }, meal = { 50, 0 }, menu = { 55, 50 },
	drink = { 0, 100 }, shake = { 20, 60 }, alcohol = { 0, 25 },
}
-- Only for a held thing without an item code: how she holds it.
local HELD = {
	[0xE3BF6C8A] = "snack", [0xB3BE1DD7] = "bar", [0x7DACC751] = "fruit", [0xDB11CD61] = "light",
	[0xD98F7809] = "drink", [0x65D42F41] = "drink",
}
local RUN, SPRINT, SWIM_H, SWIM_T = 1.3, 1.7, 1.3, 1.5
local VERY_LOW = 10
local STAMINA_COST, STAMINA_SLOW = 0.5, 0.5
local STILL_S = 12           -- standing still this long before a pose
local POSE_AGAIN_S = 90
local CARRY_S = 20           -- the upper body goes on this long while she walks
local GROWL_S, GROWL_LOW_S = { 180, 300 }, { 80, 140 } -- seconds between growls: hungry, very hungry
local LEAVE_S = 4             -- the game gets this long to end a pose by itself
local AWAKE_RATE = 2           -- the clock never runs faster than this many game minutes a second by itself
local LASTS = { hunger = 23, thirst = 7.7 } -- hours on the game's clock from full health to dead once this one is empty; both together add up
local SAFE_HEALTH = 0.4
local AFTER_DEATH = 60
local SKIP_FLOOR = 15

local function log(text)
	pcall(vise.log, "immersive_needs: " .. text)
end
local told = {}
local function log_once(key, text)
	if not told[key] then
		told[key] = true
		log(text)
	end
end

local function N(name, sig, ...)
	local ok, r = pcall(vise.native.call, name, sig, ...)
	if ok then
		return r
	end
	log_once(name, name .. " does not answer: " .. tostring(r))
	return nil
end
local function valid(h)
	if h == nil then
		return false
	end
	local ok, v = pcall(vise.native.handle_valid, h)
	return ok and v == true
end
local function ask(tbl, name, ...)
	if type(tbl) ~= "table" or type(tbl[name]) ~= "function" then
		return nil
	end
	local ok, r = pcall(tbl[name], ...)
	return if ok then r else nil
end

local function num(key, default, lo, hi)
	local v = tonumber(S[key])
	return math.clamp(if v == nil or v ~= v then default else v, lo, hi)
end
local LOW = num("low_below", 33, 5, 60)

-- ------------------------------------------------------------------ the two needs
local need = { hunger = 100, thirst = 100 }
local ON = { hunger = S.hunger == true, thirst = S.thirst == true }
do
	local text = ask(vise.storage, "get", "needs")
	if type(text) == "string" then
		local h, t = string.match(text, "^([%d%.]+)|([%d%.]+)$")
		if h then
			need.hunger, need.thirst = math.clamp(tonumber(h) or 100, 0, 100), math.clamp(tonumber(t) or 100, 0, 100)
		end
	end
end
local function save()
	ask(vise.storage, "set", "needs", string.format("%.1f|%.1f", need.hunger, need.thirst))
end
local function add(h, t)
	need.hunger = math.clamp(need.hunger + h, 0, 100)
	need.thirst = math.clamp(need.thirst + t, 0, 100)
end
local function lowest()
	return math.min(if ON.hunger then need.hunger else 100, if ON.thirst then need.thirst else 100)
end

local shown_left = 3 -- the bars show once after loading
local function show_bars(seconds)
	shown_left = math.max(shown_left, seconds or num("bars_seconds", 3, 1, 15))
end

-- ------------------------------------------------------------------ input
local function pad(b)
	return ask(vise.input, "pad_is_down", b) == true
end
local function key(k)
	return ask(vise.input, "is_down", k) == true
end
local BUTTONS = { "A", "B", "X", "Y", "LB", "RB", "LT", "RT", "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT" }
local KEYS = { "E", "F", "Q", "R", "G", "SPACE", "TAB", "RETURN", "MOUSE1", "MOUSE2" }
local MOVE_KEYS = { "W", "A", "S", "D" }
local function button_down()
	for _, b in BUTTONS do
		if pad(b) then
			return true
		end
	end
	for _, k in KEYS do
		if key(k) then
			return true
		end
	end
	return false
end
local function stick_moved()
	local x = tonumber(ask(vise.input, "pad_axis", "LX")) or 0
	local y = tonumber(ask(vise.input, "pad_axis", "LY")) or 0
	if x * x + y * y > 0.09 then
		return true
	end
	for _, k in MOVE_KEYS do
		if key(k) then
			return true
		end
	end
	return false
end

-- ------------------------------------------------------------------ menus, pause, the map
local frozen, black = 0, false
local real_at = nil
local function paused()
	if frozen >= 0.25 or black then
		return true
	end
	local c = ask(vise.time, "clock")
	return real_at ~= nil and type(c) == "number" and c - real_at > 0.5
end

local racemenu_open, rm_parts = false, nil
ask(vise.events, "on", "racemenu.state", function(p)
	if type(p) ~= "table" or type(p.t) ~= "string" then
		return
	end
	local n, i, of, text = tonumber(p.n) or 0, tonumber(p.i) or 1, tonumber(p.of) or 1, p.t
	if of > 1 then
		if rm_parts == nil or rm_parts.n ~= n or i == 1 then
			rm_parts = { n = n, got = {} }
		end
		if #rm_parts.got ~= i - 1 then
			return -- a part got lost: the next change sends everything again
		end
		table.insert(rm_parts.got, p.t)
		if i < of then
			return
		end
		text = table.concat(rm_parts.got)
		rm_parts = nil
	end
	racemenu_open = string.find("\n" .. text .. "\n", "\nopen\t1[\t\r\n]") ~= nil
end)
local skating = false
ask(vise.events, "on", "skate.state", function(p)
	skating = type(p) == "table" and p.on == true
end)

local function menu_open()
	return racemenu_open
		or ask(type(vise.gameui) == "table" and vise.gameui.phone or nil, "is_open") == true
		or N("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b") == false
		or N("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") == true
end
local after_menu, menu_before, hidden = 0, false, false

-- INPUT_REVEAL_HUD, the game's own signal for its three bars (seen in the log of 12-29): it comes when a tap on D-pad
-- down is let go, not on a hold, and was silent while a list had the D-pad. It follows the game's own key bindings.
local REVEAL_HUD = 0xCF8A4ECA
local function follow_reveal()
	if not hidden and N("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, REVEAL_HUD) == true then
		show_bars()
	end
end

local bars_alpha, beat = 0, 0
local pinned, end_before = false, false
local function follow_bars(dt)
	beat = (beat + dt) % 3600
	shown_left = math.max(0, shown_left - dt)
	after_menu = math.max(0, after_menu - dt)
	local menu = menu_open()
	if menu_before and not menu then
		after_menu = 1
	end
	menu_before = menu
	hidden = menu or paused() or after_menu > 0
	if hidden then
		bars_alpha = 0
		shown_left = 0
		return
	end
	local want = if S.bars_always == true or pinned or shown_left > 0 then 1 else 0
	local step = dt / 0.25
	bars_alpha = if bars_alpha < want then math.min(want, bars_alpha + step) else math.max(want, bars_alpha - step)
end

-- ------------------------------------------------------------------ eating and drinking
-- Every bite or sip of a thing in her hand gives its share, so half a burger is half a meal.
local hands = {}
local eating = nil -- { item, held, taken, away }
local eat_wait = 0

local function look_at_hand(side, ped)
	local h = N("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_" .. side .. "_HAND", "h->h", ped)
	local limit = if valid(h) then N("OBJECT::_GET_ENTITY_ITEM_USE_LIMIT", "h->i32", h) else nil
	if type(limit) ~= "number" or limit <= 0 then
		hands[side] = nil
		return 0, nil
	end
	local model = N("ENTITY::GET_ENTITY_MODEL", "h->u32", h) or 0
	local count = N("OBJECT::_GET_ENTITY_ITEM_USE_COUNT", "h->i32", h) or 0
	local before = hands[side]
	hands[side] = { model = model, count = count }
	if before == nil or before.model ~= model or count <= before.count then
		return 0, model
	end
	return math.min(1, (count - before.count) / limit), model
end

local function eating_done()
	local e = eating
	eating = nil
	if e and e.taken > 0 then
		log(string.format("item 0x%08X (%s), %d %% eaten: hunger %d, thirst %d", e.item or 0, e.kind or "not food",
			math.round(e.taken * 100), math.round(need.hunger), math.round(need.thirst)))
		save()
	end
end

local function follow_eating(ped, s)
	eat_wait += s
	if eat_wait < 0.1 then
		return
	end
	local step = eat_wait
	eat_wait = 0
	local r, rm = look_at_hand("RIGHT", ped)
	local l, lm = look_at_hand("LEFT", ped)
	if r > 0 and l > 0 and rm == lm then
		l = 0 -- held with both hands
	end
	local part = r + l
	local item = N("TASK::GET_ITEM_INTERACTION_ITEM_ID", "h,b->u32", ped, true)
	item = if type(item) == "number" and item ~= 0 then item % 4294967296 else nil
	if eating then
		eating.away = if item == nil or (hands.RIGHT == nil and hands.LEFT == nil) then eating.away + step else 0
		if (item ~= nil and item ~= eating.item) or eating.away > (if item == nil then 1 else 3) then
			eating_done()
		end
	end
	if eating == nil then
		if item == nil and part <= 0 then
			return
		end
		eating = { item = item, taken = 0, away = 0 }
	end
	if eating.held == nil then
		local st = N("TASK::GET_ITEM_INTERACTION_STATE", "h->u32", ped)
		eating.held = if type(st) == "number" then HELD[st % 4294967296] else nil
	end
	if part > 0 then
		local kind = if eating.item then FOOD[eating.item] else eating.held
		eating.kind, eating.taken = kind, eating.taken + part
		local w = if kind then WORTH[kind] else nil
		if w then
			add(w[1] * part, w[2] * part)
			show_bars()
		end
	end
end

-- ------------------------------------------------------------------ the game's clock, sleep and skipped time
local clock_at, clock_real = nil, 0
-- Returns the game minutes she lived through awake since the last look (about once a second), else 0. A jump is sleep
-- or skipped time: it costs the sleep price and is never counted as awake too.
local function follow_clock(s, counts)
	clock_real += s
	if clock_real < 1 then
		return 0
	end
	local took = clock_real
	clock_real = 0
	local h, m, sec = N("CLOCK::GET_CLOCK_HOURS", "->i32"), N("CLOCK::GET_CLOCK_MINUTES", "->i32"), N("CLOCK::GET_CLOCK_SECONDS", "->i32")
	if type(h) ~= "number" or type(m) ~= "number" then
		return 0
	end
	local now = h * 60 + m + (if type(sec) == "number" then sec / 60 else 0)
	local gone = if clock_at then (now - clock_at) % 1440 else 0
	clock_at = now
	-- Over 23 hours is a clock set back a little.
	if gone > 1380 or not counts then
		return 0
	end
	if gone <= AWAKE_RATE * took then
		return gone
	end
	local part = gone / 480
	local function take(id, cost)
		if ON[id] then
			need[id] = math.max(math.min(need[id], SKIP_FLOOR), need[id] - cost * part)
		end
	end
	take("hunger", num("sleep_hunger", 10, 0, 100))
	take("thirst", num("sleep_thirst", 20, 0, 100))
	if gone >= 20 then
		log(string.format("%.1f game hours skipped: hunger %d, thirst %d", gone / 60, need.hunger, need.thirst))
		save()
	end
	return 0
end

-- For the log: the clock's speed at the first look and then every 5 minutes, with what it cost.
local seen = nil
local function log_clock(s, minutes)
	if seen then
		seen.s, seen.m = seen.s + s, seen.m + minutes
		if seen.s < 300 then
			return
		end
	end
	local at = string.format("%s:%s", tostring(N("CLOCK::GET_CLOCK_HOURS", "->i32")), tostring(N("CLOCK::GET_CLOCK_MINUTES", "->i32")))
	log(string.format("clock %s, a game minute is set to %s ms", at, tostring(N("CLOCK::GET_MILLISECONDS_PER_GAME_MINUTE", "->i32"))))
	if seen then
		log(string.format("%.1f game minutes awake in %d s: hunger %.1f to %.1f, thirst %.1f to %.1f", seen.m, seen.s, seen.h, need.hunger, seen.t, need.thirst))
	end
	seen = { s = 0, m = 0, h = need.hunger, t = need.thirst }
end

-- ------------------------------------------------------------------ what she shows
local pose = nil -- { kind = "tired" | "ill", age, health }
local leaving = nil -- { t, carry }: the game is walking her out of a pose
local carry = nil -- { dict, t }: only her upper body goes on
local pose_wait = 0
local still, walked, moving_for = 0, false, 0

local SCENE = {
	tired = "stand_exhausted",
	ill = "stand_ill",
	-- lying_ground_passedout is kept for falling asleep; not used yet.
}
for k, v in SCENE do
	SCENE[k] = vise.joaat(v)
end

-- The clips behind the standing poses, named the way the game names its other standing ones. Only a name the game
-- says it has is used; without one the pose just ends.
local CLIP = "base"
local UPPER = {}
do
	for kind, name in { tired = "exhausted", ill = "ill" } do
		for _, who in { "female_a@average", "female_b@average", "female_a", "male_a@average" } do
			local dict = "ambient@scenarios@stand@" .. name .. "@" .. who .. "@base"
			if UPPER[kind] == nil and ask(vise.anim, "dict_exists", dict) == true then
				UPPER[kind] = dict
			end
		end
		log("upper body, " .. kind .. ": " .. (UPPER[kind] or "no clip found"))
	end
end

local function carry_end(ped, why)
	if carry then
		ask(vise.anim, "stop", ped, carry.dict, CLIP, 2)
		log("upper body ends: " .. why)
		carry = nil
	end
end
local function clear(ped)
	N("TASK::CLEAR_PED_TASKS", "h,b,b->", ped, true, false)
end
-- Where the stick or the keys point, 3 m from her. The game turns her that way as she leaves the pose.
local function ahead(ped)
	local ok, x, y, z = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	local ok2, _, _, yaw = pcall(vise.native.call, "CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
	if not (ok and ok2 and type(x) == "number" and type(yaw) == "number") then
		return nil
	end
	local sx = (tonumber(ask(vise.input, "pad_axis", "LX")) or 0) + (if key("D") then 1 else 0) - (if key("A") then 1 else 0)
	local sy = (tonumber(ask(vise.input, "pad_axis", "LY")) or 0) + (if key("W") then 1 else 0) - (if key("S") then 1 else 0)
	local long = math.sqrt(sx * sx + sy * sy)
	if long < 0.1 then
		return nil
	end
	sx, sy = sx / long, sy / long
	return x + 3 * (sx * math.cos(yaw) - sy * math.sin(yaw)), y + 3 * (sx * math.sin(yaw) + sy * math.cos(yaw)), z
end

local NOWHERE = 3.4028234663852886e38 -- the game's own "no direction, just stand up"
-- how: "walk" = the game's own way out, then the upper body goes on; "ease" = only the way out; nil = at once.
local function pose_end(ped, why, how)
	if pose == nil then
		return
	end
	if valid(ped) then
		if how then
			local x, y, z = ahead(ped)
			N("TASK::_EASE_PED_OUT_OF_SCENARIO_TOWARDS_COORD", "h,b,v3->", ped, false, x or NOWHERE, y or NOWHERE, z or NOWHERE)
			leaving = { t = 0, dict = if how == "walk" then UPPER[pose.kind] else nil }
		else
			clear(ped)
		end
	end
	log(pose.kind .. " ends: " .. why)
	pose_wait = POSE_AGAIN_S
	pose = nil
	still, walked, moving_for = 0, false, 0
end
local function pose_start(ped, kind)
	local heading = N("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
	N("TASK::TASK_START_SCENARIO_IN_PLACE_HASH", "h,u32,i32,b,u32,f32,b->", ped, SCENE[kind], -1, true, 0,
		if type(heading) == "number" then heading else 0.0, false)
	pose = { kind = kind, age = 0, health = N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped) }
	log(string.format("%s starts: hunger %d, thirst %d", kind, need.hunger, need.thirst))
end

-- Only plain standing or walking about: never in a car, water, fight, mission, menu or while she holds something.
local function free(ped, mission)
	return not (mission or hidden or skating)
		and N("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false) == false
		and N("PED::IS_PED_SWIMMING", "h->b", ped) ~= true
		and N("PED::IS_PED_IN_MELEE_COMBAT", "h->b", ped) ~= true
		and N("ENTITY::_IS_ENTITY_IN_ITEM_INTERACTION", "h->b", ped) ~= true
		and N("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped) ~= true
		and N("WEAPON::IS_PED_ARMED", "h,i32->b", ped, 7) ~= true
		and (N("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped) or 0) == 0
end

-- After a pose: wait until the game let her go, then the upper body goes on until something else wants her.
local function follow_leaving(ped, s, mission, stick, button)
	local l = leaving
	if l then
		l.t += s
		if N("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped) == true then
			if l.t > LEAVE_S then
				log("the game did not let her go by itself, cleared")
				clear(ped)
				leaving = nil
			end
			return
		end
		leaving = nil
		log(string.format("out of the pose after %.1f s", l.t))
		if l.dict and stick and not button and lowest() < LOW and free(ped, mission) then
			local r = ask(vise.anim, "play", ped, l.dict, CLIP,
				{ upper_body = true, secondary = true, loop = true, blend_in = 2, blend_out = 2, timeout = 2 })
			log("upper body goes on: " .. tostring(if type(r) == "table" then r.status else r))
			carry = { dict = l.dict, t = 0, health = N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped) }
		end
		return
	end
	local c = carry
	if c then
		c.t += s
		local hp = N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
		if type(hp) == "number" and type(c.health) == "number" and hp < c.health - 3 then
			carry_end(ped, "she is hurt")
		elseif button then
			carry_end(ped, "you do something else")
		elseif c.t > CARRY_S then
			carry_end(ped, "done")
		elseif lowest() >= LOW then
			carry_end(ped, "she is fine again")
		elseif not free(ped, mission) then
			carry_end(ped, "something else needs her")
		end
	end
end

local last_x, last_y
local function follow_pose(ped, s, mission)
	pose_wait = math.max(0, pose_wait - s)
	local stick, button = stick_moved(), button_down()
	local p = pose
	if p then
		p.age += s
		local hp = N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
		local hit = type(hp) == "number" and type(p.health) == "number" and hp < p.health - 3
		if mission or hit then
			pose_end(ped, if hit then "she is hurt" else "a mission started")
		elseif p.age > 2 and N("TASK::PED_HAS_USE_SCENARIO_TASK", "h->b", ped) == false then
			pose_end(ped, "the game took over")
		elseif button then
			pose_end(ped, "you pressed something", "ease")
		elseif stick then
			pose_end(ped, "you moved", "walk")
		elseif lowest() >= LOW then
			pose_end(ped, "she is fine again", "ease")
		end
		return
	end
	follow_leaving(ped, s, mission, stick, button)

	local x, y = nil, nil
	local ok, a, b = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	if ok and type(a) == "number" then
		x, y = a, b
	end
	local went = if x and last_x then math.sqrt((x - last_x) ^ 2 + (y - last_y) ^ 2) / math.max(s, 0.001) else 0
	last_x, last_y = x, y

	-- Walked there with the stick and pressed nothing since: that keeps poses out of shops, gyms, beds and scenes
	-- of other mods, which all begin with a button.
	if button then
		walked, still, moving_for = false, 0, 0
	elseif stick then
		still = 0
		moving_for = if went > 0.7 and went < 15 then moving_for + s else 0
		if moving_for > 1 then
			walked = true
		end
	else
		moving_for = 0
		still = if went < 0.1 then still + s else 0
	end

	local v = lowest()
	if v < LOW and S.show_in_body == true and pose_wait <= 0 and walked and still >= STILL_S and not carry and not leaving and free(ped, mission) then
		pose_start(ped, if v <= VERY_LOW then "ill" else "tired")
	end
end

-- ------------------------------------------------------------------ her stomach
-- Once soon after she gets hungry, then now and then. play_at without a listener plays centred, and unlike play it
-- never cuts off another script's sound.
local growl_wait = nil
local function follow_stomach(s)
	if not ON.hunger or need.hunger >= LOW or S.stomach_sound ~= true then
		growl_wait = nil
		return
	end
	local every = if need.hunger <= VERY_LOW then GROWL_LOW_S else GROWL_S
	growl_wait = math.min(growl_wait or 5 + 15 * math.random(), every[2]) - s
	if growl_wait > 0 or eating then
		return
	end
	growl_wait = every[1] + (every[2] - every[1]) * math.random()
	local id = ask(vise.audio, "play_at", "immersive_needs/stomach.wav", 0, 0, 0, { volume = num("stomach_volume", 70, 0, 200) / 100 })
	log(string.format("stomach growls: hunger %d, sound %s", need.hunger, if type(id) == "number" then "plays" else "does NOT play"))
end

-- ------------------------------------------------------------------ breath and health
local stam_before = nil
local function follow_stamina(ped)
	local cur = if S.weak_stamina == true and lowest() < LOW then N("PED::_GET_PED_STAMINA", "h->f32", ped) else nil
	local before = stam_before
	stam_before = cur
	if type(cur) ~= "number" or before == nil then
		return
	end
	local max = N("PED::_GET_PED_MAX_STAMINA", "h->f32", ped)
	max = if type(max) == "number" and max > 0 then max else 100
	local d = cur - before
	if d == 0 or math.abs(d) > max * 0.2 then
		return
	end
	local change = if d < 0 then d * STAMINA_COST else -d * STAMINA_SLOW
	N("PED::CHANGE_PED_STAMINA", "h,f32->b", ped, change)
	stam_before = math.clamp(cur + change, 0, max)
end

local NOBODY = string.rep("\0", 16)
local hurt_wait, health_left = 0, nil
local function follow_health(ped, minutes)
	if S.lose_health ~= true or lowest() > 0 then
		hurt_wait, health_left = 0, nil
		return
	end
	hurt_wait += minutes
	if hurt_wait < 1 then
		return
	end
	local waited = hurt_wait
	hurt_wait = 0
	local hp, max = N("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped), N("ENTITY::GET_ENTITY_MAX_HEALTH", "h,b->i32", ped, false)
	if type(hp) ~= "number" or type(max) ~= "number" or hp <= 0 or max <= 0 then
		return
	end
	local part = 0
	for id, hours in LASTS do
		if ON[id] and need[id] <= 0 then
			part += waited / (hours * 60)
		end
	end
	-- The game heals a little by itself: count from what the last loss left, unless she was really healed. The game
	-- keeps whole points, so the parts of a point are kept here.
	local left = health_left
	local from = if left and hp >= math.floor(left) and hp - left < max * 0.05 then left else hp
	local to = from - max * part
	if S.can_die ~= true then
		to = math.max(to, max * SAFE_HEALTH)
	end
	to = math.max(0, to)
	health_left = to
	to = math.floor(to)
	if to < hp then
		N("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", ped, to, NOBODY, false, false)
		for _, p in { pose or false, carry or false } do
			if p then
				p.health = to
			end
		end
	end
end

-- ------------------------------------------------------------------ every frame
local effort = { h = 0, t = 0, s = 0 } -- how hard she worked since the last look at the clock
local function follow_effort(ped, s)
	local mh, mt = 1, 1
	if N("PED::IS_PED_SWIMMING", "h->b", ped) == true then
		mh, mt = SWIM_H, SWIM_T
	elseif N("TASK::IS_PED_SPRINTING", "h->b", ped) == true then
		mh, mt = SPRINT, SPRINT
	elseif N("TASK::IS_PED_RUNNING", "h->b", ped) == true then
		mh, mt = RUN, RUN
	end
	effort.h, effort.t, effort.s = effort.h + mh * s, effort.t + mt * s, effort.s + s
end
local function drain(minutes)
	if minutes <= 0 or effort.s <= 0 then
		return
	end
	local mh, mt = effort.h / effort.s, effort.t / effort.s
	effort.h, effort.t, effort.s = 0, 0, 0
	local before = lowest()
	add(if ON.hunger then -minutes * mh * 100 / (60 * num("hunger_hours", 46, 4, 200)) else 0,
		if ON.thirst then -minutes * mt * 100 / (60 * num("thirst_hours", 23, 4, 200)) else 0)
	local after = lowest()
	-- No messages: the bars come up by themselves when it turns bad.
	for _, line in { LOW, VERY_LOW, 0 } do
		if before > line and after <= line then
			show_bars(5)
		end
	end
end

local old_mod, old_wait = false, 0
local timer_at, dead, save_wait = nil, false, 0
vise.on_tick(function(dt)
	dt = if type(dt) == "number" then dt else 1 / 60
	old_wait -= dt
	if old_wait <= 0 then
		old_wait = 5
		old_mod = ask(vise.exports, "has", "faim_soif.etat") == true
		if old_mod then
			log_once("old", "Faim et soif is still installed: Immersive Needs waits until it is gone")
		end
	end
	if old_mod or not (ON.hunger or ON.thirst) then
		bars_alpha = 0
		return
	end

	local t = N("MISC::GET_GAME_TIMER", "->i32")
	local s = dt
	if type(t) == "number" then
		if timer_at ~= nil and t == timer_at then
			frozen += dt
		else
			frozen, real_at = 0, ask(vise.time, "clock")
		end
		s = if timer_at then math.clamp((t - timer_at) / 1000, 0, 1) else 0
		timer_at = t
	end
	black = N("CAMERA::IS_SCREEN_FADED_OUT", "->b") == true
	follow_bars(dt)
	local e = key("END")
	if e and not end_before then
		pinned = not pinned
	end
	end_before = e
	if s <= 0 then
		return
	end

	local ped = N("PLAYER::PLAYER_PED_ID", "->h")
	if not valid(ped) then
		return
	end
	follow_reveal()
	if N("ENTITY::IS_ENTITY_DEAD", "h->b", ped) == true then
		dead, health_left, hurt_wait, pose, eating, hands = true, nil, 0, nil, nil, {}
		leaving, carry = nil, nil
		return
	end
	if dead then
		dead = false
		clock_at = nil
		need.hunger, need.thirst = math.max(need.hunger, AFTER_DEATH), math.max(need.thirst, AFTER_DEATH)
		save()
	end
	if black then
		return
	end
	local mission = S.pause_in_missions == true and ask(vise.story, "is_mission_active") == true
	local minutes = follow_clock(s, not mission)
	log_clock(s, minutes)
	follow_eating(ped, s)
	follow_pose(ped, s, mission)
	if mission then
		stam_before = nil
		return
	end
	follow_effort(ped, s)
	drain(minutes)
	follow_stamina(ped)
	follow_stomach(s)
	follow_health(ped, minutes)
	save_wait += s
	if save_wait >= 30 then
		save_wait = 0
		save()
	end
end)

-- ------------------------------------------------------------------ the bars
local EDGE, DISC, RED = { 32 / 255, 32 / 255, 44 / 255 }, { 65 / 255, 63 / 255, 56 / 255 }, { 0.91, 0.28, 0.31 }
local LOOK = {
	hunger = { "immersive_needs/hunger.png", 0xF5 / 255, 0xA6 / 255, 0x50 / 255 },
	thirst = { "immersive_needs/thirst.png", 0x5C / 255, 0xAA / 255, 0xF5 / 255 },
}
local function bar(row, u, id, a)
	local ui, v, look = vise.ui, need[id], LOOK[id]
	local r, g, b, glow = look[2], look[3], look[4], 1
	if v <= VERY_LOW then
		r, g, b = RED[1], RED[2], RED[3]
		glow = 0.775 + 0.225 * math.cos(beat * 2 * math.pi * 1.6)
	elseif v < LOW then
		glow = 0.85 + 0.15 * math.cos(beat * 2 * math.pi * 0.8)
	end
	local ox, top = num("bars_right", 0, -500, 1700) * u, (23 + 30 * row + num("bars_down", 0, -200, 900)) * u
	local d, e = math.round(25.9 * u), 1.5 * u
	local x, y = math.round(29.6 * u + ox), math.round(top)
	ui.draw_rect(x, y, d, d, EDGE[1], EDGE[2], EDGE[3], a, d / 2)
	ui.draw_rect(x + e, y + e, d - 2 * e, d - 2 * e, DISC[1], DISC[2], DISC[3], a, (d - 2 * e) / 2)
	local i = 15 * u
	local ok, drawn = pcall(ui.draw_image, look[1], x + d / 2 - i / 2, y + d / 2 - i / 2, i, i, r, g, b, a * glow)
	if not ok then
		log_once(id .. "png", "icon not drawn: " .. tostring(drawn))
	end
	local bx, by, bw, bh, k = math.round(59.8 * u + ox), math.round(top + 5.07 * u), math.round(168 * u), math.round(15.75 * u), 1.15 * u
	ui.draw_rect(bx, by, bw, bh, EDGE[1], EDGE[2], EDGE[3], a)
	ui.draw_rect(bx + k, by + k, bw - 2 * k, bh - 2 * k, (r + EDGE[1]) / 2, (g + EDGE[2]) / 2, (b + EDGE[3]) / 2, a)
	if v > 0 then
		ui.draw_rect(bx + k, by + k, (bw - 2 * k) * v / 100, bh - 2 * k, r, g, b, a * glow)
	end
end
vise.ui.on_hud(function()
	if hidden or paused() or bars_alpha <= 0 then
		return
	end
	local ok, _, h = pcall(vise.ui.viewport_size)
	local u = math.max(0.5, (if ok and type(h) == "number" and h > 0 then h else 1080) / 1080)
	local row = 3 -- under health, stamina and focus
	for _, id in { "hunger", "thirst" } do
		if ON[id] then
			bar(row, u, id, bars_alpha)
			row += 1
		end
	end
end)

-- ------------------------------------------------------------------ for other mods
-- get() -> { hunger, thirst, version } or nil when off; add(hunger, thirst) -> the same; posing() -> true while she
-- stands, sits or lies because of this mod.
local function get()
	if old_mod or not (ON.hunger or ON.thirst) then
		return nil
	end
	return { hunger = need.hunger, thirst = need.thirst, version = VERSION }
end
vise.exports.provide("immersive_needs.get", get)
vise.exports.provide("immersive_needs.add", function(h, t)
	if get() == nil then
		return nil
	end
	add(tonumber(h) or 0, tonumber(t) or 0)
	show_bars()
	save()
	return get()
end)
vise.exports.provide("immersive_needs.posing", function()
	return pose ~= nil or leaving ~= nil
end)

vise.on_unload(function()
	save()
	if pose then
		pose_end(N("PLAYER::PLAYER_PED_ID", "->h"), "reload")
	end
	carry_end(N("PLAYER::PLAYER_PED_ID", "->h"), "reload")
end)
log(string.format("%s ready: hunger %d, thirst %d", VERSION, need.hunger, need.thirst))
