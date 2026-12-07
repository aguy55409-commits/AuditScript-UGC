local Watermark = {}
Watermark.__index = Watermark

function Watermark.new(app)
    return setmetatable({ app = app, _gui = nil }, Watermark)
end

function Watermark:_cfg()
    return self.app.config.ui
end

function Watermark:_ensureGui()
    if self._gui and self._gui.Parent then
        return self._gui
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "AuditWatermark"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function()
        gui.Parent = self.app.services.Players.LocalPlayer:WaitForChild("PlayerGui")
    end)
    if not gui.Parent then
        gui.Parent = gethui and gethui() or game:GetService("CoreGui")
    end
    local frame = Instance.new("TextLabel")
    frame.Name = "Label"
    frame.BackgroundTransparency = 0.35
    frame.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
    frame.BorderSizePixel = 0
    frame.Font = Enum.Font.GothamMedium
    frame.TextSize = 13
    frame.TextColor3 = Color3.fromRGB(200, 230, 255)
    frame.TextXAlignment = Enum.TextXAlignment.Left
    frame.AutomaticSize = Enum.AutomaticSize.X
    frame.Size = UDim2.new(0, 0, 0, 22)
    frame.Position = UDim2.new(0, 10, 0, 10)
    frame.Parent = gui
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)
    pad.Parent = frame
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame
    self._gui = gui
    self._label = frame
    return gui
end

function Watermark:start()
    self:stop()
    local cfg = self:_cfg()
    if not cfg or not cfg.watermark then
        return
    end
    self:_ensureGui()
    if self._label then
        self._label.Text = string.format(
            "  Audit · %s  |  %s  ",
            tostring(getgenv().AUDIT_VERSION or "?"),
            self.app.config.place and self.app.config.place.gameName or "UGC"
        )
        self._label.Visible = true
    end
end

function Watermark:stop()
    if self._gui then
        pcall(function()
            self._gui:Destroy()
        end)
        self._gui = nil
        self._label = nil
    end
end

return Watermark