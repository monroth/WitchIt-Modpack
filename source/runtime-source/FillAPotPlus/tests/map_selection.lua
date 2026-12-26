local game=dofile('review-tests/reflection/game.lua')
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')..'../'
local hooks={}
local spec={}
local function map()
    local rows={}
    return {rows=rows,Add=function(_,key,value) rows[key]=value end,
        Find=function(_,key) return {get=function() return assert(rows[key],'missing native map key: '..key) end} end,
        ForEach=function(_,fn) for key,value in pairs(rows) do
            fn({get=function() return key end},{get=function() return value end})
        end end}
end
local MATCH_OPTIONS='/Game/Blueprints/Match/B_MatchOptions.B_MatchOptions_C'
local BUTTON='/Game/UserInterface/Maps/B_MapButtonData.B_MapButtonData_C'
local mm={MapDataByFileName=map(),LayoutDataByFileName=map(),CustomMapTextureImages=map(),
    SmallMapList={},BigMapList={},QuickmatchMapList={},RandomMapCycle={file='RandomMapCycle'}}
function mm:GetAddress()return 1 end
game.stub('/Game/Blueprints/Match/B_MapManager.B_MapManager_C',mm)
local options=game.stub(MATCH_OPTIONS,{plus=true,CustomMapSelected=false,MapData={file='Stock'}})
local gi=game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C',{MapManager=mm,NextMatchOptions=options})
local S={preferences={},dir=dir,F={file='file',name='name',objective='objective',builtin='builtin',preview='preview'},
    L={file='file',name='name',map='map',type='type',screenshot='screenshot'},
    R={log=function() end,post=function(path,fn) hooks[path]=fn end,pre=function() end,on=function() end,valid=function() return false end},
    C={state=function() end,files={read_json=function() return {} end},session=function() return {gi=gi} end},
    K={spec=function() return spec end,on_read=function() end,on_blocks=function() end,
        manifest=function() return {needs={},modes={}} end,allowed=function() return true end,missing=function() return {} end,
            kept=function(_,key) if key=='FillAPotPlus.target' then return 3 end return {pots=5,respawns=2,classes=8} end,   -- (a map's counts, as read from its file; its target, from its map record)

            card=function(_,map,layout,on) return game.stub(BUTTON,{MapData=map,LayoutData=layout,selected=on,GetAddress=function(self) return self end}) end}}
function S.path(folder,name,method) return tostring(folder)..name..':'..method end
function S.selected(o) return o.plus end
S.codec={ID='monroth.fap'}
function S.text(value) return value end
function S.values(values) return values end
S.calc={quantity=function(info) return (info.target or 3)..'/'..info.pots end}
function S.asset() return game.stub('/Script/CoreUObject.Class',{GetCDO=function() return game.stub(BUTTON,{LayoutData={}}) end}) end
function S.new() return game.stub(BUTTON,{LayoutData={},MapData={}}) end
function FName(value) return value end
function FText(value) return value end
local statics=game.stub({'/Script/PropWitchHuntModule.ImageLoader','/Script/Engine.GameplayStatics'},{LoadImageFromDisk=function() end,GetGameInstance=function()return gi end})   -- (the image loader and the gameplay statics, one table)
function StaticFindObject() return statics end
dofile('candidate/runtime-source/FillAPotPlus/tests/lib/scope.lua')(S)
S.K.MAP,S.K.LAYOUT=S.F,S.L
dofile('candidate/runtime-source/MapKit/choice.lua')(S.K,S.C,function() end,function() end)   -- (MapKit's one writer of the choice)
dofile(dir..'maps.lua')(S)
function S.baseMap() return {file='Stock',name='Stock'} end
-- The bundled maps go into the game's tables when it makes them, and again each time it reads its saved maps
-- (emptying its table of layouts first); their pictures are read from disk once (review 11-22: registered from
-- eight places, the pictures read again on every Custom Match change of mode).
do
    local loads,valid,find=0,S.R.valid,StaticFindObject;local savedStatics=statics
    statics=game.stub({'/Script/PropWitchHuntModule.ImageLoader','/Script/Engine.GameplayStatics'},{LoadImageFromDisk=function() loads=loads+1;return {picture=loads} end,GetGameInstance=function() return gi end})
    StaticFindObject=function() return statics end
    S.R.valid=function(v) return v end
    local function count() local n=0;for _ in pairs(mm.LayoutDataByFileName.rows) do n=n+1 end;return n end
    local bundles=#dofile(dir..'bundles.lua')
    hooks[S.path(S.MATCH,'B_MapManager','Initialize')](mm,gi)
    assert(count()==bundles and loads==bundles,'Registered as the game makes its tables, with their pictures')
    -- (the picture itself goes into the game's table of pictures - live VM2 11-22: a true went there, and MapKit
    -- stopped working at load)
    for _,picture in pairs(mm.CustomMapTextureImages.rows) do assert(type(picture)=='table' and picture.picture,'the table of pictures holds pictures') end
    assert(next(mm.CustomMapTextureImages.rows),'the bundled pictures are in the table')
    -- (the game takes a random map of its own Fill a Pot's among those marked so: TODO 418, ours came up there)
    for id,row in pairs(mm.MapDataByFileName.rows) do assert(not row.objective,id..' is not one of the game\'s own Fill a Pot maps') end
    mm.LayoutDataByFileName=map()
    hooks[S.path(S.MATCH,'B_MapManager','SetLayoutDataByFileName')](mm)
    assert(count()==bundles and loads==bundles,'Registered again as the game reads its saved maps; the pictures are not read again')
    S.R.valid,StaticFindObject=valid,find;statics=savedStatics
end
local pools=S.catalogue()
local row=pools.official[1]
S.selectMap(options,row)
S.modeChanged(false,options)
assert(not options.CustomMapSelected,'other modes never load a modpack layout')
-- Returning to Fill a Pot+ restores nothing: the player's next pick is the map (user, 11-04).
options.LayoutData={file='Castle/Copy_Castle01_test.pl'};options.CustomMapSelected=true
S.modeChanged(true,options)
assert(options.CustomMapSelected and options.LayoutData.file=='Castle/Copy_Castle01_test.pl')
local factory='/Game/UserInterface/UIElements/MenuTileView/B_MenuTileViewManager.B_MenuTileViewManager_C:GetMapButtonData'
local w=game.stub('/Game/UserInterface/Maps/WB_MapList.WB_MapList_C',{NextMatchOptions=options,CurrentMapCategory=0,MenuState=0,TileViewManager={}})
function w.TileViewManager:GetMapButtonData(selected,owner,mapData,layoutData,editing)
    local item=game.stub(BUTTON,{MapData=mapData,LayoutData=layoutData,selected=selected,GetAddress=function(self) return self end})
    hooks[factory](self,nil,nil,nil,nil,nil,{get=function() return item end})
end
local stock=game.stub(BUTTON,{MapData={file='Stock',objective=true},GetAddress=function(self)return self end})
local out={value={stock},get=function(self) return self.value end,set=function(self,v) self.value=v end}
-- Core's list: the game's rows through the mode's spec.list.
local function build()
    local rows={}
    for i,item in ipairs(out.value) do rows[i]={item=item,ok=true} end
    local items={}
    for i,row in ipairs(spec.list(w,rows)) do items[i]=row.item end
    out.value=items
end
build()
assert(out.value[#out.value].MapData==mm.RandomMapCycle,'Random must exist even when native list omits it')
local count=#out.value
build()
assert(#out.value==count,'Random must appear exactly once')
S.R.valid=function(value)return value end
local quantityPath='/Game/UserInterface/Maps/WB_MapButton.WB_MapButton_C:'
for _,data in ipairs({stock,out.value[2]}) do
    local widget=game.stub('/Game/UserInterface/Maps/WB_MapButton.WB_MapButton_C',{ItemData=data})
    local text={set=function(self,value)self.value=value end}
    hooks[quantityPath..'GetQuantityText'](widget,text)
    assert(text.value=='3/5','stock and bundled cauldron quantities replace native player counts')
    assert(hooks[quantityPath..'GetPlayernumberText'](widget)=='3/5','native return getter receives the same metadata')
    for _,asset in ipairs({'WB_MapButton','WB_MapListButton'}) do
        local visible={set=function(self,value)self.value=value end}
        hooks['/Game/UserInterface/Maps/'..asset..'.'..asset..'_C:GetQuantityVisibility'](widget,visible)
        assert(visible.value==true,'native cards show known cauldron quantities')
    end
    options.plus=false
    assert(hooks[quantityPath..'GetPlayernumberText'](widget)==nil,'vanilla keeps native player counts')
    options.plus=true
end
local random=game.stub('/Game/UserInterface/Maps/WB_MapButton.WB_MapButton_C',{ItemData=out.value[#out.value]})
assert(hooks[quantityPath..'GetPlayernumberText'](random)=='','Random hides native player ranges')
local visible={set=function(self,value)self.value=value end}
hooks[quantityPath..'GetQuantityVisibility'](random,visible)
assert(visible.value==false,'Random has no quantity badge')
print('PASS native layout rescan across mode switches and missing/duplicate Random cards')
