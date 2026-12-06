local SpreadUtil = {}

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

--- Only touch bloom; zeroing other weapon fields broke game spread math (nil divisors).
function SpreadUtil.zeroWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    weaponState.bloom = 0
end

return SpreadUtil