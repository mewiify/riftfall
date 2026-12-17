if not game:GetService("RunService"):IsStudio() then return end
local root=script.Parent
local rewards
local http=game.HttpService
-- Studio attribute bridge runs in the game VM, reusing the live hero atlas cache.
local player=game.Players.LocalPlayer
local function read()
	local args=http:JSONDecode(script:GetAttribute("Request"))
	if args.results then assert(#args.results==1 or #args.results==10,"Preview needs 1 or 10 entries") end
	rewards=rewards or require(root)
	local ctl=rewards.control
	if args.results then ctl=rewards.preview(args.results,args.options)
	elseif args.skip then ctl.skip()
	elseif args.play then ctl.resume()
	elseif args.next then ctl.next()
	elseif args.time then ctl.seek(args.time,args.run) end
	local gui=player.PlayerGui:FindFirstChild("SummonRewards")
	local shots={}
	if ctl then for _,v in ctl.plan.shots do table.insert(shots,v.id) end end
	script:SetAttribute("Status",http:JSONEncode({time=ctl and ctl.time,shots=shots,frames=ctl and ctl.frames,elapsed=ctl and ctl.seconds,cards=gui and gui:FindFirstChild("Results")~=nil}))
end
script:GetAttributeChangedSignal("Request"):Connect(function()
	local ok,err=xpcall(read,debug.traceback)
	if not ok then script:SetAttribute("Status",tostring(err)) end
	script:SetAttribute("Done",script:GetAttribute("Seq"))
end)
