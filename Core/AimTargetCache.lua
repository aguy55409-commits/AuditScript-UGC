--[[ Throttle enemy target scans (silent aim / wallbang). ]]

local AimTargetCache = {
    _until = 0,
    _player = nil,
    _pos = nil,
    _part = nil,
}

local CACHE_SEC = 0.055

function AimTargetCache.clear()
    AimTargetCache._until = 0
    AimTargetCache._player = nil
    AimTargetCache._pos = nil
    AimTargetCache._part = nil
end

function AimTargetCache.pick(app, opts)
    local now = os.clock()
    if now < AimTargetCache._until and AimTargetCache._pos then
        return AimTargetCache._player, AimTargetCache._pos, AimTargetCache._part
    end
    local ts = app.targetSelect
    if not ts or not ts.pickBest then
        return nil, nil, nil
    end
    local plr, pos, part = ts.pickBest(app, opts)
    AimTargetCache._until = now + CACHE_SEC
    AimTargetCache._player = plr
    AimTargetCache._pos = pos
    AimTargetCache._part = part
    return plr, pos, part
end

return AimTargetCache