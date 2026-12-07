--[[ Pace outbound Fire payloads for server ShotValidation (rate + seq + shotTime). ]]

local FirePacing = {
    _lastOutboundShotTime = nil,
}

local RATE_TOLERANCE = 0.9
local MAX_LEAD = 0.1
local MAX_AGE = 1

function FirePacing.reset()
    FirePacing._lastOutboundShotTime = nil
end

function FirePacing.minShotGap(ws, aiming)
    local audit = getgenv().BetaAudit
    local we = audit and audit.weaponEquip
    if not we or not we.equippedWeaponConfig then
        return 0.1
    end
    local cfg = we.equippedWeaponConfig(ws)
    if type(cfg) ~= "table" then
        return 0.1
    end
    local fireRate = cfg.fireRate
    if aiming == true and type(cfg.ads) == "table" and type(cfg.ads.fireRate) == "number" then
        fireRate = cfg.ads.fireRate
    end
    if type(fireRate) ~= "number" or fireRate <= 0 then
        return 0.1
    end
    return (1 / fireRate) * RATE_TOLERANCE
end

function FirePacing.serverNow()
    return workspace:GetServerTimeNow()
end

function FirePacing.alignOutboundPayload(payload, ws)
    if type(payload) ~= "table" or type(ws) ~= "table" then
        return payload
    end
    if payload._auditPaced == true then
        return payload
    end
    local now = FirePacing.serverNow()
    local aiming = payload.aiming == true
    local gap = FirePacing.minShotGap(ws, aiming)
    local last = FirePacing._lastOutboundShotTime
    if type(last) ~= "number" then
        last = ws.lastShotTime
    end
    if type(last) ~= "number" or last ~= last then
        last = now - gap
    end
    local shotTime = payload.shotTime
    if type(shotTime) ~= "number" or shotTime ~= shotTime then
        shotTime = now
    end
    local minTime = last + gap
    if shotTime >= minTime - 0.001 then
        FirePacing._lastOutboundShotTime = math.max(last, shotTime)
        payload._auditPaced = true
        return payload
    end
    local paced = math.max(shotTime, minTime)
    paced = math.max(paced, now - MAX_AGE)
    paced = math.min(paced, now + MAX_LEAD)
    payload.shotTime = paced
    payload._auditPaced = true
    FirePacing._lastOutboundShotTime = paced
    return payload
end

function FirePacing.readyToEmit(ws, aiming)
    local now = FirePacing.serverNow()
    local gap = FirePacing.minShotGap(ws, aiming)
    local last = FirePacing._lastOutboundShotTime
    if type(last) ~= "number" then
        last = ws and ws.lastShotTime
    end
    if type(last) ~= "number" or last ~= last then
        return true
    end
    return now >= last + gap * 0.98
end

return FirePacing