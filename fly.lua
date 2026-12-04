if not game:IsLoaded() then game.Loaded:Wait() end
local P=game:GetService("Players")
local R=game:GetService("RunService")
local U=game:GetService("UserInputService")
if getgenv().FC then pcall(getgenv().FC) end
local pl=P.LocalPlayer
local pg=pl:WaitForChild("PlayerGui")
local spd,turbo,on,idx=160,380,false,1
local A={
	{n="VUELO",id="rbxassetid://102395666091912",p=0},
	{n="PLANEO",id="rbxassetid://73293817715118",p=0},
	{n="PICADO",id="rbxassetid://114894735088933",p=-35},
	{n="FLOTAR",id="rbxassetid://105615965391929",p=0},
}
local H={W=0,A=0,S=0,D=0,U=0,N=0,T=0}
local lv,ao,tl,loop,tracks,cur
local function gr() local c=pl.Character return c and c.HumanoidRootPart end
local function gh() local c=pl.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function mk(c,p,pa) local o=Instance.new(c) for k,v in pairs(p) do o[k]=v end o.Parent=pa return o end
local function cr(o,r) mk("UICorner",{CornerRadius=UDim.new(0,r)},o) end

local g=mk("ScreenGui",{Name="Fly",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=999},pg)
local pn=mk("Frame",{Size=UDim2.fromOffset(220,262),Position=UDim2.new(0,20,0,90),BackgroundColor3=Color3.fromRGB(10,13,22),BackgroundTransparency=.06},g)
cr(pn,14)
mk("UIStroke",{Color=Color3.fromRGB(50,120,230),Thickness=1.5,Transparency=.2,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},pn)
local hd=mk("TextButton",{Size=UDim2.new(1,0,0,32),BackgroundColor3=Color3.fromRGB(16,22,36),Text="✥  VUELO",Font=Enum.Font.GothamBold,TextSize=13,TextColor3=Color3.fromRGB(150,205,255),AutoButtonColor=false},pn)
cr(hd,14)

local fb=mk("TextButton",{Size=UDim2.fromOffset(196,44),Position=UDim2.fromOffset(12,38),BackgroundColor3=Color3.fromRGB(140,35,45),Text="VUELO: OFF",Font=Enum.Font.GothamBlack,TextSize=15,TextColor3=Color3.fromRGB(255,205,205),AutoButtonColor=false},pn)
cr(fb,10)
local function paint(v)
	fb.Text=v and "VUELO: ON" or "VUELO: OFF"
	fb.BackgroundColor3=v and Color3.fromRGB(20,115,60) or Color3.fromRGB(140,35,45)
	fb.TextColor3=v and Color3.fromRGB(195,255,220) or Color3.fromRGB(255,205,205)
end

local function small(t,x,y,w,h,pa,cbk)
	local b=mk("TextButton",{Size=UDim2.fromOffset(w,h),Position=UDim2.fromOffset(x,y),BackgroundColor3=Color3.fromRGB(26,34,52),Text=t,Font=Enum.Font.GothamBold,TextSize=12,TextColor3=Color3.fromRGB(210,225,245),AutoButtonColor=false},pa)
	cr(b,8) b.MouseButton1Click:Connect(cbk) return b
end

local sp=mk("TextLabel",{Size=UDim2.fromOffset(104,28),Position=UDim2.fromOffset(52,92),BackgroundTransparency=1,Text="VEL: 160",Font=Enum.Font.GothamBold,TextSize=12,TextColor3=Color3.fromRGB(140,210,255)},pn)
local function st(d) spd=math.clamp(spd+d,60,800) turbo=spd*2.5 sp.Text="VEL: "..spd end
small("-",12,92,34,28,pn,function() st(-50) end)
small("+",162,92,34,28,pn,function() st(50) end)
local tbb=small("TURBO: OFF",12,128,196,28,pn,function() end)
local tOn=false
tbb.MouseButton1Click:Connect(function()
	tOn=not tOn
	tbb.Text="TURBO: "..(tOn and "ON" or "OFF")
	tbb.TextColor3=tOn and Color3.fromRGB(120,255,170) or Color3.fromRGB(210,225,245)
end)

local abs={}
local function rp() for i,b in ipairs(abs) do b.BackgroundColor3=(i==idx) and Color3.fromRGB(35,95,190) or Color3.fromRGB(26,34,52) end end
for i,m in ipairs(A) do
	local col=(i-1)%2
	local row=math.floor((i-1)/2)
	abs[i]=small(m.n,12+col*102,164+row*34,94,28,pn,function() if on then sm(i) else idx=i rp() end end)
end

local pd=mk("Frame",{Size=UDim2.fromOffset(160,160),Position=UDim2.new(0,16,1,-216),BackgroundTransparency=1},g)
local function pb(t,x,y,k,pa)
	local b=mk("TextButton",{Size=UDim2.fromOffset(50,50),Position=UDim2.fromOffset(x,y),BackgroundColor3=Color3.fromRGB(20,30,50),BackgroundTransparency=.2,Text=t,Font=Enum.Font.GothamBold,TextSize=18,TextColor3=Color3.fromRGB(160,210,255),AutoButtonColor=false},pa)
	cr(b,10)
	b.MouseButton1Down:Connect(function() H[k]=1 end)
	b.MouseButton1Up:Connect(function() H[k]=0 end)
	b.MouseLeave:Connect(function() H[k]=0 end)
end
pb("▲",55,0,"W",pd) pb("◀",0,55,"A",pd) pb("▼",55,110,"S",pd) pb("▶",110,55,"D",pd)
local sd=mk("Frame",{Size=UDim2.fromOffset(50,160),Position=UDim2.new(1,-66,1,-216),BackgroundTransparency=1},g)
pb("↑",0,0,"U",sd) pb("↓",0,55,"N",sd) pb("»",0,110,"T",sd)

-- arrastrar
local dr,ds,dp
hd.InputBegan:Connect(function(i)
	if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
		dr=true ds=i.Position dp=pn.AbsolutePosition
	end
end)
U.InputChanged:Connect(function(i)
	if dr and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
		local d=i.Position-ds
		pn.Position=UDim2.fromOffset(math.clamp(dp.X+d.X,0,9999),math.clamp(dp.Y+d.Y,0,9999))
	end
end)
U.InputEnded:Connect(function(i)
	if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dr=false end
end)

local function stp() if cur then cur:Stop(.15) cur=nil end end
local function sm(i) idx=i stp() if tracks[i] then tracks[i]:Play(.15) cur=tracks[i] end rp() end

local function off()
	if not on then return end
	on=false paint(false)
	if loop then loop:Disconnect() loop=nil end
	stp() tracks={}
	if lv then lv:Destroy() lv=nil end
	if ao then ao:Destroy() ao=nil end
	if tl then tl:Destroy() tl=nil end
	local h,r=gh(),gr()
	if h then h.AutoRotate=true pcall(function() h:ChangeState(Enum.HumanoidStateType.Freefall) end) end
	if r then for _,n in ipairs({"FA","FO"}) do local a=r:FindFirstChild(n) if a then a:Destroy() end end end
end

local function on_()
	local r,h=gr(),gh()
	if not r or not h or on then return end
	on=true paint(true)
	h.AutoRotate=false
	pcall(function() h:ChangeState(Enum.HumanoidStateType.Physics) end)
	lv=mk("LinearVelocity",{Attachment0=mk("Attachment",{Name="FA"},r),VelocityConstraintMode=Enum.VelocityConstraintMode.Vector,MaxForce=1e9,VectorVelocity=Vector3.zero},r)
	ao=mk("AlignOrientation",{Attachment0=mk("Attachment",{Name="FO"},r),Mode=Enum.OrientationAlignmentMode.OneAttachment,MaxTorque=1e6,Responsiveness=22,CFrame=r.CFrame.Rotation},r)
	local a1=mk("Attachment",{Position=Vector3.new(.6,0,0)},r)
	local a2=mk("Attachment",{Position=Vector3.new(-.6,0,0)},r)
	tl=mk("Trail",{Attachment0=a1,Attachment1=a2,Lifetime=.4,LightEmission=1,Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(70,160,255)),Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.25),NumberSequenceKeypoint.new(1,1)})},r)
	tracks={}
	local an=h:FindFirstChildOfClass("Animator") or h:WaitForChild("Animator",3)
	if an then
		for i,m in ipairs(A) do
			local ok,t=pcall(function()
				local a=Instance.new("Animation") a.AnimationId=m.id
				local x=an:LoadAnimation(a) x.Priority=Enum.AnimationPriority.Action4 x.Looped=true
				return x
			end)
			tracks[i]=ok and t or nil
		end
	end
	sm(idx)
	loop=R.Heartbeat:Connect(function(dt)
		local rr,hh=gr(),gh()
		if not rr or not hh or not on then return end
		if hh:GetState()~=Enum.HumanoidStateType.Physics then pcall(function() hh:ChangeState(Enum.HumanoidStateType.Physics) end) end
		local cam=workspace.CurrentCamera
		local d=Vector3.zero
		if H.W==1 then d+=cam.CFrame.LookVector end
		if H.S==1 then d-=cam.CFrame.LookVector end
		if H.D==1 then d+=cam.CFrame.RightVector end
		if H.A==1 then d-=cam.CFrame.RightVector end
		if H.U==1 then d+=Vector3.yAxis end
		if H.N==1 then d-=Vector3.yAxis end
		if d.Magnitude<.1 and hh.MoveDirection.Magnitude>.1 then d=hh.MoveDirection.Unit end
		local v=d.Magnitude>0 and d.Unit*(tOn and turbo or spd) or Vector3.zero
		lv.VectorVelocity=lv.VectorVelocity:Lerp(v,math.clamp(8*dt,0,1))
		if d.Magnitude>.05 then
			local goal=CFrame.lookAt(Vector3.zero,d.Unit)*CFrame.Angles(math.rad(A[idx].p),0,0)
			ao.CFrame=ao.CFrame:Lerp(goal,math.clamp(11*dt,0,1))
		end
	end)
end

fb.MouseButton1Click:Connect(function() if on then off() else on_() end end)
rp()

local K={[Enum.KeyCode.W]="W",[Enum.KeyCode.A]="A",[Enum.KeyCode.S]="S",[Enum.KeyCode.D]="D",[Enum.KeyCode.Space]="U",[Enum.KeyCode.LeftShift]="N",[Enum.KeyCode.LeftControl]="T"}
local C={}
C[#C+1]=U.InputBegan:Connect(function(i,pr)
	if pr then return end
	if i.KeyCode==Enum.KeyCode.Q then if on then off() else on_() end
	elseif K[i.KeyCode] then H[K[i.KeyCode]]=1
	else local n=tonumber(i.KeyCode.Name:match("%d")) if n and A[n] then if on then sm(n) else idx=n rp() end end end
end)
C[#C+1]=U.InputEnded:Connect(function(i) if K[i.KeyCode] then H[K[i.KeyCode]]=0 end end)
C[#C+1]=pl.CharacterAdded:Connect(function() off() for k in pairs(H) do H[k]=0 end end)
getgenv().FC=function() pcall(off) for _,c in ipairs(C) do c:Disconnect() end g:Destroy() getgenv().FC=nil end
