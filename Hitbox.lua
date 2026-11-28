-- ============================================================
-- HITBOX EXPANDER + HITBOX CHỈNH - ROBLOX (LOCALSCRIPT)
-- Yêu cầu: executor hỗ trợ LocalScript (Synapse, Fluxus, Delta, v.v.)
-- File: HitboxExpander.lua
-- Chạy trong executor khi đã vào game
-- ============================================================

-- ================= CẤU HÌNH =================
local CONFIG = {
    Enabled         = true,
    HitboxSize      = 8.0,      -- kích thước hitbox mở rộng (studs)
    Transparency    = 0.7,      -- độ trong suốt hitbox debug (0 = rõ, 1 = vô hình)
    TeamCheck       = true,     -- bỏ qua đồng đội
    WallCheck       = false,    -- chỉ mở rộng khi không bị tường chắn
    FOVRadius       = 500,      -- bán kính FOV (studs), 0 = tắt FOV
    UpdateInterval  = 0.1,      -- giây giữa các lần cập nhật
    HeadOnly        = false,    -- chỉ mở rộng hitbox đầu
    ShowDebug       = true,     -- hiển thị hitbox trong suốt
}

-- ================= SERVICES =================
local Players       = game:GetService("Players")
local RunService    = game:GetService("RunService")
local Workspace     = game:GetService("Workspace")
local Camera        = Workspace.CurrentCamera
local LocalPlayer   = Players.LocalPlayer

-- ================= BIẾN TOÀN CỤC =================
local hitboxFolder  = Instance.new("Folder")
hitboxFolder.Name   = "HitboxExpander_Debug"
hitboxFolder.Parent = Workspace

local tracked       = {}   -- [player] = {hitbox=Part, conn=RBXScriptConnection}
local currentFOV    = CONFIG.FOVRadius

-- ================= HÀM TIỆN ÍCH =================
local function isTeammate(plr)
    if not CONFIG.TeamCheck then return false end
    if not LocalPlayer.Team or not plr.Team then return false end
    return plr.Team == LocalPlayer.Team
end

local function getCharacter(plr)
    local char = plr.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    return char, hrp
end

local function withinFOV(hrp)
    if CONFIG.FOVRadius <= 0 then return true end
    if not Camera then return false end
    local screenPoint, onScreen = Camera:WorldToViewportPoint(hrp.Position)
    if not onScreen then return false end
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local dist = (Vector2.new(screenPoint.X, screenPoint.Y) - center).Magnitude
    return dist <= CONFIG.FOVRadius
end

local function isVisible(hrp)
    if not CONFIG.WallCheck then return true end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character, hrp.Parent, hitboxFolder}
    local origin = Camera.CFrame.Position
    local dir = (hrp.Position - origin)
    local result = Workspace:Raycast(origin, dir, params)
    return result == nil or result.Instance:IsDescendantOf(hrp.Parent)
end

-- ================= TẠO / XOÁ HITBOX =================
local function createHitbox(plr, char)
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end

    -- Xoá hitbox cũ nếu có
    if tracked[plr] and tracked[plr].hitbox then
        tracked[plr].hitbox:Destroy()
    end

    -- Tạo part hitbox mới
    local hb = Instance.new("Part")
    hb.Name              = "HB_" .. plr.Name
    hb.Size              = Vector3.new(CONFIG.HitboxSize, CONFIG.HitboxSize, CONFIG.HitboxSize)
    hb.Transparency      = CONFIG.Transparency
    hb.Color             = Color3.fromRGB(255, 0, 0)
    hb.Material          = Enum.Material.Neon
    hb.CanCollide        = false
    hb.CanQuery          = false    -- không chặn raycast
    hb.CanTouch          = false
    hb.Anchored          = true
    hb.Massless          = true
    hb.Parent            = hitboxFolder

    -- Gắn vào nhân vật để follow
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = hb
    weld.Part1 = hrp
    weld.Parent = hb

    -- Đặt vị trí ban đầu
    hb.CFrame = hrp.CFrame

    -- Lưu trữ
    tracked[plr] = {hitbox = hb, char = char, weld = weld}
end

local function removeHitbox(plr)
    if tracked[plr] then
        if tracked[plr].hitbox then tracked[plr].hitbox:Destroy() end
        if tracked[plr].weld then tracked[plr].weld:Destroy() end
        tracked[plr] = nil
    end
end

-- ================= CẬP NHẬT HITBOX =================
local function updateHitboxes()
    for plr, data in pairs(tracked) do
        local char, hrp = getCharacter(plr)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hrp or not hum or hum.Health <= 0 then
            removeHitbox(plr)
            continue
        end

        -- Kiểm tra đồng đội
        if isTeammate(plr) then
            if data.hitbox then data.hitbox.Transparency = 1 end
            continue
        end

        -- Kiểm tra FOV
        local inFov = withinFOV(hrp)
        local visible = isVisible(hrp)

        if CONFIG.Enabled and inFov and visible then
            data.hitbox.Size = Vector3.new(CONFIG.HitboxSize, CONFIG.HitboxSize, CONFIG.HitboxSize)
            data.hitbox.Transparency = CONFIG.Transparency
            data.hitbox.CanQuery = false
        else
            data.hitbox.Size = Vector3.new(0.1, 0.1, 0.1)
            data.hitbox.Transparency = 1
        end
    end
end

-- ================= XỬ LÝ PLAYER =================
local function onCharacterAdded(plr, char)
    -- Đợi HumanoidRootPart xuất hiện
    local hrp = char:WaitForChild("HumanoidRootPart", 5)
    if not hrp then return end
    local hum = char:WaitForChild("Humanoid", 3)
    if not hum then return end

    createHitbox(plr, char)

    -- Theo dõi khi chết
    hum.Died:Connect(function()
        removeHitbox(plr)
    end)
end

local function onPlayerAdded(plr)
    if plr == LocalPlayer then return end
    if plr.Character then
        onCharacterAdded(plr, plr.Character)
    end
    plr.CharacterAdded:Connect(function(char)
        onCharacterAdded(plr, char)
    end)
end

-- ================= KHỞI TẠO =================
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer then
        onPlayerAdded(plr)
    end
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(plr)
    removeHitbox(plr)
end)

-- ================= VÒNG LẶP CHÍNH =================
local heartbeatConn = RunService.Heartbeat:Connect(function()
    updateHitboxes()
end)

-- ================= API ĐIỀU KHIỂN =================
_G.HitboxExpander = {
    SetEnabled = function(state) CONFIG.Enabled = state end,
    SetSize = function(size) CONFIG.HitboxSize = size end,
    SetFOV = function(radius) CONFIG.FOVRadius = radius; currentFOV = radius end,
    SetTransparency = function(t) CONFIG.Transparency = t end,
    SetTeamCheck = function(state) CONFIG.TeamCheck = state end,
    SetWallCheck = function(state) CONFIG.WallCheck = state end,
    GetTracked = function() return tracked end,
    Destroy = function()
        if heartbeatConn then heartbeatConn:Disconnect() end
        for plr in pairs(tracked) do removeHitbox(plr) end
        hitboxFolder:Destroy()
    end,
}

print("[+] HitboxExpander loaded. _G.HitboxExpander để điều khiển.")
