-- Tests of the brain, for the ModKit's MCP bridge. They use a body that only pretends.
local Brain = require("brain")
local settings = require("settings")

local function setup(changes)
  local cfg = { spawn_minutes = 5, spawn_chance = 100, visit_minutes = 0, mischief_minutes = 6, pet_minutes = 10, max_per_hour = 6 }
  for k, v in pairs(changes or {}) do cfg[k] = v end
  local w = { said = {}, struck = 0, walking = false, alive = false, racks = 1, off = false }
  local body = {
    appear = function() w.alive = w.racks > 0; return w.alive end,
    alive = function() return w.alive end,
    leave = function() w.alive = false end,
    stop = function() w.walking = false end,
    wander = function() end,
    hunt = function() if w.racks > 0 then w.walking = true; return "rack" end end,
    can_strike = function() return w.racks > 0 end,
    arrived = function() return not w.walking end,
    strike = function() w.struck = w.struck + 1; w.off = true; return "Rack 01" end,
    is_off = function() return w.off end,
  }
  local brain = Brain.new(cfg, body, function(key) w.said[key] = (w.said[key] or 0) + 1 end, function() return 0.5 end)
  -- Lets seconds pass. arrive: the cat reaches its rack within a second.
  function w.run(seconds, arrive)
    for _ = 1, seconds do
      brain:update(1)
      if arrive then w.walking = false end
    end
  end
  return brain, w
end

DCT.test("the cat shows up after the set time", function(check)
  local brain, w = setup()
  w.run(299); check.equal(brain.here, false, "before 5 minutes")
  w.run(2); check.equal(brain.here, true, "after 5 minutes")
  check.equal(w.said.arrived, 1, "message")
end)

DCT.test("no cat with chance 0 or without running racks", function(check)
  local brain, w = setup({ spawn_chance = 0 })
  w.run(4000); check.equal(brain.here, false, "chance 0")
  brain, w = setup(); w.racks = 0
  w.run(4000); check.equal(brain.here, false, "no racks")
end)

DCT.test("mischief comes at the set pace", function(check)
  local _, w = setup()
  w.run(301, true); w.run(350, true); check.equal(w.struck, 0, "before 6 minutes")
  w.run(20, true); check.equal(w.struck, 1, "after 6 minutes")
  check.equal(w.said.struck, 1, "message")
end)

DCT.test("the limit per hour holds", function(check)
  local _, w = setup({ mischief_minutes = 1, max_per_hour = 2 })
  w.run(301, true); w.run(3400, true); check.equal(w.struck, 2, "first hour")
  w.run(600, true); check.ok(w.struck > 2, "goes on after an hour")
  _, w = setup({ max_per_hour = 0 })
  w.run(8000, true); check.equal(w.struck, 0, "limit 0")
end)

DCT.test("a petted cat is calm, then restless again", function(check)
  local brain, w = setup({ mischief_minutes = 1 })
  w.run(301, true)
  check.equal(brain:please(10), true, "petted")
  w.run(599, true); check.equal(w.struck, 0, "calm for 10 minutes")
  w.run(120, true); check.equal(w.struck, 1, "restless again")
  check.equal(w.said.restless, 1, "message")
end)

DCT.test("petting stops the cat on its way to a rack", function(check)
  local brain, w = setup()
  w.run(301); brain:hunt_now(); check.ok(brain.prey, "on its way")
  brain:please(10); w.run(60, true)
  check.equal(brain.prey, nil, "gave up"); check.equal(w.struck, 0, "rack still on")
end)

DCT.test("with misbehave off the cat visits but never switches a rack off", function(check)
  local brain, w = setup({ misbehave = false, mischief_minutes = 1 })
  w.run(301); check.ok(brain.here, "came")
  w.run(3600, true); check.equal(w.struck, 0, "no racks off")
  brain:please(1); w.run(120, true); check.equal(w.said.restless, nil, "never restless")
  brain.cfg.misbehave = true; brain:hunt_now(); check.ok(brain.prey, "on its way")
  brain.cfg.misbehave = false; w.run(60, true)
  check.equal(brain.prey, nil, "turned off on the way"); check.equal(w.struck, 0, "rack still on")
end)

DCT.test("the cat gives up when the rack is gone or too far", function(check)
  local brain, w = setup()
  w.run(301); brain:hunt_now(); w.racks = 0; w.run(1)
  check.equal(brain.prey, nil, "rack gone")
  w.racks = 1; brain:hunt_now(); w.run(91); check.equal(w.struck, 0, "never arrived")
end)

DCT.test("a rack that stays off is mentioned again, three times at most", function(check)
  local brain, w = setup({ max_per_hour = 1 })
  w.run(301, true); brain:hunt_now(); w.run(2, true)
  check.equal(w.struck, 1, "switched off"); check.equal(w.said.still_off, nil, "not at once")
  w.run(61, true); check.equal(w.said.still_off, 1, "after a minute")
  w.run(1000, true); check.equal(w.said.still_off, 3, "three at most")
  brain, w = setup({ max_per_hour = 1 })
  w.run(301, true); brain:hunt_now(); w.run(2, true); w.off = false; w.run(1000, true)
  check.equal(w.said.still_off, nil, "switched on in time")
end)

DCT.test("time standing still changes nothing", function(check)
  local brain = setup()
  for _ = 1, 1000 do brain:update(0) end
  check.equal(brain.now, 0, "clock")
end)

DCT.test("a visit ends", function(check)
  local brain, w = setup({ visit_minutes = 2 })
  w.run(301, true); w.run(121, true); check.equal(brain.here, false, "left")
  check.equal(w.said.left, 1, "message")
end)

DCT.test("settings stay within their limits", function(check)
  local c = settings.clean({ enabled = "yes", spawn_minutes = -3, spawn_chance = 900, visit_minutes = "x", mischief_minutes = 0,
    pet_minutes = 5, max_per_hour = 3 })
  check.equal(c.enabled, true, "enabled"); check.equal(c.spawn_minutes, 1, "spawn_minutes")
  check.equal(c.spawn_chance, 100, "spawn_chance"); check.equal(c.visit_minutes, 20, "visit_minutes")
  check.equal(c.mischief_minutes, 1, "mischief_minutes"); check.equal(c.pet_minutes, 5, "pet_minutes")
end)

local Pose = require("pose")
local model = require("cat_model")

-- Lets seconds pass at this speed (cm per second). Returns the last pose and whether the eyes are closed.
local function hold(pose, seconds, speed)
  local now, shut
  for _ = 1, seconds * 30 do now, shut = pose:update(1 / 30, speed / 30) end
  return now, shut
end

DCT.test("a cat with nothing to do sits down, then sleeps, and wakes up to walk", function(check)
  local pose = Pose.new()
  hold(pose, 6, 0); check.equal(pose.sitting, 1, "sits"); check.equal(pose:asleep(), false, "awake")
  local _, shut = hold(pose, 20, 0); check.equal(pose:asleep(), true, "sleeps"); check.equal(shut, true, "eyes closed")
  pose:please(); hold(pose, 1, 0); check.equal(pose:asleep(), true, "petting does not wake it")
  hold(pose, 1, 110); check.equal(pose:asleep(), false, "woke up"); check.equal(pose.sitting, 0, "stands")
  check.equal(pose.sneaking, 0, "walks"); hold(pose, 1, 170); check.equal(pose.sneaking, 1, "sneaks")
end)

DCT.test("a petted cat opens its eyes again and stays awake for a while", function(check)
  local pose, open = Pose.new(), 0
  hold(pose, 4, 0); pose:please()
  local _, shut = hold(pose, 1, 0); check.equal(shut, true, "enjoys it")
  hold(pose, 1, 0)
  for _ = 1, 15 * 30 do local _, closed = pose:update(1 / 30, 0); if not closed then open = open + 1 end end
  check.ok(open > 13 * 30, "eyes mostly open"); check.equal(pose:asleep(), false, "awake")
end)

DCT.test("every part of the cat always has a good angle", function(check)
  local pose = Pose.new()
  for _, speed in ipairs({ 0, 110, 170, 0 }) do
    for _ = 1, 20 do
      local now = hold(pose, 1, speed)
      for name, p in pairs(now) do
        for _, v in ipairs(p) do if v ~= v or math.abs(v) > 360 then check.ok(false, name .. " at speed " .. speed) end end
      end
    end
  end
  local now = pose:update(0.1, 0, 1)
  for _, part in ipairs(model.parts) do
    if part.name ~= "eyes" and part.name ~= "lids" then check.ok(now[part.name], part.name) end
  end
end)
