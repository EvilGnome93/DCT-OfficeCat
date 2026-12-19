-- How the cat looks: draws cat_model.lua and lets pose.lua move it. Nothing else in the mod knows what the cat is made
-- of, so a real skeletal model can take its place.
--
-- The actor that moves (and that the host sends to the other players) is a ball nobody sees: the game's look for things
-- to use hits it. The cat hangs on it and is made by every PC itself.
local texts = require("texts")
local model = require("cat_model")
local Pose = require("pose")

local M = {}

M.HEIGHT = 26                       -- cm from the floor to the middle of the body
local GROUP = "cat"
local BALL = 0.4                    -- size of the ball, 1 = a metre. The same in every direction, or the cat gets bent.
local SPHERE = "/Engine/BasicShapes/Sphere.Sphere"
local PAINT = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
local MESH = "/Script/ProceduralMeshComponent.ProceduralMeshComponent"
local INTERACTABLE = "/Script/InteractionSystem.InteractableComponent"
local KEEP_RELATIVE, MOVABLE, IGNORE, BLOCK, QUERY_ONLY = 0, 2, 0, 2, 1
local NONE = { X = 0, Y = 0, Z = 0 }
local NO_TURN = { X = 0, Y = 0, Z = 0, W = 1 }
local NO_OFFSET = { Rotation = NO_TURN, Translation = NONE, Scale3D = { X = 1, Y = 1, Z = 1 } }
-- Undoes the size of the ball.
local ON_BALL = { Rotation = NO_TURN, Translation = NONE, Scale3D = { X = 1 / BALL, Y = 1 / BALL, Z = 1 / BALL } }

local parts = {}                    -- name -> component
local pose, closed = nil, false

-- The channel the game looks for things to use on.
local function trace_channel()
  local ok, channel = pcall(function() return DCT.player().Pawn:GetInteractionComponent().TraceChannel end)
  return ok and type(channel) == "number" and channel > 0 and channel or 16
end

-- Nobody bumps into the cat and staff walk through it: only the game's look for things to use hits it.
local function only_for_petting(mesh)
  mesh:SetCollisionEnabled(QUERY_ONLY)
  mesh:SetCollisionResponseToAllChannels(IGNORE)
  mesh:SetCollisionResponseToChannel(trace_channel(), BLOCK)
  pcall(function() mesh:SetCanEverAffectNavigation(false) end)
end

local function add_prompt(actor)
  local class = DCT.object(INTERACTABLE)
  if not class then error("the game's InteractableComponent was not found", 0) end
  local c = actor:AddComponentByClass(class, false, NO_OFFSET, false)
  if not DCT.valid(c) then error("no petting prompt", 0) end
  c:SetPromptTexts(FText(texts.get("prompt")), FText(texts.get("name")))
  c:SetInteractionEnabled(true)
end

-- The points of the model as the engine wants them. Made once.
local function unpack_model()
  if model.ready then return end
  for _, part in ipairs(model.parts) do
    for _, s in ipairs(part.sections) do
      local points, normals, v = {}, {}, s.v
      for i = 1, #v, 6 do
        points[#points + 1] = { X = v[i], Y = v[i + 1], Z = v[i + 2] }
        normals[#normals + 1] = { X = v[i + 3], Y = v[i + 4], Z = v[i + 5] }
      end
      s.points, s.normals, s.v = points, normals, nil
    end
  end
  model.ready = true
end

local function add_parts(actor)
  local class, paint = DCT.object(MESH), DCT.object(PAINT)
  if not class or not paint then error("the game can't draw own models", 0) end
  unpack_model()
  parts, pose, closed = {}, Pose.new(), false
  local paints = {}
  for _, part in ipairs(model.parts) do
    local comp = actor:AddComponentByClass(class, false, part.parent and NO_OFFSET or ON_BALL, false)
    if not DCT.valid(comp) then error("could not add " .. part.name, 0) end
    parts[part.name] = comp
    comp:SetCollisionEnabled(0)
    for i, s in ipairs(part.sections) do
      comp:CreateMeshSection_LinearColor(i - 1, s.points, s.t, s.normals, {}, {}, {}, {}, {}, {}, false, false)
      if paints[s.color] then
        comp:SetMaterial(i - 1, paints[s.color])
      else
        local m, c = comp:CreateDynamicMaterialInstance(i - 1, paint, FName("None")), model.colors[s.color]
        m:SetVectorParameterValue(FName("Color"), { R = c[1], G = c[2], B = c[3], A = 1 })
        paints[s.color] = m
      end
    end
    if part.parent then
      comp:K2_AttachToComponent(parts[part.parent], FName("None"), KEEP_RELATIVE, KEEP_RELATIVE, KEEP_RELATIVE, false)
      comp:K2_SetRelativeLocation({ X = part.pivot[1], Y = part.pivot[2], Z = part.pivot[3] }, false, {}, true)
    end
  end
  parts.lids:SetVisibility(false, false)
  M.animate(0, 0)
end

-- Moves the cat's parts. dt: seconds, cm: how far it walked in them, air: 0 to 1, how far into the air it is.
function M.animate(dt, cm, air)
  if not pose or not DCT.valid(parts.body) then return end
  local now, shut = pose:update(dt, cm, air)
  for name, p in pairs(now) do
    parts[name]:K2_SetRelativeRotation({ Pitch = p[1], Yaw = p[2], Roll = p[5] or 0 }, false, {}, true)
  end
  local b, h, neck = now.body, now.head, model.parts[2].pivot
  parts.head:K2_SetRelativeLocation({ X = neck[1] + h[3], Y = neck[2] + (h[6] or 0), Z = neck[3] + h[4] }, false, {}, true)
  parts.body:K2_SetRelativeLocation({ X = b[3] / BALL, Y = 0, Z = b[4] / BALL }, false, {}, true)
  if shut ~= closed then
    closed = shut
    parts.eyes:SetVisibility(not shut, false)
    parts.lids:SetVisibility(shut, false)
  end
end

-- It was petted: closed eyes and a tail straight up.
function M.please() if pose then pose:please() end end
function M.asleep() return pose ~= nil and pose:asleep() end

-- A new cat on this PC (the host's). at: a place on the floor.
function M.create(at)
  DCT.blocks_clear(GROUP)
  local size = BALL * 100
  local actor = DCT.shape("Sphere", { at.x, at.y, at.z + M.HEIGHT }, { size, size, size }, { solid = true, group = GROUP, color = { 1, 1, 1 } })
  actor.StaticMeshComponent:SetVisibility(false, false)
  only_for_petting(actor.StaticMeshComponent)
  add_parts(actor)
  add_prompt(actor)
  return actor
end

-- A co-op guest gets only the bare actor from the host: give it the same looks and the prompt.
function M.dress(actor)
  local mesh, sphere = actor.StaticMeshComponent, DCT.object(SPHERE)
  if not sphere then error("basic shapes not loaded", 0) end
  mesh:SetMobility(MOVABLE)
  mesh:SetStaticMesh(sphere)
  mesh:SetVisibility(false, false)
  actor:SetActorScale3D({ X = BALL, Y = BALL, Z = BALL })
  only_for_petting(mesh)
  add_parts(actor)
  add_prompt(actor)
end

-- The world is gone and the cat with it: touch nothing.
function M.forget() parts, pose, closed = {}, nil, false end

-- Takes away everything this PC made.
function M.clear()
  M.forget()
  DCT.blocks_clear(GROUP)
end

return M
