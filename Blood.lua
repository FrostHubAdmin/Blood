local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local environment = getgenv and getgenv() or _G
if type(environment.BloodUnload) == "function" then pcall(environment.BloodUnload) end

-- Blood 2.3 - RoSiege body adapter and rebuilt input aim
-- language: Luau, file: Blood.lua, target: Roblox executor (Fluent UI)
-- Camera aim, recoil, config, external ESP and sound ESP.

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
    AimEnabled = false, AimKey = Enum.UserInputType.MouseButton2, AimKeyMode = "Hold",
    AimFOV = 90, AimBone = "Head", AimSmoothing = 3,
    AimWallCheck = true, AimShowFOV = true, AimFOVColor = Color3.fromRGB(190, 35, 50),
    AimUseRCS = false, AimRCSStrength = 1,
    RecoilSensitivity = 0.008, RecoilFirstPersonOnly = true,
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
    Fluent:Notify({Title="Blood 2.3", Content=tostring(message), Duration=4})
end
local function keyName(key)
    if key == Enum.UserInputType.MouseButton1 then return "MouseLeft" end
    if key == Enum.UserInputType.MouseButton2 then return "MouseRight" end
    return key.Name
end
local function setAimKey(value)
    -- Fluent reports KeyCode.Unknown for mouse binds; its display stores the actual button.
    if value == Enum.KeyCode.Unknown then
        local option = Fluent.Options.AimKey
        value = option and option.Value
    end
    if type(value) == "string" then
        if value == "MouseLeft" then value = Enum.UserInputType.MouseButton1
        elseif value == "MouseRight" then value = Enum.UserInputType.MouseButton2
        else
            local ok, key = pcall(function() return Enum.KeyCode[value] end)
            if not ok then return false end
            value = key
        end
    end
    if typeof(value) ~= "EnumItem" or value == Enum.KeyCode.Unknown then return false end
    if value.EnumType ~= Enum.KeyCode and value ~= Enum.UserInputType.MouseButton1
        and value ~= Enum.UserInputType.MouseButton2 then return false end
    return setConfigValue("AimKey", value)
end
local function keyDown(key)
    if key.EnumType == Enum.UserInputType then return UserInputService:IsMouseButtonPressed(key) end
    return UserInputService:IsKeyDown(key)
end
local function origin()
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
                if k == "AimKey" then setAimKey(item)
                elseif item.EnumType == Enum.KeyCode or item.EnumType == Enum.UserInputType then Config[k] = item end
            end)
        elseif type(v) == "table" and v.__color then
            Config[k] = Color3.new(v.r, v.g, v.b)
        else
            setConfigValue(k, v)
        end
    end
    if Config.AimBone == "UpperTorso" or Config.AimBone == "HumanoidRootPart" then
        Config.AimBone = "Torso"
    elseif Config.AimBone ~= "Head" and Config.AimBone ~= "Torso" then
        Config.AimBone = "Head"
    end
    if Config.AimKeyMode ~= "Hold" and Config.AimKeyMode ~= "Toggle" and Config.AimKeyMode ~= "Always" then
        Config.AimKeyMode = "Hold"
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
-- ROSIEGE AIM
-- ============================================================
-- Aim reads the same body registry and renamed-head resolver as the supplied reference.
local Aim = {
    target = nil, model = nil, part = nil, toggled = false, status = "Off",
    remainder = Vector2.zero, lastMethod = "none",
}
local function resetAim(reason)
    Aim.target = nil
    Aim.model = nil
    Aim.part = nil
    Aim.remainder = Vector2.zero
    Aim.status = reason
end

local AimWorld = {bodyIndex = nil, rules = nil, mode = "loading", error = nil}
local function loadAimWorld()
    local combat = game:GetService("ReplicatedStorage"):FindFirstChild("Combat")
    if not combat then
        AimWorld.mode = "standard characters"
        return
    end
    local indexModule = combat:FindFirstChild("BodyIndex")
    local rulesModule = combat:FindFirstChild("Rules")
    AimWorld.mode = "RoSiege loading"
    if not indexModule or not rulesModule then
        AimWorld.error = "Combat.BodyIndex or Combat.Rules is missing"
        return
    end
    local ok, index, rules = pcall(function()
        return require(indexModule), require(rulesModule)
    end)
    if not running then return end
    if not ok then AimWorld.error = tostring(index); return end
    if type(index) ~= "table" or type(index.folder) ~= "function" or type(index.ownerOf) ~= "function"
        or type(rules) ~= "table" or type(rules.Head) ~= "function" then
        AimWorld.error = "Combat body/head APIs do not match the reference"
        return
    end
    AimWorld.bodyIndex = index
    AimWorld.rules = rules
    AimWorld.mode = "RoSiege bodies"
    AimWorld.error = nil
end

local teamCache = {}
local function sideMembers(side)
    local raw = Workspace:GetAttribute("OV_T" .. side)
    local cached = teamCache[side]
    if cached and cached.raw == raw then return cached.members end
    local members = {}
    if type(raw) == "string" then
        local ok, values = pcall(HttpService.JSONDecode, HttpService, raw)
        if ok and type(values) == "table" then
            if #values > 0 then
                for _, userId in pairs(values) do
                    local id = tonumber(userId)
                    if id then members[id] = true end
                end
            else
                for userId, included in pairs(values) do
                    local id = tonumber(userId)
                    if id and included ~= false then members[id] = true end
                end
            end
        end
    end
    teamCache[side] = {raw = raw, members = members}
    return members
end

local function localSide()
    local side = tonumber(LocalPlayer:GetAttribute("OVSide"))
    if side == 1 or side == 2 then return side end
    for candidate = 1, 2 do
        if sideMembers(candidate)[LocalPlayer.UserId] then return candidate end
    end
    return nil
end

local function liveHumanoid(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0 and hum or nil
end

local function aimBodies()
    local bodies = {}
    local ownBody
    if AimWorld.bodyIndex then
        local ok, folder = pcall(AimWorld.bodyIndex.folder)
        if not ok or typeof(folder) ~= "Instance" then
            return bodies, nil, "BodyIndex folder unavailable"
        end
        local side = localSide()
        local allies = side and sideMembers(side)
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local ownerOK, owner = pcall(AimWorld.bodyIndex.ownerOf, model)
                if ownerOK then
                    if owner == LocalPlayer then
                        ownBody = model
                    else
                        table.insert(bodies, {
                            model = model, owner = owner,
                            ally = owner and allies and allies[owner.UserId] == true or false,
                        })
                    end
                end
            end
        end
    elseif AimWorld.mode == "standard characters" then
        ownBody = LocalPlayer.Character
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                table.insert(bodies, {
                    model = player.Character, owner = player,
                    ally = not player.Neutral and not LocalPlayer.Neutral and player.Team ~= nil
                        and player.Team == LocalPlayer.Team,
                })
            end
        end
    else
        return bodies, nil, AimWorld.error or "Waiting for Combat body/head APIs"
    end
    return bodies, ownBody
end

local function aimHead(model)
    if AimWorld.rules then
        local ok, head = pcall(AimWorld.rules.Head, model)
        if ok and typeof(head) == "Instance" and head:IsA("BasePart") and head:IsDescendantOf(model) then
            return head
        end
    end
    local head = model:FindFirstChild("Head")
    if head and head:IsA("BasePart") then return head end
    return nil
end

local function getAimPart(model)
    if Config.AimBone == "Torso" then
        local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
        if torso and torso:IsA("BasePart") then return torso end
    end
    -- A missing head is a diagnostic condition, never a guess at the root's position.
    return aimHead(model)
end

-- ESP keeps its existing helper. Aim can also exclude the game's actual local body.
local function visible(model, part, ownBody)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.RespectCanCollide = false
    local excluded = {Camera}
    if LocalPlayer.Character then table.insert(excluded, LocalPlayer.Character) end
    if ownBody and ownBody ~= LocalPlayer.Character then table.insert(excluded, ownBody) end
    params.FilterDescendantsInstances = excluded
    local hit = Workspace:Raycast(Camera.CFrame.Position, part.Position - Camera.CFrame.Position, params)
    return not hit or hit.Instance:IsDescendantOf(model)
end

local function aimCandidate(body, ownBody)
    if not body.model.Parent then return nil, "removed body" end
    if body.ally then return nil, "teammate" end
    if not liveHumanoid(body.model) then return nil, "dead body" end
    local part = getAimPart(body.model)
    if not part then return nil, "head/torso unavailable" end
    local point, onScreen = Camera:WorldToViewportPoint(part.Position)
    if not onScreen or point.Z <= 0 then return nil, "off screen" end
    local delta = Vector2.new(point.X, point.Y) - origin()
    local distance = delta.Magnitude
    if distance > configNumber("AimFOV", 10, 400) then return nil, "outside circle" end
    if Config.AimWallCheck and not visible(body.model, part, ownBody) then return nil, "obstructed" end
    return {
        model = body.model, owner = body.owner, part = part, delta = delta, score = distance,
        name = body.owner and body.owner.DisplayName or body.model.Name,
    }
end

local function selectTarget(ignoreLock)
    local bodies, ownBody, errorMessage = aimBodies()
    if errorMessage then Aim.scanSummary = errorMessage; return nil end
    if ownBody then
        local hum = ownBody:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then Aim.scanSummary = "Local fighter is dead"; return nil end
    end
    local best, locked, counts = nil, nil, {}
    local eligible = 0
    for _, body in ipairs(bodies) do
        local candidate, reason = aimCandidate(body, ownBody)
        if candidate then
            eligible += 1
            if candidate.model == Aim.model then locked = candidate end
            if not best or candidate.score < best.score then best = candidate end
        else
            counts[reason] = (counts[reason] or 0) + 1
        end
    end
    local reasons = {}
    for reason, count in pairs(counts) do table.insert(reasons, reason .. " " .. count) end
    table.sort(reasons)
    Aim.scanSummary = string.format("%d bodies / %d eligible", #bodies, eligible)
    if #reasons > 0 then Aim.scanSummary ..= "\n" .. table.concat(reasons, ", ") end
    if locked and not ignoreLock then return locked end
    return best
end

local function aimBlend(dt)
    local smoothing = configNumber("AimSmoothing", 1, 20)
    return 1 - (1 - 1 / smoothing) ^ math.clamp(dt * 60, 0, 6)
end

local function acquisitionReport()
    Camera = Workspace.CurrentCamera
    if not Camera then return "Camera unavailable" end
    local candidate = selectTarget(true)
    return string.format("Blood aim 2.3\nStatus: %s\nModel source: %s\nActivation: %s / %s\nRadius: %.0f px\nSmoothing: %.1f (1 = immediate)\n%s\nCandidate: %s\nResolved part: %s\nLast control method: %s\nAdapter error: %s",
        Aim.status, AimWorld.mode, Config.AimKeyMode, keyName(Config.AimKey),
        configNumber("AimFOV", 10, 400), configNumber("AimSmoothing", 1, 20),
        Aim.scanSummary or "No scan", candidate and candidate.name or "none",
        candidate and candidate.part.Name or "none", Aim.lastMethod, AimWorld.error or "none")
end

task.spawn(function()
    while running do
        loadAimWorld()
        if AimWorld.bodyIndex then return end
        task.wait(5)
    end
end)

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

local function applyDelta(candidate, dt)
    local alpha = aimBlend(dt)
    if alpha <= 0 then return end
    if not RecoilCamera.active and type(mousemoverel) == "function" then
        local movement = candidate.delta * alpha + Aim.remainder
        local dx = math.round(movement.X)
        local dy = math.round(movement.Y)
        Aim.remainder = movement - Vector2.new(dx, dy)
        if dx ~= 0 or dy ~= 0 then mousemoverel(dx, dy) end
        Aim.lastMethod = "mouse input"
    else
        -- Share the existing recoil baseline when it controls the camera.
        local frame = Camera.CFrame
        if (candidate.part.Position - frame.Position).Magnitude < 0.001 then return end
        local _, _, roll = frame:ToEulerAnglesYXZ()
        local goal = CFrame.lookAt(frame.Position, candidate.part.Position) * CFrame.Angles(0, 0, roll)
        Camera.CFrame = frame:Lerp(goal, alpha)
        if RecoilCamera.active then captureRecoilRotation(Camera) end
        Aim.remainder = Vector2.zero
        Aim.lastMethod = RecoilCamera.active and "camera + recoil" or "camera fallback"
    end
end

local function updateAim(dt)
    if not Config.AimEnabled then resetAim("Off"); return end
    if not RecoilCamera.focused then resetAim("Paused — game unfocused"); return end
    if UserInputService:GetFocusedTextBox() or GuiService.MenuIsOpen then
        resetAim("Paused — menu or typing")
        Aim.toggled = false
        return
    end
    if Camera.CameraType == Enum.CameraType.Scriptable then resetAim("Paused — scripted camera"); return end
    local mode = Config.AimKeyMode
    local active = mode == "Always" or mode == "Toggle" and Aim.toggled or mode == "Hold" and keyDown(Config.AimKey)
    if not active then
        resetAim((mode == "Toggle" and "Press " or "Hold ") .. keyName(Config.AimKey))
        return
    end
    if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
        resetAim("Ready — enter first person / lock the mouse")
        return
    end
    local candidate = selectTarget()
    if not candidate then resetAim(Aim.scanSummary or "Searching"); return end
    if Aim.model ~= candidate.model then Aim.remainder = Vector2.zero end
    Aim.model = candidate.model
    Aim.target = candidate.owner
    Aim.part = candidate.part
    applyDelta(candidate, math.clamp(dt, 0, 0.1))
    Aim.status = "Tracking " .. candidate.name .. "\n" .. Aim.lastMethod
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
local fovCircle, targetDot = draw("Circle"), draw("Circle")
local function updateIndicators()
    for _, item in ipairs(visuals) do item.Visible = false end
    local center = origin()
    if fovCircle and Config.AimShowFOV and Config.AimEnabled then
        fovCircle.Color=Config.AimFOVColor; fovCircle.Thickness=1; fovCircle.Filled=false
        fovCircle.Position=center; fovCircle.Radius=configNumber("AimFOV", 10, 400)
        fovCircle.Visible=true
    end
    local part = Aim.part
    if targetDot and Config.AimEnabled and part and part.Parent then
        local point, onScreen = Camera:WorldToViewportPoint(part.Position)
        targetDot.Position = Vector2.new(point.X, point.Y)
        targetDot.Radius = 3
        targetDot.Color = Config.AimFOVColor
        targetDot.Filled = true
        targetDot.Visible = onScreen and point.Z > 0
    end
end
connect(RunService.RenderStepped, function(dt)
    if not running then return end
    Camera = Workspace.CurrentCamera
    if not Camera then return end
    updateESP()
    updateIndicators()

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
    local aimOK, aimError = pcall(updateAim, dt)
    if not aimOK then
        resetAim("Error: " .. tostring(aimError))
        if Aim.lastError ~= tostring(aimError) then warn("[Blood aim] " .. tostring(aimError)) end
        Aim.lastError=tostring(aimError)
    else Aim.lastError=nil end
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
end)
connect(UserInputService.WindowFocusReleased, function() Aim.toggled = false; resetAim("Ready") end)
connect(Players.PlayerRemoving, function(player)
    destroyESP(player)
    if soundMarkers[player] then soundMarkers[player]:Destroy(); soundMarkers[player] = nil end
    soundLast[player] = nil
    if Aim.target == player then resetAim("Searching: target left") end
end)


-- ============================================================
-- FLUENT UI
-- ============================================================
applyBloodTheme()

local Window = Fluent:CreateWindow({
    Title = "Blood",
    SubTitle = "2.3 | RoSiege aim",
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
    Recoil = Window:AddTab({ Title = "Recoil", Icon = "activity" }),
    ESP = Window:AddTab({ Title = "ESP", Icon = "eye" }),
    Config = Window:AddTab({ Title = "Config", Icon = "settings" }),
    Theme = Window:AddTab({ Title = "Theme", Icon = "palette" }),
}

-- Focused aim controls; working recoil has a separate tab.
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

Tabs.Aim:AddSection("Aim assist")
Tabs.Aim:AddToggle("AimEnabled", {Title="Enable aim", Default=Config.AimEnabled, Callback=function(v)
    setConfigValue("AimEnabled", v); Aim.toggled=false; resetAim(v and "Ready" or "Off")
end})
Tabs.Aim:AddKeybind("AimKey", {Title="Activation key", Default=keyName(Config.AimKey), Mode="Hold", ChangedCallback=function(v)
    setAimKey(v); Aim.toggled=false; resetAim("Ready")
end})
Tabs.Aim:AddDropdown("AimKeyMode", {Title="Activation", Values={"Hold","Toggle","Always"}, Default=table.find({"Hold","Toggle","Always"},Config.AimKeyMode) or 1, Callback=function(v)
    setConfigValue("AimKeyMode",v); Aim.toggled=false; resetAim("Ready")
end})
local aimStatus = Tabs.Aim:AddParagraph({Title="Status", Content="Off"})
Tabs.Aim:AddSection("Tracking")
slider(Tabs.Aim,"AimFOV","Aim radius (pixels)",10,400)
slider(Tabs.Aim,"AimSmoothing","Smoothing (1 = immediate)",1,20,1)
dropdown(Tabs.Aim,"AimBone","Aim point",{"Head","Torso"})
toggle(Tabs.Aim,"AimWallCheck","Visible targets only")
toggle(Tabs.Aim,"AimShowFOV","Show aim circle")

Tabs.Recoil:AddSection("Camera recoil control")
Tabs.Recoil:AddToggle("AimUseRCS", {Title="Enable recoil control",Default=Config.AimUseRCS,Callback=function(v)
    setConfigValue("AimUseRCS",v); RecoilCamera.active=false; RecoilCamera.camera=nil
end})
slider(Tabs.Recoil,"AimRCSStrength","Strength (1 = full)",0,1,2)
slider(Tabs.Recoil,"RecoilSensitivity","Mouse sensitivity",0.0001,0.03,4)
toggle(Tabs.Recoil,"RecoilFirstPersonOnly","First person only")
Tabs.Recoil:AddButton({Title="Copy recoil status",Callback=function()
    local ok,report=pcall(recoilReport)
    if not ok then report="Diagnostic error: " .. tostring(report) end
    warn("[Blood recoil check] " .. report)
    if setclipboard then pcall(setclipboard,report) end
    Fluent:Notify({Title="Recoil status",Content=report,Duration=20})
end})
Tabs.Recoil:AddParagraph({Title="Camera control",Content="Controls camera kick. Spread and weapon animation are separate. The working recoil behavior is unchanged."})
task.spawn(function()
    while running do
        pcall(function() aimStatus:SetDesc(Aim.status) end)
        task.wait(0.25)
    end
end)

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

Tabs.Config:AddButton({Title="Copy target acquisition report",Callback=function()
    local ok,report=pcall(acquisitionReport)
    if not ok then report="Aim diagnostic error: " .. tostring(report) end
    warn("[Blood aim check] " .. report)
    if setclipboard then pcall(setclipboard,report) end
    Fluent:Notify({Title="Target acquisition",Content=report,Duration=20})
end})

Tabs.Config:AddButton({Title="Reset aim settings",Callback=function()
    for key,value in pairs(DefaultConfig) do
        if key:match("^Aim") and key~="AimUseRCS" and key~="AimRCSStrength" then Config[key]=value end
    end
    syncOptions(); notify("Aim defaults restored.")
end})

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
    Aim.toggled = false; resetAim("Ready")
end
Tabs.Config:AddButton({Title="Reset all settings", Callback=function()
    Config = table.clone(DefaultConfig); syncOptions(); notify("Settings reset.")
end})
Tabs.Config:AddButton({Title="Refresh saved configs", Callback=function()
    Fluent.Options.ConfigList:SetValues(listConfigs())
end})
local function unload()
    if not running then return end
    running = false; resetAim("Unloaded")
    for _, connection in ipairs(connections) do connection:Disconnect() end
    for _, connection in pairs(soundConns) do connection:Disconnect() end
    for player in pairs(espCache) do destroyESP(player) end
    for player in pairs(chamsCache) do destroyESP(player) end
    for _, item in ipairs(visuals) do pcall(function() item:Remove() end) end
    RunService:UnbindFromRenderStep("BloodCameraRecoil")
    RecoilCamera.active = false; RecoilCamera.bound = false; RecoilCamera.camera = nil
    HiddenESP:Destroy()
    Fluent:Destroy()
    if environment.BloodUnload == unload then environment.BloodUnload = nil end
end
environment.BloodUnload = unload
Tabs.Config:AddButton({Title="Unload Blood", Callback=unload})
Window:SelectTab(1)
notify("Blood 2.3 loaded. Aim uses RoSiege body/head lookup. Diagnostics and aim reset are in Config.")
if not Drawing then notify("Drawing API unavailable: FOV, boxes, bars and tracers need Drawing support. Chams and sound markers remain available.") end
