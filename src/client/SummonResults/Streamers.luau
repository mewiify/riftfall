-- Position history is generated in the world by each moving pair of attachments.
local F=require(script.Parent.Forge)
local V=Vector3.new
local function ribbon(root,name,a,b,life,opacity,emit)
	local tr=Instance.new("Trail")
	tr.Name=name
	tr.Attachment0=F.pin(root,a)
	tr.Attachment1=F.pin(root,b)
	tr.Lifetime=life
	tr.FaceCamera=true
	tr.LightInfluence=0
	tr.LightEmission=emit
	tr.MinLength=.035
	tr.WidthScale=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.24,.63),
		NumberSequenceKeypoint.new(1,0)})
	tr.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1-opacity),NumberSequenceKeypoint.new(.4,1-opacity*.52),
		NumberSequenceKeypoint.new(1,1)})
	tr.Parent=root
	return tr
end
return function(core)
	local traces={
		ribbon(core,"Ion wake",V(0,.83,0),V(0,-.83,0),.48,.47,.65),
		ribbon(core,"Hot seam",V(0,.2,0),V(0,-.2,0),.59,.94,.86),
		ribbon(core,"Penumbra",V(0,1.47,0),V(0,-1.47,0),.42,.16,1),
		ribbon(core,"Filament",V(1,.04,0),V(1,-.04,0),.52,.86,1),
		ribbon(core,"Counter filament",V(-1,.055,0),V(-1,-.055,0),.62,.78,1)
	}
	local last
	return function(color)
		if last==color then return end
		last=color
		local shade=ColorSequence.new(color,color:Lerp(F.void,.35))
		for i,tr in traces do
			tr.Color=if i==2 then ColorSequence.new(color:Lerp(Color3.new(1,1,1),.58),color) else shade
		end
	end
end