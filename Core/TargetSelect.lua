local TargetSelect = {}

local function applyPrediction(app, part, origin, opts, cfg)
    if not part then
        return nil
    end
    local pos = part.Position
    local useLead = opts.predictLeadMs
    if useLead == nil and cfg then
        useLead = cfg.predictionLead and cfg.predictionMs or 0
    end
    if not useLead or useLead <= 0 then
        return pos
    end
    local pred = app.aimPredict
    if pred and pred.leadPosition then
        return pred.leadPosition(part, origin, useLead, cfg and cfg.predictionBulletSpeed) or pos
    end
    return pos
end

local function scoreForPriority(priority, ang, dist, health)
    if priority == "distance" then
        return dist
    end
    if priority == "health" then
        return health
    end
    return ang
end

local function partForName(character, name)
    if not character then
        return nil
    end
    if name == "Head" then
        return character:FindFirstChild("Head")
    end
    if name == "Torso" or name == "UpperTorso" then
        return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    end
    return character:FindFirstChild("HumanoidRootPart")
end

function TargetSelect.isLiving(character)
    if not character then
        return false
    end
    local hum = character:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return false
    end
    local ok, state = pcall(function()
        return hum:GetState()
    end)
    if ok and state == Enum.HumanoidStateType.Dead then
        return false
    end
    return true
end

function TargetSelect.canSee(app, lp, targetChar, aimPart, visibleOnly, useCameraRay)
    if not visibleOnly then
        return true
    end
    local vis = app.visibility
    if useCameraRay and vis and vis.canSeePartFromCamera and aimPart then
        return vis.canSeePartFromCamera(lp.Character, targetChar, aimPart)
    end
    if vis and vis.canSeeCharacterPart and aimPart then
        return vis.canSeeCharacterPart(lp.Character, targetChar, aimPart)
    end
    if vis and vis.canSeeCharacter then
        return vis.canSeeCharacter(lp.Character, targetChar)
    end
    return false
end

function TargetSelect.pickBest(app, opts)
    opts = opts or {}
    local cfg = app.config and app.config.aim
    if not cfg then
        return nil, nil, nil
    end
    local fovDeg = opts.fovDeg or cfg.silentAimFov or cfg.aimbotFov or 90
    local visibleOnly = opts.visibleOnly
    if visibleOnly == nil then
        visibleOnly = cfg.silentVisibleOnly == true or cfg.aimVisibleOnly == true
    end
    local useCameraRay = opts.useCameraRay == true
    local aimPartName = opts.aimPart or cfg.aimPart or "Head"
    local priority = opts.priority or cfg.targetPriority or "fov"
    local maxDistance = opts.maxDistance
    if type(maxDistance) ~= "number" or maxDistance <= 0 then
        maxDistance = nil
    end

    local lp = app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil, nil
    end

    local fovRad = math.rad(math.clamp(fovDeg, 1, 360))
    local bestPlr, bestPos, bestPart, bestScore = nil, nil, nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position

    for _, plr in ipairs(app.services.Players:GetPlayers()) do
        if plr ~= lp and app.team:isEnemy(plr) and plr.Character and TargetSelect.isLiving(plr.Character) then
            local part = partForName(plr.Character, aimPartName)
            if part then
                local pos = part.Position
                if maxDistance then
                    local dist = (pos - origin).Magnitude
                    if dist > maxDistance then
                        continue
                    end
                end
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad then
                    if TargetSelect.canSee(app, lp, plr.Character, part, visibleOnly, useCameraRay) then
                        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                        local hp = hum and hum.Health or math.huge
                        local dist = (pos - origin).Magnitude
                        local score = scoreForPriority(priority, ang, dist, hp)
                        if score < bestScore then
                            bestScore = score
                            bestPlr = plr
                            bestPos = applyPrediction(app, part, origin, opts, cfg)
                            bestPart = part
                        end
                    end
                end
            end
        end
    end

    return bestPlr, bestPos, bestPart
end

return TargetSelect