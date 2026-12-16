local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local environment = getgenv and getgenv() or _G
if type(environment.BloodUnload) == "function" then pcall(environment.BloodUnload) end

-- Blood 2.1.1 - integrated camera recoil control
-- language: Luau, file: Blood.lua, target: Roblox executor (Fluent UI)
-- Blood — Rosiege legit suite: aim v2, recoil, config, external ESP, sound ESP.
-- Fluent is loaded above. Game-specific weapon/raycast systems may need adapters.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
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
    AimUseRCS = false, AimRCSStrength = 1,
    RecoilSensitivity = 0.008, RecoilFirstPersonOnly = true,
    AimSensitivity = 1, AimPriority = "Crosshair", AimOrigin = "Screen center",
    AimShowFOV = true, AimShowTarget = true, AimFOVColor = Color3.fromRGB(190, 35, 50),
    AimSkipForcefield = true, AimMaxLead = 0.35,
    SilentKeyMode = "Always", SilentWallCheck = true,
    SilentTeamCheck = true, SilentIgnoreFriends = true, SilentMaxDistance = 400,
    SilentShowFOV = false,
    SilentEnabled = false, SilentKey = Enum.KeyCode.Q, SilentFOV = 120,
    SilentHitChance = 100, SilentBone = "Head", SilentFirstPersonOnly = true,
    EspEnabled = false, EspMode = "Drawing", -- "Drawing" | "Chams" | "Both"
    EspBox = true, EspName = true, EspHealth = true, EspDistance = true,
    EspChams = false, EspChamsColor = Color3.fromRGB(190, 22, 28),
    EspChamsTransparency = 0.55, EspTeamCheck = true,
    EspTracers = false, EspTracerOrigin = "Bottom", EspHealthBar = true,
    EspMaxDistance = 1000, EspVisibleOnly = false, EspVisibilityColors = true,
    EspVisibleColor = Color3.fromRGB(80, 220, 130), EspDisplayName = false,
    EspTextSize = 14, EspTargetColor = Color3.fromRGB(255, 205, 65),
    EspHighlightTarget = true,
    SoundEspEnabled = false, SoundEspMaxDist = 300,
    SoundEspReplay = false, SoundEspLifetime = 1.5, SoundEspCooldown = 0.2,
    SoundEspVolume = 1.5, SoundEspPitch = 1.0,
    ThemeName = "Blood",
}
local Config = table.clone(DefaultConfig)
local function setConfigValue(key, value)
    local default = DefaultConfig[key]
    if default == nil then return false end
    if type(default) == "number" then
        value = tonumber(value)
        if not value or value ~= value or math.abs(value) == math.huge then return false end
    elseif typeof(value) ~= typeof(default) then
        return false
    end
    Config[key] = value
    return true
end
local function configNumber(key, minimum, maximum)
    local value = tonumber(Config[key])
    if not value or value ~= value or math.abs(value) == math.huge then value = DefaultConfig[key] end
    if minimum then value = math.clamp(value, minimum, maximum) end
    Config[key] = value
    return value
end
local ConfigName = "default"
local syncOptions = function() end
local running = true
local connections = {}
local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(connections, c)
    return c
end
local function notify(message)
    Fluent:Notify({Title="Blood 2.1.1", Content=tostring(message), Duration=4})
end
local function keyName(key)
    if key == Enum.UserInputType.MouseButton1 then return "MB1" end
    if key == Enum.UserInputType.MouseButton2 then return "MB2" end
    return key.Name
end
local function keyDown(key)
    if key.EnumType == Enum.UserInputType then return UserInputService:IsMouseButtonPressed(key) end
    return UserInputService:IsKeyDown(key)
end
local function origin()
    if Config.AimOrigin == "Mouse" then
        return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
    end
    return Camera.ViewportSize * 0.5
end

-- ============================================================
-- CONFIG SYSTEM
-- ============================================================
local ConfigFolder = "BloodConfigs"
local function ensureFolder()
    if makefolder and isfolder and not isfolder(ConfigFolder) then makefolder(ConfigFolder) end
end

local function saveConfig(name)
    if type(name) ~= "string" or not name:match("^[%w_-]+$") then notify("Use letters, numbers, _ or - for config names."); return end
    if not writefile then notify("Config saving is unavailable in this environment."); return end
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
    local ok, err = pcall(writefile, ConfigFolder .. "/" .. name .. ".json", HttpService:JSONEncode(data))
    notify(ok and "Saved " .. name or err)
end

local function loadConfig(name)
    if type(name) ~= "string" or not name:match("^[%w_-]+$") then return false end
    local path = ConfigFolder .. "/" .. name .. ".json"
    if not (isfile and readfile and isfile(path)) then return false end
    local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(decoded) ~= "table" then return false end
    for k, v in pairs(decoded) do
        if DefaultConfig[k] == nil then continue end
        if type(v) == "table" and v.__enum then
            pcall(function()
                local enumType = Enum[v.enumType:gsub("^Enum%.", "")]
                local item = enumType[v.name]
                if item.EnumType == Enum.KeyCode or item.EnumType == Enum.UserInputType then Config[k] = item end
            end)
        elseif type(v) == "table" and v.__color then
            Config[k] = Color3.new(v.r, v.g, v.b)
        else
            setConfigValue(k, v)
        end
    end
    syncOptions()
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
    table.sort(out)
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
local friends = {}
local function isFriend(player)
    local entry = friends[player]
    if entry then return entry.value end
    entry = {value=false}; friends[player] = entry
    task.spawn(function()
        local ok, value = pcall(function() return LocalPlayer:IsFriendsWith(player.UserId) end)
        if ok then entry.value = value end
    end)
    return false
end

local function getAimPart(char)
    if Config.AimBone == "Nearest" then
        local best, distance
        for _, name in ipairs({"Head", "UpperTorso", "Torso", "HumanoidRootPart"}) do
            local part = char:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                local point, on = Camera:WorldToViewportPoint(part.Position)
                local d = (Vector2.new(point.X, point.Y) - origin()).Magnitude
                if on and (not distance or d < distance) then best, distance = part, d end
            end
        end
        return best
    end
    return char:FindFirstChild(Config.AimBone) or char:FindFirstChild("Head")
        or char:FindFirstChild("HumanoidRootPart")
end

local function isValid(p, char, part, silent)
    if p == LocalPlayer or not char or not part then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if Config.AimSkipForcefield and char:FindFirstChildOfClass("ForceField") then return false end
    local teamCheck = Config.AimTeamCheck
    local ignoreFriends = Config.AimIgnoreFriends
    if silent then teamCheck = Config.SilentTeamCheck; ignoreFriends = Config.SilentIgnoreFriends end
    if teamCheck and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team then return false end
    if ignoreFriends then
        if isFriend(p) then return false end
    end
    return true
end

local function visible(char, part)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LocalPlayer.Character, char }
    return Workspace:Raycast(Camera.CFrame.Position, part.Position - Camera.CFrame.Position, params) == nil
end

local function selectTarget()
    local vp = Camera.ViewportSize
    local c = origin()
    local best, bestScore, bestPart
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local part = char and getAimPart(char)
        if isValid(p, char, part) and (not Config.AimWallCheck or visible(char, part)) then
            local dist3 = (part.Position - Camera.CFrame.Position).Magnitude
            if dist3 <= Config.AimMaxDistance then
                local sp, on = Camera:WorldToViewportPoint(part.Position)
                if on then
                    local d = Config.AimFOVShape == "Square"
                        and math.max(math.abs(sp.X-c.X), math.abs(sp.Y-c.Y))
                        or (Vector2.new(sp.X, sp.Y)-c).Magnitude
                    if d <= Config.AimFOV then
                        local score = d
                        if Config.AimPriority == "Distance" then score = dist3 end
                        if Config.AimPriority == "Lowest health" then score = char:FindFirstChildOfClass("Humanoid").Health end
                        if Config.AimSticky and Aim.target == p then
                            score = score * Config.AimSwitchHysteresis
                        end
                        score = score + d * 0.0001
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
    return pos + vel * math.clamp(ping + travel, 0, Config.AimMaxLead)
end

-- Camera lock method recovered from https://pastefy.app/ihYpxG2n/raw.
-- Shared with aim so camera corrections are not overwritten.
local RecoilCamera = {active=false, camera=nil, rotationX=0, rotationY=0,
    focused=true, frames=0, bound=false, lastError=nil}
local function captureRecoilRotation(camera)
    RecoilCamera.rotationX, RecoilCamera.rotationY = camera.CFrame:ToEulerAnglesYXZ()
    RecoilCamera.camera = camera
end
local function recoilCanRun(camera)
    if not running then return false, "unloaded" end
    if not Config.AimUseRCS then return false, "toggle is off" end
    if configNumber("AimRCSStrength", 0, 1) <= 0 then return false, "strength is zero" end
    if not camera then return false, "camera unavailable" end
    if not RecoilCamera.focused then return false, "game window is unfocused" end
    if UserInputService:GetFocusedTextBox() then return false, "typing in a text box" end
    if GuiService.MenuIsOpen then return false, "Roblox menu is open" end
    if camera.CameraType == Enum.CameraType.Scriptable then return false, "scripted camera" end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false, "character unavailable or dead" end
    if Config.RecoilFirstPersonOnly and (camera.CFrame.Position - camera.Focus.Position).Magnitude >= 1 then
        return false, "first-person view required"
    end
    return true
end
local function updateRecoilCamera(dt)
    local camera = Workspace.CurrentCamera
    local active, reason = recoilCanRun(camera)
    RecoilCamera.inactiveReason = reason
    if not active then
        RecoilCamera.active = false
        RecoilCamera.camera = nil
        return
    end
    if not RecoilCamera.active or RecoilCamera.camera ~= camera then captureRecoilRotation(camera) end
    RecoilCamera.active = true
    local _, _, roll = camera.CFrame:ToEulerAnglesYXZ()
    local desired = CFrame.new(camera.CFrame.Position) *
        CFrame.fromEulerAnglesYXZ(RecoilCamera.rotationX, RecoilCamera.rotationY, roll)
    local strength = configNumber("AimRCSStrength", 0, 1)
    local alpha = 1 - (1 - strength) ^ math.clamp(dt * 60, 0, 6)
    camera.CFrame = camera.CFrame:Lerp(desired, alpha)
    RecoilCamera.frames = RecoilCamera.frames + 1
    RecoilCamera.lastError = nil
end
connect(UserInputService.InputChanged, function(input, processed)
    if processed or input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local camera = Workspace.CurrentCamera
    if not recoilCanRun(camera) then return end
    if not RecoilCamera.active or RecoilCamera.camera ~= camera then captureRecoilRotation(camera) end
    RecoilCamera.active = true
    local sensitivity = configNumber("RecoilSensitivity", 0.0001, 0.03)
    RecoilCamera.rotationY = RecoilCamera.rotationY - input.Delta.X * sensitivity
    RecoilCamera.rotationX = math.clamp(RecoilCamera.rotationX - input.Delta.Y * sensitivity, math.rad(-89), math.rad(89))
end)
connect(UserInputService.WindowFocusReleased, function()
    RecoilCamera.focused = false; RecoilCamera.active = false; RecoilCamera.camera = nil
end)
connect(UserInputService.WindowFocused, function() RecoilCamera.focused = true end)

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
        if RecoilCamera.active then captureRecoilRotation(Camera) end
    end
end

local function updateAim(dt)
    local now = os.clock()
    local active = keyDown(Config.AimKey)
    if Config.AimKeyMode == "Toggle" then active = Aim.toggled end
    if UserInputService:GetFocusedTextBox() then active = false end
    local ownHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not ownHum or ownHum.Health <= 0 then active = false end
    if not Config.AimEnabled or not active then Aim.target=nil; Aim.acquire=0; Aim.subPixel=Vector2.zero; return end

    local target, part = selectTarget()
    if not target or not part then Aim.target=nil; Aim.acquire=0; Aim.subPixel=Vector2.zero; return end

    if target ~= Aim.target then
        Aim.target = target
        Aim.acquire = now
        Aim.reaction = math.random(math.min(Config.AimReactionMin, Config.AimReactionMax), math.max(Config.AimReactionMin, Config.AimReactionMax)) / 1000
        Aim.phase = randPhase()
        Aim.overshoot = 0; Aim.overshootVel = (math.random()-0.5)*Config.AimOvershoot*50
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
            noise(now*0.2, Aim.phase)*0.5*Config.AimBoneVariance*s.X,
            noise(now*0.2+9, Aim.phase)*0.5*Config.AimBoneVariance*s.Y, 0)
    end

    local sp = Camera:WorldToViewportPoint(aimPos)
    local vp = Camera.ViewportSize
    local delta = (Vector2.new(sp.X, sp.Y) - origin()) + Aim.miss

    local maxPixels = Config.AimMaxAngle * (vp.Y / 90) * math.clamp(dt * 60, 0.1, 3)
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
local function recoilReport()
    return string.format("Camera recoil control: %s\nLate render binding: %s\nCamera updates applied: %d\nStrength: %.0f%%\nMouse sensitivity: %.4f\nFirst-person restriction: %s\nLast error: %s\nThis method controls camera rotation; it does not change spread or weapon animation.",
        RecoilCamera.active and "active" or "inactive: " .. (RecoilCamera.inactiveReason or "waiting for a camera update"),
        tostring(RecoilCamera.bound), RecoilCamera.frames, configNumber("AimRCSStrength", 0, 1)*100,
        configNumber("RecoilSensitivity", 0.0001, 0.03), tostring(Config.RecoilFirstPersonOnly), RecoilCamera.lastError or "none")
end

-- ============================================================
-- SILENT AIM
-- ============================================================
local Silent = { target=nil, installed=false, toggled=false }
local function selectSilent()
    local vp = Camera.ViewportSize
    local c = origin()
    local best, bestD, bestPart
    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        local part = char and (char:FindFirstChild(Config.SilentBone) or char:FindFirstChild("Head"))
        if isValid(p, char, part, true)
            and (part.Position - Camera.CFrame.Position).Magnitude <= Config.SilentMaxDistance
            and (not Config.SilentWallCheck or visible(char, part)) then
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
    if not (getrawmetatable and setreadonly and newcclosure and getnamecallmethod and checkcaller) then return end
    Silent.installed = true
    local mt = getrawmetatable(game)
    local old = mt.__namecall
    setreadonly(mt, false)
    local handler = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        local args = table.pack(...)
        if running and not checkcaller() and Config.SilentEnabled and self == Workspace then
            local part = Silent.target
            if part and part.Parent and math.random()*100 <= Config.SilentHitChance then
                if method == "Raycast" and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                    local origin, dir = args[1], args[2]
                    local delta = part.Position - origin
                    if delta.Magnitude < 0.001 then return old(self, ...) end
                    args[2] = delta.Unit * dir.Magnitude
                    return old(self, table.unpack(args, 1, args.n))
                elseif (method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList")
                    and typeof(args[1]) == "Ray" then
                    local ray = args[1]
                    local delta = part.Position - ray.Origin
                    if delta.Magnitude < 0.001 then return old(self, ...) end
                    args[1] = Ray.new(ray.Origin, delta.Unit * ray.Direction.Magnitude)
                    return old(self, table.unpack(args, 1, args.n))
                end
            end
        end
        return old(self, ...)
    end)
    mt.__namecall = handler
    setreadonly(mt, true)
    Silent.restore = function()
        if mt.__namecall == handler then
            setreadonly(mt, false); mt.__namecall = old; setreadonly(mt, true)
        end
    end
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
            local distance = root and (root.Position - Camera.CFrame.Position).Magnitude or math.huge
            local inSight = root and visible(char, root)
            local ok = hum and root and head and hum.Health > 0 and distance <= Config.EspMaxDistance
            if Config.EspVisibleOnly and not inSight then ok = false end
            local color = Config.EspChamsColor
            if Config.EspVisibilityColors and inSight then color = Config.EspVisibleColor end
            if Config.EspHighlightTarget and p == Aim.target then color = Config.EspTargetColor end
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
                    chamsCache[p] = makeChams(char, color, Config.EspChamsTransparency)
                else
                    chamsCache[p].Adornee = char
                    chamsCache[p].FillColor = color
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
                        tracer = Drawing.new("Line"),
                        healthBack = Drawing.new("Square"),
                        healthFill = Drawing.new("Square"),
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
                    e.box.Color = color
                    for _, label in ipairs({e.name, e.hp, e.dist}) do label.Size = Config.EspTextSize; label.Outline = true end
                    local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                    e.healthBack.Filled = true
                    e.healthBack.Color = Color3.new(0,0,0)
                    e.healthBack.Position = Vector2.new(top.X - 7, top.Y - 1)
                    e.healthBack.Size = Vector2.new(5, height + 2)
                    e.healthBack.Visible = Config.EspHealthBar
                    e.healthFill.Filled = true
                    e.healthFill.Color = Color3.fromRGB(240,65,65):Lerp(Color3.fromRGB(70,230,110), ratio)
                    e.healthFill.Position = Vector2.new(top.X - 6, top.Y + height * (1-ratio))
                    e.healthFill.Size = Vector2.new(3, math.max(1, height * ratio))
                    e.healthFill.Visible = Config.EspHealthBar
                    e.tracer.Visible = Config.EspTracers
                    local vp = Camera.ViewportSize
                    local start = Vector2.new(vp.X/2, vp.Y)
                    if Config.EspTracerOrigin == "Center" then start = vp/2 end
                    if Config.EspTracerOrigin == "Mouse" then start = UserInputService:GetMouseLocation() - GuiService:GetGuiInset() end
                    e.tracer.From = start
                    e.tracer.To = Vector2.new(feetSP.X, feetSP.Y)
                    e.tracer.Color = color
                    e.tracer.Thickness = 1

                    e.name.Visible = Config.EspName
                    e.name.Position = Vector2.new(headSP.X, top.Y - 18)
                    e.name.Text = Config.EspDisplayName and p.DisplayName or p.Name
                    e.name.Color = Color3.fromRGB(230, 230, 230)

                    e.hp.Visible = Config.EspHealth
                    e.hp.Position = Vector2.new(top.X - 38, top.Y + 4)
                    e.hp.Text = string.format("%d", math.floor(hum.Health))
                    e.hp.Color = Color3.fromRGB(220, 50, 50)

                    e.dist.Visible = Config.EspDistance
                    e.dist.Position = Vector2.new(top.X + width + 6, top.Y + 4)
                    e.dist.Text = string.format("%d studs", math.floor(distance))
                    e.dist.Color = Color3.fromRGB(190, 190, 190)
                else
                    for _, object in pairs(e) do object.Visible = false end
                end
            elseif espCache[p] then
                for _, obj in pairs(espCache[p]) do pcall(function() obj:Remove() end) end
                espCache[p] = nil
            end
        else
            destroyESP(p)
        end
    end
end

-- ============================================================
-- SOUND ESP
-- ============================================================
local soundMarkers = {}
local soundConns = {}
local soundLast = {}

local function makeSoundMarker(char)
    local head = char:FindFirstChild("Head")
    if not head then return end
    local bb = Instance.new("BillboardGui")
    bb.Name = "\0"
    bb.Size = UDim2.new(0, 180, 0, 40)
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
    lbl.Text = "SOUND"
    lbl.Parent = bb
    return bb
end

local function hookSound(sound, player)
    if soundConns[sound] then return end
    soundConns[sound] = sound.Played:Connect(function()
        if not running or not Config.SoundEspEnabled then return end
        local now = os.clock()
        if now - (soundLast[player] or 0) < Config.SoundEspCooldown then return end
        soundLast[player] = now
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return end
        if (root.Position - Camera.CFrame.Position).Magnitude > Config.SoundEspMaxDist then return end
        if Config.SoundEspReplay then
        local copy = Instance.new("Sound")
        copy.SoundId = sound.SoundId
        copy.Volume = Config.SoundEspVolume
        copy.PlaybackSpeed = Config.SoundEspPitch
        copy.Parent = SoundService
        copy:Play()
        task.delay(2, function() if copy then copy:Destroy() end end)
        end
        if soundMarkers[player] then soundMarkers[player]:Destroy() end
        local marker = makeSoundMarker(char)
        soundMarkers[player] = marker
        if marker then
            marker.TextLabel.Text = player.DisplayName .. " - SOUND"
            task.delay(Config.SoundEspLifetime, function()
                if soundMarkers[player] == marker then soundMarkers[player] = nil end
                marker:Destroy()
            end)
        end
    end)
end

local function scanSounds()
    if not Config.SoundEspEnabled then
        for _, c in pairs(soundConns) do pcall(function() c:Disconnect() end) end
        soundConns = {}
        for p, m in pairs(soundMarkers) do m:Destroy(); soundMarkers[p] = nil end
        return
    end
    for sound, connection in pairs(soundConns) do
        if not sound:IsDescendantOf(Workspace) then connection:Disconnect(); soundConns[sound] = nil end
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
local visuals = {}
local function draw(kind)
    if not Drawing then return nil end
    local ok, item = pcall(Drawing.new, kind)
    if ok then item.Transparency = 1; table.insert(visuals, item); return item end
    return nil
end
local fovCircle, fovSquare, silentCircle, targetLine = draw("Circle"), draw("Square"), draw("Circle"), draw("Line")
local function updateIndicators()
    for _, item in ipairs(visuals) do item.Visible = false end
    local center = origin()
    local fov = Config.AimFOVShape == "Square" and fovSquare or fovCircle
    if fov and Config.AimShowFOV and Config.AimEnabled then
        fov.Color = Config.AimFOVColor; fov.Thickness = 1; fov.Filled = false
        if Config.AimFOVShape == "Square" then
            fov.Position = center - Vector2.new(Config.AimFOV, Config.AimFOV)
            fov.Size = Vector2.new(Config.AimFOV*2, Config.AimFOV*2)
        else fov.Position = center; fov.Radius = Config.AimFOV end
        fov.Visible = true
    end
    if silentCircle and Config.SilentShowFOV and Config.SilentEnabled then
        silentCircle.Position = center; silentCircle.Radius = Config.SilentFOV
        silentCircle.Color = Color3.fromRGB(180,120,240); silentCircle.Filled = false
        silentCircle.Thickness = 1; silentCircle.Visible = true
    end
    local char = Aim.target and Aim.target.Character
    local part = char and getAimPart(char)
    if targetLine and Config.AimShowTarget and part then
        local point, on = Camera:WorldToViewportPoint(predict(part))
        targetLine.From = center; targetLine.To = Vector2.new(point.X, point.Y)
        targetLine.Color = Config.EspTargetColor; targetLine.Thickness = 1; targetLine.Visible = on
    end
end
connect(RunService.RenderStepped, function(dt)
    if not running then return end
    Camera = Workspace.CurrentCamera
    if not Camera then return end
    updateESP()
    updateIndicators()
    local silentActive = Config.SilentEnabled and not UserInputService:GetFocusedTextBox()
    if Config.SilentKeyMode == "Hold" then silentActive = silentActive and keyDown(Config.SilentKey) end
    if Config.SilentKeyMode == "Toggle" then silentActive = silentActive and Silent.toggled end
    if Config.SilentFirstPersonOnly then silentActive = silentActive and (Camera.CFrame.Position-Camera.Focus.Position).Magnitude < 1 end
    if silentActive then
        local _, part = selectSilent()
        Silent.target = part
    else
        Silent.target = nil
    end
end)

-- Run after the ordinary camera update; aim then builds on the corrected camera.
RunService:BindToRenderStep("BloodCameraRecoil", 2000, function(dt)
    Camera = Workspace.CurrentCamera
    if not running or not Camera then return end
    local ok, err = pcall(updateRecoilCamera, dt)
    if not ok then
        RecoilCamera.active = false
        if RecoilCamera.lastError ~= tostring(err) then warn("[Blood recoil] " .. tostring(err)) end
        RecoilCamera.lastError = tostring(err)
    end
    updateAim(dt)
end)
RecoilCamera.bound = true

task.spawn(function()
    while running and task.wait(0.5) do pcall(scanSounds) end
end)

connect(UserInputService.InputBegan, function(input, gp)
    if gp then return end
    if Config.AimKeyMode == "Toggle" and (input.KeyCode == Config.AimKey or input.UserInputType == Config.AimKey) then
        Aim.toggled = not Aim.toggled
    end
    if Config.SilentKeyMode == "Toggle" and (input.KeyCode == Config.SilentKey or input.UserInputType == Config.SilentKey) then Silent.toggled = not Silent.toggled end
end)
connect(UserInputService.WindowFocusReleased, function() Aim.toggled = false; Silent.toggled = false end)
connect(Players.PlayerRemoving, function(player)
    destroyESP(player)
    if soundMarkers[player] then soundMarkers[player]:Destroy(); soundMarkers[player] = nil end
    soundLast[player] = nil
    friends[player] = nil
    if Aim.target == player then Aim.target = nil end
end)

local silentReady, silentError = pcall(installSilent)

-- ============================================================
-- FLUENT UI
-- ============================================================
applyBloodTheme()

local Window = Fluent:CreateWindow({
    Title = "Blood",
    SubTitle = "2.1.1 | camera recoil control",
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
Tabs.Aim:AddToggle("AimEnabled", { Title="Enable Aimbot", Default=Config.AimEnabled, Callback=function(v) setConfigValue("AimEnabled", v) end })
Tabs.Aim:AddKeybind("AimKey", { Title="Aim Key", Default=keyName(Config.AimKey), Mode="Hold", ChangedCallback=function(v) setConfigValue("AimKey", v); Aim.toggled=false end })
Tabs.Aim:AddDropdown("AimMethod", { Title="Method", Values={"Hybrid","Mouse","Camera"}, Default=table.find({"Hybrid","Mouse","Camera"}, Config.AimMethod) or 1, Callback=function(v) setConfigValue("AimMethod", v) end })
Tabs.Aim:AddSlider("AimFOV", { Title="FOV", Default=Config.AimFOV, Min=10, Max=300, Rounding=0, Callback=function(v) setConfigValue("AimFOV", v) end })
Tabs.Aim:AddDropdown("AimFOVShape", { Title="FOV Shape", Values={"Circle","Square"}, Default=table.find({"Circle","Square"}, Config.AimFOVShape) or 1, Callback=function(v) setConfigValue("AimFOVShape", v) end })
Tabs.Aim:AddDropdown("AimBone", { Title="Bone", Values={"Head","UpperTorso","Torso","HumanoidRootPart","Nearest"}, Default=table.find({"Head","UpperTorso","Torso","HumanoidRootPart","Nearest"}, Config.AimBone) or 1, Callback=function(v) setConfigValue("AimBone", v) end })
Tabs.Aim:AddToggle("AimSticky", { Title="Sticky Target", Default=Config.AimSticky, Callback=function(v) setConfigValue("AimSticky", v) end })
Tabs.Aim:AddSlider("AimSwitchHysteresis", { Title="Switch Hysteresis", Default=Config.AimSwitchHysteresis, Min=0.3, Max=1.0, Rounding=2, Callback=function(v) setConfigValue("AimSwitchHysteresis", v) end })
Tabs.Aim:AddSlider("AimMaxDistance", { Title="Max Distance", Default=Config.AimMaxDistance, Min=50, Max=1000, Rounding=0, Callback=function(v) setConfigValue("AimMaxDistance", v) end })
Tabs.Aim:AddToggle("AimWallCheck", { Title="Wall Check", Default=Config.AimWallCheck, Callback=function(v) setConfigValue("AimWallCheck", v) end })
Tabs.Aim:AddToggle("AimTeamCheck", { Title="Team Check", Default=Config.AimTeamCheck, Callback=function(v) setConfigValue("AimTeamCheck", v) end })
Tabs.Aim:AddToggle("AimIgnoreFriends", { Title="Ignore Friends", Default=Config.AimIgnoreFriends, Callback=function(v) setConfigValue("AimIgnoreFriends", v) end })

Tabs.Aim:AddSection("Humanizer")
Tabs.Aim:AddDropdown("AimKeyMode", { Title="Key Mode", Values={"Hold","Toggle"}, Default=table.find({"Hold","Toggle"}, Config.AimKeyMode) or 1, Callback=function(v) setConfigValue("AimKeyMode", v) end })
Tabs.Aim:AddSlider("AimReactionMin", { Title="Reaction Min (ms)", Default=Config.AimReactionMin, Min=0, Max=400, Rounding=0, Callback=function(v) setConfigValue("AimReactionMin", v) end })
Tabs.Aim:AddSlider("AimReactionMax", { Title="Reaction Max (ms)", Default=Config.AimReactionMax, Min=0, Max=500, Rounding=0, Callback=function(v) setConfigValue("AimReactionMax", v) end })
Tabs.Aim:AddSlider("AimSmooth", { Title="Smoothing", Default=Config.AimSmooth, Min=0.05, Max=0.99, Rounding=2, Callback=function(v) setConfigValue("AimSmooth", v) end })
Tabs.Aim:AddSlider("AimMaxAngle", { Title="Turn limit (degrees at 60 FPS)", Default=Config.AimMaxAngle, Min=0.3, Max=8, Rounding=1, Callback=function(v) setConfigValue("AimMaxAngle", v) end })
Tabs.Aim:AddSlider("AimJitter", { Title="Jitter", Default=Config.AimJitter, Min=0, Max=3, Rounding=2, Callback=function(v) setConfigValue("AimJitter", v) end })
Tabs.Aim:AddSlider("AimOvershoot", { Title="Overshoot", Default=Config.AimOvershoot, Min=0, Max=1, Rounding=2, Callback=function(v) setConfigValue("AimOvershoot", v) end })
Tabs.Aim:AddSlider("AimBoneVariance", { Title="Bone Variance", Default=Config.AimBoneVariance, Min=0, Max=1, Rounding=2, Callback=function(v) setConfigValue("AimBoneVariance", v) end })
Tabs.Aim:AddSlider("AimHitChance", { Title="Hit Chance %", Default=Config.AimHitChance, Min=1, Max=100, Rounding=0, Callback=function(v) setConfigValue("AimHitChance", v) end })
Tabs.Aim:AddToggle("AimPrediction", { Title="Prediction", Default=Config.AimPrediction, Callback=function(v) setConfigValue("AimPrediction", v) end })
Tabs.Aim:AddSlider("AimBulletSpeed", { Title="Bullet Speed (0 = hitscan)", Default=Config.AimBulletSpeed, Min=0, Max=5000, Rounding=0, Callback=function(v) setConfigValue("AimBulletSpeed", v) end })

Tabs.Aim:AddSection("RCS / Silent")
Tabs.Aim:AddButton({Title="Camera recoil status", Description="Copies the camera-control status report when clipboard access is available.", Callback=function()
    local ok, report = pcall(recoilReport)
    if not ok then report = "Diagnostic error: " .. tostring(report) end
    warn("[Blood recoil check] " .. report)
    if setclipboard then pcall(setclipboard, report) end
    Fluent:Notify({Title="Camera recoil status", Content=report, Duration=20})
end})
Tabs.Aim:AddToggle("AimUseRCS", { Title="Enable camera recoil control", Default=Config.AimUseRCS, Callback=function(v) setConfigValue("AimUseRCS", v); RecoilCamera.active=false; RecoilCamera.camera=nil end })
Tabs.Aim:AddSlider("AimRCSStrength", { Title="Recoil control strength (1 = full)", Default=Config.AimRCSStrength, Min=0, Max=1, Rounding=2, Callback=function(v) setConfigValue("AimRCSStrength", v) end })
Tabs.Aim:AddToggle("SilentEnabled", { Title="Silent Aim", Default=Config.SilentEnabled, Callback=function(v) setConfigValue("SilentEnabled", v) end })
Tabs.Aim:AddSlider("SilentFOV", { Title="Silent FOV", Default=Config.SilentFOV, Min=10, Max=400, Rounding=0, Callback=function(v) setConfigValue("SilentFOV", v) end })
Tabs.Aim:AddSlider("SilentHitChance", { Title="Silent Hit %", Default=Config.SilentHitChance, Min=1, Max=100, Rounding=0, Callback=function(v) setConfigValue("SilentHitChance", v) end })

-- ESP TAB
Tabs.ESP:AddSection("External ESP")
Tabs.ESP:AddToggle("EspEnabled", { Title="Enable ESP", Default=Config.EspEnabled, Callback=function(v) setConfigValue("EspEnabled", v) end })
Tabs.ESP:AddDropdown("EspMode", { Title="Mode", Values={"Drawing","Chams","Both"}, Default=table.find({"Drawing","Chams","Both"}, Config.EspMode) or 1, Callback=function(v) setConfigValue("EspMode", v) end })
Tabs.ESP:AddToggle("EspBox", { Title="Box", Default=Config.EspBox, Callback=function(v) setConfigValue("EspBox", v) end })
Tabs.ESP:AddToggle("EspName", { Title="Name", Default=Config.EspName, Callback=function(v) setConfigValue("EspName", v) end })
Tabs.ESP:AddToggle("EspHealth", { Title="Health", Default=Config.EspHealth, Callback=function(v) setConfigValue("EspHealth", v) end })
Tabs.ESP:AddToggle("EspDistance", { Title="Distance", Default=Config.EspDistance, Callback=function(v) setConfigValue("EspDistance", v) end })
Tabs.ESP:AddColorpicker("EspChamsColor", { Title="ESP Color", Default=Config.EspChamsColor, Callback=function(v) setConfigValue("EspChamsColor", v) end })
Tabs.ESP:AddSlider("EspChamsTransparency", { Title="Chams Transparency", Default=Config.EspChamsTransparency, Min=0, Max=1, Rounding=2, Callback=function(v) setConfigValue("EspChamsTransparency", v) end })
Tabs.ESP:AddToggle("EspTeamCheck", { Title="Team Check", Default=Config.EspTeamCheck, Callback=function(v) setConfigValue("EspTeamCheck", v) end })

Tabs.ESP:AddSection("Sound ESP")
Tabs.ESP:AddToggle("SoundEspEnabled", { Title="Enable Sound ESP", Default=Config.SoundEspEnabled, Callback=function(v) setConfigValue("SoundEspEnabled", v) end })
Tabs.ESP:AddSlider("SoundEspMaxDist", { Title="Max Distance", Default=Config.SoundEspMaxDist, Min=50, Max=1000, Rounding=0, Callback=function(v) setConfigValue("SoundEspMaxDist", v) end })
Tabs.ESP:AddSlider("SoundEspVolume", { Title="Volume", Default=Config.SoundEspVolume, Min=0.1, Max=5, Rounding=1, Callback=function(v) setConfigValue("SoundEspVolume", v) end })

-- CONFIG TAB
Tabs.Config:AddSection("Configs")
Tabs.Config:AddInput("ConfigName", { Title="Name", Default="default", Placeholder="config_name", Callback=function(v) ConfigName=v end })
Tabs.Config:AddButton({ Title="Save", Callback=function() saveConfig(ConfigName) end })
Tabs.Config:AddButton({ Title="Load", Callback=function() notify(loadConfig(ConfigName) and "Loaded "..ConfigName or "Could not load that config.") end })
Tabs.Config:AddDropdown("ConfigList", { Title="Saved", Values=listConfigs(), Default="", Callback=function(v) if v and v~="" then ConfigName=v; loadConfig(v) end end })
Tabs.Config:AddButton({ Title="Set Autoload", Callback=function()
    ensureFolder()
    if writefile then
        local ok, err = pcall(writefile, ConfigFolder.."/autoload.json", HttpService:JSONEncode({ name=ConfigName }))
        notify(ok and "Autoload set to "..ConfigName or err)
    else notify("Config saving is unavailable.") end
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



-- Expanded feature controls. Every control maps directly to a runtime setting.
local function toggle(tab, id, title)
    return tab:AddToggle(id, {Title=title, Default=Config[id], Callback=function(v) setConfigValue(id, v) end})
end
local function slider(tab, id, title, lo, hi, decimals)
    return tab:AddSlider(id, {Title=title, Default=Config[id], Min=lo, Max=hi, Rounding=decimals or 0, Callback=function(v) setConfigValue(id, v) end})
end
local function dropdown(tab, id, title, values)
    return tab:AddDropdown(id, {Title=title, Values=values, Default=table.find(values,Config[id]) or 1, Callback=function(v) setConfigValue(id, v) end})
end
local function colorpicker(tab, id, title)
    return tab:AddColorpicker(id, {Title=title, Default=Config[id], Callback=function(v) setConfigValue(id, v) end})
end
Tabs.Aim:AddSection("Target selection and indicators")
dropdown(Tabs.Aim,"AimPriority","Target priority",{"Crosshair","Distance","Lowest health"})
dropdown(Tabs.Aim,"AimOrigin","FOV origin",{"Screen center","Mouse"})
slider(Tabs.Aim,"AimSensitivity","Mouse sensitivity",0.1,3,2)
slider(Tabs.Aim,"AimMaxLead","Prediction limit (seconds)",0,1,2)
toggle(Tabs.Aim,"AimSkipForcefield","Skip protected characters")
toggle(Tabs.Aim,"AimShowFOV","Show aim FOV")
toggle(Tabs.Aim,"AimShowTarget","Show target line")
colorpicker(Tabs.Aim,"AimFOVColor","Aim FOV color")
Tabs.Aim:AddSection("Camera recoil settings")
Tabs.Aim:AddParagraph({Title="How this works", Content="Enable in first person. Strength 1 locks camera rotation against kick while mouse input still aims. Match mouse sensitivity below. Spread and weapon animation are separate."})
slider(Tabs.Aim,"RecoilSensitivity","Recoil-control mouse sensitivity",0.0001,0.03,4)
toggle(Tabs.Aim,"RecoilFirstPersonOnly","Only control recoil in first person")
Tabs.Aim:AddSection("Silent aim controls")
Tabs.Aim:AddKeybind("SilentKey", {Title="Silent aim key", Default=keyName(Config.SilentKey), Mode="Hold", ChangedCallback=function(v) setConfigValue("SilentKey", v); Silent.toggled=false end})
dropdown(Tabs.Aim,"SilentKeyMode","Activation",{"Always","Hold","Toggle"})
dropdown(Tabs.Aim,"SilentBone","Silent aim bone",{"Head","UpperTorso","Torso","HumanoidRootPart"})
slider(Tabs.Aim,"SilentMaxDistance","Silent max distance (studs)",50,2000)
toggle(Tabs.Aim,"SilentFirstPersonOnly","First person only")
toggle(Tabs.Aim,"SilentWallCheck","Silent wall check")
toggle(Tabs.Aim,"SilentTeamCheck","Silent team check")
toggle(Tabs.Aim,"SilentIgnoreFriends","Silent ignore friends")
toggle(Tabs.Aim,"SilentShowFOV","Show silent aim FOV")
Tabs.ESP:AddSection("Expanded overlays")
toggle(Tabs.ESP,"EspHealthBar","Health bars")
toggle(Tabs.ESP,"EspTracers","Tracers")
dropdown(Tabs.ESP,"EspTracerOrigin","Tracer origin",{"Bottom","Center","Mouse"})
toggle(Tabs.ESP,"EspDisplayName","Use display names")
slider(Tabs.ESP,"EspTextSize","Text size",10,24)
slider(Tabs.ESP,"EspMaxDistance","ESP max distance (studs)",50,3000)
toggle(Tabs.ESP,"EspVisibleOnly","Only show visible players")
toggle(Tabs.ESP,"EspVisibilityColors","Color visible players differently")
colorpicker(Tabs.ESP,"EspVisibleColor","Visible player color")
toggle(Tabs.ESP,"EspHighlightTarget","Highlight current target")
colorpicker(Tabs.ESP,"EspTargetColor","Current target color")
Tabs.ESP:AddSection("Sound cues")
slider(Tabs.ESP,"SoundEspLifetime","Marker duration (seconds)",0.25,5,2)
slider(Tabs.ESP,"SoundEspCooldown","Cue cooldown (seconds)",0.1,2,2)
toggle(Tabs.ESP,"SoundEspReplay","Replay sound cues")
slider(Tabs.ESP,"SoundEspPitch","Replay pitch",0.5,2,2)

syncOptions = function()
    for id, value in pairs(Config) do
        local option = Fluent.Options[id]
        if option then
            pcall(function()
                if typeof(value) == "EnumItem" then option:SetValue(keyName(value), "Hold")
                elseif typeof(value) == "Color3" then option:SetValueRGB(value)
                else option:SetValue(value) end
            end)
        end
    end
    Aim.toggled = false; Silent.toggled = false
end
Tabs.Config:AddButton({Title="Reset all settings", Callback=function()
    Config = table.clone(DefaultConfig); syncOptions(); notify("Settings reset.")
end})
Tabs.Config:AddButton({Title="Refresh saved configs", Callback=function()
    Fluent.Options.ConfigList:SetValues(listConfigs())
end})
local function unload()
    if not running then return end
    running = false; Config.SilentEnabled = false; Silent.target = nil
    for _, connection in ipairs(connections) do connection:Disconnect() end
    for _, connection in pairs(soundConns) do connection:Disconnect() end
    for player in pairs(espCache) do destroyESP(player) end
    for player in pairs(chamsCache) do destroyESP(player) end
    for _, item in ipairs(visuals) do pcall(function() item:Remove() end) end
    RunService:UnbindFromRenderStep("BloodCameraRecoil")
    RecoilCamera.active = false; RecoilCamera.bound = false; RecoilCamera.camera = nil
    if Silent.restore then pcall(Silent.restore) end
    HiddenESP:Destroy()
    Fluent:Destroy()
    if environment.BloodUnload == unload then environment.BloodUnload = nil end
end
environment.BloodUnload = unload
Tabs.Config:AddButton({Title="Unload Blood", Callback=unload})
Tabs.Aim:AddSection("Aim presets")
local presets = {
    {"Smooth", {AimSmooth=0.93, AimMaxAngle=1.2, AimFOV=65, AimJitter=0.08, AimBoneVariance=0.12, AimReactionMin=140, AimReactionMax=210}},
    {"Balanced", {AimSmooth=0.80, AimMaxAngle=2.5, AimFOV=95, AimJitter=0.05, AimBoneVariance=0.08, AimReactionMin=90, AimReactionMax=150}},
    {"Responsive", {AimSmooth=0.40, AimMaxAngle=5, AimFOV=130, AimJitter=0, AimBoneVariance=0, AimReactionMin=30, AimReactionMax=60}},
}
for _, preset in ipairs(presets) do
    Tabs.Aim:AddButton({Title=preset[1], Callback=function()
        for key, value in pairs(preset[2]) do Config[key] = value end
        syncOptions(); notify(preset[1] .. " aim settings applied.")
    end})
end
Window:SelectTab(1)
notify("Blood 2.1.1 loaded. Camera recoil control is available in Aim. Enable it in first person and set strength to 1 for full control.")
if not Drawing then notify("Drawing API unavailable: FOV, boxes, bars and tracers need Drawing support. Chams and sound markers remain available.") end
if not silentReady or not Silent.installed then notify("Silent aim hook unavailable in this environment."); warn(silentError or "Missing hook APIs") end
