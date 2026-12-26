-- A place for a witch: a random point with no hunter near, else the farthest from the hunters, never her own nearest
-- nor one closer than the least ride while there are others.
local choose = dofile('candidate/runtime-source/WitchRespawns/choose.lua')
local function v(x, y, z) return {X = x, Y = y, Z = z or 0} end
local points = {v(0, 0), v(5000, 0), v(10000, 0), v(0, 9000)}
for _ = 1, 50 do
    local i, why = choose(points, {v(10000, 500)}, v(100, 0), 30, 0)
    assert((i == 2 or i == 4) and why:find('no hunter'), 'A random point with no hunter within 30 m, not her own nearest')
end
local seen = {}
for _ = 1, 200 do seen[choose(points, {}, v(100, 0), 30, 0)] = true end
assert(seen[2] and seen[3] and seen[4] and not seen[1], 'Every other point can be the one')
local i, why = choose(points, {v(5000, 100), v(10000, 100), v(0, 8900)}, v(100, 0), 30, 0)
assert(i == 2 or i == 3 or i == 4, 'Every point has a hunter near: one of the others')
i, why = choose({v(0, 0), v(2000, 0), v(4000, 0)}, {v(3500, 0)}, v(0, 0), 30, 0)
assert(i == 2 and why:find('farthest'), 'Every point has a hunter near: the farthest from them')
assert(choose({v(7, 7)}, {v(7, 7)}, v(7, 7), 30, 20) == 1, 'A single point is a ride even next to her')
assert(choose({}, {}, v(0, 0), 30, 20) == nil, 'No point: no ride')
seen = {}
for _ = 1, 200 do seen[choose({v(0, 0), v(1000, 0), v(1500, 0), v(9000, 0)}, {}, v(0, 0), 30, 20)] = true end
assert(seen[4] and not seen[1] and not seen[2] and not seen[3], 'Least ride 20 m: the points closer to her are no ride')
seen = {}
for _ = 1, 200 do seen[choose({v(0, 0), v(1000, 0), v(1500, 0)}, {}, v(0, 0), 30, 20)] = true end
assert(seen[2] and seen[3] and not seen[1], 'Every point closer than the least ride: every one but her nearest')
local _, near = choose({v(9000, 9000), v(2999, 0)}, {v(0, 0)}, v(9000, 9000), 30, 20)
local _, far = choose({v(9000, 9000), v(3000, 0)}, {v(0, 0)}, v(9000, 9000), 30, 20)
assert(near:find('farthest') and far:find('no hunter'), 'The game\'s rule: closer than the distance rules a point out')
print('PASS Witch respawns: the place')
