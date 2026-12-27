-- Run from the worktree root. A rules offer comes into force one way, whoever takes it: the host's Accept
-- and a mod that takes offers (Auto host's Yes-man) give the same effects (review 11-22 A3: Yes-man's take
-- was in force at once, the host's Accept only from the next match).
local MODE='/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectiveGameMode.B_ObjectiveGameMode_C'
local game=dofile('review-tests/reflection/game.lua')
local GAMESTATE='/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectiveGameState.B_ObjectiveGameState_C'
local calls
local gs={}
for _,name in ipairs({'UpdateMatchRules','UpdateSkillRules','UpdateModRules','UpdatePowerupRules'}) do
    gs[name]=function() calls[#calls+1]=name end
end
game.stub(GAMESTATE,gs)
local gm=game.stub(MODE,{IsLiveRuleEditingAllowed=true})
local state={role='host',mode='B_ObjectiveGameMode_C',gs=gs,gm=gm,is_creative=false}
local watches,requests,events,lines={},{},{},{}
local R={log=function() end,text=function(v) return v end,on=function(name,fn) events[name]=fn end}
local C={session=function() return state end,state=function() end,
    net={publish=function(topic) calls[#calls+1]='publish '..topic end,watch=function(topic,fn) watches[topic]=fn end,
        request=function() end,on_request=function(topic,fn) requests[topic]=fn end}}
local D={clean=function(doc) assert(type(doc)=='table','Invalid rules');return doc end,clone=function(doc) return doc end}
local RK={load_sections=function(extras) calls[#calls+1]='load '..tostring(extras.mine) end}
local live=true
local M={R=R,C=C,doc=D,RK=RK,U={error_line=function(text) lines[#lines+1]=text end},
    CORE='/Game/Blueprints/Core/',hooks={on=function() end,post=function() end,session=function() end},
    stage=function(doc) calls[#calls+1]='stage';return doc.mode==MODE end,
    live=function() return live end,
    pathOf=function(v) return v end,
    nextOptions=function() return {GameMode=MODE} end,
    capture=function() return {} end,
    refreshEffects=function() calls[#calls+1]='effects' end,
    creativeApply=function() calls[#calls+1]='creative' end}
dofile('candidate/runtime-source/MatchRulesPlusPlus/sharing.lua')(M)
local function player(id) return game.stub('/Script/Engine.PlayerState',{GetAddress=function() return id end,GetPlayerName=function() return id end}) end
local function offer(id,mode) return {document={mode=mode or MODE,extras={mine=id}}} end
local function same(a,b) return table.concat(a,',')==table.concat(b,',') end

-- Accepted by the host in a live match: staged, the mods' rules loaded, the game's rules in force now, the
-- guests' view published.
calls={}
requests['mrpp.offer'](player('Alice'),offer('Alice'))
assert(#M.offers==1 and #calls==0,'With no taker the offer waits in the tab')
assert(M.accept(1) and #M.offers==0,'Accept takes it out of the queue')
local accepted=calls
assert(same(accepted,{'stage','load Alice','UpdateMatchRules','UpdateSkillRules','UpdateModRules','UpdatePowerupRules','effects','publish mrpp.rules'}),
    'An accepted offer is in force at once where rules change live: '..table.concat(accepted,','))

-- Taken by a mod: it only answers yes; the very same effects follow.
local asked
M.taker=function(name,doc) asked={name,doc.extras.mine};return true end
calls={}
requests['mrpp.offer'](player('Bob'),offer('Alice'))
assert(asked[1]=='Bob' and #M.offers==0,'A taken offer does not wait')
assert(same(calls,accepted),'A taken offer comes into force as an accepted one: '..table.concat(calls,','))
assert(lines[#lines]=='Bob\'s rules taken')

-- Not live (rules change from the next match): staged and loaded only, both ways.
live=false
calls={}
requests['mrpp.offer'](player('Bob'),offer('Alice'))
assert(same(calls,{'stage','load Alice'}),'Not live: for the next match only')
M.taker=function() return false end
calls={}
requests['mrpp.offer'](player('Bob'),offer('Alice'))
assert(#calls==0 and #M.offers==1,'A taker that says no leaves the offer in the tab')
assert(M.accept(1) and same(calls,{'stage','load Alice'}),'Accepted, not live: the same as taken')

-- An offer of another game mode is never taken by a mod: it cannot be staged, so it waits for the host.
M.taker=function() error('asked about an offer of another mode') end
calls={}
requests['mrpp.offer'](player('Eve'),offer('Eve','/Game/Other.Other_C'))
assert(#calls==0 and #M.offers==1,'An offer of another mode waits')
assert(not M.accept(1) and #M.offers==1,'and Accept cannot stage it either')
M.offers={}

-- A Creative playtest with live editing applies an offer as its own live edits do.
live=true;state.is_creative=true;M.taker=nil
calls={}
requests['mrpp.offer'](player('Ann'),offer('Ann'))
assert(M.accept(1) and same(calls,{'stage','load Ann','creative','publish mrpp.rules'}),'Playtest: '..table.concat(calls,','))
print('PASS: one apply of a rules offer, the same for Accept and a taker')
