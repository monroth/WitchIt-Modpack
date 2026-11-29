-- The game's facts this mode asks, each from one place (audit 11-20): replication indices, round, team, lives.
return function(S)
    local C=S.C
    -- S.REP: the replication indices of the fields this mode writes or watches (C.replicate marks a field dirty by
    -- its index), by the class that owns the field: a number means something only with its class (52 is a
    -- player's IsTeamInitialized and the state's FilledCauldronColors). Was hand-copied numbers.
    S.REP={
        player={TEAM=21,SELECTED_TEAM=22,IS_DEAD=24,VOTED_MAP_INDEX=37,LIVES=49,OBJECTIVE_TEAM=50,IS_TEAM_INITIALIZED=52},
        state={GAMEMODE_DISPLAY_NAME=19,MAPS_TO_VOTE=36,CAULDRON_TARGET=46,MAX_LIVES=47,CURRENT_ROUND=49,
            REQUIRED_PLAYERS_PER_TEAM=51,FILLED_CAULDRON_COLORS=52},
        cauldron={STACKS=10,FILLED=12,VISUAL_CIRCLE_FILL=15},   -- (written every tick)
    }
    -- The round, two facts (audit 11-20). S.round(): the match's real round - the match manager's on the machine that
    -- runs the match, the game state's replicated copy on a guest (who has no manager). S.shownRound(): the round
    -- the players' screens show, the game state's on every machine - it differs from the real one only after
    -- Single round ends the match (gameplay.lua sets it to 2 while the manager keeps 1).
    function S.round() return S.host() and S.manager().CurrentRound or C.session().gs.CurrentRound end
    -- The match's team A/B (1, 2; 0 unassigned) of a player, two facts (audit 11-20). S.team(ps): the player's own,
    -- 0 before the player picks and for a watcher kept out of the match (rejoin.lua's quarantine zeroes it).
    -- S.rosterTeam(mps): the match manager's roster record of that player (ObjectiveMatchPlayerState), which
    -- outlives the player's connection and is what a returning player is given back; A/B do not swap at
    -- halftime (the round decides which team is the witches), so a kept record's team stays true.
    function S.team(ps) return ps.ObjectiveTeam end
    function S.rosterTeam(mps) return mps.ObjectiveTeam end
    function S.shownRound() return C.session().gs.CurrentRound end
    -- Infinite lives, asked of the rule (rules: a read of S.rules(), or the rules now) - the one reader (audit 11-20).
    -- The game's own fields (the state's MaxLives 0, a witch's Lives 99) are what the mod writes to make the game
    -- behave so (gameplay.lua), not a second place to ask.
    function S.infinite(rules) return (rules or S.rules()).lives=='infinite' end
    -- Players per team the match needs (the host's Required Players per Team; 0, an empty team, only with Uncapped
    -- teams).
    function S.required()
        return math.max(S.rules().uncapped and 0 or 1,math.tointeger(C.options().RequiredPlayersPerTeam) or 0)
    end
    -- The start of a match, decided whole here (review 11-22: the ready check and the waiting text had their own copies
    -- of the start's checks, and could say "Starting match" while the start was refused). Where the game's own team
    -- check is off (Uncapped teams or Start when ready: gameplay.lua) the mode checks the teams and the Ready itself.
    function S.ownCheck(rules) rules=rules or S.rules();return rules.uncapped or rules.startReady end
    -- Everyone present is ready for a step of the start - 'team': the team screen's Ready (the game's
    -- AreAllPlayersReadyWithTeamSelection), 'round': a round's Ready (its CheckIfAllPlayersAreReady). Present: not
    -- watching until the next round (rejoin.lua), and not leaving - which counts on the team screen as in the game's
    -- own check unless Start when ready is on; player id 0 need not be ready for a round, as in the game's own check,
    -- unless Start when ready is on. Returns all ready (and someone present), the players present.
    function S.ready(step)
        local startReady=S.rules().startReady
        local property=step=='team' and 'IsReadyObjectiveTeamSelection' or 'IsReady'
        local skipLeaving=step~='team' or startReady
        local exceptId0=step~='team' and not startReady
        local count,all=0,true
        for _,ps in ipairs(S.players()) do
            if not S.waiter(ps) and not (skipLeaving and ps.IsPendingDisconnect) then
                count=count+1
                if not ps[property] and not (exceptId0 and ps:GetPlayerId()==0) then all=false end
            end
        end
        return all and count>0,count
    end
    -- The teams: each has the required players (Uncapped: at least them, and not both empty - spectators are no
    -- players of the match; live VM 11-21 the host alone as a spectator, Ready by Auto host, started an empty match).
    -- Returns ok; why not, as the waiting text says it; the players in team A, in team B, the needed.
    function S.teams()
        local a,b=0,0
        for _,ps in ipairs(S.players()) do
            if not ps.IsPendingDisconnect then
                if S.team(ps)==1 then a=a+1 elseif S.team(ps)==2 then b=b+1 end
            end
        end
        local n=S.required()
        local why
        if a<n or b<n then why=n>1 and ('Waiting for '..n..' players on each team') or 'Waiting for a player on each team'
        elseif a+b==0 then why='Waiting for players to choose a team'
        elseif not S.rules().uncapped and (a>n or b>n) then why=n==1 and 'Only one player per team' or ('Only %d players per team'):format(n) end
        return why==nil,why,a,b,n
    end
    -- The waiting text of the start, read from the checks above (nil: the game's own check and text; '': a round is
    -- running). A spectator is a choice the start allows - the host's Auto host is one: who has not joined a team is
    -- no reason to wait (live 11-22 'choose a team' while the only witch had not pressed Ready).
    function S.startText()
        if not S.ownCheck() then return nil end
        if S.round()>0 and C.session().gs.State~=0 then return '' end
        local ready,present=S.ready(S.round()==0 and 'team' or 'round')
        if present==0 then return 'Waiting for players' end
        local ok,why=S.teams()
        if not ok then return why end
        return ready and 'Starting match' or 'Waiting for ready players'
    end
end
