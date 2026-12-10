-- EldoUI_MarketData 1 fixture
-- A small file in the format of docs/wiki/auction-market-data.md, written by
-- hand for tools/marketdata/test_market_data.lua. Day 20432 is 10.12.2025 (UTC).
EldoUI_MarketData = {
	version = 1,
	made = 1765400500,
	days = 14,
	houses = {
		{ key = "Region-PvE - Horde", at = 1765400400, day = 20432, items = 5, data = [[
2589,120,500,12,110,130,,125
2772,,,,,900,950
82800,5000,1,1,5000
14047,30000,4,2,29000,40000,42000,41000,40000,39000
4306,800,20,3,800
]] },
		{ key = "Region-PvE - Neutral", at = 1765396800, day = 20432, items = 1, data = [[
2589,150,40,2,150,160,155
]] },
		{ key = "no faction here", at = 1765396800, day = 20432, data = [[
2589,1,1,1
]] },
	},
}
-- end
