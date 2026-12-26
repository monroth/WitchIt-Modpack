-- The team screen's: the waiting text and the logos of the sides.
return function(S)
    local R,C=S.R,S.C
    local status={}
    -- With a choice of sides the two team logos show the native witch and hunter logos
    -- (WB_TeamLogo, TeamId 0 and 1). The native logo image is bound, so ours lies over it.
    -- The screen outlives worlds, so its own children say whether ours is there.
    local function sideLogos(w)
        local choice=S.rules().roleChoice==true
        for team,logo in pairs({[0]=w.TeamALogo,[1]=w.TeamBLogo}) do
            local box=logo.Logo:GetParent()
            local present=box:GetChildrenCount()>2
            if choice and not present then
                local icon=StaticFindObject('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(w,w.SpectatorLogo:GetClass(),w:GetOwningPlayer())
                icon.TeamId=team
                box:AddChild(icon)
            elseif present and not choice then box:GetChildAt(2):RemoveFromParent() end
            C.state('FillAPotPlus','Team logos',choice and 'game logos (sides are chosen)' or 'left as the game made them')
            local visibility=choice and 1 or 4
            logo.Logo:SetVisibility(visibility);logo.Name:SetVisibility(visibility)
        end
    end
    function S.refreshStatus()
        local policy=S.hudPolicy()
        for id,w in pairs(status) do
            if R.valid(w) then
                w.BalanceTeamSelection:SetText(policy and policy.reason~=nil and FText(policy.reason) or w:Get_BalanceTeamSelection_Text_0())
                sideLogos(w)
            else status[id]=nil end
        end
    end
    -- A guest's lobby can open before the host's mode arrives: always remember the
    -- widget; refreshHUD paints it only in Plus.
    R.post('/Game/Blueprints/UserInterface/B_IngameUIManager.B_IngameUIManager_C:ShowTeamSelectionObjective',function(ui)
        local w=R.valid(ui.TeamSelectionObjectiveWidget)
        if w then status[w:GetAddress()]=w;S.refreshHUD() end
    end)
    R.on('world_end',function() status={} end)
end
