-- Witch respawns: where witches come back after they die and how many times. A library: its marker is in the map
-- editor's palette (points.lua), the levels have points of their own (defaults.lua), and the mods that bring
-- witches back use both (Fill a Pot+, Match Rules ++'s Extra lives, abilities). By itself it changes nothing.
-- Mods reach it as R.packages.WitchRespawns:
--   ID                          the marker's record id
--   markers()                   the map's markers (MapMarkers' rows)
--   points()                    the points a witch can stand at: {destination = {ground, marker, witch}, yaw, actor (its
--                               marker; nil: a point of the level)}; how many she cannot; whether they are the level's
--   known(level)                the points a level has without markers, or nil
--   ground(actor)               the safe ground for a witch at an actor, or near it
--   transform(actor, point)     a transform at a point, turned as the actor
--   pick(from, safe, travel)    a place for a witch who was at `from`, away from the hunters: {X, Y, Z, Yaw}, what it is
--   lives                       how many times she comes back (lives.lua)
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C)
    local MM=assert(R.packages.MapMarkers,'Witch respawns needs MapMarkers')
    local M=dofile(dir..'points.lua')(R,C,MM,dofile(dir..'defaults.lua'))
    M.lives=dofile(dir..'lives.lua')(R,C,M)
    dofile(dir..'hearts.lua')(R,C,M.lives)
    return M
end
