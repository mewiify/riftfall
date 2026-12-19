-- Robux gem packs: the gems arrive once, even when Roblox delivers the same receipt again, and a purchase made
-- while saves are failing is paid out later instead of being lost or paid twice.
return {
	name = "shop: gem pack receipts pay out exactly once",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(30)
		local Shop = server:module("ReplicatedStorage.Shared.Progression.Shop")
		local pack = Shop.Packs[1]
		pack.productId = 9000101 -- not set up on Roblox yet, so the test gives it an id
		u.products[pack.productId] = { name = pack.name, price = pack.robux }

		local bob = server:join(u:account(2002, "Bob"))
		local _, start = bob:invoke("HubRequest", "get")
		local gems = start.view.gems

		t.equal(bob:buyProduct(pack.productId), "PurchaseGranted", "first purchase")
		local _, after = bob:invoke("HubRequest", "get")
		t.equal(after.view.gems, gems + pack.gems, "gems after one pack")

		-- Roblox can deliver the same receipt twice
		local receipt = {
			PlayerId = 2002, PlaceIdWherePurchased = server.placeId, PurchaseId = "purchase-000001",
			ProductId = pack.productId, CurrencyType = "Robux", CurrencySpent = pack.robux,
		}
		t.equal(bob:deliver(receipt), "PurchaseGranted", "same receipt delivered again")
		local _, twice = bob:invoke("HubRequest", "get")
		t.equal(twice.view.gems, gems + pack.gems, "gems after the same receipt came twice")

		-- Saves fail for a while: the purchase must wait, not vanish
		u:advance(10)
		u:failStores({ service = "DataStore", times = 1000, message = "502: API Services rejected request" })
		local decision = bob:buyProduct(pack.productId)
		t.check(decision ~= "PurchaseGranted", "a purchase was granted while every save was failing")
		u:clearFailures()
		u:advance(60)
		bob:leave()
		u:advance(10)
		local back = server:join(u:account(2002))
		u:advance(30) -- Roblox tries the waiting receipt again while they play
		local _, final = back:invoke("HubRequest", "get")
		t.equal(final.view.gems, gems + 2 * pack.gems, "gems after the failed-save purchase was retried")
		t.equal(#u.receipts, 0, "receipts Roblox still has to deliver")
		t.clean(u, { allowErrors = { "502: API Services" } })
	end,
}
