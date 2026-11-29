-- Host rules and waiting text; guests display the same facts, including late joins.
-- One copy of the facts on every machine: what the host published (fap.hud), the host's own included - it hears its
-- publish as it sends it (review 11-22: the host kept its own copy and asked the role to pick between the two).
return function(S)
    local R,C=S.R,S.C
    local policy
    function S.hudPolicy() return policy end
    function S.updateHUDPolicy()
        if not S.host() then return end
        local gs,rules=C.session().gs,S.rules()
        local ceiling=S.ceiling or gs.CauldronTarget
        if policy and S.shownRound()==2 then ceiling=math.max(ceiling,policy.ceiling) end
        -- The filled cauldrons' colours, in fill order: a guest's game calls nothing when the
        -- replicated list changes, so guests draw the progress bar from this message.
        local filled={}
        for i,c in ipairs(S.values(gs.FilledCauldronColors)) do filled[i]={R=c.R,G=c.G,B=c.B} end
        local wanted={round=S.shownRound(),infinite=S.infinite(rules),
            reason=S.startText(),ceiling=ceiling,target=gs.CauldronTarget,filled=filled}
        if policy then
            local same=#policy.filled==#filled
            for _,key in ipairs({'round','infinite','reason','ceiling','target'}) do
                if policy[key]~=wanted[key] then same=false end
            end
            for i,c in ipairs(filled) do
                local o=policy.filled[i]
                if not o or o.R~=c.R or o.G~=c.G or o.B~=c.B then same=false end
            end
            if same then return end
        end
        C.state('FillAPotPlus','HUD waiting text',wanted.reason==nil and 'the game\'s own' or wanted.reason=='' and 'none (match running)' or wanted.reason)
        C.net.publish('fap.hud',wanted)
    end
    C.net.watch('fap.hud',function(value) policy=value;S.refreshHUD() end)
    R.on('world_end',function() policy=nil end)
end
