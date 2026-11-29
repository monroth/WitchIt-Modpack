return function(S)
    local R,C=S.R,S.C
    local F=S.F
    local ballot,offers,screen,grid
    local cards={}
    local placeholder='/Game/UserInterface/Maps/T_MapPicPlaceholder.T_MapPicPlaceholder'
    -- The host's options decide whether this match ends with the Plus ballot.
    local function enabled()
        local s=C.session()
        local opts=s.gi.NextMatchOptions
        local cycle=s.gi.MapManager.CustomMapCycle
        local why=not S.selected(opts) and 'the next match is not this mode' or opts.CustomMapSelected and 'a saved map is chosen'
            or S.text(opts.MapData[F.file])~='RandomMapCycle' and 'the map is not the random cycle'
            or R.valid(cycle) and #S.values(cycle.FileNames)>0 and 'a custom map cycle is set'
            or opts.IsTournamentMode and 'tournament mode' or opts.IsRecordingMode and 'recording mode'
        C.state('FillAPotPlus','Map vote ballot',why and 'the game\'s own vote - '..why or 'the mode\'s own ballot')
        return not why   -- (why is false, not nil, when no reason holds: the last test's value - live 11-21 the ballot was never made)
    end
    local function counts()
        local result={}
        for i=1,#offers do result[i]=0 end
        for _,ps in ipairs(S.players()) do
            if not ps.IsPendingDisconnect then
                local index=ps.VotedMapIndex+1
                if result[index] then result[index]=result[index]+1 end
            end
        end
        return result
    end
    local function refresh(w)
        if not ballot then return end
        local node=w.WB_MapVoteBar.Map1
        local box
        for _=1,8 do
            if not R.valid(node) then break end
            if S.text(node:GetFName())=='MapBox' then box=node;break end
            node=node:GetParent()
        end
        assert(box,'native map vote container missing')
        if not R.valid(grid) or grid:GetParent():GetAddress()~=box:GetAddress() then
            for _,child in ipairs(S.values(box:GetAllChildren())) do child:SetVisibility(1) end
            grid=S.new('/Script/UMG.UniformGridPanel',w);box:AddChild(grid);cards={}
        end
        for i,row in ipairs(ballot.rows) do
            local card=cards[i]
            if not card then
                local frame=S.new('/Script/UMG.SizeBox',w)
                frame:SetWidthOverride(220);frame:SetClipping(1)
                grid:AddChildToUniformGrid(frame,math.floor((i-1)/5),(i-1)%5)
                card=StaticFindObject('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(w,
                    S.asset('/Game/UserInterface/Maps/WB_MapVote.WB_MapVote_C'),w:GetOwningPlayer())
                frame:AddChild(card);cards[i]=card
                frame:SetHeightOverride(card.MapVotePanel:GetChildAt(0).Slot:GetOffsets().Bottom)
                -- The card's own scale box shrinks a long name to the card width; on one line.
                card.MapName:SetAutoWrapText(false)
            end
            card.MapToVoteIndex=i-1;card:SetVisibility(0);card:SetIsEnabled(ballot.open)
            -- No author line on any card, so official and custom cards keep one height.
            card.MapAuthor:SetVisibility(1)
            card:UpdateMapData()
            local display=card.MapEntry.MapData
            display[F.file]=FName(row.file);display[F.name]=FText(row.name)
            display[F.objective]=true
            -- Bundled maps ship their picture; a custom layout's screenshot exists on the host only.
            local path=row.previewFile and S.dir..'bundled-maps/'..row.previewFile or row.previewPath
            C.state('FillAPotPlus','Vote picture '..i,tostring(path or 'none - the placeholder'))
            local image=path and StaticFindObject('/Script/PropWitchHuntModule.Default__ImageLoader'):LoadImageFromDisk(w,path)
            display[F.preview]=R.valid(image) or S.asset(row.preview)
            card.MapEntry:SetButtonParameters()
            card.MapName:SetText(FText(row.name))
            card.MapType:SetText(FText(row.label))
            card.MapName:SetToolTipText(FText(row.name))
            local quantity=row.quantity or ''
            card.MapEntry.GridButton.Quantity=FText(quantity);card.MapEntry.GridButton.bShowQuantity=quantity~=''
            card.MapVotePanel:SetVisibility(4)
            local n=ballot.tally[i] or 0
            card.Votes:SetText(FText(tostring(n)..(n==1 and ' Vote' or ' Votes')))
        end
        for i=#ballot.rows+1,#cards do cards[i]:SetVisibility(1) end
        for i,card in ipairs(cards) do
            if i<=#ballot.rows then
                for _,move in ipairs({{0,i-1},{1,i+1},{2,i-5},{3,i+5}}) do
                    if move[2]>=1 and move[2]<=#ballot.rows then
                        card.MapEntry:SetNavigationRuleExplicit(move[1],cards[move[2]].MapEntry)
                    end
                end
            end
        end
    end
    local function publish()
        ballot.tally=counts();C.net.publish('fap.ballot',ballot)
        if R.valid(screen) then refresh(screen) end
    end
    -- (the game asks for vote maps in the first round too: the ballot is made once the match is over)
    local function create()
        S.log('Map vote: making the ballot (one already: %s)',ballot and (ballot.open and 'open' or 'closed') or 'no')
        if ballot then return end
        if not enabled() then S.log('Map vote: not made - the game\'s own vote');return end
        if not S.manager().IsMatchOver then S.log('Map vote: not yet - the match is not over');return end
        local s=C.session()
        -- The catalogue registers the bundled maps, which the current map is looked up in.
        local pools=S.catalogue()
        offers=S.calc.selectOffers(S.currentMap(),pools)
        S.log('Map vote: %d maps to offer (current map %s)',#offers,tostring(S.currentMap() and (S.currentMap().name or S.currentMap().file)))
        if #offers==0 then C.state('FillAPotPlus','Map vote ballot','the game\'s own vote - no map to offer');return end
        S.log('Map vote: %d maps offered',#offers)
        local rows={}
        local holder=S.new('/Game/UserInterface/Maps/B_MapButtonData.B_MapButtonData_C',s.gi)
        s.gs:FlushNetDormancy()
        s.gs.MapsToVote:Empty()
        for i,row in ipairs(offers) do
            if row.kind=='stock' then holder.MapData=S.pinStock(row)
            else holder.MapData=S.baseMap(row.world or S.text(S.layoutData(row)[S.L.map])) end
            local texture=holder.MapData[F.preview]
            local preview=row.kind=='stock' and R.valid(texture) and S.classpath(texture) or placeholder
            local token='FAPV:'..i
            holder.MapData[F.file]=FName(token);holder.MapData[F.name]=FText(row.name)
            holder.MapData[F.preview]=S.asset(placeholder);holder.MapData[F.objective]=true
            s.gs.MapsToVote[i]=holder.MapData
            rows[i]={file=token,name=row.name,quantity=row.info and S.calc.quantity(row.info),
                -- (the map's line under its picture, user 11-20: where it came from - the game's own Fill a Pot
                -- maps Vanilla Map, the modpack's maps of the Official tab Official Map, of the Featured tab
                -- Featured Map)
                label=row.kind=='custom' and 'Custom with cauldrons' or row.kind=='stock' and 'Vanilla Map'
                    or row.featured and 'Featured Map' or 'Official Map',
                preview=preview,previewFile=row.kind=='bundle' and row.def.preview or nil,
                previewPath=row.kind=='custom' and S.text(S.layoutData(row)[S.L.screenshot]) or nil}
        end
        C.replicate(s.gs,'MapsToVote',nil,S.REP.state.MAPS_TO_VOTE)
        for _,ps in ipairs(S.players()) do C.replicate(ps,'VotedMapIndex',-1,S.REP.player.VOTED_MAP_INDEX) end
        s.gm.MapsToVoteUpdateNeeded=false
        ballot={rows=rows,open=true,tally={}}
        publish()
    end
    S.onMatchHost.pre(S.path(S.CORE,'B_GameMode','DetermineNewMapsForVote'),function(gm)
        if not enabled() then return end
        create();return true   -- (the mode's ballot, or none yet in the first round: never the game's own vote)
    end)
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveGameMode','HandleEndMatchOverride'),function(gm)
        create()
    end)
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveGameMode','GetRoundEndTimerUntilRestart'),function(gm,out)
        if not enabled() then return end
        create()
        if ballot then out:set(math.max(30,out:get())) end
    end)
    S.onMatchHost.pre('/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C:VoteMap',function(pc,index)
        if not ballot then return end
        if not ballot.open or index%1~=0 or index<0 or index>=#offers then S.log('Map vote refused: index %s, ballot %s',tostring(index),ballot.open and 'open' or 'closed');return true end
    end)
    S.onMatchHost.post('/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C:VoteMap',function(pc)
        if ballot and ballot.open then publish() end
    end)
    S.onMatchHost.on('player_left',function() if ballot then publish() end end)
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveGameMode','K2_OnLogout'),function(gm)
        create()
        if ballot then publish() end
    end)
    local uiPath='/Game/Blueprints/UserInterface/B_IngameUIManager.B_IngameUIManager_C:'
    S.onMatch.post(uiPath..'ShowRewards',function(ui)
        local straight=S.shownRound()==2 and ballot~=nil
        S.log('Map vote: the results screen shows (%s)',straight and 'the vote screen right after' or ballot and 'not the last round' or 'no ballot from the host yet')
        if straight then ui.RewardsWidget.NextScreenTime=0 end
    end)
    -- A spectator gets the results screen but not the rewards and the vote after it (the game's own way,
    -- live VM 11-21): the vote screen opens for them as long after the results as the players get it.
    S.onMatch.post(uiPath..'ShowObjectiveResult',function(ui)
        local ps=R.valid(C.session().pc) and R.valid(C.session().pc.PlayerState)
        if not (ps and S.team(ps)==0 and S.shownRound()==2) then return end
        R.after(10000,function()
            if not (ballot and ballot.open and R.valid(ui)) then S.log('Map vote: no vote screen for the spectator (%s)',ballot and 'the ballot is closed' or 'no ballot');return end
            S.log('Map vote: the vote screen opens for the spectator')
            ui:ShowMapVote()
        end)
    end)
    local preserveRandom=false
    S.onMatchHost.pre(S.path(S.CORE,'B_GameMode','DetermineNextMapFromVotes'),function(gm)
        S.log('Map vote: the game picks the next map (ballot: %s)',ballot and (ballot.open and 'open' or 'closed') or 'none - the game\'s own choice')
        if not ballot then return end
        if not ballot.open then return true end
        local index=S.calc.winner(counts(),#offers)
        local s=C.session();local row=offers[index]
        S.log('Map vote won: %s (%s)',tostring(row.name),tostring(row.kind))
        if row.kind=='stock' then S.K.choose(s.gi.UsedMatchOptions,s.gs.MapsToVote[index],nil,row.file)
        else S.selectMap(s.gi.UsedMatchOptions,row) end
        S.K.opening(s.gi,s.gi.UsedMatchOptions,true)
        preserveRandom=true;ballot.open=false;ballot.winner=index-1;publish()
        return true
    end)
    local copyingRandom=false
    -- After a Plus ballot the next match keeps "random map" instead of the voted map.
    S.onMatchHost.pre(S.path(S.MATCH,'B_MatchOptions','CopyMatchOptions'),function(options,source)
        local gi=C.session().gi
        copyingRandom=R.valid(source) and preserveRandom and options==gi.NextMatchOptions
            and source==gi.UsedMatchOptions and S.text(options.MapData[F.file])=='RandomMapCycle'
    end)
    S.onMatchHost.post(S.path(S.MATCH,'B_MatchOptions','CopyMatchOptions'),function(options,source)
        local gi=C.session().gi
        if R.valid(source) and copyingRandom and options==gi.NextMatchOptions and source==gi.UsedMatchOptions then
            S.K.choose(options,gi.MapManager.RandomMapCycle)
            preserveRandom,copyingRandom=false,false
        end
    end)
    C.net.watch('fap.ballot',function(value)
        ballot=value
        -- (a guest's view of the ballot: on its change only, not on each vote)
        C.state('FillAPotPlus','Map vote ballot from the host',value and ('%d maps, %s'):format(#value.rows,value.open and 'open' or 'closed') or 'none')
        if R.valid(screen) then refresh(screen) end
    end)
    S.onMatch.post('/Game/UserInterface/MatchResult/MapVote/WB_MapVoteScreen.WB_MapVoteScreen_C:Construct',function(w)
        screen=w;refresh(w)
    end)
    S.onMatch.post('/Game/Blueprints/UserInterface/B_IngameUIManager.B_IngameUIManager_C:ShowMapVote',function(ui)
        local w=ui.MapVoteWidget
        S.log('Map vote: the vote screen shows (%s)',ballot and 'the mode\'s ballot' or 'no ballot - the game\'s own')
        if R.valid(w) then
            screen=w;refresh(w)
            if cards[1] then cards[1].MapEntry:SetUserFocus(w:GetOwningPlayer());cards[1].MapEntry:SetKeyboardFocus() end
        end
    end)
    S.onMatch.post('/Game/UserInterface/MatchResult/MapVote/WB_MapVoteScreen.WB_MapVoteScreen_C:GetInitialFocusWidget',function(w,out)
        if ballot and cards[1] then out:set(cards[1].MapEntry) end
    end)
    R.on('world_end',function() ballot=nil;offers=nil;screen=nil;grid=nil;cards={} end)
    -- A ballot's random cycle carries only into the next match; back in the main menu the
    -- player's own pick decides (user, 11-04: a custom layout opened a random map).
    R.on('world_begin',function(world)
        local gi=StaticFindObject('/Script/Engine.Default__GameplayStatics'):GetGameInstance(world)
        if R.valid(gi) and not gi.IsCurrentlyInMatch then preserveRandom,copyingRandom=false,false end
    end)
end
