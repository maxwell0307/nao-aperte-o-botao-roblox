local Players=game:GetService('Players')
local RunService=game:GetService('RunService')
local HttpService=game:GetService('HttpService')
local Points=require(script.Parent.PointsService)
local Wins=require(script.Parent.WinRecords)
local Shield=require(script.Parent.ShieldService)
local Revive=require(script.Parent.ReviveManager)
local M={Config={Duration=60,Radius=78,CourseX=1550,FloorY=100,SlimeY=40,ArenaRadius=52,
 DropFirst=10,DropEvery=7,DropWarning=3,GrabRange=6,GrabDuration=1.2,GrabCooldown=3,KnockSpeedLower=30,KnockSpeedUpper=14,KnockDurationLower=.7,KnockDurationUpper=0,ForceDuration=.12}}

function M.Run(map,state,finished,activator)
 local cfg=M.Config local origin=Vector3.new(cfg.CourseX,cfg.FloorY,0)
 local folder=Instance.new('Folder') folder.Name='SaltosEspetaculares' folder.Parent=workspace
 local active,participants,links,sectors,holds,heldBy,lastGrab={},{},{},{},{},{},{}
 local done=false local start=os.clock() local lowAngle=0 local highAngle=1.4 local remainingSlices=8 local warnSector=nil local nextDrop=cfg.DropFirst
 local colors={Color3.fromRGB(85,176,219),Color3.fromRGB(112,196,224),Color3.fromRGB(236,164,191),Color3.fromRGB(241,197,113)}
 local function part(name,size,cf,color,collide)
  local p=Instance.new('Part') p.Name=name p.Size=size p.CFrame=cf p.Color=color p.Anchored=true
  p.Material=Enum.Material.Plastic p.Reflectance=0 p.CanCollide=collide p.CanTouch=collide p.Parent=folder return p
 end
 local up=Vector3.yAxis local radial=cfg.ArenaRadius*math.cos(math.pi/8) local sideLength=cfg.ArenaRadius*math.sin(math.pi/8)
 for i=1,8 do
  local angle=(i-1)*math.pi/4 local u=Vector3.new(math.cos(angle),0,math.sin(angle)) local v=u:Cross(up)
  local model=Instance.new('Model') model.Name='Fatia '..i
  local sector={model=model,parts={},angle=angle,state='solid',color=colors[(i-1)%#colors+1]}
  for _,side in {-1,1} do
   local wedge=Instance.new('WedgePart') wedge.Name='Piso' wedge.Size=Vector3.new(2,sideLength,radial)
   wedge.CFrame=CFrame.fromMatrix(origin+u*radial/2+v*side*sideLength/2,up*side,v*side,u)
   wedge.Anchored=true wedge.Material=Enum.Material.Plastic wedge.Color=sector.color wedge.Parent=model
   table.insert(sector.parts,{part=wedge,base=wedge.CFrame})
  end
  local seam=Instance.new('Part') seam.Name='União central' seam.Size=Vector3.new(.45,2,radial)
  seam.CFrame=CFrame.lookAt(origin+u*radial/2,origin+u*radial) seam.Anchored=true seam.Material=Enum.Material.Plastic seam.Color=sector.color seam.Parent=model
  table.insert(sector.parts,{part=seam,base=seam.CFrame}) model.Parent=folder sectors[i]=sector
 end
 local pillar=part('Coluna central',Vector3.new(8,28,8),CFrame.new(origin+Vector3.new(0,15,0)),Color3.fromRGB(227,153,191),true)
 local slime=part('Gosma rosa',Vector3.new(145,2,145),CFrame.new(cfg.CourseX,cfg.SlimeY-1,0),Color3.fromRGB(231,124,176),false)
 slime.Transparency=.18 slime.CanQuery=false
 local lower=part('Barra inferior',Vector3.new(3,2,2*cfg.ArenaRadius+8),CFrame.new(origin+Vector3.new(0,3,0)),Color3.fromRGB(226,122,170),false)
 local upper=part('Barra superior',Vector3.new(4,5,2*cfg.ArenaRadius+8),CFrame.new(origin+Vector3.new(0,10,0)),Color3.fromRGB(115,193,211),true)
 lower.CanTouch=true upper.CanTouch=true lower.CanQuery=false upper.CanQuery=false
 local roundId=HttpService:GenerateGUID(false)
 local grab=Instance.new('RemoteEvent') grab.Name='JumpFinalGrab' grab.Parent=game.ReplicatedStorage
 local function release(p)
  local hold=holds[p] if not hold then return end holds[p]=nil heldBy[hold.target]=nil
  for _,obj in hold.objects do if obj.Parent then obj:Destroy() end end
  local h=hold.h
  if h and h.Parent then
   if h.WalkSpeed==5 then h.WalkSpeed=hold.walk end
   if h.JumpPower==0 then h.JumpPower=hold.jumpPower end
   if h.JumpHeight==0 then h.JumpHeight=hold.jumpHeight end
  end
 end
 local function releasePlayer(p) release(p) local owner=heldBy[p] if owner then release(owner) end end
 table.insert(links,grab.OnServerEvent:Connect(function(p)
  local r=active[p] local now=os.clock()
  if done or not r or p.Character~=r.char or r.h.Health<=0 or not r.root.Parent or now<(r.safeUntil or 0) or holds[p] or heldBy[p] or now-(lastGrab[p] or -100)<cfg.GrabCooldown then return end
  lastGrab[p]=now local nearest,dist=nil,cfg.GrabRange
  for target,t in active do
   if target~=p and not heldBy[target] and not holds[target] and target.Character==t.char and t.h.Health>0 and t.root.Parent and now>=(t.safeUntil or 0) then
    local d=(t.root.Position-r.root.Position).Magnitude if d<dist then nearest=target dist=d end
   end
  end
  if not nearest then return end local target=active[nearest]
  local a=Instance.new('Attachment') a.Name='AgarrarA' a.Parent=r.root
  local b=Instance.new('Attachment') b.Name='AgarrarB' b.Parent=target.root
  local rope=Instance.new('RopeConstraint') rope.Name='Agarrão' rope.Attachment0=a rope.Attachment1=b rope.Length=math.max(3,dist-.5) rope.Visible=true rope.Thickness=.12 rope.Parent=r.root
  holds[p]={target=nearest,objects={rope,a,b},h=target.h,walk=target.h.WalkSpeed,jumpPower=target.h.JumpPower,jumpHeight=target.h.JumpHeight}
  heldBy[nearest]=p target.h.WalkSpeed=5 target.h.JumpPower=0 target.h.JumpHeight=0 target.h.Jump=false
  task.delay(cfg.GrabDuration,function() release(p) end)
 end))
 for _,p in Players:GetPlayers() do
  local c=p.Character local root=c and c:FindFirstChild('HumanoidRootPart') local h=c and c:FindFirstChildOfClass('Humanoid')
  if root and h and h.Health>0 and (p==activator or (Vector2.new(root.Position.X,root.Position.Z).Magnitude<=cfg.Radius and root.Position.Y>-5 and root.Position.Y<120)) then
   active[p]={char=c,root=root,h=h} table.insert(participants,p)
   p:SetAttribute('RoundResult','Active') p:SetAttribute('RoundMessage','PULE AS BARRAS E NÃO CAIA!') Shield.Begin(p,roundId)
  end
 end
 table.sort(participants,function(a,b) return a.UserId<b.UserId end)
 for i,p in participants do
  local angle=(i-1)*math.pi*2/math.max(#participants,1)+.08 local dest=origin+Vector3.new(math.cos(angle)*33,5,math.sin(angle)*33)
  local r=active[p] r.char:PivotTo(CFrame.new(dest)) r.root.AssemblyLinearVelocity=Vector3.zero
 end
 local function releaseKnockControl(r,knock)
  if r.knock~=knock or knock.controlReleased then return end
  knock.controlReleased=true
  if knock.h and knock.h.Parent then knock.h.PlatformStand=knock.wasPlatformStand end
 end
 local function releaseKnockForce(knock)
  if knock.velocity then knock.velocity:Destroy() knock.velocity=nil end
  if knock.attachment then knock.attachment:Destroy() knock.attachment=nil end
 end
 local function finishKnock(r)
  local knock=r.knock if not knock then return end
  releaseKnockControl(r,knock) releaseKnockForce(knock) r.knock=nil
 end
 local function remove(p,r)
  if not active[p] then return end releasePlayer(p) finishKnock(r) active[p]=nil Shield.Finish(p)
  local offered=Revive.Offer(p,roundId,r.char,function(char,root,h)
   if done or not folder.Parent then return false end
   if remainingSlices>2 and not warnSector and nextDrop-(os.clock()-start)<4 then return false end
   local best,score local old=r.root.Position
   for _,sector in sectors do
    if sector.state=='solid' and sector~=warnSector then
     local angle=sector.angle+.08 local pos=origin+Vector3.new(math.cos(angle)*33,5,math.sin(angle)*33)
     local occupied=false for other,record in active do if other~=p and record.root.Parent and (record.root.Position-pos).Magnitude<7 then occupied=true break end end
     local params=RaycastParams.new() params.FilterType=Enum.RaycastFilterType.Include params.FilterDescendantsInstances={sector.model}
     local hit=workspace:Raycast(pos,Vector3.new(0,-10,0),params)
     local distance=(pos-old).Magnitude
     if not occupied and hit and hit.Instance.CanCollide and (not score or distance<score) then best=pos score=distance end
    end
   end
   if not best then return false end char:PivotTo(CFrame.new(best)) root.AssemblyLinearVelocity=Vector3.zero
   if (root.Position-best).Magnitude>8 then return false end
   r.char=char r.root=root r.h=h r.safeUntil=os.clock()+3.5 active[p]=r
   local immunity={}
   for _,body in char:GetDescendants() do if body:IsA('BasePart') then
    for _,bar in {lower,upper} do local n=Instance.new('NoCollisionConstraint') n.Part0=body n.Part1=bar n.Parent=body table.insert(immunity,n) end
   end end
   task.delay(3.5,function() for _,n in immunity do n:Destroy() end end)
   p:SetAttribute('RoundResult','Active') p:SetAttribute('RoundMessage','VOCÊ REVIVEU! PULE AS BARRAS!') return true
  end,function() p:SetAttribute('RoundResult',p.Parent==Players and 'Defeat' or 'Left') Wins.Result(p,false) end)
  if offered then p:SetAttribute('RoundResult','RevivePending') return end
  p:SetAttribute('RoundResult',p.Parent==Players and 'Defeat' or 'Left') Wins.Result(p,false)
  if p.Parent==Players and p.Character==r.char then task.defer(function() if p.Parent==Players and p.Character==r.char then p:LoadCharacterAsync() end end) end
 end
 local function stop(reward)
  if done or (reward and Revive.HasPending(roundId)) then return end done=true
  local owners={} for p in holds do table.insert(owners,p) end for _,p in owners do release(p) end
  for _,link in links do link:Disconnect() end grab:Destroy()
  local winners={} local lobby=workspace:FindFirstChild('SpawnLobby',true)
  for p,r in active do
   finishKnock(r) Shield.Finish(p)
   if reward and p.Parent==Players and p.Character==r.char and r.h.Health>0 then
    p:SetAttribute('RoundResult','Victory') Points.AddCoins(p,15) Points.Add(p,10) Wins.Result(p,true)
    p:SetAttribute('RoundMessage','VITÓRIA! +15 moedas') table.insert(winners,p.DisplayName)
   end
   if p.Parent==Players and p.Character==r.char and r.h.Health>0 then r.char:PivotTo(lobby and lobby.CFrame+Vector3.new(0,4,0) or CFrame.new(0,12,0)) r.root.AssemblyLinearVelocity=Vector3.zero end
  end
  folder:Destroy() state:SetAttribute('EventActive',false) state:SetAttribute('Phase','Results')
  state:SetAttribute('Result',#winners>0 and ('VENCEDORES: '..table.concat(winners,', ')) or 'RODADA SEM VENCEDOR')
  if reward then task.delay(5,finished) end
 end
 local function chooseSector()
  local choices={}
  for i,sector in sectors do if sector.state=='solid' then
   local prev=sectors[(i-2)%8+1] local next=sectors[i%8+1]
   if remainingSlices==8 or prev.state~='solid' or next.state~='solid' then table.insert(choices,sector) end
  end end
  return #choices>0 and choices[Random.new():NextInteger(1,#choices)] or nil
 end
 local function hitBar(p,r,bar,now)
  if now<(r.safeUntil or 0) or now-(r.lastHit or -10)<.8 then return end
  local q=bar.CFrame:PointToObjectSpace(r.root.Position) local half=bar.Size/2
  if math.abs(q.X)>half.X+1.1 or math.abs(q.Y)>half.Y+2.3 or math.abs(q.Z)>half.Z+1 then return end
  r.lastHit=now if Shield.Absorb(p,'Block') then return end
  releasePlayer(p) finishKnock(r)
  local offset=r.root.Position-origin local dir=Vector3.new(offset.X,0,offset.Z)
  if dir.Magnitude<1 then dir=bar.CFrame.RightVector else dir=dir.Unit end
  local knockSpeed=bar==upper and cfg.KnockSpeedUpper or cfg.KnockSpeedLower
  local knockDuration=bar==upper and cfg.KnockDurationUpper or cfg.KnockDurationLower
  local attachment=Instance.new('Attachment') attachment.Name='ImpulsoBarraA' attachment.Parent=r.root
  local velocity=Instance.new('LinearVelocity') velocity.Name='ImpulsoBarra' velocity.Attachment0=attachment
  velocity.RelativeTo=Enum.ActuatorRelativeTo.World velocity.VelocityConstraintMode=Enum.VelocityConstraintMode.Vector
  velocity.ForceLimitsEnabled=true velocity.ForceLimitMode=Enum.ForceLimitMode.PerAxis
  local force=math.clamp(r.root.AssemblyMass*2500,10000,1000000)
  velocity.MaxAxesForce=Vector3.new(force,0,force) velocity.VectorVelocity=dir*knockSpeed velocity.Parent=r.root
  local knock={velocity=velocity,attachment=attachment,h=r.h,wasPlatformStand=r.h.PlatformStand,untilTime=now+cfg.ForceDuration,controlUntil=now+knockDuration}
  r.knock=knock
  if knockDuration>0 then r.h.PlatformStand=true r.h.Jump=false end
  r.root:ApplyImpulse((dir*knockSpeed+Vector3.new(0,5,0))*r.root.AssemblyMass)
  task.delay(knockDuration,function() if r.knock==knock then releaseKnockControl(r,knock) end end)
  task.delay(cfg.ForceDuration,function() if r.knock==knock then releaseKnockForce(knock) end end)
  task.delay(math.max(knockDuration,cfg.ForceDuration),function() if r.knock==knock then finishKnock(r) end end)
 end
 for _,bar in {lower,upper} do
  table.insert(links,bar.Touched:Connect(function(body)
   local character=body and body:FindFirstAncestorOfClass('Model')
   local p=character and Players:GetPlayerFromCharacter(character) local r=p and active[p]
   if r and r.char==character then hitBar(p,r,bar,os.clock()) end
  end))
 end
 start=os.clock() state:SetAttribute('EventEndsAt',workspace:GetServerTimeNow()+cfg.Duration)
 table.insert(links,RunService.Heartbeat:Connect(function(dt)
  if done then return end local now=os.clock() local elapsed=now-start
  lowAngle+=math.min(dt,.1)*math.min(.65+elapsed*.0125,1.4)
  highAngle+=math.min(dt,.1)*math.min(.4+elapsed*.008,1.0)
  lower.CFrame=CFrame.new(origin+Vector3.new(0,3,0))*CFrame.Angles(0,lowAngle,0)
  upper.CFrame=CFrame.new(origin+Vector3.new(0,10,0))*CFrame.Angles(0,highAngle,0)
  if remainingSlices>2 and not warnSector and elapsed>=nextDrop-cfg.DropWarning then
   warnSector=chooseSector()
   if warnSector then for p in active do p:SetAttribute('RoundMessage','UMA FATIA VAI CAIR!') end end
  end
  if warnSector then
   for _,item in warnSector.parts do item.part.CFrame=item.base+Vector3.new(0,.12*math.sin(elapsed*25),0) item.part.Color=(math.floor(elapsed*7)%2==0) and Color3.new(1,1,1) or warnSector.color end
   if elapsed>=nextDrop then
    local falling=warnSector warnSector=nil falling.state='falling' falling.dropped=elapsed remainingSlices-=1 nextDrop+=cfg.DropEvery
    for _,item in falling.parts do item.part.CanCollide=false item.part.CanTouch=false item.part.CanQuery=false end
   end
  end
  for _,sector in sectors do if sector.state=='falling' then
   local age=elapsed-sector.dropped for _,item in sector.parts do item.part.CFrame=item.base+Vector3.new(0,-age*age*12,0) end
   if age>=2.5 then sector.state='gone' sector.model:Destroy() end
  end end
  local count=0
  for p,r in active do
   if r.knock and now>=r.knock.controlUntil then releaseKnockControl(r,r.knock) end
   if r.knock and now>=r.knock.untilTime then releaseKnockForce(r.knock) end
   if r.knock and now>=math.max(r.knock.untilTime,r.knock.controlUntil) then finishKnock(r) end
   if p.Parent~=Players or p.Character~=r.char or r.h.Health<=0 or not r.root.Parent then remove(p,r)
   elseif r.root.Position.Y<=cfg.SlimeY+1 and now>=(r.safeUntil or 0) then r.h.Health=0 remove(p,r)
   else count+=1 hitBar(p,r,lower,now) hitBar(p,r,upper,now) end
  end
  state:SetAttribute('Alive',count)
  if elapsed>=cfg.Duration or count==0 then stop(true) end
 end))
 return function() stop(false) end
end
return M

