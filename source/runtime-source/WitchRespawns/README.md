Witch respawns: where witches come back after they die, and how many times. A library: by itself it changes nothing.

- `points.lua`: the respawn point marker of the map editor (block record `monroth.respawn`), the points of the map being
  played (its markers, else its level's), and a place for a witch away from the hunters (`choose.lua`);
- `defaults.lua`: the points of the game's levels, for maps without markers. The nine Fill a Pot levels have the game's
  own; the others were placed on Fill a Pot+'s maps (`tooling/LayoutExporter/mapdata.py unspawn` took them off those);
- `lives.lua`, `hearts.lua`: extra lives. A mod says how many (Match Rules ++'s rule Extra lives); in Fill a Pot they
  add to the game's Witch Lives, in the other modes a dead witch comes back after the same five seconds.

Used by World edits (brings the marker along), Fill a Pot+, Match Rules ++ and abilities; the API is in `package.lua`.
