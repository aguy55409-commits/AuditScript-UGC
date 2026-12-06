--[[ Patch aimDir on UGC ShotValidation tables using a target world position. ]]

local FireAimPatch = {}

function FireAimPatch.directionFrom(origin, targetPos)
    if typeof(origin) ~= "Vector3" or typeof(targetPos) ~= "Vector3" then
        return nil
    end
    local delta = targetPos - origin
    if delta.Magnitude < 0.05 then
        return nil
    end
    return delta.Unit
end

function FireAimPatch.applyToPayload(payload, targetPos, fallbackOrigin)
    if type(payload) ~= "table" or typeof(targetPos) ~= "Vector3" then
        return false
    end
    local origin = typeof(payload.origin) == "Vector3" and payload.origin or fallbackOrigin
    local dir = FireAimPatch.directionFrom(origin, targetPos)
    if not dir then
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