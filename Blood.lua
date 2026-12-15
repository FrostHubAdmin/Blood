local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()

-- language: Luau, file: Blood.lua, target: Roblox executor (Fluent UI)
-- Blood — Rosiege legit suite: aim v2, recoil, config, external ESP, sound ESP.
-- Fluent must be loaded before this file; vendor it inline for a self-contained build.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ============================================================
-- ANTI-ESP HIDDEN CONTAINER
-- ============================================================
local Hidden
do
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then
        Hidden = hui
    elseif syn and syn.protect_gui then
        Hidden = Instance.new("Folder")
        Hidden.Name = "\0"
        syn.protect_gui(Hidden)
        Hidden.Parent = CoreGui
    else
        Hidden = Instance.new("Folder")
        Hidden.Name = "\0"
        Hidden.Parent = CoreGui
    end
end

local HiddenESP = Instance.new("Folder")
HiddenESP.Name = "\0"
HiddenESP.Parent = Hidden

-- ============================================================
-- BLOOD THEME
-- ============================================================
local BloodTheme = {
    Accent        = Color3.fromRGB(150, 18, 24),
    AccentDark    = Color3.fromRGB(88, 10, 14),
    Button        = Color3.fromRGB(118, 14, 18),
    Slider        = Color3.fromRGB(168, 28, 32),
    Toggle        = Color3.fromRGB(156, 22, 26),
    Tab           = Color3.fromRGB(24, 7, 9),
    Selected      = Color3.fromRGB(108, 13, 17),
    Outline       = Color3.fromRGB(78, 9, 11),
}

local function applyBloodTheme()
    pcall(function() Fluent:SetTheme("Dark") end)
    for key, color in pairs(BloodTheme) do
        pcall(function() Fluent.Theme[key] = color end)
    end
end

-- ============================================================
-- CONFIG
-- ============================================================
local DefaultConfig = {
    AimEnabled = false, AimKey = Enum.KeyCode.E, AimMethod = "Hybrid",
    AimFOV = 55, AimFOVShape = "Circle", AimKeyMode = "Hold",
    AimSmooth = 0.88, AimMaxAngle = 2.0, AimJitter = 0.35,
    AimReactionMin = 110, AimReactionMax = 220, AimOvershoot = 0.15,
    AimBoneVariance = 0.35, AimHitChance = 92, AimSticky = true,
    AimSwitchHysteresis = 0.7, AimMaxDistance = 400,
    AimBone = "Head", AimWallCheck = true, AimTeamCheck = true,
    AimIgnoreFriends = true, AimPrediction = true, AimBulletSpeed = 0,
    AimUseRCS = true, AimRCSStrength = 0.65,
    SilentEnabled = false, SilentKey = Enum.KeyCode.Q, SilentFOV = 120,
    SilentHitChance = 100, SilentBone = "Head", SilentFirstPersonOnly = true,
    RecoilMultiplier = 1.0,
    EspEnabled = false, EspMode = "Drawing", -- "Drawing" | "Chams" | "Both"
    EspBox = true, EspName = true, EspHealth = true, EspDistance = true,
    EspChams = false, EspChamsColor = Color3.fromRGB(190, 22, 28),
    EspChamsTransparency = 0.55, EspTeamCheck = true,
    SoundEspEnabled = false, SoundEspMaxDist = 300,
    SoundEspVolume = 1.5, SoundEspPitch = 1.0,
    ThemeName = "Blood",
}
local Config = table.clone(DefaultConfig)

-- ============================================================
-- CONFIG SYSTEM
-- ============================================================
local ConfigFolder = "BloodConfigs"
local function ensureFolder()
    if makefolder and not isfolder(ConfigFolder) then makefolder(ConfigFolder) end
end

local function saveConfig(name)
    ensureFolder()
    local data = {}
    for k, v in pairs(Config) do
        if typeof(v) == "EnumItem" then
            data[k] = { __enum = true, name = v.Name, enumType = tostring(v.EnumType) }
        elseif typeof(v) == "Color3" then
            data[k] = { __color = true, r = v.R, g = v.G, b = v.B }
        else
            data[k] = v
        end
    end
    pcall(writefile, ConfigFolder .. "/" .. name .. ".json", HttpService:JSONEncode(data))
end

local function loadConfig(name)
    local path = ConfigFolder .. "/" .. name .. ".json"
    if not (isfile and isfile(path)) then return false end
    local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(decoded) ~= "table" then return false end
    for k, v in pairs(decoded) do
        if type(v) == "table" and v.__enum then
            local enumType = Enum[v.enumType]
            if enumType then Config[k] = enumType[v.name] end
        elseif type(v) == "table" and v.__color then
            Config[k] = Color3.new(v.r, v.g, v.b)
        else
            Config[k] = v
        end
    end
    return true
end

local function listConfigs()
    ensureFolder()
    local out = {}
    if listfiles then
        for _, f in ipairs(listfiles(ConfigFolder)) do
            local name = f:match("([^/\\]+)%.json$")
            if name then table.insert(out, name) end
        end
    end
    return out
end

pcall(function()
    if isfile and isfile(ConfigFolder .. "/autoload.json") then
        local data = HttpService:JSONDecode(readfile(ConfigFolder .. "/autoload.json"))
        if data and data.name then loadConfig(data.name) end
    end
end)

-- ============================================================
-- AIM V2 (condensed)
-- ============================================================
local Aim = { target=nil, acquire=0, reaction=0.15, phase={0,0,0},
    miss=Vector2.new(0,0), overshoot=0, overshootVel=0, subPixel=Vector2.new(0,0), toggled=false }

local function randPhase() return {math.random()*6.283, math.random()*6.283, math.random()*6.283} end
local function noise(t, ph)
    return math.sin(t*7.13+ph[1])*0.55 + math.sin(t*13.71+ph[2])*0.30 + math.sin(t*23.17+ph[3])*0.15
end

local function getAimPart(char)
    return char:FindFirstChild(Config.AimBone) or char:FindFirstChild("Head")
        or char:FindFirstChild("HumanoidRootPart")
end

local function isValid(p, char, part)
    if p == LocalPlayer or not char or not part then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if Config.AimTeamCheck and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team then return false end
    if Config.AimIgnoreFriends then
        local ok, f = pcall(function() return p:IsFriendsWith(LocalPlayer.UserId) end)
        if ok and f then return false end
    end
    return true
end

local function visible(char, part)
    if not Config.AimWallCheck then return true end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LocalPlayer.Character, char }
    return Workspace:Raycast(Camera.CFrame.Position, part.Position - Camera.CFrame.Position, params) == nil
end

local function selectTarget()
    local vp = Camera.ViewportSize
    local c = Vector2.new(vp.X*0.5, vp.Y*0.5)
    local best, bestScore, bestPart
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local part = char and getAimPart(char)
        if isValid(p, char, part) and visible(char, part) then
            local dist3 = (part.Position - Camera.CFrame.Position).Magnitude
            if dist3 <= Config.AimMaxDistance then
                local sp, on = Camera:WorldToViewportPoint(part.Position)
                if on then
                    local d = Config.AimFOVShape == "Square"
                        and math.max(math.abs(sp.X-c.X), math.abs(sp.Y-c.Y))
                        or (Vector2.new(sp.X, sp.Y)-c).Magnitude
                    if d <= Config.AimFOV then
                        local score = d
                        if Config.AimSticky and Aim.target == p then
                            score = score * Config.AimSwitchHysteresis
                        end
                        score = score + dist3 * 0.03
                        if not best or score < bestScore then best, bestScore, bestPart = p, score, part end
                    end
                end
            end
        end
    end
    return best, bestPart
end

local function predict(part)
    local pos = part.Position
    if not Config.AimPrediction then return pos end
    local vel = part.AssemblyLinearVelocity or Vector3.zero
    local ping = 0
    pcall(function() ping = LocalPlayer:GetNetworkPing() end)
    local travel = 0
    if Config.AimBulletSpeed and Config.AimBulletSpeed > 0 then
        travel = (pos - Camera.CFrame.Position).Magnitude / Config.AimBulletSpeed
    end
    return pos + vel * (ping + travel)
end

local function applyDelta(dx, dy, dt)
    local method = Config.AimMethod
    if method == "Hybrid" then
        local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
            or LocalPlayer.CameraMode == Enum.CameraMode.LockFirstPerson
        method = locked and "Mouse" or "Camera"
    end
    if method == "Mouse" and mousemoverel then
        Aim.subPixel = Aim.subPixel + Vector2.new(dx, dy) * Config.AimSensitivity
        local ix, iy = math.floor(Aim.subPixel.X+0.5), math.floor(Aim.subPixel.Y+0.5)
        if ix ~= 0 or iy ~= 0 then
            mousemoverel(ix, iy)
            Aim.subPixel = Aim.subPixel - Vector2.new(ix, iy)
        end
    else
        local vp = Camera.ViewportSize
        local deg = Camera.FieldOfView / math.max(1, vp.Y)
        Camera.CFrame = Camera.CFrame * CFrame.Angles(math.rad(-dy*deg), math.rad(-dx*deg), 0)
    end
end

local function updateAim(dt)
    local now = os.clock()
    local active = Config.AimKeyMode == "Toggle" and Aim.toggled or UserInputService:IsKeyDown(Config.AimKey)
    if not Config.AimEnabled or not active then Aim.target=nil; Aim.acquire=0; return end

    local target, part = selectTarget()
    if not target or not part then Aim.target=nil; Aim.acquire=0; return end

    if target ~= Aim.target then
        Aim.target = target
        Aim.acquire = now
        Aim.reaction = math.random(Config.AimReactionMin, Config.AimReactionMax) / 1000
        Aim.phase = randPhase()
        Aim.overshoot = 0; Aim.overshootVel = 0
        if math.random()*100 <= Config.AimHitChance then
            Aim.miss = Vector2.new(0,0)
        else
            local a = math.random()*6.283
            local mag = math.max(part.Size.Y, 1) * 4
            Aim.miss = Vector2.new(math.cos(a)*mag, math.sin(a)*mag)
        end
        return
    end
    if now - Aim.acquire < Aim.reaction then return end

    local aimPos = predict(part)
    if Config.AimBoneVariance > 0 then
        local s = part.Size
        aimPos = aimPos + Vector3.new(
            (math.random()-0.5)*Config.AimBoneVariance*s.X,
            (math.random()-0.5)*Config.AimBoneVariance*s.Y, 0)
    end

    local sp = Camera:WorldToViewportPoint(aimPos)
    local vp = Camera.ViewportSize
    local delta = (Vector2.new(sp.X, sp.Y) - Vector2.new(vp.X*0.5, vp.Y*0.5)) + Aim.miss

    local maxPixels = Config.AimMaxAngle * (vp.Y / 90)
    if delta.Magnitude > maxPixels then delta = delta.Unit * maxPixels end

    local rate = (1 - math.clamp(Config.AimSmooth, 0, 0.99)) * 18 + 0.8
    delta = delta * (1 - math.exp(-rate * dt))

    local jitterAmp = Config.AimJitter * (vp.Y / 90)
    local t = now
    delta = delta + Vector2.new(noise(t, Aim.phase), noise(t+17.3, Aim.phase)) * jitterAmp

    Aim.overshootVel = Aim.overshootVel - Aim.overshoot*60*dt
    Aim.overshootVel = Aim.overshootVel * math.exp(-14*dt)
    Aim.overshoot = Aim.overshoot + Aim.overshootVel*dt
    delta = delta + Vector2.new(Aim.overshoot, -Aim.overshoot*0.4)

    applyDelta(delta.X, delta.Y, dt)
end

-- ============================================================
-- RCS
-- ============================================================
local WeaponBase = setmetatable({}, { __mode = "k" })
local function applyRCS()
    if not Config.AimUseRCS then return end
    local mult = 1 - math.clamp(Config.AimRCSStrength, 0, 0.95)
    for _, v in next, getgc(true) do
        if typeof(v) == "table" and rawget(v, "FireRate") then
            local base = WeaponBase[v]
            if not base then
                base = { Recoil=v.Recoil, ViewKick=v.ViewKick, GunKick=v.GunKick, CameraKick=v.CameraKick }
                WeaponBase[v] = base
            end
            pcall(function()
                if setreadonly then setreadonly(v, false) end
                if base.Recoil then v.Recoil = base.Recoil*mult end
                if base.ViewKick then v.ViewKick = base.ViewKick*mult end
                if base.GunKick then v.GunKick = base.GunKick*mult end
                if base.CameraKick then v.CameraKick = base.CameraKick*mult end
                if setreadonly then setreadonly(v, true) end
            end)
        end
    end
end

-- ============================================================
-- SILENT AIM
-- ============================================================
local Silent = { target=nil, installed=false }
local function selectSilent()
    local vp = Camera.ViewportSize
    local c = Vector2.new(vp.X*0.5, vp.Y*0.5)
    local best, bestD, bestPart
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local part = char and (char:FindFirstChild(Config.SilentBone) or char:FindFirstChild("Head"))
        if isValid(p, char, part) then
            local sp, on = Camera:WorldToViewportPoint(part.Position)
            if on then
                local d = (Vector2.new(sp.X, sp.Y)-c).Magnitude
                if d <= Config.SilentFOV and (not bestD or d < bestD) then best, bestD, bestPart = p, d, part end
            end
        end
    end
    return best, bestPart
end

local function installSilent()
    if Silent.installed then return end
    Silent.installed = true
    local mt = getrawmetatable(game)
    local old = mt.__namecall
    setreadonly(mt, false)
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        local args = { ... }
        if not checkcaller() and Config.SilentEnabled and self == Workspace then
            local part = Silent.target
            if part and part.Parent and math.random()*100 <= Config.SilentHitChance then
                if method == "Raycast" and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                    local origin, dir = args[1], args[2]
                    args[2] = (part.Position - origin).Unit * math.max(dir.Magnitude, 1000)
                    return old(self, unpack(args))
                elseif (method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList")
                    and typeof(args[1]) == "Ray" then
                    local ray = args[1]
                    args[1] = Ray.new(ray.Origin, (part.Position - ray.Origin).Unit * 1000)
                    return old(self, unpack(args))
                end
            end
        end
        return old(self, ...)
    end)
    setreadonly(mt, true)
end

-- ============================================================
-- EXTERNAL ESP — Drawing API + externalized Highlight
-- ============================================================
local Drawing = Drawing or (getgenv and getgenv().Drawing)
local espCache = {}
local chamsCache = {}

local function destroyESP(p)
    local e = espCache[p]
    if e then
        for _, obj in pairs(e) do pcall(function() obj:Remove() end) end
        espCache[p] = nil
    end
    local h = chamsCache[p]
    if h then h:Destroy(); chamsCache[p] = nil end
end

local function makeChams(char, color, transparency)
    local h = Instance.new("Highlight")
    h.Name = "\0"
    h.Adornee = char
    h.FillColor = color
    h.FillTransparency = transparency
    h.OutlineTransparency = 1
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.Parent = HiddenESP          -- NOT the character
    return h
end

local function updateESP()
    if not Config.EspEnabled then
        for p in pairs(espCache) do destroyESP(p) end
        for p in pairs(chamsCache) do destroyESP(p) end
        return
    end

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local char = p.Character
            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart")
            local head = char:FindFirstChild("Head")
            local ok = hum and root and head and hum.Health > 0
            if ok and Config.EspTeamCheck and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team then
                ok = false
            end

            if not ok then
                destroyESP(p)
                continue
            end

            -- Chams: external Highlight, adornee = character, parent = hidden folder
            if Config.EspMode == "Chams" or Config.EspMode == "Both" then
                if not chamsCache[p] then
                    chamsCache[p] = makeChams(char, Config.EspChamsColor, Config.EspChamsTransparency)
                else
                    chamsCache[p].FillColor = Config.EspChamsColor
                    chamsCache[p].FillTransparency = Config.EspChamsTransparency
                end
            elseif chamsCache[p] then
                chamsCache[p]:Destroy(); chamsCache[p] = nil
            end

            -- Drawing overlay: zero DataModel instances
            if (Config.EspMode == "Drawing" or Config.EspMode == "Both") and Drawing then
                local e = espCache[p]
                if not e then
                    e = {
                        box   = Drawing.new("Square"),
                        name  = Drawing.new("Text"),
                        hp    = Drawing.new("Text"),
                        dist  = Drawing.new("Text"),
                    }
                    e.box.Thickness = 1.5
                    e.box.Filled = false
                    e.name.Size = 14
                    e.name.Center = true
                    e.name.Outline = true
                    e.hp.Size = 13
                    e.dist.Size = 12
                    espCache[p] = e
                end

                local headSP, headOn = Camera:WorldToViewportPoint(head.Position)
                local rootSP, rootOn = Camera:WorldToViewportPoint(root.Position)
                local feetSP = Camera:WorldToViewportPoint(root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y*0.5, 0))

                if headOn and rootOn then
                    local height = math.abs(feetSP.Y - headSP.Y)
                    local width = height * 0.45
                    local top = Vector2.new(headSP.X - width*0.5, headSP.Y)

                    e.box.Visible = Config.EspBox
                    e.box.Position = top
                    e.box.Size = Vector2.new(width, height)
                    e.box.Color = Config.EspChamsColor

                    e.name.Visible = Config.EspName
                    e.name.Position = Vector2.new(headSP.X, top.Y - 18)
                    e.name.Text = p.Name
                    e.name.Color = Color3.fromRGB(230, 230, 230)

                    e.hp.Visible = Config.EspHealth
                    e.hp.Position = Vector2.new(top.X - 38, top.Y + 4)
                    e.hp.Text = string.format("%d", math.floor(hum.Health))
                    e.hp.Color = Color3.fromRGB(220, 50, 50)

                    e.dist.Visible = Config.EspDistance
                    e.dist.Position = Vector2.new(top.X + width + 6, top.Y + 4)
                    e.dist.Text = string.format("%dm", math.floor((root.Position - Camera.CFrame.Position).Magnitude))
                    e.dist.Color = Color3.fromRGB(190, 190, 190)
                else
                    e.box.Visible = false
                    e.name.Visible = false
                    e.hp.Visible = false
                    e.dist.Visible = false
                end
            elseif espCache[p] then
                for _, obj in pairs(espCache[p]) do pcall(function() obj:Remove() end) end
                espCache[p] = nil
            end
        end
    end
end

-- ============================================================
-- SOUND ESP
-- ============================================================
local soundMarkers = {}
local soundConns = {}

local function makeSoundMarker(char)
    local head = char:FindFirstChild("Head")
    if not head then return end
    local bb = Instance.new("BillboardGui")
    bb.Name = "\0"
    bb.Size = UDim2.new(0, 40, 0, 40)
    bb.StudsOffset = Vector3.new(0, 4, 0)
    bb.AlwaysOnTop = true
    bb.Adornee = head
    bb.Parent = HiddenESP          -- NOT the character
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1,0,1,0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = Color3.fromRGB(255, 210, 90)
    lbl.TextStrokeTransparency = 0.3
    lbl.Font = Enum.Font.SourceSansBold
    lbl.TextSize = 16
    lbl.Text = "♪"
    lbl.Parent = bb
    return bb
end

local function hookSound(sound, player)
    if soundConns[sound] then return end
    soundConns[sound] = sound.Played:Connect(function()
        if not Config.SoundEspEnabled then return end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return end
        if (root.Position - Camera.CFrame.Position).Magnitude > Config.SoundEspMaxDist then return end
        local copy = Instance.new("Sound")
        copy.SoundId = sound.SoundId
        copy.Volume = Config.SoundEspVolume
        copy.PlaybackSpeed = Config.SoundEspPitch
        copy.Parent = SoundService
        copy:Play()
        task.delay(2, function() if copy then copy:Destroy() end end)
        if not soundMarkers[player] then soundMarkers[player] = makeSoundMarker(char) end
    end)
end

local function scanSounds()
    if not Config.SoundEspEnabled then
        for _, c in pairs(soundConns) do pcall(function() c:Disconnect() end) end
        soundConns = {}
        for p, m in pairs(soundMarkers) do m:Destroy(); soundMarkers[p] = nil end
        return
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            for _, d in ipairs(p.Character:GetDescendants()) do
                if d:IsA("Sound") then hookSound(d, p) end
            end
        end
    end
end

-- ============================================================
-- LOOPS
-- ============================================================
RunService.RenderStepped:Connect(function(dt)
    updateAim(dt)
    updateESP()
    if Config.SilentEnabled then
        local _, part = selectSilent()
        Silent.target = part
    else
        Silent.target = nil
    end
end)

task.spawn(function()
    while task.wait(0.25) do applyRCS() end
end)

task.spawn(function()
    while task.wait(1.0) do scanSounds() end
end)

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if Config.AimKeyMode == "Toggle" and input.KeyCode == Config.AimKey then
        Aim.toggled = not Aim.toggled
    end
end)

installSilent()

-- ============================================================
-- FLUENT UI
-- ============================================================
applyBloodTheme()

local Window = Fluent:CreateWindow({
    Title = "Blood",
    SubTitle = "rosiege",
    TabWidth = 160,
    Size = UDim2.fromOffset(580, 460),
    Acrylic = false,                -- blur is a detection vector; off by default
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl,
})

-- Protect the Fluent ScreenGui: move it out of CoreGui into gethui
task.defer(function()
    task.wait(0.1)
    for _, d in ipairs(CoreGui:GetDescendants()) do
        if d:IsA("ScreenGui") and d.Name:lower():find("fluent") then
            pcall(function() d.Parent = Hidden end)
        end
    end
end)

local Tabs = {
    Aim = Window:AddTab({ Title = "Aim", Icon = "crosshair" }),
    ESP = Window:AddTab({ Title = "ESP", Icon = "eye" }),
    Config = Window:AddTab({ Title = "Config", Icon = "settings" }),
    Theme = Window:AddTab({ Title = "Theme", Icon = "palette" }),
}

-- AIM TAB
Tabs.Aim:AddSection("Target")
Tabs.Aim:AddToggle("AimEnabled", { Title="Enable Aimbot", Default=Config.AimEnabled, Callback=function(v) Config.AimEnabled=v end })
Tabs.Aim:AddKeybind("AimKey", { Title="Aim Key", Default=Config.AimKey, Callback=function(v) Config.AimKey=v end })
Tabs.Aim:AddDropdown("AimMethod", { Title="Method", Values={"Hybrid","Mouse","Camera"}, Default=Config.AimMethod, Callback=function(v) Config.AimMethod=v end })
Tabs.Aim:AddSlider("AimFOV", { Title="FOV", Default=Config.AimFOV, Min=10, Max=300, Rounding=0, Callback=function(v) Config.AimFOV=v end })
Tabs.Aim:AddDropdown("AimFOVShape", { Title="FOV Shape", Values={"Circle","Square"}, Default=Config.AimFOVShape, Callback=function(v) Config.AimFOVShape=v end })
Tabs.Aim:AddDropdown("AimBone", { Title="Bone", Values={"Head","UpperTorso","Torso","HumanoidRootPart"}, Default=Config.AimBone, Callback=function(v) Config.AimBone=v end })
Tabs.Aim:AddToggle("AimSticky", { Title="Sticky Target", Default=Config.AimSticky, Callback=function(v) Config.AimSticky=v end })
Tabs.Aim:AddSlider("AimSwitchHysteresis", { Title="Switch Hysteresis", Default=Config.AimSwitchHysteresis, Min=0.3, Max=1.0, Rounding=2, Callback=function(v) Config.AimSwitchHysteresis=v end })
Tabs.Aim:AddSlider("AimMaxDistance", { Title="Max Distance", Default=Config.AimMaxDistance, Min=50, Max=1000, Rounding=0, Callback=function(v) Config.AimMaxDistance=v end })
Tabs.Aim:AddToggle("AimWallCheck", { Title="Wall Check", Default=Config.AimWallCheck, Callback=function(v) Config.AimWallCheck=v end })
Tabs.Aim:AddToggle("AimTeamCheck", { Title="Team Check", Default=Config.AimTeamCheck, Callback=function(v) Config.AimTeamCheck=v end })
Tabs.Aim:AddToggle("AimIgnoreFriends", { Title="Ignore Friends", Default=Config.AimIgnoreFriends, Callback=function(v) Config.AimIgnoreFriends=v end })

Tabs.Aim:AddSection("Humanizer")
Tabs.Aim:AddDropdown("AimKeyMode", { Title="Key Mode", Values={"Hold","Toggle"}, Default=Config.AimKeyMode, Callback=function(v) Config.AimKeyMode=v end })
Tabs.Aim:AddSlider("AimReactionMin", { Title="Reaction Min (ms)", Default=Config.AimReactionMin, Min=0, Max=400, Rounding=0, Callback=function(v) Config.AimReactionMin=v end })
Tabs.Aim:AddSlider("AimReactionMax", { Title="Reaction Max (ms)", Default=Config.AimReactionMax, Min=0, Max=500, Rounding=0, Callback=function(v) Config.AimReactionMax=v end })
Tabs.Aim:AddSlider("AimSmooth", { Title="Smoothing", Default=Config.AimSmooth, Min=0.05, Max=0.99, Rounding=2, Callback=function(v) Config.AimSmooth=v end })
Tabs.Aim:AddSlider("AimMaxAngle", { Title="Max Angle (deg/frame)", Default=Config.AimMaxAngle, Min=0.3, Max=8, Rounding=1, Callback=function(v) Config.AimMaxAngle=v end })
Tabs.Aim:AddSlider("AimJitter", { Title="Jitter", Default=Config.AimJitter, Min=0, Max=3, Rounding=2, Callback=function(v) Config.AimJitter=v end })
Tabs.Aim:AddSlider("AimOvershoot", { Title="Overshoot", Default=Config.AimOvershoot, Min=0, Max=1, Rounding=2, Callback=function(v) Config.AimOvershoot=v end })
Tabs.Aim:AddSlider("AimBoneVariance", { Title="Bone Variance", Default=Config.AimBoneVariance, Min=0, Max=1, Rounding=2, Callback=function(v) Config.AimBoneVariance=v end })
Tabs.Aim:AddSlider("AimHitChance", { Title="Hit Chance %", Default=Config.AimHitChance, Min=1, Max=100, Rounding=0, Callback=function(v) Config.AimHitChance=v end })
Tabs.Aim:AddToggle("AimPrediction", { Title="Prediction", Default=Config.AimPrediction, Callback=function(v) Config.AimPrediction=v end })
Tabs.Aim:AddSlider("AimBulletSpeed", { Title="Bullet Speed (0 = hitscan)", Default=Config.AimBulletSpeed, Min=0, Max=5000, Rounding=0, Callback=function(v) Config.AimBulletSpeed=v end })

Tabs.Aim:AddSection("RCS / Silent")
Tabs.Aim:AddToggle("AimUseRCS", { Title="Enable RCS", Default=Config.AimUseRCS, Callback=function(v) Config.AimUseRCS=v end })
Tabs.Aim:AddSlider("AimRCSStrength", { Title="RCS Strength", Default=Config.AimRCSStrength, Min=0, Max=0.95, Rounding=2, Callback=function(v) Config.AimRCSStrength=v end })
Tabs.Aim:AddToggle("SilentEnabled", { Title="Silent Aim", Default=Config.SilentEnabled, Callback=function(v) Config.SilentEnabled=v end })
Tabs.Aim:AddSlider("SilentFOV", { Title="Silent FOV", Default=Config.SilentFOV, Min=10, Max=400, Rounding=0, Callback=function(v) Config.SilentFOV=v end })
Tabs.Aim:AddSlider("SilentHitChance", { Title="Silent Hit %", Default=Config.SilentHitChance, Min=1, Max=100, Rounding=0, Callback=function(v) Config.SilentHitChance=v end })

-- ESP TAB
Tabs.ESP:AddSection("External ESP")
Tabs.ESP:AddToggle("EspEnabled", { Title="Enable ESP", Default=Config.EspEnabled, Callback=function(v) Config.EspEnabled=v end })
Tabs.ESP:AddDropdown("EspMode", { Title="Mode", Values={"Drawing","Chams","Both"}, Default=Config.EspMode, Callback=function(v) Config.EspMode=v end })
Tabs.ESP:AddToggle("EspBox", { Title="Box", Default=Config.EspBox, Callback=function(v) Config.EspBox=v end })
Tabs.ESP:AddToggle("EspName", { Title="Name", Default=Config.EspName, Callback=function(v) Config.EspName=v end })
Tabs.ESP:AddToggle("EspHealth", { Title="Health", Default=Config.EspHealth, Callback=function(v) Config.EspHealth=v end })
Tabs.ESP:AddToggle("EspDistance", { Title="Distance", Default=Config.EspDistance, Callback=function(v) Config.EspDistance=v end })
Tabs.ESP:AddColorpicker("EspChamsColor", { Title="ESP Color", Default=Config.EspChamsColor, Callback=function(v) Config.EspChamsColor=v end })
Tabs.ESP:AddSlider("EspChamsTransparency", { Title="Chams Transparency", Default=Config.EspChamsTransparency, Min=0, Max=1, Rounding=2, Callback=function(v) Config.EspChamsTransparency=v end })
Tabs.ESP:AddToggle("EspTeamCheck", { Title="Team Check", Default=Config.EspTeamCheck, Callback=function(v) Config.EspTeamCheck=v end })

Tabs.ESP:AddSection("Sound ESP")
Tabs.ESP:AddToggle("SoundEspEnabled", { Title="Enable Sound ESP", Default=Config.SoundEspEnabled, Callback=function(v) Config.SoundEspEnabled=v end })
Tabs.ESP:AddSlider("SoundEspMaxDist", { Title="Max Distance", Default=Config.SoundEspMaxDist, Min=50, Max=1000, Rounding=0, Callback=function(v) Config.SoundEspMaxDist=v end })
Tabs.ESP:AddSlider("SoundEspVolume", { Title="Volume", Default=Config.SoundEspVolume, Min=0.1, Max=5, Rounding=1, Callback=function(v) Config.SoundEspVolume=v end })

-- CONFIG TAB
Tabs.Config:AddSection("Configs")
Tabs.Config:AddInput("ConfigName", { Title="Name", Default="default", Placeholder="config_name", Callback=function(v) ConfigName=v end })
Tabs.Config:AddButton({ Title="Save", Callback=function() saveConfig(ConfigName) end })
Tabs.Config:AddButton({ Title="Load", Callback=function() loadConfig(ConfigName) end })
Tabs.Config:AddDropdown("ConfigList", { Title="Saved", Values=listConfigs(), Default="", Callback=function(v) if v and v~="" then ConfigName=v; loadConfig(v) end end })
Tabs.Config:AddButton({ Title="Set Autoload", Callback=function()
    ensureFolder()
    writefile(ConfigFolder.."/autoload.json", HttpService:JSONEncode({ name=ConfigName }))
end })

-- THEME TAB
Tabs.Theme:AddSection("Blood Theme")
Tabs.Theme:AddParagraph({ Title="Preset", Content="Blood is the default: dark red accent, black-red tab bar, muted outlines.\nAcrylic blur is disabled because it is a detection vector." })
Tabs.Theme:AddColorpicker("ThemeAccent", { Title="Accent", Default=BloodTheme.Accent, Callback=function(v)
    pcall(function() Fluent.Theme.Accent = v; Fluent.Theme.Slider = v; Fluent.Theme.Toggle = v; Fluent.Theme.Button = v end)
end })
Tabs.Theme:AddColorpicker("ThemeTab", { Title="Tab Background", Default=BloodTheme.Tab, Callback=function(v)
    pcall(function() Fluent.Theme.Tab = v end)
end })
Tabs.Theme:AddColorpicker("ThemeOutline", { Title="Outline", Default=BloodTheme.Outline, Callback=function(v)
    pcall(function() Fluent.Theme.Outline = v end)
end })
Tabs.Theme:AddButton({ Title="Reset to Blood", Callback=applyBloodTheme })

