-- How the cat looks: a placeholder made of basic shapes. Phase 2 swaps this file for a real model; nothing else in the
-- mod knows what the cat is made of.
--
-- The body is the actor that moves (and that the host sends to the other players). Everything else hangs on it and is
-- made by every PC itself.
local texts = require("texts")

local M = {}

M.HEIGHT = 26                       -- cm from the floor to the middle of the body
local GROUP = "cat"
local SIZE = { 44, 20, 22 }
local ORANGE, DARK, CREAM = { 0.85, 0.36, 0.05 }, { 0.4, 0.13, 0.02 }, { 0.9, 0.78, 0.6 }
local PINK, GREEN, BLACK = { 0.85, 0.35, 0.35 }, { 0.25, 0.65, 0.1 }, { 0.01, 0.01, 0.01 }
local SPHERE = "/Engine/BasicShapes/Sphere.Sphere"
local PAINT = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
local INTERACTABLE = "/Script/InteractionSystem.InteractableComponent"
local KEEP_WORLD, MOVABLE, IGNORE, BLOCK, QUERY_ONLY = 1, 2, 0, 2, 1
local NO_OFFSET = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 },
  Scale3D = { X = 1, Y = 1, Z = 1 } }

-- shape, forward, right, up (cm from the middle of the body), size, colour, pitch, roll
local PARTS = {
  -- chest, back and the light front
  { "Sphere", 13, 0, 1, { 22, 19, 22 }, ORANGE },
  { "Sphere", -14, 0, 0, { 22, 21, 23 }, ORANGE },
  { "Sphere", 19, 0, -2, { 14, 13, 16 }, CREAM },
  -- stripes around the body
  { "Cylinder", -14, 0, 0, { 23.8, 21.8, 2.5 }, DARK, 90 },
  { "Cylinder", -5, 0, 0, { 22.4, 20.4, 2.5 }, DARK, 90 },
  { "Cylinder", 4, 0, 0, { 22.6, 20.6, 2.5 }, DARK, 90 },
  -- head
  { "Sphere", 27, 0, 15, { 20, 20, 18 }, ORANGE },
  { "Sphere", 28, 0, 23, { 9, 2, 3 }, DARK },
  { "Sphere", 28, -4, 22, { 8, 2, 3 }, DARK },
  { "Sphere", 28, 4, 22, { 8, 2, 3 }, DARK },
  { "Sphere", 35.5, -2.8, 12, { 7, 7, 6 }, CREAM },
  { "Sphere", 35.5, 2.8, 12, { 7, 7, 6 }, CREAM },
  { "Sphere", 39, 0, 14.5, { 3, 4, 2.5 }, PINK },
  { "Sphere", 34.5, -4.8, 18, { 4, 4.5, 5 }, GREEN },
  { "Sphere", 34.5, 4.8, 18, { 4, 4.5, 5 }, GREEN },
  { "Sphere", 36.1, -5, 18, { 1.8, 1.4, 4.2 }, BLACK },
  { "Sphere", 36.1, 5, 18, { 1.8, 1.4, 4.2 }, BLACK },
  { "Cone", 25, -6, 26, { 7, 8, 10 }, ORANGE },
  { "Cone", 25, 6, 26, { 7, 8, 10 }, ORANGE },
  { "Cone", 26.6, -6, 25.3, { 5, 5.5, 7.5 }, PINK },
  { "Cone", 26.6, 6, 25.3, { 5, 5.5, 7.5 }, PINK },
  -- whiskers
  { "Cylinder", 36, -9, 13, { 0.4, 0.4, 10 }, CREAM, 0, 82 },
  { "Cylinder", 36, -9, 11, { 0.4, 0.4, 10 }, CREAM, 0, 98 },
  { "Cylinder", 36, 9, 13, { 0.4, 0.4, 10 }, CREAM, 0, 98 },
  { "Cylinder", 36, 9, 11, { 0.4, 0.4, 10 }, CREAM, 0, 82 },
  -- tail: three pieces that curve up
  { "Cylinder", -23.9, 0, 9.4, { 5, 5, 12 }, ORANGE, 55 },
  { "Sphere", -28.8, 0, 12.9, { 5, 5, 5 }, ORANGE },
  { "Cylinder", -30.9, 0, 18.5, { 5, 5, 12 }, DARK, 20 },
  { "Sphere", -32.9, 0, 24.2, { 5, 5, 5 }, ORANGE },
  { "Cylinder", -31.5, 0, 29.5, { 5, 5, 11 }, ORANGE, -15 },
  { "Sphere", -30, 0, 34.8, { 5, 5, 6 }, DARK },
}
-- Legs: forward, right, and which of the two steps it makes (a walking cat moves opposite legs together).
local LEGS = { { 14, -6, 0 }, { 14, 6, 1 }, { -14, -6.5, 1 }, { -14, 6.5, 0 } }
local STRIDE, SWING, LIFT = 34, 4.5, 2.5    -- cm
local legs = {}                             -- { actor, forward, right, up, step }
local walked, standing = 0, true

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

local function add_parts(actor)
  local at, yaw = actor:K2_GetActorLocation(), actor:K2_GetActorRotation().Yaw
  local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
  local function add(shape, x, y, z, size, color, pitch, roll)
    local part = DCT.shape(shape, { at.X + c * x - s * y, at.Y + s * x + c * y, at.Z + z }, size,
      { color = color, solid = false, group = GROUP, rot = { yaw = yaw, pitch = pitch, roll = roll } })
    part:K2_AttachToActor(actor, FName("None"), KEEP_WORLD, KEEP_WORLD, KEEP_WORLD, false)
    return part
  end
  for _, p in ipairs(PARTS) do add(table.unpack(p, 1, 8)) end
  legs, walked, standing = {}, 0, true
  for _, l in ipairs(LEGS) do
    legs[#legs + 1] = { add("Cylinder", l[1], l[2], -16, { 6, 6, 18 }, ORANGE), l[1], l[2], -16, l[3] }
    legs[#legs + 1] = { add("Sphere", l[1] + 1.5, l[2], -23.5, { 9, 7, 5 }, CREAM), l[1] + 1.5, l[2], -23.5, l[3] }
  end
end

-- Moves the legs for this many cm of walking; 0 puts them back under the cat.
function M.walk(cm)
  if cm < 0.1 then
    if standing then return end
    standing, walked = true, 0
  else
    standing, walked = false, walked + cm
  end
  for _, leg in ipairs(legs) do
    local x, z = 0, 0
    if not standing then
      local a = 2 * math.pi * (walked / STRIDE + leg[5] / 2)
      x, z = SWING * math.sin(a), LIFT * math.max(0, math.cos(a))
    end
    -- Places on the body count in the body's own, stretched size.
    leg[1]:K2_SetActorRelativeLocation({ X = (leg[2] + x) * 100 / SIZE[1], Y = leg[3] * 100 / SIZE[2],
      Z = (leg[4] + z) * 100 / SIZE[3] }, false, {}, true)
  end
end

-- A new cat on this PC (the host's). at: a place on the floor.
function M.create(at)
  DCT.blocks_clear(GROUP)
  local actor = DCT.shape("Sphere", { at.x, at.y, at.z + M.HEIGHT }, SIZE, { color = ORANGE, solid = true, group = GROUP })
  only_for_petting(actor.StaticMeshComponent)
  add_parts(actor)
  add_prompt(actor)
  return actor
end

-- A co-op guest gets only the bare actor from the host: give it the same looks and the prompt.
function M.dress(actor)
  DCT.blocks_clear(GROUP)
  local mesh, sphere, paint = actor.StaticMeshComponent, DCT.object(SPHERE), DCT.object(PAINT)
  if not sphere or not paint then error("basic shapes not loaded", 0) end
  mesh:SetMobility(MOVABLE)
  mesh:SetStaticMesh(sphere)
  actor:SetActorScale3D({ X = SIZE[1] / 100, Y = SIZE[2] / 100, Z = SIZE[3] / 100 })
  local m = mesh:CreateDynamicMaterialInstance(0, paint, FName("None"))
  m:SetVectorParameterValue(FName("Color"), { R = ORANGE[1], G = ORANGE[2], B = ORANGE[3], A = 1 })
  only_for_petting(mesh)
  add_parts(actor)
  add_prompt(actor)
end

-- The world is gone and the cat with it: touch nothing.
function M.forget() legs, standing = {}, true end

-- Takes away everything this PC made.
function M.clear()
  M.forget()
  DCT.blocks_clear(GROUP)
end

return M
