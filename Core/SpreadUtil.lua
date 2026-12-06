local SpreadUtil = {}

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.cloneTable(t)
    if type(t) ~= "table" then
        return {}
    end
    if table.clone then
        return table.clone(t)
    end
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

function SpreadUtil.zeroWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    weaponState.bloom = 0
    if weaponState.shotInBurst ~= nil then
        weaponState.shotInBurst = 0
    end
    if weaponState.shotIndex ~= nil and weaponState.localSeq ~= nil then
        -- keep seq; only accuracy state cleared
    end
    if type(weaponState.stability) == "table" then
        for k, v in pairs(weaponState.stability) do
            if type(v) == "number" then
                weaponState.stability[k] = 0
            end
        end
    elseif type(weaponState.stability) == "number" then
        weaponState.stability = 0
    end
end

function SpreadUtil.zeroShotResult(shotResult)
    if type(shotResult) ~= "table" then
        return
    end
    shotResult.bloom = 0
    if type(shotResult.stability) == "number" then
        shotResult.stability = 0
    elseif type(shotResult.stability) == "table" then
        for k, v in pairs(shotResult.stability) do
            if type(v) == "number" then
                shotResult.stability[k] = 0
            end
        end
    end
    if type(shotResult.after) == "table" then
        SpreadUtil.zeroWeaponState(shotResult.after)
    end
end

function SpreadUtil.zeroLook(look)
    if type(look) ~= "table" then
        return look
    end
    local out = SpreadUtil.cloneTable(look)
    for _, key in ipairs({
        "bloom",
        "spread",
        "inaccuracy",
        "dispersion",
        "accuracyPenalty",
        "movePenalty",
        "movementPenalty",
    }) do
        if type(out[key]) == "number" then
            out[key] = 0
        end
    end
    if typeof(out.velocity) == "Vector3" then
        out.velocity = Vector3.zero
    end
    if typeof(out.vel) == "Vector3" then
        out.vel = Vector3.zero
    end
    if out.moving ~= nil then
        out.moving = false
    end
    if out.isMoving ~= nil then
        out.isMoving = false
    end
    if type(out.speed) == "number" then
        out.speed = 0
    end
    if type(out.moveSpeed) == "number" then
        out.moveSpeed = 0
    end
    return out
end

function SpreadUtil.alignLookToCamera(look, cam)
    if not cam then
        return look
    end
    local lv = cam.CFrame.LookVector
    local out = SpreadUtil.zeroLook(look)
    if type(out) ~= "table" then
        out = {}
    end
    out.x = lv.X
    out.y = lv.Y
    out.z = lv.Z
    if out.lookX ~= nil then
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
    out.yaw = math.atan2(-lv.X, -lv.Z)
    out.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    return out
end

function SpreadUtil.freezeMovement(fn)
    local Players = game:GetService("Players")
    local char = Players.LocalPlayer and Players.LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local savedVel, savedWalk, savedJump
    if root then
        savedVel = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.zero
    end
    if hum then
        savedWalk = hum.WalkSpeed
        savedJump = hum.JumpPower
        hum.WalkSpeed = 0
    end
    local ok, result = pcall(fn)
    if root and savedVel then
        root.AssemblyLinearVelocity = savedVel
    end
    if hum and savedWalk then
        hum.WalkSpeed = savedWalk
        if savedJump then
            hum.JumpPower = savedJump
        end
    end
    if ok then
        return result
    end
    return nil
end

function SpreadUtil.patchFirePayload(payload)
    if type(payload) ~= "table" then
        return payload
    end
    local out = SpreadUtil.cloneTable(payload)
    for _, key in ipairs({ "bloom", "spread", "inaccuracy", "dispersion" }) do
        if type(out[key]) == "number" then
            out[key] = 0
        end
    end
    if type(out.stability) == "number" then
        out.stability = 0
    end
    return out
end

return SpreadUtil