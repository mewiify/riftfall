-- Checks the Robux price a shop button shows (src/shared/Progression/Shop.luau) and the product list that
-- docs/release/robux-products.md is made from. Run: lune run tests/lune/rules
local Shop = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Progression.Shop)

-- Roblox's real price wins once it is known; the number in Shop.luau shows until then.
assert(Shop.robuxText(80, nil) == "80 Robux", "no real price yet: the listed one")
assert(Shop.robuxText(80, 99) == "99 Robux", "the real price wins")
assert(Shop.robuxText(80, 0) == "80 Robux", "a product with no price on Roblox keeps the listed one")
assert(Shop.robuxText(nil, 99) == "99 Robux", "an outfit with no listed price still shows the real one")
assert(Shop.robuxText(nil, nil) == "Robux", "no price at all never errors")

assert(Shop.priceDiffers(80, 99), "a different price is reported")
assert(not Shop.priceDiffers(80, 80), "the same price is fine")
assert(not Shop.priceDiffers(80, nil), "an unknown price is not a difference")
assert(not Shop.priceDiffers(80, 0), "no price on Roblox is not a difference")

-- Two items sharing one Roblox id would pay out the wrong thing. Products and passes are separate id spaces.
local products, passes = {}, {}
local function add(seen: { [number]: string }, id: number, name: string, robux: number?)
	assert(typeof(robux) == "number" and robux > 0, name .. " has a price")
	if id ~= 0 then
		assert(seen[id] == nil, name .. " shares an id with " .. tostring(seen[id]))
		seen[id] = name
	end
end
for _, pack in Shop.Packs do
	add(products, pack.productId, pack.name, pack.robux)
end
add(products, Shop.GoldBoost24h.productId, Shop.GoldBoost24h.name, Shop.GoldBoost24h.robux)
for _, c in Shop.Cosmetics do
	if c.source == "shop" and c.robux then
		add(products, c.productId or 0, c.name, c.robux)
	end
end
add(passes, Shop.Pass.gamePassId, Shop.Pass.name, Shop.Pass.robux)
add(passes, Shop.GoldBooster.gamePassId, Shop.GoldBooster.name, Shop.GoldBooster.robux)

print("shop prices: all checks passed")
