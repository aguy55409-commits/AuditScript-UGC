--[[ Patch aimDir on UGC ShotValidation tables using a target world position. ]]

local FireAimPatch = {}

local function asVector3(v)
    if typeof(v) == "Vector3" then
        return v
    end
    if typeof(v) == "vector" then
        return Vector3.new(v.x, v.y, v.z)
    end
    return nil
end

function FireAimPatch.directionFrom(origin, targetPos)
    origin = asVector3(origin)
    targetPos = asVector3(targetPos)
    if not origin or not targetPos then
        return nil
    end
    local delta = targetPos - origin
    if delta.Magnitude < 0.05 then
        return nil
    end
    return delta.Unit
end

function FireAimPatch.payloadOrigin(payload, fallbackOrigin)
    if type(payload) ~= "table" then
        return asVector3(fallbackOrigin)
    end
    return asVector3(payload.origin) or asVector3(fallbackOrigin)
end

function FireAimPatch.applyToPayload(payload, targetPos, fallbackOrigin)
    if type(payload) ~= "table" then
        return false
    end
    targetPos = asVector3(targetPos)
    if not targetPos then
        return false
    end
    local origin = FireAimPatch.payloadOrigin(payload, fallbackOrigin)
    local dir = FireAimPatch.directionFrom(origin, targetPos)
    if not dir or not origin then
        return false
    end
    payload.aimDir = dir
    if payload.direction ~= nil then
        payload.direction = dir
    end
    if payload.dir ~= nil then
        payload.dir = dir
    end
    return true
end

return FireAimPatch