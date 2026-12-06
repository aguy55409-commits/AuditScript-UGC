--[[ Silent aim helpers — rewrite look + fire payload toward target (server path). ]]

local SilentShot = {}

function SilentShot.aimUnitVector(cam, aimPoint)
    if not cam then
        return Vector3.new(0, 0, -1)
    end
    if aimPoint then
        local delta = aimPoint - cam.CFrame.Position
        if delta.Magnitude > 0.05 then
            return delta.Unit
        end
    end
    return cam.CFrame.LookVector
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

function SilentShot.buildLookAtTarget(template, cam, aimPoint)
    local lv = SilentShot.aimUnitVector(cam, aimPoint)
    local out = SilentShot.normalizeLook(template, cam)
    if type(template) == "table" then
        for k, v in pairs(template) do
            out[k] = v
        end
    end
    out.x = lv.X
    out.y = lv.Y
    out.z = lv.Z
    if out.lookX ~= nil or out.lookY ~= nil or out.lookZ ~= nil then
        out.lookX, out.lookY, out.lookZ = lv.X, lv.Y, lv.Z
    end
    if out.forward ~= nil then
        out.forward = lv
    end
    if out.direction ~= nil then
        out.direction = lv
    end
    if out.dir ~= nil then
        out.dir = lv
    end
    if out.aim ~= nil and typeof(out.aim) == "Vector3" then
        out.aim = lv
    end
    if out.look ~= nil and typeof(out.look) == "Vector3" then
        out.look = lv
    end
    if cam and out.cframe ~= nil and typeof(out.cframe) == "CFrame" then
        out.cframe = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + lv)
    end
    out.yaw = math.atan2(-lv.X, -lv.Z)
    out.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    return out
end

function SilentShot.clampShotResult(shotResult, cam, aimPoint)
    if type(shotResult) ~= "table" or not cam or not aimPoint then
        return
    end
    local lv = SilentShot.aimUnitVector(cam, aimPoint)
    shotResult.direction = lv
    shotResult.dir = lv
    if shotResult.origin == nil then
        shotResult.origin = cam.CFrame.Position
    end
end

function SilentShot.alignPayloadToAim(payload, cam, aimPoint)
    if type(payload) ~= "table" or not cam or not aimPoint then
        return payload
    end
    local lv = SilentShot.aimUnitVector(cam, aimPoint)
    local origin = cam.CFrame.Position
    payload.direction = lv
    payload.dir = lv
    if typeof(payload.origin) ~= "Vector3" then
        payload.origin = origin
    end
    if payload.x ~= nil then
        payload.x, payload.y, payload.z = lv.X, lv.Y, lv.Z
    end
    if payload.lookX ~= nil then
        payload.lookX, payload.lookY, payload.lookZ = lv.X, lv.Y, lv.Z
    end
    if typeof(payload.look) == "Vector3" then
        payload.look = lv
    end
    if typeof(payload.forward) == "Vector3" then
        payload.forward = lv
    end
    return payload
end

return SilentShot