local Players = game:GetService("Players")
local Wallet = require(game.ServerScriptService:WaitForChild("PointsService"))
local zone = workspace:WaitForChild("ZonaAFK"):WaitForChild("Plataforma")
local INTERVALO, RECOMPENSA = 600, 5
local entered = {}
local function inside(player)
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not root then return false end
    local p = zone.CFrame:PointToObjectSpace(root.Position)
    local half = zone.Size / 2
    return math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z
        and p.Y >= half.Y and p.Y <= half.Y + 8
end
Players.PlayerRemoving:Connect(function(player) entered[player] = nil end)
while true do
    local now = os.clock()
    for _, player in Players:GetPlayers() do
        if inside(player) then
            local start = entered[player]
            if not start then
                entered[player] = now
                start = now
            end
            player:SetAttribute('AFKSegundosRestantes', math.max(0, math.ceil(INTERVALO - (now - start))))
            if now - start >= INTERVALO then
                if Wallet.AddCoins(player, RECOMPENSA) then
                    entered[player] = now
                end
            end
        else
            entered[player] = nil
            if player:GetAttribute('AFKSegundosRestantes') ~= nil then player:SetAttribute('AFKSegundosRestantes', nil) end
        end
    end
    task.wait(1)
end
