--[[ Pick config + place profile module from game.PlaceId (authorized audit targets). ]]

local PlaceRouter = {}

local UGC_BETA = 126053292546368
local UGC_LIVE = 134649509355224

local ROUTES = {
    [UGC_LIVE] = {
        key = "ugc",
        label = "Ugc",
        profileModule = "Config/Profiles/Ugc.lua",
        configModule = "Config/Places/Ugc.lua",
    },
    [UGC_BETA] = {
        key = "ugc_beta",
        label = "Ugc beta",
        profileModule = "Config/Profiles/Ugc.lua",
        configModule = "Config/Places/UgcBeta.lua",
    },
}

local FALLBACK = {
    key = "generic",
    label = "Generic (unregistered place)",
    profileModule = "Config/Profiles/Generic.lua",
    configModule = "Config/Places/Generic.lua",
}

local function deepMerge(base, patch)
    if type(base) ~= "table" or type(patch) ~= "table" then
        return base
    end
    for k, v in pairs(patch) do
        if type(v) == "table" and type(base[k]) == "table" then
            deepMerge(base[k], v)
        else
            base[k] = v
        end
    end
    return base
end

function PlaceRouter.routes()
    return ROUTES
end

function PlaceRouter.resolve(placeId)
    local override = getgenv and getgenv().AUDIT_FORCE_ROUTE
    if type(override) == "table" and type(override.profileModule) == "string" then
        return override
    end
    if type(override) == "string" and ROUTES[placeId] and ROUTES[placeId].key == override then
        return ROUTES[placeId]
    end
    return ROUTES[placeId] or FALLBACK
end

function PlaceRouter.loadConfig(defaultConfig, route, import)
    local cfg = defaultConfig
    if route and route.configModule and import then
        local ok, patch = pcall(import, route.configModule)
        if ok and type(patch) == "table" then
            deepMerge(cfg, patch)
        end
    end
    if type(cfg.place) ~= "table" then
        cfg.place = {}
    end
    cfg.place.gameName = (route and route.label) or cfg.place.gameName or "Audit"
    cfg.place.profileKey = route and route.key
    cfg.place.activePlaceId = game.PlaceId
    return cfg
end

function PlaceRouter.register(placeId, route)
    if type(placeId) ~= "number" or type(route) ~= "table" then
        return false
    end
    if type(route.profileModule) ~= "string" then
        return false
    end
    ROUTES[placeId] = route
    return true
end

return PlaceRouter