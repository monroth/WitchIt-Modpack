-- Niagara systems and bursts of particles toward targets. The mod's own systems are in its pak
-- (Paks/EffectKit_P, built by content/build-effects.sh): SPARK_STREAM, glowing sparks along the
-- component's Z, User.Color (HDR: it glows) and User.SpawnRate; WISPS, soft wisps drifting along Z on swirling
-- paths, fading in and out, User.Color (its alpha: how faint), User.SpawnRate, User.Speed and
-- User.Lifetime (a pointer's burst sets those two and User.Drag), drawn with the game's possession dot.
return function(R, C, E)
    E.SPARK_STREAM = '/Game/EffectKit/NS_SparkStream.NS_SparkStream'
    E.WISPS = '/Game/EffectKit/NS_Wisps.NS_Wisps'
    E.WISPS_DRAG = 0.1   -- (NS_Wisps' own drag; a pointer's burst sets User.Drag to its own)
    -- (its own systems, said as the mods start: live VM2 23.11 a game's first Nitro Hook flew without its sparks when
    -- the first use only started loading them)
    R.assets({E.SPARK_STREAM, E.WISPS})
    local function find(path) return StaticFindObject(path) end
    function E.params(component, params)
        for name, value in pairs(params or {}) do
            local key = FName(name)
            if type(value) == 'number' then component:SetVariableFloat(key, value)
            elseif type(value) == 'boolean' then component:SetVariableBool(key, value)
            elseif type(value) == 'string' then component:SetVariableMaterial(key, R.asset(value))
            elseif value.R then component:SetVariableLinearColor(key, value)
            elseif value.Z == nil then component:SetVariableVec2(key, value)
            else component:SetVariableVec3(key, value) end
        end
    end
    local ZERO = {Pitch = 0, Yaw = 0, Roll = 0}
    -- (each system's first start is told before it starts: a game that fails on the graphics card then
    -- ends its log at that effect - live 11-21 a player's GPU fault; once a system, no cost after)
    local started = {}
    function E.niagara(context, system, opts)
        opts = opts or {}
        local name = system:GetFullName()
        if not started[name] then started[name] = true; R.log('EffectKit', 'First start of %s', name) end
        local library = find('/Script/Niagara.Default__NiagaraFunctionLibrary')
        local component
        if opts.attach then
            -- (at and rotation relative to what it is attached to: EAttachLocation 0, KeepRelativeOffset - 1 is
            -- KeepWorldPosition, which left the Mana Shield's aura at the world's origin, live VM2 24.11)
            component = library:SpawnSystemAttached(system, opts.attach, FName('None'), opts.at or {X = 0, Y = 0, Z = 0},
                opts.rotation or ZERO, 0, not opts.keep, false, 0, true)
        else
            component = library:SpawnSystemAtLocation(context, system, opts.at, opts.rotation or ZERO, {X = 1, Y = 1, Z = 1},
                not opts.keep, false, 0, true)
        end
        component = R.valid(component)
        C.state('EffectKit', 'Niagara spawn', component and 'working' or 'failed - the game made no particle component')
        if not component then return end
        E.params(component, opts.params)
        for _, emitter in ipairs(opts.off or {}) do component:SetEmitterEnable(FName(emitter), false) end
        component:Activate(true)
        return component
    end
    function E.remove(component)
        if R.valid(component) then component:K2_DestroyComponent(component) end
    end

    -- Particles from points toward targets, in bursts: each burst is an effect of its own where its point was then,
    -- turned toward its target (a little off it, more the closer), giving particles for one period and left to fade
    -- by itself (user 11-21: a stream turned and moved with the witch every frame dragged its particles along, and
    -- went at once when she went out of reach). Nothing is moved or removed: a target out of reach only gets no new
    -- bursts. look: path (a Niagara system), off (emitters left off), params(closeness) -> its user parameters
    -- (Color, SpawnRate ...), speed(closeness) -> cm/s, length (cm a particle travels; or length(distance to the target)), drag
    -- (the effect's own), spread(closeness) -> degrees a burst may turn from the target, period (s between bursts).
    function E.pointers(look)
        local P, live = {}, {}
        local function system()
            local asset = R.asset(look.path)
            C.state('EffectKit', 'Effect ' .. look.path, asset and 'loaded' or 'not in memory (not yet, or the EffectKit pak is missing): no effect is drawn')
            return asset
        end
        local MATH = find('/Script/Engine.Default__KismetMathLibrary')
        local function turned(d, degrees)
            local length = math.sqrt(d.X ^ 2 + d.Y ^ 2 + d.Z ^ 2)
            if length < 1e-3 then return {X = 0, Y = 0, Z = 1} end
            local k = math.tan(math.rad(math.min(degrees, 80))) * length
            local x, y, z
            repeat x, y, z = math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1 until x * x + y * y + z * z <= 1
            return {X = d.X + x * k, Y = d.Y + y * k, Z = d.Z + z * k}
        end
        function P:aim(key, context, from, to, closeness)
            local s = live[key] or {}
            live[key], s.seen = s, true   -- (aimed at in this frame: kept by done, burst or not)
            local now = find('/Script/Engine.Default__GameplayStatics'):GetTimeSeconds(context)
            if s.last and now - s.last < look.period then return end
            local asset = system()
            if not asset then return end
            s.last = now
            local d = {X = to.X - from.X, Y = to.Y - from.Y, Z = to.Z - from.Z}
            local length = type(look.length) == 'function' and look.length(math.sqrt(d.X ^ 2 + d.Y ^ 2 + d.Z ^ 2)) or look.length
            local direction = turned(d, look.spread(closeness))
            -- Each particle stops after length: with drag k one starting at v covers v (1 - e^-kt) / k in t seconds.
            local k = look.drag
            local v = math.max(look.speed(closeness), length * k * 1.25)
            local params = look.params(closeness)
            params.Speed, params.Lifetime, params.Drag = v, -math.log(1 - length * k / v) / k, k
            local burst = E.niagara(context, asset, {at = from, rotation = MATH:MakeRotFromZ(direction), params = params, off = look.off})
            if burst then R.after(look.period * 1000, function() if R.valid(burst) then burst:Deactivate() end end) end
        end
        -- (the targets not aimed at since the last done get no more bursts; theirs fade by themselves)
        function P:done() for key, s in pairs(live) do if not s.seen then live[key] = nil end s.seen = nil end end
        R.on('world_end', function() live = {} end)
        return P
    end
end
