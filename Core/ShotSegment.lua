--[[ Parse UGC ShotFx / HitConfirm payloads into world line segments (origin → end). ]]

local ShotSegment = {}

local ORIGIN_KEYS = { "origin", "from", "start", "muzzle", "fireOrigin", "src" }
local END_KEYS = { "end", "hitPos", "hit", "position", "impact", "hitPosition", "contact", "endPos", "to" }
local AIM_KEYS = { "aimDir", "direction", "dir", "forward", "look" }
local DIST_KEYS = { "distance", "range", "length", "maxRange", "travel" }

local function isVec3(v)
    return typeof(v) == "Vector3" or typeof(v) == "vector"
end

local function vec3(v)
    if isVec3(v) then
        return v
    end
    if type(v) == "table" and type(v.x) == "number" then
        return Vector3.new(v.x, v.y or 0, v.z or 0)
    end
    return nil
end

local function firstVec3(tbl, keys)
    for _, key in ipairs(keys) do
        local v = vec3(tbl[key])
        if v then
            return v
        end
    end
    return nil
end

local function distanceFrom(tbl)
    for _, key in ipairs(DIST_KEYS) do
        local n = tbl[key]
        if type(n) == "number" and n > 0 then
            return n
        end
    end
    return nil
end

local function unitDir(fromPos, toPos)
    if not fromPos or not toPos then
        return nil
    end
    local delta = toPos - fromPos
    if delta.Magnitude < 1e-4 then
        return nil
    end
    return delta.Unit, delta.Magnitude
end

local function pushSegment(out, seen, origin, endPos)
    if not isVec3(origin) or not isVec3(endPos) then
        return
    end
    local dist = (endPos - origin).Magnitude
    if dist < 0.2 then
        return
    end
    local key = string.format(
        "%.2f,%.2f,%.2f|%.2f,%.2f,%.2f",
        origin.X,
        origin.Y,
        origin.Z,
        endPos.X,
        endPos.Y,
        endPos.Z
    )
    if seen[key] then
        return
    end
    seen[key] = true
    out[#out + 1] = { origin = origin, ["end"] = endPos, distance = dist }
end

local function segmentFromTable(tbl, seen, out, depth)
    if type(tbl) ~= "table" or depth > 6 then
        return
    end
    local origin = firstVec3(tbl, ORIGIN_KEYS)
    local endPos = firstVec3(tbl, END_KEYS)
    if origin and endPos then
        pushSegment(out, seen, origin, endPos)
        return
    end
    if origin then
        local aim = firstVec3(tbl, AIM_KEYS)
        if aim then
            local dist = distanceFrom(tbl) or aim.Magnitude
            if dist < 1 then
                dist = 800
            end
            if aim.Magnitude > 1e-4 then
                endPos = origin + aim.Unit * dist
            end
            pushSegment(out, seen, origin, endPos)
        end
    end
    if type(tbl.impacts) == "table" then
        for _, hit in ipairs(tbl.impacts) do
            segmentFromTable(hit, seen, out, depth + 1)
        end
    end
    if type(tbl.hits) == "table" then
        for _, hit in ipairs(tbl.hits) do
            segmentFromTable(hit, seen, out, depth + 1)
        end
    end
    if type(tbl.segments) == "table" then
        for _, seg in ipairs(tbl.segments) do
            segmentFromTable(seg, seen, out, depth + 1)
        end
    end
    if type(tbl.pellets) == "table" then
        for _, pellet in ipairs(tbl.pellets) do
            segmentFromTable(pellet, seen, out, depth + 1)
        end
    end
    for _, v in pairs(tbl) do
        if type(v) == "table" then
            segmentFromTable(v, seen, out, depth + 1)
        end
    end
end

function ShotSegment.fromArgs(...)
    local out = {}
    local seen = {}
    local n = select("#", ...)
    for i = 1, n do
        local arg = select(i, ...)
        if type(arg) == "table" then
            segmentFromTable(arg, seen, out, 0)
        elseif isVec3(arg) and i + 1 <= n then
            local nxt = select(i + 1, ...)
            if isVec3(nxt) then
                pushSegment(out, seen, arg, nxt)
            end
        end
    end
    return out
end

return ShotSegment