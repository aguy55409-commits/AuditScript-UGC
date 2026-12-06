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
    if out.pitchDeg ~= nil then
        out.pitchDeg = math.deg(math.asin(math.clamp(dir.Y, -1, 1)))
    end
    if out.yawDeg ~= nil then
        out.yawDeg = math.deg(math.atan2(-dir.X, -dir.Z))
    end
    if out.aimDir ~= nil and typeof(out.aimDir) == "Vector3" then
        out.aimDir = dir
    end
    if type(out.look) == "vector" or typeof(out.look) == "Vector3" then
        out.look = dir
    end
    if out.x == nil and out.lookX == nil then
        out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    end
    return out
end

function AimUtil.syncLookToCamera(cam, look, audit)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return look
    end
    local lv = cam.CFrame.LookVector
    if type(look) ~= "table" then
        look = {}
    elseif table.clone then
        look = table.clone(look)
    else
        local copy = {}
        for k, v in pairs(look) do
            copy[k] = v
        end
        look = copy
    end
    look.x, look.y, look.z = lv.X, lv.Y, lv.Z
    if look.lookX ~= nil or look.lookY ~= nil or look.lookZ ~= nil then
        look.lookX, look.lookY, look.lookZ = lv.X, lv.Y, lv.Z
    end
    if typeof(look.forward) == "Vector3" or look.forward == nil then
        look.forward = lv
    end
    if typeof(look.direction) == "Vector3" or look.direction == nil then
        look.direction = lv
    end
    if typeof(look.dir) == "Vector3" or look.dir == nil then
        look.dir = lv
    end
    if look.yaw ~= nil then
        look.yaw = math.atan2(-lv.X, -lv.Z)
    end
    if look.pitch ~= nil then
        look.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    end
    local from = shotOrigin(cam, audit)
    if typeof(from) == "Vector3" then
        if look.origin ~= nil then
            look.origin = from
        end
        if look.muzzle ~= nil then
            look.muzzle = from
        end
    end
    return look
end

function AimUtil.freshCameraLook(cam, template, audit)
    return AimUtil.syncLookToCamera(cam, template, audit)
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