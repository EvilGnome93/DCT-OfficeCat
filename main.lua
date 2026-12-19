-- Office Cat: a cat that steps on the power buttons of your racks, unless you pet it.
--
-- settings.lua  config.json            brain.lua  what the cat wants (no game objects)
-- texts.lua     messages, en and nl    body.lua   walking and mischief, on the host
-- racks.lua     the racks              look.lua   draws the cat
-- nav.lua       ways across the floor  pose.lua   how it walks, sits and looks around (no game objects)
-- voice.lua     what DataAI says       cat_model.lua  its shape, made in Blender (tools/from_blend.py)
-- corner.lua    racks still off        guest.lua  co-op guests
-- sound.lua     the purr (sounds/)
-- upstairs.lua  the Second Floor mod   floorgrid.lua  a walking map for upstairs (no game objects)
local settings = require("settings")
local texts = require("texts")
local Brain = require("brain")
local body = require("body")
local look = require("look")
local guest = require("guest")
local voice = require("voice")
local corner = require("corner")
local sound = require("sound")
local nav = require("nav")

local cfg = settings.read()
texts.language = cfg.language

local brain = nil            -- only on the host
local petted = false         -- set by the hooks, handled by the timer
local pet_at = -10
local called = false         -- Ctrl+F5 was pressed: the cat comes to you (host only)

local function read_settings()
  cfg = settings.read()
  texts.language = cfg.language
  if brain then brain.cfg = cfg end
end

-- "host" or "guest" and the game state, or nil without a game. While a guest is joining, the ModKit may still say
-- "host", so the game state is asked too.
local function role()
  if not DCT.world() then return nil end
  local gs = DCT.game_state()
  if not gs then return nil end
  local ok, host = pcall(function() return gs:HasAuthority() end)
  if not ok then return nil end
  return host and DCT.has_authority() and "host" or "guest", gs
end

local function forget()
  brain, petted = nil, false
  body.forget()
  guest.forget()
  corner.forget()
  sound.forget()
  nav.forget()
end

-- The cat's messages on the host. DataAI is an extra: when she fails, the cat goes on.
local function say(key, name, rack)
  texts.say(key, name)
  if key ~= "struck" then return end
  if rack then
    local ok, e = pcall(corner.add, rack, name)
    if not ok then DCT.warn("corner panel: %s", tostring(e)) end
  end
  local ok, e = pcall(voice.say)
  if not ok then DCT.warn("DataAI could not say it: %s", tostring(e)) end
end

-- Petting ------------------------------------------------------------------------
-- A press of E on this PC ends in HandleInteractionCompleted; a guest's press reaches the host as Server_Interact.
-- Both can come for one press, so they only set a flag. The work is done in the timer: hooks run in the middle of the
-- player's key press, where little should happen (UE4SS issue 1445).
local function on_interact(_, target)
  local t = target:get()
  if body.is(t) or guest.is(t) then petted = true end
end
DCT.hook("/Script/AITycoon.DCTCharacter:HandleInteractionCompleted", on_interact)
DCT.hook("/Script/InteractionSystem.InteractionComponent:Server_Interact", on_interact)

local function handle_petting()
  if not petted then return end
  petted = false
  if os.clock() - pet_at < 1 then return end
  pet_at = os.clock()
  local purr = false
  if brain then
    if brain:please(cfg.pet_minutes) then body.petted(); texts.say("petted"); purr = true end
  else
    look.please()            -- a guest: the host does the rest
    texts.say("petted")
    purr = true
  end
  if purr then             -- only the player who pets hears it
    local ok, e = pcall(sound.play, "purr.m4a")
    if not ok then DCT.warn("purr: %s", tostring(e)) end
  end
end

-- Ctrl+F5: calls the cat to you. Only the host has a cat to call. Not Ctrl+F10 (Second Floor's debug mark) or Ctrl+F11
-- (fullscreen in windowed mode); Ctrl+F6 to F9 belong to the ModKit (18.12.2026).
DCT.key("F5", { "CONTROL" }, function() called = true end)

local function handle_call()
  if not called then return end
  called = false
  local pawn = DCT.player() and DCT.player().Pawn
  if not DCT.valid(pawn) then return end
  local l = pawn:K2_GetActorLocation()
  local half = 90
  pcall(function() half = pawn.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
  if brain:call() then
    if body.come_to({ x = l.X, y = l.Y, z = l.Z - half }) then DCT.log("Derp was called")
    else DCT.log("Derp was called, but he sees no way to you (another floor?)") end
  end
end

-- Timers --------------------------------------------------------------------------
-- An error is logged once per timer and does not stop the cat.
local function every(ms, name, fn)
  local last
  DCT.every(ms, function()
    local ok, e = pcall(fn)
    if not ok and tostring(e) ~= last then last = tostring(e); DCT.warn("%s: %s", name, last) end
  end)
end

local clock, rounds = nil, 0
every(500, "cat", function()
  local who, gs = role()
  if not who then
    if brain then forget() end
    clock = nil
    return
  end
  local ok, e = pcall(corner.tick)       -- on its own: a problem with the panel never stops the cat
  if not ok then DCT.warn("corner panel: %s", tostring(e)) end
  if who == "guest" then
    if brain then forget() end
    called = false
    handle_petting()
    rounds = rounds + 1
    if rounds % 6 == 0 then guest.look_for_cat(); voice.ready() end
    guest.watch_racks()
    return
  end
  if not brain then brain = Brain.new(cfg, body, say) end
  handle_petting()
  -- Game time: it stands still while the game is paused. The company's time can be stopped too.
  local now = gs:GetServerWorldTimeSeconds()
  local dt = clock and now - clock or 0
  clock = now
  if not cfg.enabled then
    if brain.here then brain:go_away(true) end
    return
  end
  handle_call()
  if gs:IsTimeStopped() then return end
  brain:update(math.max(0, math.min(dt, 2)))
end)

local moved_at = nil
-- Every frame: with 16 ms the timer missed 1 frame in 10 and the cat stuttered (19.12.2026).
every(1, "walking", function()
  if not brain then return end
  if not brain.here then moved_at = nil; return end
  local gs = DCT.game_state()
  if not gs then return end
  local now = gs:GetServerWorldTimeSeconds()
  local dt = moved_at and now - moved_at or 0
  moved_at = now
  if dt > 0 then body.tick(math.min(dt, 0.2)) end
end)

-- A guest gets the cat's places from the host, which come less often than its own frames.
every(16, "guest", function() if not brain then guest.tick() end end)

-- Measures the floor upstairs (Second Floor mod) a little at a time: only the host walks a cat.
every(50, "upstairs", function()
  if not brain then return end
  local gs = DCT.game_state()
  if gs then nav.scan(gs:GetServerWorldTimeSeconds()) end
end)

DCT.on("map_loaded", forget)
DCT.on("game_ready", read_settings)
DCT.on("data_reloaded", read_settings)      -- Ctrl+F7

-- For testing through the ModKit's MCP bridge.
DCT.export({
  brain = function() return brain end,
  body = body,
  say = say,
  corner = corner,
  come = function() return brain and brain:come() end,
  call = function() called = true end,
  hunt = function() return brain and brain.here and brain:hunt_now() end,
})
require("tests")
DCT.log("Office Cat %s loaded", tostring(DCT.mod.version))
