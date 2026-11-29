-- EffectKit: the mods' particles in the world. Each machine draws its own; nothing here is sent to
-- other players, and nothing is drawn unless a mod asks. (Painting - colours, decals, flat colours, 3D
-- dots - is WorldKit's.)
--   E.niagara(context, system, opts)  a Niagara system (an object): at opts.at (opts.rotation), or
--       attached to opts.attach; opts.params (as E.params); opts.off: emitters left off; opts.keep:
--       kept when it finishes (destroy it with E.remove). The component.
--   E.params(component, params)  Niagara user parameters by name: a number, a boolean, a colour
--       {R,G,B,A}, a vector {X,Y} or {X,Y,Z}, or a material (its path)
--   E.remove(component)
--   E.pointers(look)  bursts of particles from points toward targets, more the closer: each frame
--       P:aim(key, context, from, to, closeness 0..1) for each one wanted, then P:done(); each burst flies from
--       where its point was and fades by itself (particles.lua: look's fields)
local dir = debug.getinfo(1, 'S').source:match('^@(.+[\\/])')
return function(R, C)
    local E = {}
    dofile(dir .. 'particles.lua')(R, C, E)
    return E
end
