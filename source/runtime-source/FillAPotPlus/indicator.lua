-- The witches' hot/cold orb (the game's WB_DivineOrb, fed by GetPropClosePercent on the witch's own
-- client): its range as a rule, and EffectKit's wisps in the witches' violet drifting from the
-- witch toward every prop a cauldron wants within reach, each stream by its own distance: at the
-- edge of the range a faint, slow few,
-- closer more, faster, brighter and less transparent, each burst flying a little past the prop's surface and
-- spreading from it the more, the closer she is. A witch's own: hunters have none, and no one else sees them
-- (each machine makes its own).
return function(S)
    local R,C=S.R,S.C
    local E=R.packages.EffectKit
    -- How much (user 11-21: too bright from the first moment): at the edge of the range faint and few, close brighter
    -- and more; each burst flies from her toward the prop, a little past its surface, and the closer she is the more
    -- they spread from it (no switch to another effect at the prop: its length jumped).
    local function look(closeness)
        local k=closeness^2
        local glow=1.4*(.25+1.75*k)
        return {SpawnRate=2+16*k,Color={R=.45*glow,G=.15*glow,B=glow,A=.2+.8*k}}
    end
    -- (as far as the prop's surface and a metre past it, at least 2.5 m: about the same length near and far)
    local sparks=E.pointers({path=E.WISPS,params=look,speed=function(c) return 60+240*c end,drag=E.WISPS_DRAG,period=.25,
        spread=function(c) return 3+32*c end,length=function(d) return math.max(250,d+100) end})
    -- Where the prop's own surface is nearest the witch, and how far (user 11-20: measured to a sphere round
    -- the prop - much bigger than a long or flat prop - the wisps never reached it and turned to leaving it
    -- while she was still away). The prop's collision itself; without one, its bounds' sphere.
    local MESH='/Script/Engine.StaticMeshComponent'
    local function surface(actor,at)
        local mesh=R.valid(actor:GetComponentByClass(StaticFindObject(MESH)))
        local out={}
        local d=mesh and mesh:GetClosestPointOnCollision(at,out,FName('None'))
        if d and d>=0 then return d,{X=out.X,Y=out.Y,Z=out.Z} end
        local origin,extent={},{}
        actor:GetActorBounds(false,origin,extent,false)
        local r=math.sqrt(extent.X^2+extent.Y^2+extent.Z^2)*.8
        local to=actor:K2_GetActorLocation()
        local dist=math.sqrt(S.distance2(at,to))
        local k=math.min(1,r/math.max(dist,1))
        return math.max(0,dist-r),{X=to.X+(at.X-to.X)*k,Y=to.Y+(at.Y-to.Y)*k,Z=to.Z+(at.Z-to.Z)*k}
    end
    -- Each frame of the orb (divination.lua, which looks over the free wanted props for both): the
    -- wisps toward each of near ({prop, d cm}, those within the rule's reach).
    -- (what the wisps do and why, in the log as it changes - live 11-20 a witch beside a wanted prop saw none)
    function S.indicate(pawn,near)
        local rules=S.rules()
        local from=(rules.propSparksFrom or 6)*100
        local witch=C.side(pawn.PlayerState)=='witch'
        C.state('FillAPotPlus','Prop sparks',not rules.propSparks and 'off - the rule is off' or not witch and 'off - not a witch'
            or ('on - wanted props within %d m: %d'):format(from//100,#near))
        if rules.propSparks and witch then
            local at=pawn:K2_GetActorLocation()
            for _,n in ipairs(near) do
                local gap,point=surface(n.prop,at)
                sparks:aim(tostring(n.prop:GetAddress()),pawn,at,point,math.max(0,1-gap/from))   -- (toward the nearest point of its surface)
            end
        end
        sparks:done()
    end
end
