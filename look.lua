-- How the cat looks: a placeholder made of basic shapes. Phase 2 swaps this file for a real model; nothing else in the
-- mod knows what the cat is made of.
--
-- The body is the actor that moves (and that the host sends to the other players). Head, ears and tail hang on it and
-- are made by every PC itself.
local texts = require("texts")

local M = {}

M.HEIGHT = 20                       -- cm from the floor to the middle of the body
local GROUP = "cat"
local SIZE = { 46, 22, 26 }
local ORANGE, DARK = { 0.85, 0.36, 0.05 }, { 0.45, 0.17, 0.03 }
local SPHERE = "/Engine/BasicShapes/Sphere.Sphere"
local PAINT = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
local INTERACTABLE = "/Script/InteractionSystem.InteractableComponent"
local KEEP_WORLD, MOVABLE, IGNORE, BLOCK, QUERY_ONLY = 1, 2, 0, 2, 1
local NO_OFFSET = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 },
  Scale3D = { X = 1, Y = 1, Z = 1 } }

-- shape, forward, right, up (cm from the middle of the body), size, colour
local PARTS = {
  { "Sphere", 24, 0, 13, { 20, 19, 18 }, ORANGE },
  { "Cone", 24, -5.5, 24, { 7, 7, 9 }, DARK },
  { "Cone", 24, 5.5, 24, { 7, 7, 9 }, DARK },
  { "Sphere", 33, 0, 11, { 5, 6, 4 }, DARK },
  { "Cylinder", -21, 0, 18, { 4, 4, 26 }, DARK },
}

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
  for _, p in ipairs(PARTS) do
    local part = DCT.shape(p[1], { at.X + c * p[2] - s * p[3], at.Y + s * p[2] + c * p[3], at.Z + p[4] }, p[5],
      { color = p[6], solid = false, group = GROUP, rot = { yaw = yaw } })
    part:K2_AttachToActor(actor, FName("None"), KEEP_WORLD, KEEP_WORLD, KEEP_WORLD, false)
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

-- Takes away everything this PC made.
function M.clear() DCT.blocks_clear(GROUP) end

return M
