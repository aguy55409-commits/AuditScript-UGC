--[[ Rewrites Shared.Net Fire payload so the server receives through-wall hit data. ]]

local WallbangFire = {}

local DIRECTION_KEYS = { "direction", "dir", "forward", "look", "aim", "velocity" }
local POSITION_KEYS = { "end", "hitPos", "hit", "position", "impact", "hitPosition", "contact" }
local ORIGIN_KEYS = { "origin", "from", "start", "muzzle" }
local USER_KEYS = {
    "targetUserId",
    "victimUserId",
    "userId",
    "playerId",
    "targetId",
    "victimId",
    "entityId",
}
local PENETRATE_KEYS = {
    "penetrate",
    "penetrated",
    "throughWall",
    "wallbang",
    "ignoreWalls",
    "ignoreCover",
    "canPenetrate",
}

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

function WallbangFire.apply(payload, ctx)
    if type(payload) ~= "table" or type(ctx) ~= "table" then
        return payload
    end
    local hit = ctx.hit
    local hitPos = ctx.hitPos
    if typeof(hitPos) ~= "Vector3" and hit and typeof(hit.Position) == "Vector3" then
        hitPos = hit.Position
    end
    local origin = ctx.origin
    local dir = ctx.direction
    if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
        return payload
    end
    if typeof(hitPos) ~= "Vector3" then
        return payload
    end
    dir = (hitPos - origin).Unit

    local out = clonePayload(payload)
    for _, key in ipairs(ORIGIN_KEYS) do
        if out[key] ~= nil then
            writeField(out, key, origin)
        end
    end
    for _, key in ipairs(POSITION_KEYS) do
        if out[key] ~= nil then
            if typeof(out[key]) == "Vector3" then
                writeField(out, key, hitPos)
            end
        end
    end
    for _, key in ipairs(DIRECTION_KEYS) do
        if typeof(out[key]) == "Vector3" then
            writeField(out, key, dir)
        end
    end
    if type(out.x) == "number" then
        writeField(out, "x", dir.X)
        writeField(out, "y", dir.Y)
        writeField(out, "z", dir.Z)
    end
    if type(out.lookX) == "number" then
        writeField(out, "lookX", dir.X)
        writeField(out, "lookY", dir.Y)
        writeField(out, "lookZ", dir.Z)
    end
    if out.distance ~= nil and type(out.distance) == "number" then
        writeField(out, "distance", (hitPos - origin).Magnitude)
    end
    if out.range ~= nil and type(out.range) == "number" then
        writeField(out, "range", (hitPos - origin).Magnitude)
    end

    local plr = ctx.player
    local userId = plr and plr.UserId
    if userId then
        for _, key in ipairs(USER_KEYS) do
            if out[key] ~= nil and type(out[key]) == "number" then
                writeField(out, key, userId)
            end
        end
        if out.target ~= nil and type(out.target) == "number" then
            writeField(out, "target", userId)
        end
    end

    local inst = hit and hit.Instance
    if inst then
        if out.hitPart ~= nil then
            writeField(out, "hitPart", inst)
        end
        if out.part ~= nil then
            writeField(out, "part", inst)
        end
        if out.instance ~= nil then
            writeField(out, "instance", inst)
        end
        if out.material ~= nil then
            pcall(function()
                writeField(out, "material", inst.Material.Name)
            end)
        end
    end
    if hit and typeof(hit.Normal) == "Vector3" then
        if out.normal ~= nil then
            writeField(out, "normal", hit.Normal)
        end
        if out.hitNormal ~= nil then
            writeField(out, "hitNormal", hit.Normal)
        end
    end

    for _, key in ipairs(PENETRATE_KEYS) do
        if out[key] ~= nil then
            if type(out[key]) == "boolean" then
                writeField(out, key, true)
            elseif type(out[key]) == "number" then
                writeField(out, key, math.max(out[key], 1))
            end
        end
    end
    if out.penetrationCount ~= nil and type(out.penetrationCount) == "number" then
        writeField(out, "penetrationCount", math.max(out.penetrationCount, 1))
    end
    if out.wallCount ~= nil and type(out.wallCount) == "number" then
        writeField(out, "wallCount", 0)
    end

    return out
end

return WallbangFire