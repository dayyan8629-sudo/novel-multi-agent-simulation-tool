return {
	Get = function(player, ctx) return ctx.require("ServerScriptService.Data").get(player) end,
	Give = function(player, amount, ctx) ctx.require("ServerScriptService.Data").get(player).Gems += amount end,
}
