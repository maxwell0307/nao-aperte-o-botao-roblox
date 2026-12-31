local Players=game:GetService('Players')
local RunService=game:GetService('RunService')
local HttpService=game:GetService('HttpService')
local Points=require(script.Parent.PointsService)
local Wins=require(script.Parent.WinRecords)
local Shield=require(script.Parent.ShieldService)
local Revive=require(script.Parent.ReviveManager)

local M={Config={Duration=60,Radius=78,CourseX=1950,CenterY=100,SlimeY=40,
 Rows=24,Columns=8,HexRadius=5,LayerSpacing=65,VanishDelay=.65,StartSpeed=.08,Acceleration=.003,MaxSpeed=.27}}

function M.Run(map,state,finished,activator)
 local cfg=M.Config local template=game.ServerStorage:FindFirstChild('HexTileTemplate')
 assert(template and template:IsA('MeshPart'),'Molde hexagonal indisponível')
 local folder=Instance.new('Folder') folder.Name='PesNoChao' folder.Parent=workspace
 local active,participants,tiles,byPart,links,warnings={},{},{},{},{},{}
 local done=false local onTouch local phase=0 local angularSpeed=cfg.StartSpeed
 local drumRadius=cfg.Rows*1.5*cfg.HexRadius/(2*math.pi)
 local tileWidth=math.sqrt(3)*cfg.HexRadius local origin=Vector3.new(cfg.CourseX,cfg.CenterY,0)
 local purple=Color3.fromRGB(152,95,194)
 local slime=Instance.new('Part') slime.Name='Gosma roxa' slime.Size=Vector3.new(150,2,150)
 slime.CFrame=CFrame.new(cfg.CourseX,cfg.SlimeY-1,0) slime.Anchored=true slime.CanCollide=false slime.CanTouch=false slime.CanQuery=false
 slime.Color=purple slime.Material=Enum.Material.Plastic slime.Transparency=.15 slime.Parent=folder
 for layer=1,2 do
  local layerOrigin=origin+Vector3.new(0,(layer-1)*cfg.LayerSpacing,0)
  for row=1,cfg.Rows do
  local rowFolder=Instance.new('Folder') rowFolder.Name='Andar '..layer..' Fileira '..row
  for col=1,cfg.Columns do
   local x=(col-(cfg.Columns+1)/2+((row%2)*.5-.25))*tileWidth
   local angle=(row-1)*2*math.pi/cfg.Rows
   local tile=template:Clone() tile.Name='Hexágono'
   tile.Size=Vector3.new(tileWidth-.08,1,2*cfg.HexRadius-.08)
   tile.Color=(col%2==0) and Color3.fromRGB(86,170,222) or Color3.fromRGB(99,184,226)
   tile.Material=Enum.Material.Plastic tile.Reflectance=0 tile.Anchored=true
   tile.CFrame=CFrame.new(layerOrigin+Vector3.new(x,drumRadius*math.cos(angle),drumRadius*math.sin(angle)))*CFrame.Angles(angle,0,0)
   tile.CanCollide=true tile.CanTouch=true tile.CanQuery=true tile.Parent=rowFolder
   local record={part=tile,x=x,origin=layerOrigin,initial=angle,angle=angle,state='intact',color=tile.Color}
   table.insert(tiles,record) byPart[tile]=record
   table.insert(links,tile.Touched:Connect(function(body) if onTouch then onTouch(record,body) end end))
  end
  rowFolder.Parent=folder
  if row%4==0 then task.wait() end
  end
 end
 local roundId=HttpService:GenerateGUID(false)
 for _,p in Players:GetPlayers() do
  local c=p.Character local root=c and c:FindFirstChild('HumanoidRootPart') local h=c and c:FindFirstChildOfClass('Humanoid')
  if root and h and h.Health>0 and (p==activator or (Vector2.new(root.Position.X,root.Position.Z).Magnitude<=cfg.Radius and root.Position.Y>-5 and root.Position.Y<120)) then
   active[p]={char=c,root=root,h=h} table.insert(participants,p)
   p:SetAttribute('RoundResult','Active') p:SetAttribute('RoundMessage','CORRA E NÃO CAIA!') Shield.BeginNoUse(p,roundId)
  end
 end
 table.sort(participants,function(a,b) return a.UserId<b.UserId end)
 for i,p in participants do
  local column=(i-1)%cfg.Columns local row=math.floor((i-1)/cfg.Columns)
  local rowCount=math.ceil(#participants/cfg.Columns)
  local x=(column-(cfg.Columns-1)/2)*tileWidth
  local z=(row-(rowCount-1)/2)*3.4
  local y=math.sqrt(math.max(0,drumRadius*drumRadius-z*z))+5
  local dest=origin+Vector3.new(x,y+cfg.LayerSpacing,z)
  local r=active[p] r.safeUntil=os.clock()+2
  r.char:PivotTo(CFrame.new(dest)) r.root.AssemblyLinearVelocity=Vector3.zero
 end
 local solo=#participants==1
 local function activate(tile,p)
  local r=active[p] local now=os.clock()
  if not r or tile.state~='intact' or not tile.part.Parent or not tile.part.CanCollide or now<(r.safeUntil or 0) or now<(tile.reservedUntil or 0) then return end
  tile.state='warning' tile.began=now tile.removeAt=now+cfg.VanishDelay table.insert(warnings,tile)
 end
 onTouch=function(tile,body)
  local model=body and body:FindFirstAncestorOfClass('Model') local p=model and Players:GetPlayerFromCharacter(model) local r=p and active[p]
  if not r or r.char~=model or r.h.Health<=0 or not r.root.Parent then return end
  local q=tile.part.CFrame:PointToObjectSpace(r.root.Position)
  if q.Y>=0 and q.Y<r.h.HipHeight+r.root.Size.Y/2+3 then activate(tile,p) end
 end
 local function remove(p,r)
  if not active[p] then return end active[p]=nil Shield.Finish(p)
  local offered=Revive.Offer(p,roundId,r.char,function(char,root,h)
   if done or not folder.Parent then return false end
   local best,score local old=r.root.Position local reserveFor=3.5
   for _,tile in tiles do
    if tile.state=='intact' and tile.part.Parent and tile.part.CanCollide and math.cos(tile.angle)>.83 and math.cos(tile.angle+angularSpeed*reserveFor)>.83 then
     local dest=tile.part.Position+tile.part.CFrame.UpVector*5 local occupied=false
     for other,record in active do if other~=p and record.root.Parent and (record.root.Position-dest).Magnitude<8 then occupied=true break end end
     local distance=(dest-old).Magnitude
     if not occupied and (not score or distance<score) then best=tile score=distance end
    end
   end
   if not best or best.state~='intact' or not best.part.CanCollide then return false end
   local dest=best.part.Position+best.part.CFrame.UpVector*5
   best.reservedUntil=os.clock()+reserveFor char:PivotTo(CFrame.new(dest)) root.AssemblyLinearVelocity=Vector3.zero
   if (root.Position-dest).Magnitude>8 then best.reservedUntil=nil return false end
   r.char=char r.root=root r.h=h r.safeUntil=os.clock()+reserveFor active[p]=r
   p:SetAttribute('RoundResult','Active') p:SetAttribute('RoundMessage','VOCÊ REVIVEU! NÃO PARE!') return true
  end,function() p:SetAttribute('RoundResult',p.Parent==Players and 'Defeat' or 'Left') Wins.Result(p,false) end)
  if offered then p:SetAttribute('RoundResult','RevivePending') return end
  p:SetAttribute('RoundResult',p.Parent==Players and 'Defeat' or 'Left') Wins.Result(p,false)
  if p.Parent==Players and p.Character==r.char then task.defer(function() if p.Parent==Players and p.Character==r.char then p:LoadCharacterAsync() end end) end
 end
 local function stop(reward)
  if done or (reward and Revive.HasPending(roundId)) then return end done=true
  for _,link in links do link:Disconnect() end
  local winners={} local lobby=workspace:FindFirstChild('SpawnLobby',true)
  for p,r in active do
   Shield.Finish(p)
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
 local params=RaycastParams.new() params.FilterType=Enum.RaycastFilterType.Include params.FilterDescendantsInstances={folder}
 local start=os.clock() local lastScan=0 state:SetAttribute('EventEndsAt',workspace:GetServerTimeNow()+cfg.Duration)
 table.insert(links,RunService.Heartbeat:Connect(function(dt)
  if done then return end local now=os.clock() local elapsed=now-start
  angularSpeed=math.min(cfg.StartSpeed+elapsed*cfg.Acceleration,cfg.MaxSpeed)
  phase+=angularSpeed*math.min(dt,.1)
  for _,tile in tiles do
   if tile.state~='gone' then
    local angle=tile.initial+phase tile.angle=angle
    local s,c=math.sin(angle),math.cos(angle)
    tile.part.CFrame=CFrame.new(tile.origin+Vector3.new(tile.x,drumRadius*c,drumRadius*s))*CFrame.Angles(angle,0,0)
    local solid=tile.state~='gone'
    if tile.part.CanCollide~=solid then tile.part.CanCollide=solid tile.part.CanTouch=solid tile.part.CanQuery=solid end
    if solid then tile.part.AssemblyLinearVelocity=Vector3.new(0,-angularSpeed*drumRadius*s,angularSpeed*drumRadius*c) end
   end
  end
  for i=#warnings,1,-1 do
   local tile=warnings[i]
   if not tile.part.Parent then tile.state='gone' table.remove(warnings,i)
   elseif now>=tile.removeAt then
    tile.state='gone' tile.part.CanCollide=false tile.part.CanTouch=false tile.part.CanQuery=false tile.part.Transparency=1 table.remove(warnings,i)
   else tile.part.Color=(math.floor((now-tile.began)*12)%2==0) and Color3.new(1,1,1) or tile.color end
  end
  local scanDelta=math.min(math.max(now-lastScan,0),.12)
  local scan=now-lastScan>=.08 if scan then lastScan=now end local count=0
  for p,r in active do
   if p.Parent~=Players or p.Character~=r.char or r.h.Health<=0 or not r.root.Parent then remove(p,r)
   elseif r.root.Position.Y<=cfg.SlimeY+1 and now>=(r.safeUntil or 0) then r.h.Health=0 remove(p,r)
   else
    count+=1
    if scan then
     local reach=r.h.HipHeight+r.root.Size.Y/2+1
     local hit=workspace:Raycast(r.root.Position,Vector3.new(0,-reach,0),params)
     local tile=hit and byPart[hit.Instance]
     if tile then
      activate(tile,p)
      -- Complementa a esteira para manter o movimento perceptível em clientes.
      if now>=(r.safeUntil or 0) then
       local angle=tile.angle
       local tangent=Vector3.new(0,-math.sin(angle),math.cos(angle))
       r.root:ApplyImpulse(tangent*scanDelta*angularSpeed*drumRadius*1.5*r.root.AssemblyMass)
      end
     end
    end
   end
  end
  state:SetAttribute('Alive',count)
  if elapsed>=cfg.Duration or count==0 or (not solo and count==1) then stop(true) end
 end))
 return function() stop(false) end
end
return M



