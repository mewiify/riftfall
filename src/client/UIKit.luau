--!strict
-- Shared look and small GUI helpers for the client screens.

local UIKit = {}


UIKit.COLORS = {
	bg = Color3.fromRGB(24, 22, 34),
	panel = Color3.fromRGB(40, 36, 56),
	panelLight = Color3.fromRGB(60, 54, 82),
	text = Color3.fromRGB(240, 236, 250),
	muted = Color3.fromRGB(170, 162, 190),
	hp = Color3.fromRGB(90, 210, 110),
	hpEnemy = Color3.fromRGB(230, 80, 80),
	ready = Color3.fromRGB(255, 205, 70),
	cooling = Color3.fromRGB(70, 66, 90),
	active = Color3.fromRGB(255, 230, 120),
	heal = Color3.fromRGB(110, 240, 140),
	damage = Color3.fromRGB(255, 255, 255),
}

UIKit.RARITY_COLORS = {
	Common = Color3.fromRGB(180, 180, 180),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(180, 90, 255),
	Legendary = Color3.fromRGB(255, 170, 40),
	Mythic = Color3.fromRGB(255, 80, 120),
}

-- The middle of the screen. The battlefield, hero cards and every tab share this exact spot,
-- and only one of them shows at a time, so they can never overlap.
UIKit.CENTER_POSITION = UDim2.fromScale(0.13, 0.165)
UIKit.CENTER_SIZE = UDim2.fromScale(0.74, 0.56)

function UIKit.make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	return inst
end

function UIKit.corner(radius: number?): UICorner
	return UIKit.make("UICorner", { CornerRadius = UDim.new(radius or 0.15, 0) })
end

function UIKit.label(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = UIKit.COLORS.text,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
	}
	for k, v in props do
		if k ~= "MaxText" then
			base[k] = v
		end
	end
	return UIKit.make("TextLabel", base, { UIKit.make("UITextSizeConstraint", { MaxTextSize = props.MaxText or 22 }) })
end

function UIKit.button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = UIKit.COLORS.panelLight,
		TextColor3 = UIKit.COLORS.text,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		AutoButtonColor = true,
	}
	for k, v in props do
		if k ~= "MaxText" then
			base[k] = v
		end
	end
	return UIKit.make("TextButton", base, { UIKit.corner(0.2), UIKit.make("UITextSizeConstraint", { MaxTextSize = props.MaxText or 22 }) })
end

return UIKit
