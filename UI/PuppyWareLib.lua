--[[ PuppyWare-style UI library (audit fork — API compatible with provided PuppyWare snippet). ]]

local tws = game:GetService("TweenService")
local uis = game:GetService("UserInputService")
local cre = game:GetService("CoreGui")

local library = {
    Renders = {},
    Connections = {},
    Folder = "PuppyWare",
    Assets = "Assets",
    Configs = "Configs",
}
local utility = {}

local pages = {}
local sections = {}

library.__index = library
pages.__index = pages
sections.__index = sections

function utility:RenderObject(renderType, props, hidden)
    local inst = Instance.new(renderType)
    if type(props) == "table" then
        for k, v in pairs(props) do
            if k ~= "RenderTime" then
                inst[k] = v
            end
        end
    end
    library.Renders[#library.Renders + 1] = { inst, props, hidden, props and props.RenderTime }
    return inst
end

function utility:CreateConnection(signal, fn)
    local conn = signal:Connect(fn)
    library.Connections[#library.Connections + 1] = conn
    return conn
end

function utility:MouseLocation()
    return uis:GetMouseLocation()
end

function library:CreateWindow(_props)
    local Window = {
        Pages = {},
        Accent = Color3.fromRGB(255, 120, 30),
        Enabled = true,
        Key = Enum.KeyCode.Z,
    }

    local ScreenGui = utility:RenderObject("ScreenGui", {
        DisplayOrder = 9999,
        Enabled = true,
        IgnoreGuiInset = true,
        Parent = cre,
        ResetOnSpawn = false,
        ZIndexBehavior = "Global",
    })
    local Main = utility:RenderObject("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.fromRGB(25, 25, 25),
        BorderColor3 = Color3.fromRGB(12, 12, 12),
        BorderMode = "Inset",
        BorderSizePixel = 1,
        Parent = ScreenGui,
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 660, 0, 560),
    })
    utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(40, 40, 40),
        BorderSizePixel = 0,
        Parent = Main,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
    })
    local Inner = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(12, 12, 12),
        BorderColor3 = Color3.fromRGB(60, 60, 60),
        BorderMode = "Inset",
        BorderSizePixel = 1,
        Parent = Main,
        Position = UDim2.new(0, 3, 0, 3),
        Size = UDim2.new(1, -6, 1, -6),
    })
    local Tabs = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(12, 12, 12),
        BorderSizePixel = 0,
        Parent = Inner,
        Position = UDim2.new(0, 0, 0, 4),
        Size = UDim2.new(0, 74, 1, -4),
    })
    local PagesFrame = utility:RenderObject("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BorderSizePixel = 0,
        Parent = Inner,
        Position = UDim2.new(1, 0, 0, 4),
        Size = UDim2.new(1, -73, 1, -4),
    })
    utility:RenderObject("UIListLayout", {
        Padding = UDim.new(0, 4),
        Parent = Tabs,
        FillDirection = "Vertical",
    })
    utility:RenderObject("UIPadding", { Parent = Tabs, PaddingTop = UDim.new(0, 9) })
    local PagesBorder = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(45, 45, 45),
        BorderSizePixel = 0,
        Parent = PagesFrame,
        Position = UDim2.new(0, 1, 0, 0),
        Size = UDim2.new(1, -1, 1, 0),
    })
    local PagesInner = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(20, 20, 20),
        BorderSizePixel = 0,
        Parent = PagesBorder,
        Position = UDim2.new(0, 1, 0, 0),
        Size = UDim2.new(1, -1, 1, 0),
    })
    local PagesHolder = utility:RenderObject("Folder", { Parent = PagesInner })
    utility:RenderObject("ImageLabel", {
        BackgroundTransparency = 1,
        Parent = PagesInner,
        Size = UDim2.new(1, 0, 1, 0),
        Image = "rbxassetid://8547666218",
        ImageColor3 = Color3.fromRGB(12, 12, 12),
        ScaleType = "Tile",
        TileSize = UDim2.new(0, 8, 0, 8),
    })

    Window._screenGui = ScreenGui
    Window.TabsHolder = Tabs
    Window.PagesHolder = PagesHolder

    function Window:SetPage(Page)
        for _, page in ipairs(Window.Pages) do
            if page.Open and page ~= Page then
                page:Set(false)
            end
        end
    end

    function Window:Fade(state)
        for _, render in ipairs(library.Renders) do
            if not render[3] and render[1].Parent then
                local inst, props = render[1], render[2] or {}
                local ti = TweenInfo.new(render[4] or 0.25, Enum.EasingStyle.Linear)
                if inst:IsA("Frame") and (props.BackgroundTransparency or 0) ~= 1 then
                    tws:Create(inst, ti, { BackgroundTransparency = state and (props.BackgroundTransparency or 0) or 1 }):Play()
                elseif inst:IsA("TextLabel") then
                    tws:Create(inst, ti, { TextTransparency = state and 0 or 1 }):Play()
                end
            end
        end
    end

    function Window:Unload()
        if Window._beforeUnload then
            pcall(Window._beforeUnload)
        end
        ScreenGui:Destroy()
        for _, c in ipairs(library.Connections) do
            pcall(function()
                c:Disconnect()
            end)
        end
        table.clear(library.Connections)
    end

    utility:CreateConnection(uis.InputBegan, function(input)
        if input.KeyCode == Window.Key then
            Window.Enabled = not Window.Enabled
            Window:Fade(Window.Enabled)
        elseif input.KeyCode == Enum.KeyCode.X then
            Window:Unload()
        end
    end)

    return setmetatable(Window, library)
end

function library:CreatePage(props)
    props = props or {}
    local Page = {
        Image = props.Image or props.icon or props.Icon,
        Size = props.Size or UDim2.new(0, 50, 0, 50),
        Open = false,
        Window = self,
    }

    local Tab = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = Page.Window.TabsHolder,
        Size = UDim2.new(1, 0, 0, 72),
    })
    local TabBorder = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        Parent = Tab,
        Size = UDim2.new(1, 0, 1, 0),
        Visible = false,
        ZIndex = 2,
    })
    local TabImage = utility:RenderObject("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Parent = Tab,
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = Page.Size,
        ZIndex = 2,
        Image = Page.Image,
        ImageColor3 = Color3.fromRGB(100, 100, 100),
    })
    local TabBtn = utility:RenderObject("TextButton", {
        BackgroundTransparency = 1,
        Parent = Tab,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "",
    })

    local PageFrame = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = Page.Window.PagesHolder,
        Position = UDim2.new(0, 20, 0, 20),
        Size = UDim2.new(1, -40, 1, -40),
        Visible = false,
    })
    local Left = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = PageFrame,
        Size = UDim2.new(0.5, -10, 1, 0),
    })
    local Right = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = PageFrame,
        Position = UDim2.new(0.5, 10, 0, 0),
        Size = UDim2.new(0.5, -10, 1, 0),
    })
    utility:RenderObject("UIListLayout", { Padding = UDim.new(0, 18), Parent = Left, FillDirection = "Vertical" })
    utility:RenderObject("UIListLayout", { Padding = UDim.new(0, 18), Parent = Right, FillDirection = "Vertical" })

    Page.Page = PageFrame
    Page.Left = Left
    Page.Right = Right

    function Page:Set(state)
        Page.Open = state
        PageFrame.Visible = state
        TabBorder.Visible = state
        TabImage.ImageColor3 = state and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(90, 90, 90)
        if state then
            Page.Window:SetPage(Page)
        end
    end

    utility:CreateConnection(TabBtn.MouseButton1Click, function()
        if not Page.Open then
            Page:Set(true)
        end
    end)

    if #Page.Window.Pages == 0 then
        Page:Set(true)
    end
    Page.Window.Pages[#Page.Window.Pages + 1] = Page
    return setmetatable(Page, pages)
end

function pages:CreateSection(props)
    props = props or {}
    local Section = {
        Name = props.Name or props.name or "Section",
        Size = props.Size or props.size or 150,
        Side = props.Side or props.side or "Left",
        Page = self,
        Window = self.Window,
        Content = {},
        Holder = nil,
        Extra = nil,
    }

    local Holder = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(40, 40, 40),
        BorderColor3 = Color3.fromRGB(12, 12, 12),
        BorderMode = "Inset",
        BorderSizePixel = 1,
        Parent = Section.Page[Section.Side],
        Size = UDim2.new(1, 0, 0, Section.Size),
        ZIndex = 2,
    })
    local Frame = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(23, 23, 23),
        BorderSizePixel = 0,
        Parent = Holder,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 2,
    })
    utility:RenderObject("TextLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundTransparency = 1,
        Parent = Holder,
        Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -26, 0, 15),
        ZIndex = 5,
        Font = Enum.Font.Code,
        RichText = true,
        Text = "<b>" .. Section.Name .. "</b>",
        TextColor3 = Color3.fromRGB(205, 205, 205),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local Scroll = utility:RenderObject("ScrollingFrame", {
        BackgroundTransparency = 1,
        Parent = Frame,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 4,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 5,
        ScrollBarImageColor3 = Color3.fromRGB(65, 65, 65),
        BorderSizePixel = 0,
    })
    utility:RenderObject("UIListLayout", { Parent = Scroll, FillDirection = "Vertical", HorizontalAlignment = Enum.HorizontalAlignment.Center })
    utility:RenderObject("UIPadding", { Parent = Scroll, PaddingTop = UDim.new(0, 15), PaddingBottom = UDim.new(0, 15) })

    Section.Holder = Scroll
    Section.Extra = Frame

    function Section:CloseContent()
        if Section.Content.Open then
            pcall(Section.Content.Close, Section.Content)
            Section.Content = {}
        end
    end

    return setmetatable(Section, sections)
end

function sections:CreateToggle(props)
    props = props or {}
    local Content = {
        Name = props.Name or props.name or "Toggle",
        State = props.State or props.state or props.Default or false,
        Callback = props.callback or props.Callback or function() end,
    }

    local Row = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = self.Holder,
        Size = UDim2.new(1, 0, 0, 18),
        ZIndex = 3,
    })
    local Outline = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(12, 12, 12),
        Parent = Row,
        Position = UDim2.new(0, 20, 0, 5),
        Size = UDim2.new(0, 8, 0, 8),
        ZIndex = 3,
    })
    local Inner = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(77, 77, 77),
        BorderSizePixel = 0,
        Parent = Outline,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 3,
    })
    utility:RenderObject("TextLabel", {
        BackgroundTransparency = 1,
        Parent = Row,
        Position = UDim2.new(0, 41, 0, 0),
        Size = UDim2.new(1, -41, 1, 0),
        ZIndex = 3,
        Font = Enum.Font.Code,
        Text = Content.Name,
        TextColor3 = Color3.fromRGB(205, 205, 205),
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local Btn = utility:RenderObject("TextButton", {
        BackgroundTransparency = 1,
        Parent = Row,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "",
    })

    Content.Window = self.Window

    function Content:Set(state)
        Content.State = state == true
        Inner.BackgroundColor3 = Content.State and Content.Window.Accent or Color3.fromRGB(77, 77, 77)
        Content.Callback(Content:Get())
    end
    function Content:Get()
        return Content.State
    end

    utility:CreateConnection(Btn.MouseButton1Click, function()
        Content:Set(not Content:Get())
    end)
    Content:Set(Content.State)
    return Content
end

function sections:CreateSlider(props)
    props = props or {}
    local Content = {
        Name = props.Name or props.name,
        State = props.State or props.state or props.Default or props.min or props.Min or 0,
        Min = props.Min or props.min or 0,
        Max = props.Max or props.max or 100,
        Ending = props.Ending or props.Suffix or props.suffix or "",
        Decimals = 1 / (props.Decimals or props.decimals or props.tick or props.Tick or 1),
        Callback = props.callback or props.Callback or function() end,
        Holding = false,
    }

    local h = Content.Name and 29 or 18
    local Row = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = self.Holder,
        Size = UDim2.new(1, 0, 0, h),
        ZIndex = 3,
    })
    if Content.Name then
        utility:RenderObject("TextLabel", {
            BackgroundTransparency = 1,
            Parent = Row,
            Position = UDim2.new(0, 41, 0, 4),
            Size = UDim2.new(1, -41, 0, 10),
            ZIndex = 3,
            Font = Enum.Font.Code,
            Text = Content.Name,
            TextColor3 = Color3.fromRGB(205, 205, 205),
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
        })
    end
    local TrackO = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(12, 12, 12),
        Parent = Row,
        Position = UDim2.new(0, 40, 0, Content.Name and 18 or 5),
        Size = UDim2.new(1, -99, 0, 7),
        ZIndex = 3,
    })
    local Track = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(71, 71, 71),
        BorderSizePixel = 0,
        Parent = TrackO,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 3,
    })
    local Fill = utility:RenderObject("Frame", {
        BackgroundColor3 = self.Window.Accent,
        BorderSizePixel = 0,
        Parent = Track,
        Size = UDim2.new(0, 0, 1, 0),
        ZIndex = 3,
    })
    local Btn = utility:RenderObject("TextButton", {
        BackgroundTransparency = 1,
        Parent = Row,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "",
    })

    function Content:Set(state)
        Content.State = math.clamp(math.round(state * Content.Decimals) / Content.Decimals, Content.Min, Content.Max)
        local alpha = (Content.State - Content.Min) / math.max(Content.Max - Content.Min, 1e-6)
        Fill.Size = UDim2.new(alpha, 0, 1, 0)
        Content.Callback(Content:Get())
    end
    function Content:Refresh()
        local mouse = utility:MouseLocation()
        local rel = math.clamp(mouse.X - Track.AbsolutePosition.X, 0, Track.AbsoluteSize.X)
        local alpha = rel / math.max(Track.AbsoluteSize.X, 1)
        Content:Set(Content.Min + (Content.Max - Content.Min) * alpha)
    end
    function Content:Get()
        return Content.State
    end

    utility:CreateConnection(Btn.MouseButton1Down, function()
        Content.Holding = true
        Content:Refresh()
    end)
    utility:CreateConnection(uis.InputChanged, function()
        if Content.Holding then
            Content:Refresh()
        end
    end)
    utility:CreateConnection(uis.InputEnded, function(input)
        if Content.Holding and input.UserInputType == Enum.UserInputType.MouseButton1 then
            Content.Holding = false
        end
    end)
    Content:Set(Content.State)
    return Content
end

function sections:CreateDropdown(props)
    props = props or {}
    local Content = {
        Name = props.Name or props.name or "Dropdown",
        State = props.State or props.state or props.Default or 1,
        Options = props.Options or props.options or props.list or { "A", "B" },
        Callback = props.callback or props.Callback or function() end,
        Content = { Open = false },
    }

    local Row = utility:RenderObject("Frame", {
        BackgroundTransparency = 1,
        Parent = self.Holder,
        Size = UDim2.new(1, 0, 0, 39),
        ZIndex = 3,
    })
    utility:RenderObject("TextLabel", {
        BackgroundTransparency = 1,
        Parent = Row,
        Position = UDim2.new(0, 41, 0, 4),
        Size = UDim2.new(1, -41, 0, 10),
        Font = Enum.Font.Code,
        Text = Content.Name,
        TextColor3 = Color3.fromRGB(205, 205, 205),
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local BoxO = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(12, 12, 12),
        Parent = Row,
        Position = UDim2.new(0, 40, 0, 15),
        Size = UDim2.new(1, -98, 0, 20),
        ZIndex = 3,
    })
    local Box = utility:RenderObject("Frame", {
        BackgroundColor3 = Color3.fromRGB(36, 36, 36),
        BorderSizePixel = 0,
        Parent = BoxO,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 3,
    })
    local Label = utility:RenderObject("TextLabel", {
        BackgroundTransparency = 1,
        Parent = Box,
        Position = UDim2.new(0, 8, 0, 0),
        Size = UDim2.new(1, -16, 1, 0),
        Font = Enum.Font.Code,
        Text = "",
        TextColor3 = Color3.fromRGB(155, 155, 155),
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    local Btn = utility:RenderObject("TextButton", {
        BackgroundTransparency = 1,
        Parent = Row,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "",
    })

    local section = self

    function Content:Set(state)
        Content.State = state
        Label.Text = tostring(Content.Options[Content.State] or Content.Options[1])
        Content.Callback(Content:Get())
    end
    function Content:Get()
        return Content.State
    end

    function Content:OpenMenu()
        section:CloseContent()
        local menu = utility:RenderObject("Frame", {
            BackgroundTransparency = 1,
            Parent = section.Extra,
            Position = UDim2.new(0, BoxO.AbsolutePosition.X - section.Extra.AbsolutePosition.X, 0, BoxO.AbsolutePosition.Y - section.Extra.AbsolutePosition.Y + 22),
            Size = UDim2.new(0, BoxO.AbsoluteSize.X, 0, 18 * #Content.Options + 2),
            ZIndex = 8,
        })
        local inner = utility:RenderObject("Frame", {
            BackgroundColor3 = Color3.fromRGB(35, 35, 35),
            Parent = menu,
            Position = UDim2.new(0, 1, 0, 1),
            Size = UDim2.new(1, -2, 1, -2),
            ZIndex = 8,
        })
        for i, opt in ipairs(Content.Options) do
            local optBtn = utility:RenderObject("TextButton", {
                BackgroundColor3 = Color3.fromRGB(35, 35, 35),
                BorderSizePixel = 0,
                Parent = inner,
                Position = UDim2.new(0, 0, 0, 18 * (i - 1)),
                Size = UDim2.new(1, 0, 1 / #Content.Options, 0),
                Text = tostring(opt),
                Font = Enum.Font.Code,
                TextSize = 9,
                TextColor3 = i == Content.State and section.Window.Accent or Color3.fromRGB(205, 205, 205),
                ZIndex = 8,
            })
            utility:CreateConnection(optBtn.MouseButton1Click, function()
                Content:Set(i)
                Content.Content:Close()
            end)
        end
        function Content.Content:Close()
            Content.Content.Open = false
            menu:Destroy()
            section.Content = {}
        end
        Content.Content.Open = true
        section.Content = Content.Content
        task.defer(function()
            utility:CreateConnection(uis.InputBegan, function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 and Content.Content.Open then
                    local m = utility:MouseLocation()
                    local p, s = menu.AbsolutePosition, menu.AbsoluteSize
                    if not (m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y) then
                        Content.Content:Close()
                    end
                end
            end)
        end)
    end

    utility:CreateConnection(Btn.MouseButton1Click, function()
        if Content.Content.Open then
            Content.Content:Close()
        else
            Content:OpenMenu()
        end
    end)
    Content:Set(Content.State)
    return Content
end

function sections:CreateButton(props)
    props = props or {}
    local Content = {
        Name = props.Name or props.name or "Button",
        Callback = props.callback or props.Callback or props.Func or function() end,
    }
    local Btn = utility:RenderObject("TextButton", {
        BackgroundColor3 = Color3.fromRGB(36, 36, 36),
        Parent = self.Holder,
        Position = UDim2.new(0, 40, 0, 0),
        Size = UDim2.new(1, -80, 0, 22),
        Font = Enum.Font.Code,
        Text = Content.Name,
        TextColor3 = Color3.fromRGB(205, 205, 205),
        TextSize = 10,
        ZIndex = 3,
    })
    utility:CreateConnection(Btn.MouseButton1Click, function()
        Content.Callback()
    end)
    return Content
end

return library