-- A small panel at the bottom right that lists the racks Derp switched off, until they are all on again.
-- The game has no alert for a rack that is off, and a message is easily missed. On every PC, also for guests.
-- It sits just above the game's own alert list (AlertsDock), takes no mouse, and hides while a menu is open.
local texts = require("texts")

local M = {}

local SHOW = 5                  -- rack names shown, the rest is "+ N more"
local WIDTH = 300
local EDGE, GAP = 32, 12        -- like the game's alert list: 32 from the edges; space between the two
local NO_MOUSE, HIDDEN = 3, 2   -- ESlateVisibility: HitTestInvisible, Hidden

local list = {}                 -- { rack, name, key } in the order they went off
local widget, slot, shown = nil, nil, nil   -- shown: the text the widget was built for
local count = 0

local function rgba(r, g, b, a) return { R = r, G = g, B = b, A = a or 1 } end
local function pad(l, t, r, b) return { Left = l, Top = t or l, Right = r or l, Bottom = b or t or l } end

local function new(class, outer)
  local path = outer:GetFullName():match("^%S+%s+(.+)$")
  local name
  repeat
    count = count + 1
    name = "OfficeCat_Corner_" .. class .. count
  until not path or not StaticFindObject(path .. "." .. name):IsValid()
  local o = StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer, FName(name))
  if not DCT.valid(o) then error("could not create " .. class, 0) end
  return o
end

local function lines()
  local out = { texts.get("corner_title") }
  for i, o in ipairs(list) do
    if i > SHOW then out[#out + 1] = texts.get("corner_more"):format(#list - SHOW); break end
    out[#out + 1] = o.name
  end
  out[#out + 1] = texts.get(#list == 1 and "corner_hint_one" or "corner_hint_many")
  return out
end

local function remove()
  if widget and DCT.valid(widget) then pcall(function() widget:RemoveFromParent() end) end
  widget, slot, shown = nil, nil, nil
end

local function build(pc, text)
  local s = DCT.ui.style()
  local hud = s.panels[8] or { fill = rgba(0.0018, 0.0056, 0.0137, 0.96) }    -- the game's "Hud" panel
  local w = new("UserWidget", pc)
  local tree = new("WidgetTree", w)
  w.WidgetTree = tree
  local canvas = new("CanvasPanel", tree)
  tree.RootWidget = canvas

  local column = new("VerticalBox", tree)
  local box = DCT.ui.box(tree, hud.fill, s.Warning, s.SmallCornerRadius, 1, pad(s.SpaceL, s.SpaceM))
  box:SetContent(column)
  local size = new("SizeBox", tree)
  size:SetWidthOverride(WIDTH)
  size:SetContent(box)

  for i, line in ipairs(text) do
    local first, last = i == 1, i == #text
    local t = DCT.ui.text(tree, line, last and s.CaptionSize or s.SmallSize,
      first and s.Warning or last and s.TextSubtle or s.Text, first and "Bold" or "Regular")
    pcall(function() t:SetAutoWrapText(true) end)
    local row = column:AddChildToVerticalBox(t)
    if not first then row:SetPadding(pad(0, last and 8 or 3, 0, 0)) end
  end

  slot = canvas:AddChildToCanvas(size)
  slot:SetAnchors({ Minimum = { X = 1, Y = 1 }, Maximum = { X = 1, Y = 1 } })
  slot:SetAlignment({ X = 1, Y = 1 })
  slot:SetAutoSize(true)
  w:SetVisibility(NO_MOUSE)
  w:AddToViewport(5)
  widget, shown = w, table.concat(text, "\n")
end

-- The game's HUD and its alert list: the panel goes above the alerts, and hides with the HUD.
local function game_hud()
  local hud, dock
  for _, h in ipairs(FindAllOf("DCTHUDWidget") or {}) do
    if DCT.valid(h) and h:IsInViewport() then hud = h; break end
  end
  for _, d in ipairs(FindAllOf("DCTHudAlertsDock") or {}) do
    local ok, mine = pcall(function() return not hud or d:GetOuter():GetOuter():GetAddress() == hud:GetAddress() end)
    if DCT.valid(d) and ok and mine then dock = d; break end
  end
  return hud, dock
end

-- A rack Derp just switched off. rack: the DCTServerRack.
function M.add(rack, name)
  if not DCT.valid(rack) then return end
  local key = rack:GetAddress()
  for _, o in ipairs(list) do if o.key == key then return end end
  list[#list + 1] = { rack = rack, name = name, key = key }
end

-- Every half second: drop racks that are on again or gone, and keep the panel right.
function M.tick()
  for i = #list, 1, -1 do
    local rack = list[i].rack
    if not DCT.valid(rack) or rack.bPoweredOn == true then table.remove(list, i) end
  end
  if #list == 0 then remove(); return end

  local pc = DCT.player()
  if not DCT.valid(pc) then return end
  local text = lines()
  if not (widget and DCT.valid(widget)) or table.concat(text, "\n") ~= shown then
    remove()
    build(pc, text)
  end

  local hud, dock = game_hud()
  local menu_open = pc.bShowMouseCursor == true or (hud and not hud:IsVisible())
  widget:SetVisibility(menu_open and HIDDEN or NO_MOUSE)
  local above = 0
  if dock then
    local ok, h = pcall(function() return dock:GetDesiredSize().Y end)
    if ok and type(h) == "number" and h > 1 then above = h + GAP end
  end
  slot:SetPosition({ X = -EDGE, Y = -(EDGE + above) })
end

-- A new world destroyed the widget.
function M.forget()
  list, widget, slot, shown = {}, nil, nil, nil
end

-- For testing: what the panel shows, or nil.
function M.text() return #list > 0 and table.concat(lines(), "\n") or nil end

return M
