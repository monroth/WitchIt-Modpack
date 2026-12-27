-- Rules between players: guests see the game's rules in force (the mods' own rules reach them
-- through RulesKit).
return function(M)
    local R,C,D,RK=M.R,M.C,M.doc,M.RK

    function M.publishView()
        local s=C.session()
        if s.role~='host' then return end
        C.net.publish('mrpp.rules',{document=M.capture(),live=s.gm.IsLiveRuleEditingAllowed==true})
    end
    C.net.watch('mrpp.rules',function(value)
        local ok,result=pcall(function()
            assert(type(value)=='table','Invalid host rules')
            local doc=D.clean(value.document)
            doc.effective={}
            -- (the groups the host has: an ability whose mod is not here stays out)
            assert(type(value.document.effective)=='table','Missing current host rules')
            for key,source in pairs(value.document.effective) do
                local category,id=tostring(key):match('^(%a+):(%d+)$')
                local group=category and D.byType(category,tonumber(id))
                if group then
                    local effective={}
                    for _,row in ipairs(group.rows) do effective[row.name]=D.checked(source[row.name],row) end
                    doc.effective[key]=effective
                end
            end
            return {document=doc,live=value.live==true}
        end)
        if not ok then R.log(M.PKG,'Host rules unreadable: %s',tostring(result));return end
        C.state(M.PKG,'Host rules',('received (live editing %s)'):format(tostring(result.live)))
        M.hostView=result
    end)
    R.on('world_end',function() M.hostView=nil end)

    -- Offers: a guest offers their own rules to the host, who accepts, views or rejects each.
    -- One offer a player: a new one replaces theirs and goes to the end of the queue.
    M.offers={}
    function M.offer(doc) C.net.request('mrpp.offer',{document=D.clean(doc)}) end
    -- The one way an offer comes into force, whoever takes it (the host's Accept, or a mod that takes offers):
    -- staged for the next match with its mods' rules, and where rules change live in force now - the game's
    -- own way (its rules pages' Apply in a match: the next match's rules go to the game state, which sends and
    -- applies them; a Creative playtest applies them as its live edits do), the guests' view following at once.
    -- (live 11-21: taken by Yes-man the guests' view showed zeros until the next round; accepted here the
    -- game's rules waited for the next match - two copies of this, each fixed once)
    local function apply(o,by)
        if not M.stage(o.doc) then R.log(M.PKG,'Offer of %s not taken: the rules could not be staged',o.name);return false end
        local s=C.session()
        if s.mode~='vanilla' then RK.load_sections(o.doc.extras,'the offer of '..o.name..', '..by) end
        local live=M.live()
        if live and s.is_creative then M.creativeApply(D.clean(M.capture(true)))
        elseif live then
            for _,update in ipairs({'UpdateMatchRules','UpdateSkillRules','UpdateModRules','UpdatePowerupRules'}) do s.gs[update](s.gs) end
            M.refreshEffects()
        end
        if live then M.publishView() end
        C.state(M.PKG,'Offer of '..o.name,by..(live and ', in force now' or ', from the next match'))
        return true
    end
    C.net.on_request('mrpp.offer',function(ps,value)
        local ok,doc=pcall(D.clean,type(value)=='table' and value.document)
        if not ok then R.log(M.PKG,'Ignored an offer: %s',tostring(doc));return end
        local o={key=ps:GetAddress(),name=R.text(ps:GetPlayerName()),doc=doc}
        for i,old in ipairs(M.offers) do if old.key==o.key then table.remove(M.offers,i);break end end
        R.log(M.PKG,'Rules offered by %s',o.name)
        -- (a mod that takes offers - the host's Auto host - only answers yes; an offer of another game mode
        -- than the next match's cannot be staged and waits here for the host)
        if M.taker and doc.mode==M.pathOf(M.nextOptions().GameMode) and M.taker(o.name,doc) and apply(o,'taken by another mod') then
            M.U.error_line(o.name..'\'s rules taken',6,{R=.6,G=.85,B=1,A=1})
        else
            M.offers[#M.offers+1]=o
            M.U.error_line(o.name..' offers rules: see the Match Rules ++ tab',8,{R=.6,G=.85,B=1,A=1})
        end
        if M.refreshTab then M.refreshTab() end
    end)
    -- The host accepts an offer in the tab.
    function M.accept(i)
        local o=M.offers[i]
        if not apply(o,'accepted') then return false end
        table.remove(M.offers,i)
        return true
    end
    R.on('world_end',function() M.offers={} end)

    M.hooks.on('match_start',function()
        if C.session().role~='host' then return end
        M.refreshEffects()
        M.publishView()
    end)
    -- (the game puts a match's rules in force some time after its session is there: live 27.12 a guest on the
    -- team screen was shown the game's gravity, not the host's)
    M.hooks.post(M.CORE..'B_GameState.B_GameState_C:InitializeGameRules',M.publishView)
    M.hooks.on('round_start',M.publishView)
    M.hooks.session(function(s)
        if s.role=='host' and R.valid(s.gi) and R.valid(s.gs) and s.gs:IsA(StaticFindObject(M.CORE..'B_GameState.B_GameState_C')) then
            M.publishView()
        end
    end)
end
