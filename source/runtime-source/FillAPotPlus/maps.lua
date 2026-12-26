return function(S)
    local R,C,K=S.R,S.C,S.K
    local F,L=S.F,S.L
    local definitions=dofile(S.dir..'bundles.lua')
    -- The game calls both its Grunewald levels Grunewald Library; Fill a Pot+ tells them apart (by the
    -- level's file, the game's own key - live VM2 11-20: /Game/Maps/GameMaps/Library/LibraryHalloween is the
    -- night town, Fill a Pot's own map; .../Library the day one).
    local stockNames={LibraryHalloween='Grunewald at Night',Library='Grunewald at Day'}
    function S.stockName(map)
        local file=S.text(map[F.file])
        return stockNames[file:match('([^/]+)$')] or S.text(map[F.name])
    end
    -- What a map holds for Fill a Pot (pots, respawns, ...): MapKit's catalogue keeps it while the
    -- file stays the same, counted when the game's reader reads the file or from the map as loaded.
    local KEY,TARGET='FillAPotPlus','FillAPotPlus.target'
    -- (the cauldrons to win are the map record's, kept apart: the game reads a map file without MapKit
    -- too, and then only the blocks are counted)
    local function counts(file)
        local kept=K.kept(file,KEY)
        if not kept then return nil end
        local info={}
        for k,v in pairs(kept) do info[k]=v end
        info.target=K.kept(file,TARGET)
        return info
    end
    K.on_read(function(file,records)
        local r=records[S.codec.ID]
        K.keep(file,TARGET,S.codec.decodeMap(r and r.data).target)
    end)
    K.on_blocks(function(file,blocks,props)
        local info={pots=0,respawns=0,classes=0}
        for _,block in ipairs(blocks) do
            local r=block.records[S.codec.ID]
            if r and S.codec.decode(r.data) then
                for _,path in ipairs(S.carriers) do
                    if block.name==path:match('%.(.+)$'):gsub('_C$','') then info.pots=info.pots+1;break end
                end
            end
            -- (Witch respawns' markers: only its marker writes the record)
            if block.records[S.RP.ID] then info.respawns=info.respawns+1 end
        end
        local seen={}
        for _,name in ipairs(props) do
            seen[name]=(seen[name] or 0)+1
            if name~='' and seen[name]==2 then info.classes=info.classes+1 end
        end
        K.keep(file,KEY,info)
    end)
    -- Bundled maps by id or layout file (made once, from bundles.lua); file paths compare without case or slash
    -- style. A bundled map's counts are asked when it is used, not when it is registered: that is as the mod
    -- loads, before the runtime's hooks are in, and a reading then counts no blocks (live VM2 11-21: no x/y on
    -- any of them).
    local function key(file) return (file:gsub('\\','/'):lower()) end
    local bundled,byId={},{}
    for _,d in ipairs(definitions) do
        local row={file=S.dir..'bundled-maps/'..d.key..'.pl',id='FAPB:'..d.key,world=d.world,def=d,kind='bundle',
            featured=d.world:find('/UserMaps/',1,true)~=nil}
        bundled[#bundled+1]=row;byId[key(row.id)]=row;byId[key(row.file)]=row
    end
    local function fresh(row) if row then row.info=counts(row.file) end return row end
    local function bundle(file) return fresh(byId[key(file)]) end
    local buttonClass='/Game/UserInterface/Maps/B_MapButtonData.B_MapButtonData_C'
    local function leaf(value) return value:gsub('\\','/'):match('([^/]+)$') end
    -- (mm: the game's map manager - the session's when not given)
    function S.baseMap(level,mm)
        local result,maps=nil,(mm or C.session().gi.MapManager).MapDataByFileName
        maps:ForEach(function(_,v)
            local map=v:get();local file=S.text(map[F.file])
            if file==level or leaf(file)==leaf(level) then result=map end
        end)
        return result
    end
    -- The game's own Fill a Pot maps: five cauldrons, three to fill (one place).
    S.STOCK={pots=5,target=3,stock=true}
    -- Registered whatever mode is chosen (user 11-21: only with Fill a Pot+ chosen, and Core's memory, opening the
    -- Custom Match screen before that, did not find a remembered map of this mode - another map opened); other modes'
    -- lists leave them out (spec.own). Their pictures are read from disk once a game.
    local pictures={}
    local function register(mm,gi)
        for _,row in ipairs(bundled) do
            local d=row.def
            local holder=S.new(buttonClass,gi)
            holder.MapData=S.baseMap(d.world,mm)
            holder.MapData[F.file]=FName(row.id)
            row.name=d.name or S.text(holder.MapData[F.name])   -- (else the game's own name of that level)
            holder.MapData[F.name]=FText(row.name)
            -- (not one of the game's own Fill a Pot maps: of those it takes one at random for its mode - marked as one,
            -- ours came up in a plain Fill a Pot as levels without a pot, TODO 418. This mode's list adds them itself.)
            holder.MapData[F.objective]=false;holder.MapData[F.builtin]=false
            holder.LayoutData[L.name]=row.name;holder.LayoutData[L.file]=row.file
            holder.LayoutData[L.map]=leaf(d.world);holder.LayoutData[L.type]=1
            holder.LayoutData[L.screenshot]=S.dir..'bundled-maps/'..d.preview
            if not R.valid(pictures[d.key]) then
                pictures[d.key]=StaticFindObject('/Script/PropWitchHuntModule.Default__ImageLoader'):LoadImageFromDisk(gi,holder.LayoutData[L.screenshot])
                if not R.valid(pictures[d.key]) then S.log('Bundled map %s: picture %s not loaded - the game\'s own picture',d.key,tostring(holder.LayoutData[L.screenshot])) end
            end
            local texture=R.valid(pictures[d.key])
            if texture then holder.MapData[F.preview]=texture end
            -- (a map of a featured level is on the Featured tab, the others on the Official one; its cauldrons and
            -- respawns: counted from its file like any map - audit 11-20: they were written again in bundles.lua)
            K.register(mm,row.id,holder.MapData,row.file,holder.LayoutData,holder.LayoutData[L.screenshot],texture)
        end
        C.state('FillAPotPlus','Bundled maps',('%d in the game\'s map lists'):format(#bundled))
    end
    -- In the game's tables when it makes them (its map manager's Initialize) and each time it reads its saved maps
    -- again (SetLayoutDataByFileName empties its table of layouts first) - one trigger (review 11-22: registered
    -- from eight places, the pictures read from disk again each time).
    R.post(S.path(S.MATCH,'B_MapManager','Initialize'),register)
    R.post(S.path(S.MATCH,'B_MapManager','SetLayoutDataByFileName'),function(mm)
        -- (the game instance Core knows: none yet only while the game makes its map manager - its Initialize then)
        local gi=R.valid(C.session().gi)
        if gi then register(mm,gi) end
    end)
    -- (the game's map manager is often made before the mods load: registered now as well - live VM2 11-21 none were
    -- at start; when it is not made yet, its Initialize registers them)
    local gi=R.valid(C.session().gi)
    local mm=gi and R.valid(gi.MapManager)
    if mm then register(mm,gi) end
    function S.mapData(row)
        return C.session().gi.MapManager.MapDataByFileName:Find(row.id or row.file):get()
    end
    local EVENTS,LAYOUTS='MapLayouts_48_AE297EC34B13F1944AB59AA0ADAD72B1','Layouts_19_A000B3E94244355BDF441A9F8E04F536'
    -- A copy of a map's data whose layout list (list(data): the list's entry) holds one of its layouts
    -- at random (copied before Empty: FSoftWorldReference remains an opaque native value); nil: none.
    local function pinned(gi,data,list)
        local layouts=list(data)[LAYOUTS]
        local count=layouts:GetArrayNum()
        if count==0 then return nil end
        local selected=layouts[math.random(count)]
        local stage=S.new(buttonClass,gi);stage.MapData=data
        local target=list(stage.MapData)[LAYOUTS]
        target:Empty();target[1]=selected
        return stage.MapData
    end
    function S.pinStock(row)
        local gi=C.session().gi
        local holder=S.new(buttonClass,gi)
        holder.MapData=S.mapData(row)
        local events=holder.MapData[EVENTS]
        local keys={}
        events:ForEach(function(k) keys[#keys+1]=k:get() end)
        for _,key in ipairs(keys) do
            local function entry(data) return data[EVENTS]:Find(key):get() end
            local copy=pinned(gi,holder.MapData,entry)
            if copy then events:Add(key,entry(copy)) end
        end
        holder.MapData=pinned(gi,holder.MapData,function(data) return data[F.layouts] end) or holder.MapData
        return holder.MapData
    end
    function S.layoutData(row)
        return C.session().gi.MapManager.LayoutDataByFileName:Find(row.file):get()
    end
    local function levelOf(file)
        local row=byId[key(file)]
        if row then return row.world end
        local layouts=C.session().gi.MapManager.LayoutDataByFileName
        return layouts:Contains(file) and S.text(layouts:Find(file):get()[L.map]) or nil
    end
    -- (its witches come back at points of its own, else at its level's)
    function S.playable(info,file)
        return not info or info.pots>=3 and info.classes>=info.pots+1 and (info.respawns>0 or S.RP.known(levelOf(file))~=nil)
    end
    function S.catalogue()
        local pools={vanilla={},official={},featured={},custom={}}
        -- (a map missing modules on this machine is never offered or picked at random - user 11-21)
        for _,row in ipairs(bundled) do
            if #K.missing(row.file)==0 then table.insert(row.featured and pools.featured or pools.official,fresh(row)) end
        end
        local mm=C.session().gi.MapManager
        local seen={}
        for _,key in ipairs({'SmallMapList','BigMapList','QuickmatchMapList'}) do
            for _,map in ipairs(S.values(mm[key])) do
                local file=S.text(map[F.file])
                if map[F.objective] and not map[F.builtin] and file~='RandomMapCycle' and not seen[file] then
                    seen[file]=true
                    pools.vanilla[#pools.vanilla+1]={file=file,name=S.stockName(map),kind='stock',info=S.STOCK}
                end
            end
        end
        mm.LayoutDataByFileName:ForEach(function(k,v)
            local layout=v:get();local file=S.text(k:get())
            local ownFile=S.text(layout[L.file])
            if not ownFile:find('[\\/]') and file:find('[\\/]') then layout[L.file]=file end
            if not bundle(file) and K.verdict(file,{mode=S.codec.ID})=='plays' then
                pools.custom[#pools.custom+1]={file=file,name=S.text(layout[L.name]),kind='custom',info=counts(file)}
            end
        end)
        table.sort(pools.custom,function(a,b) return a.name==b.name and a.file<b.file or a.name<b.name end)
        C.state('FillAPotPlus','Map pools',('%d game, %d official, %d featured, %d custom maps'):format(#pools.vanilla,#pools.official,#pools.featured,#pools.custom))
        return pools
    end
    function S.currentMap()
        local options=C.options()
        if options.CustomMapSelected then
            local file=S.text(options.LayoutData[L.file])
            return bundle(file) or {file=file,name=S.text(options.LayoutData[L.name]),kind='custom',info=counts(file)}
        end
        local file=S.text(options.MapData[F.file])
        return {file=file,name=S.stockName(options.MapData),kind='stock',info=S.STOCK}
    end
    function S.selectMap(options,row)
        if row.kind=='stock' then K.choose(options,S.mapData(row))
        else
            local layout=S.layoutData(row)
            K.choose(options,S.baseMap(row.world or S.text(layout[L.map])),layout)
        end
    end
    local quantities={}
    local function describe(info)
        local label=S.calc.quantity(info)
        return {label=label,details='Cauldrons to win / total: '..label..
            (info.stock and '\nOriginal Fill a Pot map' or '\nWitch respawn points: '..(info.respawns>0 and info.respawns or 'the level\'s own'))}
    end
    local function card(w,row,current)
        local layout=row.kind=='stock' and S.asset(buttonClass):GetCDO().LayoutData or S.layoutData(row)
        local data=K.card(w,S.mapData(row),layout,current)
        quantities[data:GetAddress()]=row.info and describe(row.info) or nil
        return data
    end
    -- Core builds this mode's Custom Maps tab; Fill a Pot+ says which maps play and labels them.
    local spec=K.spec(S.codec.ID)
    spec.custom_maps=true
    function spec.playable(file) return S.playable(counts(file),file) end
    -- The modpack's maps are on the Official Maps tab.
    function spec.own(file) return bundle(file)~=nil end
    function spec.annotate(file,button) local info=counts(file);quantities[button:GetAddress()]=info and describe(info) or nil end
    -- The official maps tab: the game's maps with their cauldron counts, then the modpack's maps
    -- and the random cycle.
    function spec.list(w,rows)
        -- (the game's tabs: 0 Official, 1 Custom Maps (Core's), 2 Featured)
        if w.CurrentMapCategory==1 then return rows end
        local out={}
        local current=w.NextMatchOptions.CustomMapSelected and S.text(w.NextMatchOptions.LayoutData[L.file])
            or S.text(w.NextMatchOptions.MapData[F.file])
        local function add(item,selected) out[#out+1]={item=item,on=selected,ok=true} end
        -- The Featured tab: the modpack's maps of featured levels only.
        local featuredTab=w.CurrentMapCategory==2
        -- In the game's order (user 11-21): each map of the mode's own right after the game's map of its level; those
        -- of a level the game's list does not have (Grunewald Library: only this mode's) at the end, before Random.
        local mine={}
        for _,row in ipairs(bundled) do
            if row.featured==featuredTab then local level=leaf(row.world);mine[level]=mine[level] or {};table.insert(mine[level],row) end
        end
        local function addMine(level)
            for _,row in ipairs(mine[level] or {}) do
                local selected=row.file==current or row.id==current
                add(card(w,fresh(row),selected),selected)
            end
            mine[level]=nil
        end
        for _,row in ipairs(featuredTab and {} or rows) do
            local file=S.text(row.item.MapData[F.file])
            if file~='RandomMapCycle' and not bundle(file) then
                if row.item.MapData[F.objective] then quantities[row.item:GetAddress()]=describe(S.STOCK) end
                row.item.MapData[F.name]=FText(S.stockName(row.item.MapData))
                add(row.item,file==current)
                addMine(leaf(file))
            end
        end
        for _,row in ipairs(bundled) do addMine(leaf(row.world)) end
        if w.MenuState==0 and not featuredTab then
            local random=S.new(buttonClass,C.session().gi)
            random.MapData=C.session().gi.MapManager.RandomMapCycle;random.MapData[F.objective]=true
            local data=K.card(w,random.MapData,S.asset(buttonClass):GetCDO().LayoutData,current=='RandomMapCycle')
            quantities[data:GetAddress()]={label='',details=''}
            add(data,current=='RandomMapCycle')
        end
        return out
    end
    local function quantity(w)
        if not S.selected(StaticFindObject('/Script/Engine.Default__GameplayStatics'):GetGameInstance(w).NextMatchOptions) then return end
        local data=w.ItemData
        return R.valid(data) and quantities[data:GetAddress()] or nil
    end
    R.post('/Game/UserInterface/Maps/WB_MapButton.WB_MapButton_C:GetQuantityText',function(w,out)
        local value=quantity(w)
        if value then out:set(FText(value.label)) end
    end)
    R.post('/Game/UserInterface/Maps/WB_MapButton.WB_MapButton_C:GetPlayernumberText',function(w)
        local value=quantity(w)
        if value then return FText(value.label) end
    end)
    for _,asset in ipairs({'WB_MapButton','WB_MapListButton'}) do
        R.post('/Game/UserInterface/Maps/'..asset..'.'..asset..'_C:GetQuantityVisibility',function(w,out)
            local value=quantity(w)
            if value then out:set(value.label~='') end
        end)
    end
    R.post('/Game/UserInterface/Maps/WB_MapListButton.WB_MapListButton_C:GetTooltip',function(w,out)
        local value=quantity(w)
        local tip=out:get()
        if not value or not R.valid(tip) then return end
        tip.Playernumber=FText(value.label);tip.Instructions=FText(value.details)
        tip.PlayernumberText:SetText(FText(value.label));tip.PlayernumberText:SetVisibility(4)
        tip.MapCycleInstructions:SetText(FText(value.details));tip.MapCycleInstructions:SetVisibility(4)
    end)
    R.post('/Game/UserInterface/Maps/WB_MapListButton.WB_MapListButton_C:SetSingleMapForNextMatch',function(w)
        local gi=StaticFindObject('/Script/Engine.Default__GameplayStatics'):GetGameInstance(w)
        if not S.selected(gi.NextMatchOptions) then return end
        local row=bundle(S.text(w.ItemData.MapData[F.file]))
        if row then S.selectMap(gi.NextMatchOptions,row) end
    end)
    -- Leaving Fill a Pot+ drops a modpack map: other modes never load our layouts.
    S.modeChanged=function(plus,options)
        C.state('FillAPotPlus','Bundled maps in the list',plus and 'shown (the mode is chosen)' or 'dropped - the mode is not chosen')
        if plus then return end
        local picked=options.CustomMapSelected and bundle(S.text(options.LayoutData[L.file]))
        local row=bundle(S.text(options.MapData[F.file]))
        if picked then K.choose(options,S.baseMap(picked.world))
        elseif row then K.choose(options,S.baseMap(row.world),options.CustomMapSelected and options.LayoutData or nil) end
    end
    R.post(S.path(S.MATCH,'B_MapManager','GetSpecificMapOrCustomMapFromFileName'),function(mm,file,foundMap,foundLayout,map,layout)
        if not S.selected(C.session().gi.NextMatchOptions) then C.state('FillAPotPlus','Bundled map lookup','left to the game - another mode is chosen');return end
        local row=bundle(S.text(file))
        if row then
            foundMap:set(false);foundLayout:set(true);map:set(S.baseMap(row.world));layout:set(S.layoutData(row))
        end
    end)
    R.post(S.path(S.MATCH,'B_MapManager','UpdateNextMapFromCustomMapCycle'),function(mm,options)
        if not R.valid(options) or not S.selected(options) then return end
        local row=bundle(S.text(options.MapData[F.file]))
        if options.CustomMapSelected then row=bundle(S.text(options.LayoutData[L.file])) end
        if row then S.selectMap(options,row) end
    end)
    R.pre(S.path(S.CORE,'B_GameInstance','OpenMatchByOptions'),function(gi)
        if not R.valid(gi) then return end
        if not S.selected(gi.UsedMatchOptions) or not S.host() then return end
        local options=gi.UsedMatchOptions
        -- A picked layout decides; MapData can still name an earlier pick (user 11-04).
        local row
        if options.CustomMapSelected then row=bundle(S.text(options.LayoutData[L.file]))
        else row=bundle(S.text(options.MapData[F.file])) end
        if not options.CustomMapSelected and S.text(options.MapData[F.file])=='RandomMapCycle' then
            local pools=S.catalogue();local candidates={}
            for _,pool in ipairs({pools.vanilla,pools.official}) do for _,v in ipairs(pool) do candidates[#candidates+1]=v end end
            row=candidates[math.random(#candidates)]
        end
        S.log('Opening the match map: %s',row and tostring(row.name or row.file) or 'the game\'s own choice')
        if row then S.selectMap(options,row);K.opening(gi,options) end
    end)
    local function observe(info)
        local pots,starts=#S.markers(),#S.RP.markers()
        local classes=0
        for _,group in pairs(S.propGroups(S.categories())) do if #group.props>=2 then classes=classes+1 end end
        K.keep(info.layout_id,KEY,{pots=pots,respawns=starts,classes=classes})
        K.keep(info.layout_id,TARGET,S.map.target)
    end
    S.onModeHost.on('layout_saved',observe);S.onModeHost.on('layout_loaded',observe)
    R.on('world_end',function() quantities={} end)
    -- Map cycles: the game hides its Create Map Cycle button in Fill a Pot. In Fill a Pot+ a button
    -- of the same class and caption stands in its place and calls the game's own click.
    local LIST='/Game/UserInterface/Maps/WB_MapList.WB_MapList_C:'
    local stand={}
    local function cycleButton(w)
        local native=w.CreateMapCycle
        local id=w:GetAddress()
        local own=R.valid(stand[id])
        local plus=S.selected(w.NextMatchOptions)
        if plus and not own then
            -- (beside the game's own, which its binding keeps collapsed in Fill a Pot)
            own=S.U.button(native:GetParent(),{class=native:GetClass(),label=S.text(native.Text),on_click=function()
                w:BndEvt__WB_MapList_CreateMapCycle_K2Node_ComponentBoundEvent_5_Clicked__DelegateSignature()
            end})
            stand[id]=own
        end
        if own then own:SetVisibility(plus and w.MenuState==0 and 0 or 1) end
    end
    R.post(LIST..'InitializeMenu',cycleButton)
    R.post(LIST..'SetMenuState',cycleButton)
end
