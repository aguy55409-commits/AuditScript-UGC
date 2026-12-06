--[[ Detect and walk UGC Fire / hitscan payload tables in outbound net args. ]]

local FirePayloadUtil = {}

local MAX_DEPTH = 4

local function isVec3(v)
    return typeof(v) == "Vector3" or typeof(v) == "vector"
end

function FirePayloadUtil.looksLikePayload(t)
    if type(t) ~= "table" then
        return false
    end
    local wid = t.weaponId
    if type(wid) ~= "string" and type(wid) ~= "number" then
        return false
    end
    if not isVec3(t.origin) then
        return false
    end
    if isVec3(t.aimDir) then
        return true
    end
    local d = t.direction or t.dir
    return isVec3(d)
end

function FirePayloadUtil.collectFromValue(value, out, depth, seen)
    if depth > MAX_DEPTH then
        return
    end
    if type(value) ~= "table" then
        return
    end
    if seen[value] then
        return
    end
    seen[value] = true
    if FirePayloadUtil.looksLikePayload(value) then
        out[#out + 1] = value
    end
    for _, v in pairs(value) do
        if type(v) == "table" then
            FirePayloadUtil.collectFromValue(v, out, depth + 1, seen)
        end
    end
end

function FirePayloadUtil.collectFromArgs(args)
    local out = {}
    local seen = {}
    for i = 1, #args do
        FirePayloadUtil.collectFromValue(args[i], out, 0, seen)
    end
    return out
end

return FirePayloadUtil