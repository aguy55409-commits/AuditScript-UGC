local TeamUtil = {}

function TeamUtil.new(services, placeProfile, config)
    return setmetatable({
        services = services,
        placeProfile = placeProfile,
        config = config,
    }, { __index = TeamUtil })
end

function TeamUtil:isEnemy(other)
    local cfg = self.config.team
    if not cfg or not cfg.enabled then
        return true
    end
    local lp = self.services.Players.LocalPlayer
    if not lp or not other then
        return false
    end
    if cfg.ignoreTeammates and self.placeProfile.isEnemy then
        return self.placeProfile.isEnemy(lp, other)
    end
    return other ~= lp
end

function TeamUtil:colorFor(player)
    local vis = self.config.visual
    if not self:isEnemy(player) then
        return vis.teamColor
    end
    local lt = self.placeProfile.getTeam and self.placeProfile.getTeam(self.services.Players.LocalPlayer)
    local ot = self.placeProfile.getTeam and self.placeProfile.getTeam(player)
    if not lt or not ot then
        if self.config.team.treatNeutralAsEnemy then
            return vis.enemyColor
        end
        return vis.neutralColor
    end
    return lt == ot and vis.teamColor or vis.enemyColor
end

return TeamUtil