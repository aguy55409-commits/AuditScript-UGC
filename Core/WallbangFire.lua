--[[ Rewrites Shared.Net Fire (id 59) payload for UGC hitscan schema (ShotValidation). ]]

local WallbangFire = {}

local ORIGIN_KEYS = { "origin", "from", "start", "muzzle" }
local AIM_KEYS = { "aimDir", "direction", "dir", "forward", "look", "aim" }
local LEGACY_HIT_KEYS = { "end", "hitPos", "hit", "position", "impact", "hitPosition", "contact" }

local function writeField(t, k, v)
    pcall(function()
        t[k] = v
    end)
end

local function clonePayload(payload)
    if table.clone then
        return table.clone(payload)
    end
    local copy = {}
    for k, v in pairs(payload) do
        copy[k] = v
    end
    return copy
end

local function unitDir(fromPos, toPos)
    if typeof(fromPos) ~= "Vector3" or typeof(toPos) ~= "Vector3" then
        return nil
    end
    local delta = toPos - fromPos
    if delta.Magnitude < 1e-4 then
        return nil
    end
    return delta.Unit
end

function WallbangFire.apply(payload, ctx)
    if type(payload) ~= "table" or type(ctx) ~= "table" then
        return payload
    end
    local hit = ctx.hit
    local hitPos = ctx.hitPos
    if typeof(hitPos) ~= "Vector3" and hit and typeof(hit.Position) == "Vector3" then
        hitPos = hit.Position
    end
    local origin = typeof(payload.origin) == "Vector3" and payload.origin or ctx.origin
    if typeof(origin) ~= "Vector3" then
        origin = ctx.origin
    end
    local aimDir = unitDir(origin, hitPos) or ctx.direction
    if typeof(origin) ~= "Vector3" or typeof(aimDir) ~= "Vector3" then
        return payload
    end
    if math.abs(aimDir.Magnitude - 1) > 0.01 then
        aimDir = aimDir.Unit
    end

    local out = clonePayload(payload)

    if typeof(out.origin) == "Vector3" or out.weaponId ~= nil then
        for _, key in ipairs(ORIGIN_KEYS) do
            if typeof(out[key]) == "Vector3" then
                writeField(out, key, origin)
            end
        end
        if out.origin == nil then
            writeField(out, "origin", origin)
        end
    end

    local patchedAim = false
    for _, key in ipairs(AIM_KEYS) do
        if typeof(out[key]) == "Vector3" then
            writeField(out, key, aimDir)
            patchedAim = true
        end
    end
    if not patchedAim and (out.weaponId ~= nil or typeof(out.origin) == "Vector3") then
        writeField(out, "aimDir", aimDir)
        patchedAim = true
    end

    if patchedAim then
        for _, key in ipairs(LEGACY_HIT_KEYS) do
            if typeof(out[key]) == "Vector3" then
                writeField(out, key, hitPos)
            end
        end
        if out.distance ~= nil and type(out.distance) == "number" then
            writeField(out, "distance", (hitPos - origin).Magnitude)
        end
        if out.range ~= nil and type(out.range) == "number" then
            writeField(out, "range", (hitPos - origin).Magnitude)
        end
    end

    return out
end

return WallbangFire