-- Where a witch goes: the index of a random point with no hunter within safe metres, else the point farthest
-- from the hunters; a point closer to her than travel metres is out while there are others (the nearest of
-- them stays out too). points, hunters: locations; her: her location. nil when there is no point.
return function(points, hunters, her, safe, travel)
    local function d2(a, b) return (a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2 end
    -- (out: her nearest point while there are others, and those closer than travel while others are left)
    local nearest
    for i, p in ipairs(points) do if not nearest or d2(p, her) < d2(points[nearest], her) then nearest = i end end
    local out, left = {}, 0
    if #points > 1 then out[nearest] = true end
    for i, p in ipairs(points) do
        if d2(p, her) < (travel * 100) ^ 2 then out[i] = true end
        if not out[i] then left = left + 1 end
    end
    if left == 0 then out = {}; if #points > 1 then out[nearest] = true end end
    local free, far, farGap = {}, nil, -1
    for i, p in ipairs(points) do
        if not out[i] then
            local gap = math.huge
            for _, h in ipairs(hunters) do gap = math.min(gap, d2(p, h)) end
            -- (as the game's own respawn: a hunter closer than the distance rules the point out)
            if gap >= (safe * 100) ^ 2 then free[#free + 1] = i end
            if gap > farGap then far, farGap = i, gap end
        end
    end
    if #free > 0 then return free[math.random(#free)], 'no hunter within ' .. safe .. ' m' end
    return far, 'every point has a hunter within ' .. safe .. ' m - the farthest from them'
end
