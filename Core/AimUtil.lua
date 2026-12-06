local AimUtil = {}

local function shotOrigin(cam, audit)
    local util = audit and audit.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            return muzzle
        end
    end
    return cam and cam.CFrame.Position
end

function AimUtil.patchLookAt(cam, targetPos, out, audit)
    if type(out) ~= "table" or not cam or not targetPos then
        return out
    end
    local from = shotOrigin(cam, audit)
    local delta = targetPos - from
    if delta.Magnitude < 0.05 then
        return out
    end
    local dir = delta.Unit
    out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    if out.lookX ~= nil or out.lookY ~= nil or out.lookZ ~= nil then
        out.lookX, out.lookY, out.lookZ = dir.X, dir.Y, dir.Z
    end
    if out.forward ~= nil then
        out.forward = dir
    end
    if out.direction ~= nil then
        out.direction = dir
    end
    if out.dir ~= nil then
        out.dir = dir
    end
    if out.yaw ~= nil then
        out.yaw = math.atan2(-dir.X, -dir.Z)
    end
    if out.pitch ~= nil then
        out.pitch = math.asin(math.clamp(dir.Y, -1, 1))
    end
    if out.x == nil and out.lookX == nil then
        out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    end
    return out
end

function AimUtil.lookAtPosition(cam, targetPos, template, audit)
    local out = {}
    if type(template) == "table" then
        if table.clone then
            out = table.clone(template)
        else
            for k, v in pairs(template) do
                out[k] = v
            end
        end
    end
    return AimUtil.patchLookAt(cam, targetPos, out, audit)
end

return AimUtil