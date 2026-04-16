local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS        = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Scriptable

local DIST_DEFAULT    = 18
local DIST_MIN        = 5
local DIST_MAX        = 40
local Y_ANGLE_DEFAULT = -12
local Y_ANGLE_MIN     = -75
local Y_ANGLE_MAX     = 60
local X_SENS          = 0.35
local Y_SENS          = 0.28
local POS_LERP_FLY    = 0.12
local FOV_DEFAULT     = 75
local FOV_FLY         = 82
local FOV_LERP        = 0.06
local SCROLL_SPEED    = 2
local HEAD_OFFSET     = Vector3.new(0, 2.2, 0)
local CAM_TILT_SIDE   = 3
local CAM_TILT_DOWN   = 4
local CAM_TILT_SPEED  = 6

local angleX      = 0
local angleY      = Y_ANGLE_DEFAULT
local camDist     = DIST_DEFAULT
local smoothPos   = Vector3.zero
local currentFOV  = FOV_DEFAULT
local currentTilt = 0
local initialized = false

UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
UIS.MouseIconEnabled = false

UIS.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		camDist = math.clamp(camDist - input.Position.Z * SCROLL_SPEED, DIST_MIN, DIST_MAX)
	end
end)

UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	if not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end

	local delta = UIS:GetMouseDelta()
	angleX = angleX - delta.X * X_SENS
	angleY = math.clamp(angleY - delta.Y * Y_SENS, Y_ANGLE_MIN, Y_ANGLE_MAX)

	local pivot     = root.Position + HEAD_OFFSET
	local rotCF     = CFrame.Angles(0, math.rad(angleX), 0) * CFrame.Angles(math.rad(angleY), 0, 0)
	local targetPos = pivot + rotCF:VectorToWorldSpace(Vector3.new(0, 0, camDist))

	local flying = _G.playerFlying or false

	local targetTilt = 0
	if flying then
		local aDown    = UIS:IsKeyDown(Enum.KeyCode.A)
		local dDown    = UIS:IsKeyDown(Enum.KeyCode.D)
		local downDown = UIS:IsKeyDown(Enum.KeyCode.LeftControl)
		local upDown   = UIS:IsKeyDown(Enum.KeyCode.Space)
		if aDown    and not dDown  then targetTilt = targetTilt + CAM_TILT_SIDE end
		if dDown    and not aDown  then targetTilt = targetTilt - CAM_TILT_SIDE end
		if downDown and not upDown then targetTilt = targetTilt + CAM_TILT_DOWN  end
	end

	local alpha = 1 - math.exp(-CAM_TILT_SPEED * dt)
	currentTilt = currentTilt + (targetTilt - currentTilt) * alpha

	local baseLookCF
	if flying then
		if not initialized then
			smoothPos   = targetPos
			initialized = true
		end
		local posAlpha = 1 - math.exp(-POS_LERP_FLY * 60 * dt)
		smoothPos  = smoothPos:Lerp(targetPos, posAlpha)
		baseLookCF = CFrame.lookAt(smoothPos, pivot)
	else
		initialized = false
		currentTilt = 0
		baseLookCF  = CFrame.lookAt(targetPos, pivot)
	end

	camera.CFrame      = baseLookCF * CFrame.Angles(0, 0, math.rad(currentTilt))
	local targetFOV    = flying and FOV_FLY or FOV_DEFAULT
	currentFOV         = currentFOV + (targetFOV - currentFOV) * (1 - math.exp(-5 * dt))
	camera.FieldOfView = currentFOV
end)

_G.getCameraAngles = function()
	return angleX, angleY
end
