local Players    = game:GetService("Players")
local UIS        = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid")
local animator  = humanoid:WaitForChild("Animator")
local rootPart  = character:WaitForChild("HumanoidRootPart")

local LIFTOFF_ANIM_ID  = "rbxassetid://110669288600722"
local FLY_ANIM_ID      = "rbxassetid://87884890337240"
local IDLE_ANIM_ID     = "rbxassetid://94797791950854"
local FWD_ANIM_ID      = "rbxassetid://84659215876159"
local DOWN_ANIM_ID     = "rbxassetid://96265664575218"
local FLY_SOUND_ID     = "rbxassetid://139095330035399"
local LIFT_SPEED       = 120
local LIFT_TIME        = 0.35
local SPEED_BASE       = 120
local SPEED_MAX        = 380
local ACCEL_TIME       = 12
local SPEED_RESET_TIME = 2
local HOVER_DRIFT      = 0.4
local TILT_PITCH_MAX   = 55
local TILT_ROLL_MAX    = 40
local TILT_AD_BOOST    = 0.25
local STRAFE_SPEED     = 30
local TILT_SMOOTH      = 12
local TILT_RETURN      = 6
local TILT_DOWN        = 45
local GYRO_P           = 180
local GYRO_D           = 30
local SWAY_AMOUNT      = 0.8
local SWAY_SPEED       = 1.2

local flying       = false
local liftingOff   = false
local bv, bg       = nil, nil
local liftTrack    = nil
local flyTrack     = nil
local idleTrack    = nil
local fwdTrack     = nil
local downTrack    = nil
local currentAnim  = "none"
local currentPitch = 0
local currentRoll  = 0
local lastAngleX   = 0
local currentSpeed = SPEED_BASE
local flyTime      = 0
local idleTime     = 0
local swayTime     = 0
local healthConn   = nil

local DISABLED_STATES = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
}

local flySound = Instance.new("Sound")
flySound.SoundId = FLY_SOUND_ID
flySound.Looped  = true
flySound.Volume  = 4
flySound.Parent  = rootPart

local function loadAnims()
	local function make(id, looped, priority)
		local a = Instance.new("Animation")
		a.AnimationId = id
		local t = animator:LoadAnimation(a)
		t.Priority = priority or Enum.AnimationPriority.Action3
		t.Looped   = looped
		return t
	end
	liftTrack  = make(LIFTOFF_ANIM_ID, false, Enum.AnimationPriority.Action4)
	flyTrack   = make(FLY_ANIM_ID,     true)
	idleTrack  = make(IDLE_ANIM_ID,    true)
	fwdTrack   = make(FWD_ANIM_ID,     true)
	downTrack  = make(DOWN_ANIM_ID,    true)
end
loadAnims()

local function switchAnim(name)
	if currentAnim == name then return end
	currentAnim = name
	if flyTrack  and flyTrack.IsPlaying  then flyTrack:Stop(0.2)  end
	if idleTrack and idleTrack.IsPlaying then idleTrack:Stop(0.2) end
	if fwdTrack  and fwdTrack.IsPlaying  then fwdTrack:Stop(0.2)  end
	if downTrack and downTrack.IsPlaying then downTrack:Stop(0.2) end
	if name == "idle" and idleTrack then idleTrack:Play(0.2) end
	if name == "fly"  and flyTrack  then flyTrack:Play(0.2)  end
	if name == "fwd"  and fwdTrack  then fwdTrack:Play(0.2)  end
	if name == "down" and downTrack then downTrack:Play(0.2) end
end

local function setFlyStates(enabled)
	for _, state in ipairs(DISABLED_STATES) do
		humanoid:SetStateEnabled(state, enabled)
	end
end

local function startFlying()
	flying       = true
	liftingOff   = true
	currentAnim  = "none"
	currentPitch = 0
	currentRoll  = 0
	flyTime      = 0
	swayTime     = 0
	currentSpeed = SPEED_BASE
	_G.playerFlying = true
	_G.flySpeed     = SPEED_BASE

	if _G.getCameraAngles then
		lastAngleX = select(1, _G.getCameraAngles())
	end

	setFlyStates(false)
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	if healthConn then healthConn:Disconnect() end
	healthConn = humanoid.HealthChanged:Connect(function()
		if flying then
			humanoid.Health = humanoid.MaxHealth
		end
	end)

	bv          = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = Vector3.new(0, LIFT_SPEED, 0)
	bv.Parent   = rootPart

	bg           = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(4e4, 4e4, 4e4)
	bg.P         = GYRO_P
	bg.D         = GYRO_D
	bg.CFrame    = rootPart.CFrame
	bg.Parent    = rootPart

	if liftTrack then liftTrack:Play(0.1) end

	task.delay(LIFT_TIME, function()
		if not flying then return end
		liftingOff = false
		if liftTrack then liftTrack:Stop(0.2) end
		switchAnim("idle")
		flySound:Play()
	end)
end

local function stopFlying()
	flying       = false
	liftingOff   = false
	currentAnim  = "none"
	currentPitch = 0
	currentRoll  = 0
	flyTime      = 0
	currentSpeed = SPEED_BASE
	_G.playerFlying = false
	_G.flySpeed     = 0

	if healthConn then healthConn:Disconnect(); healthConn = nil end

	flySound:Stop()
	setFlyStates(true)
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)

	if bv         then bv:Destroy(); bv = nil end
	if bg         then bg:Destroy(); bg = nil end
	if liftTrack  then liftTrack:Stop(0.2)    end
	if flyTrack   then flyTrack:Stop(0.2)     end
	if idleTrack  then idleTrack:Stop(0.2)    end
	if fwdTrack   then fwdTrack:Stop(0.2)     end
	if downTrack  then downTrack:Stop(0.2)    end
end

UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F then
		if not flying then startFlying() else stopFlying() end
	end
end)

local lastState = nil
RunService.Heartbeat:Connect(function(dt)
	if not flying then return end

	local state = humanoid:GetState()
	if state ~= Enum.HumanoidStateType.Physics and state ~= lastState then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	lastState = state

	if not bv then return end
	if liftingOff then
		bv.Velocity = Vector3.new(0, LIFT_SPEED, 0)
		return
	end

	swayTime = swayTime + dt

	local camAngleX, camAngleY = 0, 0
	if _G.getCameraAngles then
		camAngleX, camAngleY = _G.getCameraAngles()
	end

	local angleDelta = camAngleX - lastAngleX
	if angleDelta >  180 then angleDelta = angleDelta - 360 end
	if angleDelta < -180 then angleDelta = angleDelta + 360 end
	lastAngleX = camAngleX

	local camCF     = CFrame.Angles(0, math.rad(camAngleX), 0) * CFrame.Angles(math.rad(camAngleY), 0, 0)
	local fullFwd   = camCF:VectorToWorldSpace(Vector3.new(0, 0, -1))
	local flatFwd   = Vector3.new(fullFwd.X, 0, fullFwd.Z)
	if flatFwd.Magnitude > 0.01 then flatFwd = flatFwd.Unit end
	local camRight  = camCF:VectorToWorldSpace(Vector3.new(1, 0, 0))
	local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
	if flatRight.Magnitude > 0.01 then flatRight = flatRight.Unit end

	local wDown    = UIS:IsKeyDown(Enum.KeyCode.W)
	local sDown    = UIS:IsKeyDown(Enum.KeyCode.S)
	local aDown    = UIS:IsKeyDown(Enum.KeyCode.A)
	local dDown    = UIS:IsKeyDown(Enum.KeyCode.D)
	local upDown   = UIS:IsKeyDown(Enum.KeyCode.Space)
	local downDown = UIS:IsKeyDown(Enum.KeyCode.LeftControl)

	local dir = Vector3.zero
	if wDown    then dir += fullFwd              end
	if sDown    then dir -= fullFwd              end
	if upDown   then dir += Vector3.new(0, 1, 0) end
	if downDown then dir -= Vector3.new(0, 1, 0) end

	local strafeDir = Vector3.zero
	if aDown and not dDown then strafeDir = -flatRight end
	if dDown and not aDown then strafeDir =  flatRight end

	local moving    = dir.Magnitude > 0.1 or strafeDir.Magnitude > 0.1
	local goingDown = downDown and not upDown
	local goingBack = sDown and not wDown and not aDown and not dDown

	if not moving then
		switchAnim("idle")
	elseif goingDown then
		switchAnim("down")
	elseif goingBack then
		switchAnim("fly")
	else
		switchAnim("fwd")
	end

	if moving then
		flyTime  = flyTime + dt
		idleTime = 0
		local t  = math.clamp(flyTime / ACCEL_TIME, 0, 1)
		currentSpeed = SPEED_BASE + (SPEED_MAX - SPEED_BASE) * (t*t*(3-2*t))
	else
		idleTime = idleTime + dt
		if idleTime >= SPEED_RESET_TIME then
			flyTime      = math.max(0, flyTime - dt * 2)
			local t      = math.clamp(flyTime / ACCEL_TIME, 0, 1)
			currentSpeed = SPEED_BASE + (SPEED_MAX - SPEED_BASE) * (t*t*(3-2*t))
		end
	end
	_G.flySpeed = currentSpeed

	local vel = Vector3.new(0, HOVER_DRIFT, 0)
	if dir.Magnitude > 0.1 then vel = dir.Unit * currentSpeed end
	if strafeDir.Magnitude > 0.1 then vel += strafeDir * STRAFE_SPEED end
	bv.Velocity = vel

	local turnRate   = math.clamp(angleDelta / math.max(dt, 0.001), -300, 300)
	local baseRoll   = math.clamp(turnRate / 300, -1, 1) * -TILT_ROLL_MAX
	local adBoost    = 0
	if aDown and not dDown then adBoost =  TILT_ROLL_MAX * TILT_AD_BOOST end
	if dDown and not aDown then adBoost = -TILT_ROLL_MAX * TILT_AD_BOOST end
	local targetRoll = baseRoll + adBoost

	local targetPitch = 0
	if wDown or sDown then
		local camPitch = math.clamp(camAngleY, -TILT_PITCH_MAX, TILT_PITCH_MAX)
		targetPitch = wDown and camPitch or -camPitch
	end
	if downDown and not upDown then targetPitch = targetPitch + TILT_DOWN end

	local pitchSpeed = (math.abs(targetPitch) > math.abs(currentPitch)) and TILT_SMOOTH or TILT_RETURN
	local rollSpeed  = (math.abs(targetRoll)  > math.abs(currentRoll))  and TILT_SMOOTH or TILT_RETURN
	currentPitch = currentPitch + (targetPitch - currentPitch) * (1 - math.exp(-pitchSpeed * dt))
	currentRoll  = currentRoll  + (targetRoll  - currentRoll)  * (1 - math.exp(-rollSpeed  * dt))

	local sway = not moving and math.sin(swayTime * SWAY_SPEED) * SWAY_AMOUNT or 0

	local baseCF = CFrame.lookAt(rootPart.Position, rootPart.Position + flatFwd)
	bg.CFrame = baseCF * CFrame.Angles(math.rad(currentPitch), 0, math.rad(currentRoll + sway))
end)

player.CharacterAdded:Connect(function(c)
	character = c
	humanoid  = c:WaitForChild("Humanoid")
	animator  = humanoid:WaitForChild("Animator")
	rootPart  = c:WaitForChild("HumanoidRootPart")
	flying = false; bv = nil; bg = nil
	currentAnim = "none"; currentPitch = 0; currentRoll = 0
	flyTime = 0; currentSpeed = SPEED_BASE; swayTime = 0
	_G.playerFlying = false; _G.flySpeed = 0

	flySound:Destroy()
	flySound = Instance.new("Sound")
	flySound.SoundId = FLY_SOUND_ID
	flySound.Looped  = true
	flySound.Volume  = 4
	flySound.Parent  = rootPart

	loadAnims()
end)
