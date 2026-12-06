local SkinChanger = {}
SkinChanger.__index = SkinChanger

function SkinChanger.new(app)
    return setmetatable({
        app = app,
        _conns = {},
        catalog = {},
    }, SkinChanger)
end

function SkinChanger:_rememberSkin(id, label)
    if id == nil or id == "" then
        return
    end
    local key = tostring(id)
    if not self.catalog[key] then
        self.catalog[key] = label or key
        self.app.report:add("Skin", "catalog +" .. key)
    end
end

function SkinChanger:_scanTable(t, depth)
    if depth > 4 or type(t) ~= "table" then
        return
    end
    local id = t.skinId or t.SkinId or t.id or t.Id or t.skin or t.Skin
    local name = t.name or t.Name or t.displayName or t.DisplayName
    if id ~= nil then
        self:_rememberSkin(id, name and tostring(name) or nil)
    end
    for _, v in pairs(t) do
        if type(v) == "table" then
            self:_scanTable(v, depth + 1)
        elseif type(v) == "string" or type(v) == "number" then
            -- nested arrays of ids handled by parent tables
        end
    end
end

function SkinChanger:_onSkinState(...)
    for i = 1, select("#", ...) do
        local arg = select(i, ...)
        if type(arg) == "table" then
            self:_scanTable(arg, 0)
        elseif type(arg) == "string" or type(arg) == "number" then
            self:_rememberSkin(arg, nil)
        end
    end
end

function SkinChanger:applyConfigured()
    local cfg = self.app.config.skinChanger
    if not cfg or not cfg.enabled then
        return false
    end
    local id = cfg.targetSkinId
    if id == nil or tostring(id) == "" then
        return false
    end
    local profile = self.app.placeProfile
    if not profile or not profile.equipSkin then
        return false
    end
    return profile.equipSkin(tostring(id))
end

function SkinChanger:start()
    self:stop()
    local RS = self.app.services.ReplicatedStorage
    local remotes = RS:FindFirstChild("Remotes")
    local skinState = remotes and remotes:FindFirstChild("SkinState")
    if skinState and skinState:IsA("RemoteEvent") then
        self._conns[#self._conns + 1] = skinState.OnClientEvent:Connect(function(...)
            self:_onSkinState(...)
        end)
    end
    local profile = self.app.placeProfile
    if profile.addNetEventListener then
        local skinNet = profile.netIds and profile.netIds.SkinAction
        local handle = profile.addNetEventListener(function(netId, ...)
            if skinNet and netId == skinNet then
                self:_onSkinState(...)
            end
        end)
        if handle then
            self._conns[#self._conns + 1] = handle
        end
    end
    if profile.requestSkinState then
        profile.requestSkinState()
    end
end

function SkinChanger:stop()
    for _, c in ipairs(self._conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    self._conns = {}
end

function SkinChanger:catalogList()
    local list = {}
    for id, name in pairs(self.catalog) do
        list[#list + 1] = { id = id, name = name }
    end
    table.sort(list, function(a, b)
        return a.id < b.id
    end)
    return list
end

return SkinChanger