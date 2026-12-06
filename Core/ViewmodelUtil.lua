local ViewmodelUtil = {}

local SKIP_MODEL = {
    bullethole = true,
    hithole = true,
    hitsparks = true,
    audiolistener = true,
}

local SKIP_PART = {
    bullethole = true,
    hitsparks = true,
    hitspark = true,
    hole = true,
    impact = true,
    decal = true,
}

function ViewmodelUtil.isViewmodelModel(inst)
    if not inst or not inst:IsA("Model") then
        return false
    end
    local n = string.lower(inst.Name)
    if SKIP_MODEL[n] then
        return false
    end
    if n == "abilityarms" then
        return true
    end
    if string.find(n, "viewmodel", 1, true) then
        return true
    end
    if string.find(n, "firstperson", 1, true) and inst.Parent == workspace.CurrentCamera then
        return true
    end
    return false
end

function ViewmodelUtil.isImpactPart(part)
    if not part or not part:IsA("BasePart") then
        return false
    end
    local n = string.lower(part.Name)
    if SKIP_PART[n] then
        return true
    end
    if string.find(n, "bullethole", 1, true) or string.find(n, "hitspark", 1, true) then
        return true
    end
    if part.Parent == workspace.CurrentCamera and not part:FindFirstAncestorOfClass("Model") then
        return true
    end
    return false
end

function ViewmodelUtil.viewmodelModels(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return {}
    end
    local out = {}
    for _, child in ipairs(cam:GetChildren()) do
        if ViewmodelUtil.isViewmodelModel(child) then
            out[#out + 1] = child
        end
    end
    return out
end

function ViewmodelUtil.weaponParts(cam)
    cam = cam or workspace.CurrentCamera
    local parts = {}
    local seen = {}
    for _, model in ipairs(ViewmodelUtil.viewmodelModels(cam)) do
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") and not ViewmodelUtil.isImpactPart(d) then
                if d.Name ~= "RootPart" or d.Transparency < 1 then
                    if not seen[d] then
                        seen[d] = true
                        parts[#parts + 1] = d
                    end
                end
            end
        end
    end
    return parts
end

function ViewmodelUtil.muzzlePosition(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return nil
    end
    local bestPos, bestDist = nil, math.huge
    for _, model in ipairs(ViewmodelUtil.viewmodelModels(cam)) do
        for _, name in ipairs({ "Muzzle", "Barrel", "MuzzleAttachment", "NeonFirstPerson_0_0" }) do
            local p = model:FindFirstChild(name, true)
            if p and p:IsA("BasePart") then
                return p.Position
            end
            if p and p:IsA("Attachment") then
                return p.WorldPosition
            end
        end
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") and not ViewmodelUtil.isImpactPart(d) then
                local dist = (d.Position - cam.CFrame.Position).Magnitude
                if dist < bestDist and dist < 6 then
                    bestDist = dist
                    bestPos = d.Position
                end
            end
        end
    end
    return bestPos or cam.CFrame.Position
end

return ViewmodelUtil