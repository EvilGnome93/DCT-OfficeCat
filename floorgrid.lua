-- A walking map of square cells for a floor without the game's walking map (upstairs with the Second Floor mod).
-- No game objects: upstairs.lua fills it, so this part is tested on its own (tests.lua).
--
-- Cells are counted from 0. A cell is "floor" when it was measured as floor, and walkable when it and its four
-- neighbours are floor: that keeps the cat a cell away from rails, machines and holes.
local Grid = {}
Grid.__index = Grid

local SQRT2 = math.sqrt(2)
local NEAR_GOAL = 2.5           -- cells: a way that ends this close to the goal counts as complete

function Grid.new(x0, y0, cell, nx, ny)
  return setmetatable({ x0 = x0, y0 = y0, cell = cell, nx = nx, ny = ny, floor = {}, ok = nil, part = nil }, Grid)
end

function Grid:index(i, j) return j * self.nx + i end
function Grid:cell_of(x, y) return math.floor((x - self.x0) / self.cell), math.floor((y - self.y0) / self.cell) end
function Grid:center(i, j) return self.x0 + (i + 0.5) * self.cell, self.y0 + (j + 0.5) * self.cell end
function Grid:inside(i, j) return i >= 0 and j >= 0 and i < self.nx and j < self.ny end

function Grid:set_floor(i, j) self.floor[self:index(i, j)] = true end

function Grid:walkable(i, j) return self:inside(i, j) and self.ok[self:index(i, j)] == true end

-- Works out the walkable cells and which of them belong together (a cat can't jump over a hole).
function Grid:finish()
  local f, ok, nx, ny = self.floor, {}, self.nx, self.ny
  local count = 0
  for j = 1, ny - 2 do
    for i = 1, nx - 2 do
      local k = j * nx + i
      if f[k] and f[k - 1] and f[k + 1] and f[k - nx] and f[k + nx] then ok[k] = true; count = count + 1 end
    end
  end
  self.ok, self.count = ok, count
  local part, n = {}, 0
  for k in pairs(ok) do
    if not part[k] then
      n = n + 1
      local stack = { k }
      part[k] = n
      while #stack > 0 do
        local c = table.remove(stack)
        for _, d in ipairs({ 1, -1, nx, -nx }) do
          local m = c + d
          if ok[m] and not part[m] and not (d == 1 and m % nx == 0) and not (d == -1 and c % nx == 0) then
            part[m] = n
            stack[#stack + 1] = m
          end
        end
      end
    end
  end
  self.part = part
  return count
end

-- The nearest walkable cell to i, j, at most `reach` cells away, or nil.
function Grid:nearest(i, j, reach)
  reach = reach or 2
  if self:walkable(i, j) then return i, j end
  for r = 1, reach do
    local best, bi, bj
    for dj = -r, r do
      for di = -r, r do
        if math.max(math.abs(di), math.abs(dj)) == r and self:walkable(i + di, j + dj) then
          local d = di * di + dj * dj
          if not best or d < best then best, bi, bj = d, i + di, j + dj end
        end
      end
    end
    if best then return bi, bj end
  end
  return nil
end

-- The same, from a place on the floor.
function Grid:nearest_to(x, y, reach)
  local i, j = self:cell_of(x, y)
  return self:nearest(i, j, reach)
end

-- Can the cat go in a straight line from one cell to the other, over walkable cells only?
function Grid:clear_line(i0, j0, i1, j1)
  local n = math.max(math.abs(i1 - i0), math.abs(j1 - j0)) * 2
  if n == 0 then return self:walkable(i0, j0) end
  for s = 0, n do
    local x, y = i0 + (i1 - i0) * s / n, j0 + (j1 - j0) * s / n
    -- every cell the line touches, also where it passes a corner
    local a, b = math.floor(x + 0.5), math.floor(y + 0.5)
    if not self:walkable(a, b) then return false end
    local fx, fy = x + 0.5 - a, y + 0.5 - b
    if (fx < 0.05 or fx > 0.95) and not self:walkable(fx < 0.5 and a - 1 or a + 1, b) then return false end
    if (fy < 0.05 or fy > 0.95) and not self:walkable(a, fy < 0.5 and b - 1 or b + 1) then return false end
  end
  return true
end

-- A small binary heap for the search.
local function push(heap, k, cost)
  heap[#heap + 1] = { k, cost }
  local c = #heap
  while c > 1 do
    local p = c // 2
    if heap[p][2] <= heap[c][2] then break end
    heap[p], heap[c] = heap[c], heap[p]
    c = p
  end
end

local function pop(heap)
  local top = heap[1]
  local last = table.remove(heap)
  if #heap > 0 then
    heap[1] = last
    local c = 1
    while true do
      local l, r, m = 2 * c, 2 * c + 1, c
      if heap[l] and heap[l][2] < heap[m][2] then m = l end
      if heap[r] and heap[r][2] < heap[m][2] then m = r end
      if m == c then break end
      heap[m], heap[c] = heap[c], heap[m]
      c = m
    end
  end
  return top[1]
end

-- The way from (ax, ay) to (bx, by): a list of { x, y } (the first is a itself) and whether it gets there.
-- nil when the start is not on the walking map.
function Grid:path(ax, ay, bx, by)
  local si, sj = self:nearest_to(ax, ay, 4)   -- the cat itself may hide a few cells from the scan
  if not si then return nil end
  local gi, gj = self:nearest_to(bx, by, 4)
  local nx = self.nx
  local start = self:index(si, sj)
  local goal = gi and self:index(gi, gj)
  if goal and self.part[goal] ~= self.part[start] then goal = nil end
  local ti, tj = self:cell_of(bx, by)
  local function guess(k)
    local i, j = k % nx, k // nx
    local dx, dy = math.abs(i - ti), math.abs(j - tj)
    return math.max(dx, dy) + (SQRT2 - 1) * math.min(dx, dy)
  end
  local cost, from, done = { [start] = 0 }, {}, {}
  local heap = {}
  push(heap, start, guess(start))
  local best, best_guess = start, guess(start)
  while #heap > 0 do
    local k = pop(heap)
    if not done[k] then
      done[k] = true
      if k == goal then best = k; break end
      local g = guess(k)
      if g < best_guess then best, best_guess = k, g end
      local i, j = k % nx, k // nx
      for dj = -1, 1 do
        for di = -1, 1 do
          if (di ~= 0 or dj ~= 0) and self:walkable(i + di, j + dj)
             and (di == 0 or dj == 0 or (self:walkable(i + di, j) and self:walkable(i, j + dj))) then
            local m = self:index(i + di, j + dj)
            local c = cost[k] + ((di ~= 0 and dj ~= 0) and SQRT2 or 1)
            if not done[m] and (not cost[m] or c < cost[m]) then
              cost[m], from[m] = c, k
              push(heap, m, c + guess(m))
            end
          end
        end
      end
    end
  end
  -- the cells back to the start, then only the corners where the straight line is blocked
  local cells = {}
  local k = best
  while k do table.insert(cells, 1, k); k = from[k] end
  local keep = { cells[1] }
  local a = 1
  while a < #cells do
    local b = #cells
    local ai, aj = cells[a] % nx, cells[a] // nx
    while b > a + 1 and not self:clear_line(ai, aj, cells[b] % nx, cells[b] // nx) do b = b - 1 end
    keep[#keep + 1] = cells[b]
    a = b
  end
  local points = { { x = ax, y = ay } }
  for n = 2, #keep do
    local x, y = self:center(keep[n] % nx, keep[n] // nx)
    points[#points + 1] = { x = x, y = y }
  end
  local ei, ej = best % nx, best // nx
  local complete = math.sqrt((ei - ti) ^ 2 + (ej - tj) ^ 2) <= NEAR_GOAL
  if complete and #points >= 1 then
    local ci, cj = self:cell_of(bx, by)
    if self:walkable(ci, cj) and self.part[self:index(ci, cj)] == self.part[best] then
      points[#points + 1] = { x = bx, y = by }
    end
  end
  if #points < 2 then points[2] = { x = points[1].x, y = points[1].y } end
  return points, complete
end

-- A random walkable place within `radius` of (x, y) that the cat can reach from there, or nil.
function Grid:random_near(x, y, radius, random)
  random = random or math.random
  local si, sj = self:nearest_to(x, y, 4)
  local part = si and self.part[self:index(si, sj)]
  local r = math.floor(radius / self.cell)
  local ci, cj = self:cell_of(x, y)
  ci, cj = si or ci, sj or cj
  for _ = 1, 40 do
    local i = ci + math.floor((random() * 2 - 1) * r + 0.5)
    local j = cj + math.floor((random() * 2 - 1) * r + 0.5)
    local k = self:index(i, j)
    if self:walkable(i, j) and (not part or self.part[k] == part) then
      local cx, cy = self:center(i, j)
      if (cx - x) ^ 2 + (cy - y) ^ 2 <= radius * radius then return cx, cy end
    end
  end
  return nil
end

return Grid
