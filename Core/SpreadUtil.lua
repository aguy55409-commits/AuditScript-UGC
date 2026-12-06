local SpreadUtil = {}

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.cameraLook(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return Vector3.new(0, 0, -1)
    end
    local lv = cam.CFrame.LookVector
    return lv.Magnitude > 0.001 and lv.Unit or Vector3.new(0, 0, -1)
end

function SpreadUtil.applyPreShot(weaponState, look)
    if not SpreadUtil.configOn() then
        return look
    end
    if type(weaponState) == "table" and weaponState.bloom ~= nil then
        weaponState.bloom = 0
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return look
    end
    local lv = SpreadUtil.cameraLook(cam)
  if type(look) ~= "table" then
        return {
            x = lv.X,
            y = lv.Y,
            z = lv.Z,
            lookX = lv.X,
            lookY = lv.Y,
            lookZ = lv.Z,
        }
    end
    local out
    if table.clone then
        out = table.clone(look)
    else
        out = {}
        for k, v in pairs(look) do
            out[k] = v
        end
    end
    out.x, out.y, out.z = lv.X, lv.Y, lv.Z
    if out.lookX ~= nil or out.lookY ~= nil or out.lookZ ~= nil then
        out.lookX, out.lookY, out.lookZ = lv.X, lv.Y, lv.Z
    end
    if typeof(out.forward) == "Vector3" then
        out.forward = lv
    end
    if typeof(out.direction) == "Vector3" then
        out.direction = lv
    end
    if typeof(out.dir) == "Vector3" then
        out.dir = lv
    end
    if out.yaw ~= nil then
        out.yaw = math.atan2(-lv.X, -lv.Z)
    end
    if out.pitch ~= nil then
        out.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    end
    return out
end

return SpreadUtil