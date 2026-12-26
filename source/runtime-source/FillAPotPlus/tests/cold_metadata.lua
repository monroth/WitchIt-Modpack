local game=dofile('review-tests/reflection/game.lua')
local kept={}
local dir='candidate/runtime-source/FillAPotPlus/'
local hooks={}
local function array(rows)
 return {GetArrayNum=function() return #rows end,ForEach=function(_,fn)
  for i,row in ipairs(rows) do fn(i,{get=function() return row end}) end
 end}
end
local function out(value) return {get=function() return value end} end
local json=dofile('candidate/runtime-source/WitchItRuntime/Scripts/json.lua')
local codec=dofile(dir..'codec.lua')(json,dofile('candidate/runtime-source/MapMarkers/colour.lua').PINK)
local mapdata=dofile('candidate/runtime-source/MapKit/mapdata.lua')
local function marker(kind)
 -- (a respawn point is World edits' marker, its own record)
 local record=kind==1 and {[codec.ID]={version=codec.VERSION,data=codec.encode(codec.defaults({kind=kind}))}}
  or {['monroth.respawn']={version=1,data='{"kind":"respawn"}'}}
 local bytes=mapdata.join('',record)
 local values={};for i=1,#bytes do values[i]=bytes:byte(i) end
 return {PrimaryAssetId={PrimaryAssetName=kind==1 and 'Pot' or 'Respawn'},MaterialIndices=array(values)}
end
local file='untouched.pl'
local S_read   -- (MapKit's on_read listener: maps.lua's)
local R={post=function(path,fn) hooks[path]=fn end,pre=function() end,on=function() end,next_frame=function(fn) fn() end,text=function(v) return v end}
-- MapKit: its reading of a map file (the real one) and its catalogue (kept values here)
local K={spec=function() return {} end,on_read=function(fn) S_read=fn end,manifest=function() return {needs={},modes={}} end,
 keep=function(f,k,v) kept[f..'/'..k]=v end,kept=function(f,k) return kept[f..'/'..k] end}
dofile('candidate/runtime-source/MapKit/blocks.lua')(R,K,mapdata)
local S={path=function(folder,name,method) return tostring(folder)..name..':'..method end,dir=dir,F={},L={file='file',name='name'},codec=codec,text=function(v) return v end,
 carriers={'/Game/Pot.Pot_C'},RP={ID='monroth.respawn'},R=R,K=K,
 C={session=function() return {gi=game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C',{IsCurrentlyInMatch=true,UsedMatchOptions=game.stub('/Game/Blueprints/Match/B_MatchOptions.B_MatchOptions_C',{CustomMapSelected=true,LayoutData={file=file,name='Custom'}})})} end}}
dofile('candidate/runtime-source/FillAPotPlus/tests/lib/scope.lua')(S)
dofile(dir..'maps.lua')(S)
local props={}
for i=1,4 do for _=1,2 do props[#props+1]={PrimaryAssetId={PrimaryAssetName='Prop'..i}} end end
local read=hooks['/Script/PropWitchHuntModule.ProjectVersionBlueprint:LoadPropLayoutFromFileCompressed']
read({},false,file) -- Native refusal must not inspect absent output arrays.
assert(S.currentMap().info==nil)
read({},true,file,out(array(props)),nil,out(array({marker(1),marker(1)})),nil,nil,
 out(array({{Structures=array({marker(1),marker(2)})}})))
-- The cauldrons to win come from the map record, once (MapKit hands it after the read).
S_read(file,{[codec.ID]={version=codec.VERSION,data=codec.encodeMap({target=1,secret=false,event=false})}})
local info=S.currentMap().info
assert(info.pots==3 and info.respawns==1 and info.classes==4 and info.target==1)
assert(S.playable(info))
assert(kept[file..'/FillAPotPlus'].pots==3,'The counts are kept in MapKit\'s catalogue')
assert(kept[file..'/FillAPotPlus.target']==1,'the target is kept apart, from the map record')
print('FillAPotPlus native read-only metadata checks passed')
