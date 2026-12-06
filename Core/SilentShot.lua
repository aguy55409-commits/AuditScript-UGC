--[[ Silent aim — full look + Fire payload toward target (server path). ]]

local SilentShot = {}

local SKIP_COPY = {
    direction = true,
    dir = true,
    forward = true,
    look = true,
    aim = true,
    x = true,
    y = true,
    z = true,
    lookx = true,
    looky = true,
    lookz = true,
    yaw = true,
    pitch = true,
    cframe = true,
    cf = true,
}

local function keySkip(k)
    if type(k) ~= "string" then
        return false
    end
    return SKIP_COPY[string.lower(k)] == true
end

function SilentShot.resolveShotOrigin(cam)
    local audit = getgenv and getgenv().BetaAudit
    local util = audit and audit.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            return muzzle
        end
    end
    return cam and cam.CFrame.Position
end

function SilentShot.aimUnitVector(cam, aimPoint, origin)
    if not cam and not origin then
        return Vector3.new(0, 0, -1)
    end
    local from = origin or SilentShot.resolveShotOrigin(cam)
    if aimPoint and from then
        local delta = aimPoint - from
        if delta.Magnitude > 0.05 then
            return delta.Unit
        end
    end
    return cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
end

function SilentShot.normalizeLook(look, cam)
    if type(look) == "table" then
        return look
    end
    if typeof(look) == "Vector3" then
        return { x = look.X, y = look.Y, z = look.Z, forward = look, direction = look, dir = look }
    end
    if typeof(look) == "CFrame" then
        local lv = look.LookVector
        return { x = lv.X, y = lv.Y, z = lv.Z, cframe = look, forward = lv, direction = lv }
    end
    if cam then
        local lv = cam.CFrame.LookVector
        return { x = lv.X, y = lv.Y, z = lv.Z }
    end
    return {}
end

function SilentShot.writeAimDirection(out, lv, cam)
    out.x = lv.X
    out.y = lv.Y
    out.z = lv.Z
    out.lookX = lv.X
    out.lookY = lv.Y
    out.lookZ = lv.Z
    out.forward = lv
    out.direction = lv
    out.dir = lv
    out.aim = lv
    out.look = lv
    out.yaw = math.atan2(-lv.X, -lv.Z)
    out.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    if cam then
        local pos = cam.CFrame.Position
        out.cframe = CFrame.lookAt(pos, pos + lv)
        out.cf = out.cframe
    end
    return out
end

function SilentShot.buildLookAtTarget(template, cam, aimPoint, origin)
    local lv = SilentShot.aimUnitVector(cam, aimPoint, origin)
    local out = {}
    if type(template) == "table" then
        for k, v in pairs(template) do
            if not keySkip(k) then
                out[k] = v
            end
        end
    end
    return SilentShot.writeAimDirection(out, lv, cam)
end

function SilentShot.clampShotResult(shotResult, cam, aimPoint, origin)
    if type(shotResult) ~= "table" or not aimPoint then
        return
    end
    local lv = SilentShot.aimUnitVector(cam, aimPoint, origin or shotResult.origin)
    shotResult.direction = lv
    shotResult.dir = lv
    if shotResult.origin == nil and cam then
        shotResult.origin = cam.CFrame.Position
    end
end

function SilentShot.mergeFirePayload(payload, look, cam, aimPoint)
    if type(payload) ~= "table" or not aimPoint then
        return payload
    end
    local origin = typeof(payload.origin) == "Vector3" and payload.origin
        or (cam and cam.CFrame.Position)
    local lv = SilentShot.aimUnitVector(cam, aimPoint, origin)
    local out = {}
    for k, v in pairs(payload) do
        out[k] = v
    end
    if type(look) == "table" then
        for k, v in pairs(look) do
            if not keySkip(k) then
                out[k] = v
            end
        end
    end
    SilentShot.writeAimDirection(out, lv, cam)
    if typeof(origin) == "Vector3" then
        out.origin = origin
    end
    return out
end

function SilentShot.alignPayloadToAim(payload, cam, aimPoint)
    return SilentShot.mergeFirePayload(payload, nil, cam, aimPoint)
end

return SilentShot