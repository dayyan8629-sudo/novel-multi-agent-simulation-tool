-- Tells Save Forge where this game keeps its number.
return {
	Get = function(player, ctx)
		local profile = ctx.shared.Profiles[player]
		return profile and profile.Data.Coins
	end,
	Add = function(player, amount, ctx)
		ctx.shared.Profiles[player].Data.Coins += amount
	end,
	Product = { Id = 111, Gives = 500 },
}
