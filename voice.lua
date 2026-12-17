-- DataAI, the game's assistant, complains about the cat. Text only: her voice is a recorded sound per line, so she
-- can't speak a new sentence.
--
-- She only says lines of the game's own table, and UE4SS can't add a row to it. So one row is borrowed: Demo_End, which
-- only the demo of the game uses. The change is in memory only and is gone when the game is closed.
local texts = require("texts")

local M = {}

local TABLE = "/Game/DCT/Data/DT_DCT_DataAILines.DT_DCT_DataAILines"
local ROW = "Demo_End"
local PRIORITY = 2             -- like the game's own line about a rack without network
local lines, count = nil, 0

-- Puts the next cat line in the borrowed row. Every PC does this for itself, in its own language.
function M.prepare()
  if not (lines and DCT.valid(lines)) then lines = DCT.object(TABLE) end
  local row = lines and lines:FindRow(ROW)
  if not row then return false end
  local choice = texts.get("voice")
  row.Line = FText(choice[count % #choice + 1])
  count = count + 1
  row.Priority = PRIORITY
  -- No sound: a reference to something that is not a sound. Otherwise she would speak the end of the demo.
  row.Voice = DCT.object("/Script/Engine.Default__KismetSystemLibrary"):Conv_ObjectToSoftObjectReference(lines)
  return true
end

-- For guests: the row has to be ready before the host lets her speak.
function M.ready()
  if not (lines and DCT.valid(lines)) then M.prepare() end
end

-- On the host. The game passes it on to the guests.
function M.say()
  local company = DCT.find("DCTProjectManagerComponent")
  if DCT.valid(company) and M.prepare() then company:MulticastSayLine(FName(ROW)) end
end

return M
