local T = require("vise_test")
local function check(ok, why)
	if not ok then
		error(why, 2)
	end
end
local GET, ADD = "immersive_needs.get", "immersive_needs.add"
local START, CLEAR = "TASK::TASK_START_SCENARIO_IN_PLACE_HASH", "TASK::CLEAR_PED_TASKS"
local EASE = "TASK::_EASE_PED_OUT_OF_SCENARIO_TOWARDS_COORD"
local SIG = "h,u32,i32,b,u32,f32,b"
local HP = "ENTITY::SET_ENTITY_HEALTH"
local clock, x = 0, 0
local function base()
	T.reset()
	T.fake("PLAYER::PLAYER_PED_ID", "h", 1)
	T.fake("PED::IS_PED_IN_ANY_VEHICLE", "b", false)
	T.fake("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "b", true)
	T.fake("ENTITY::GET_ENTITY_HEALTH", "i32", 200)
	T.fake("ENTITY::GET_ENTITY_MAX_HEALTH", "i32", 200)
	T.fake("TASK::PED_HAS_USE_SCENARIO_TASK", "b", false)
	T.fake("CLOCK::GET_CLOCK_HOURS", "i32", 12)
	T.fake("ENTITY::GET_ENTITY_COORDS", "v3", x, 0, 0)
end
local run
local function start()
	base()
	run(1100)
end
run = function(ms, walking)
	local left = ms
	while left > 0 do
		clock += 50
		left -= 50
		T.fake("MISC::GET_GAME_TIMER", "i32", clock)
		if walking then
			x += 0.1
			T.fake("ENTITY::GET_ENTITY_COORDS", "v3", x, 0, 0)
		end
		T.wait(50)
	end
end
local function get() return vise.exports.call(GET) end
local function set(h, t)
	local g = get()
	vise.exports.call(ADD, h - g.hunger, t - g.thirst)
end
local function walk(ms)
	T.hold("W")
	run(ms, true)
	T.release("W")
end

local EXIT = "TASK::PED_HAS_USE_SCENARIO_TASK"
local function to_carry()
	start() set(20, 80) walk(2000) run(13000)
	T.fake(EXIT, "b", true) run(300)
	T.fake("CAMERA::GET_GAMEPLAY_CAM_ROT", "v3", 0, 0, 0)
	T.hold("W") run(500, true)
	T.fake(EXIT, "b", false) run(300, true)
end
local function anim() return vise.exports.call("t.anim") end
T.test("upper body goes on, ends by itself", function()
	to_carry()
	local a = anim() T.equal(#a.plays, 1) T.equal(a.plays[1][3], true) T.equal(a.plays[1][4], true) T.equal(a.stops, 0)
	local e = T.calls(EASE, "h,b,v3")[1]
	check(e[4] and true or type(e[3]) == "table", "coord")
	run(15000, true) T.equal(anim().stops, 0)
	run(6000, true) T.equal(anim().stops, 1) T.release("W")
end)
T.test("a button, a wanted level and a menu cut in", function()
	for i, f in { function() T.hold("SPACE") end, function() T.fake("PLAYER::GET_PLAYER_WANTED_LEVEL", "i32", 1) end, function() T.fake("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "b", false) end } do
		local n = anim()
		start() set(80, 80) run(95000)
		to_carry()
		T.equal(#anim().plays, #n.plays + 1)
		f() run(300, true)
		T.equal(anim().stops, n.stops + 1)
		T.release("SPACE") T.release("W")
	end
end)
