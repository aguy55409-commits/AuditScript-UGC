--[[ Pick config + place profile module from game.PlaceId (authorized audit targets). ]]

local PlaceRouter = {}

local UGC_PLACE = 126053292546368

local ROUTES = {
    [UGC_PLACE] = {
        key = "ugc",
        label = "Ugc beta",
        profileModule = "Config/Profiles/Ugc.lua",
        configModule = "Config/Places/Ugc.lua",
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
    if route and route.key == "ugc" then
        cfg.place.expectedPlaceId = UGC_PLACE
    end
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