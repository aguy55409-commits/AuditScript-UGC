local SpreadUtil = {}

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.zeroWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    weaponState.bloom = 0
    if weaponState.recoil ~= nil then
        weaponState.recoil = 0
    end
    if weaponState.spread ~= nil then
        weaponState.spread = 0
    end
    if weaponState.inaccuracy ~= nil then
        weaponState.inaccuracy = 0
    end
    if weaponState.aimPenalty ~= nil then
        weaponState.aimPenalty = 0
    end
    if weaponState.movePenalty ~= nil then
        weaponState.movePenalty = 0
    end
    if weaponState.jumpPenalty ~= nil then
        weaponState.jumpPenalty = 0
    end
end

return SpreadUtil