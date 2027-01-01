-- Recipes WoW: Forever moved, replaced or took out, where the reference data
-- still has the Classic ones. Kept by hand from the client tables of build
-- 1.60.1.71619 (SkillLineAbility, SpellName, SpellReagents, SpellEffect,
-- ItemEffect, ItemSparse). Loaded after Data/Forever.lua:
--   crafts       go into E.foreverData.crafts, in that table's format.
--                recipeItems of a recipe the reference data has too replace
--                its recipe items; rankEstimated says the client has no learn
--                rank (the yellow and gray ranks are the client's).
--   E.goneCrafts recipe spells nobody can learn: the spell is gone, or no
--                profession lists it any more.
local _, E = ...

local SOURCE = "WoW: Forever 1.60.1.71619 client recipe tables."
local crafts = {
	-- First Aid makes the healing potions. The first three have no manual;
	-- their learn ranks are the Alchemy recipes' (same yellow and gray ranks;
	-- the three manuals ask for what the Alchemy recipes asked for).
	[1244431] = {count=1,grey=95,numSkillUps=1,rank=1,rankEstimated=true,reagents={[2447]=1,[2678]=1,[3371]=1},result=118,skill=129,yellow=55},
	[1244432] = {count=1,grey=125,numSkillUps=1,rank=55,rankEstimated=true,reagents={[2450]=1,[2678]=2,[3371]=1},result=858,skill=129,yellow=85},
	[1244433] = {count=1,grey=175,numSkillUps=1,rank=110,rankEstimated=true,reagents={[2453]=1,[2692]=1,[3372]=1},result=929,skill=129,yellow=135},
	[1244434] = {acquire="recipe",category=2531,categoryName="Healing Potions",count=1,grey=215,numSkillUps=1,rank=155,reagents={[2692]=3,[3357]=1,[3372]=1},recipeItems={255723},result=1710,skill=129,yellow=175},
	[1244435] = {acquire="recipe",category=2531,categoryName="Healing Potions",count=1,grey=270,numSkillUps=1,rank=215,reagents={[3713]=1,[8838]=1,[8925]=1},recipeItems={255725},result=3928,skill=129,yellow=230},
	[1244436] = {acquire="recipe",category=2531,categoryName="Healing Potions",count=1,grey=330,numSkillUps=1,rank=275,reagents={[3713]=3,[8925]=1,[13464]=1},recipeItems={255729},result=13446,skill=129,yellow=290},
	-- Six mail recipes went from Blacksmithing to Leatherworking.
	[16650] = {count=1,grey=285,numSkillUps=1,rank=245,reagents={[8153]=4,[8170]=40,[12364]=1,[12803]=4,[12810]=2,[14341]=1},reagentsComplete=true,result=12624,skill=165,yellow=265},
	[16661] = {count=1,grey=310,numSkillUps=1,rank=270,reagents={[7080]=4,[8170]=20,[12361]=4,[12810]=4,[14341]=1},reagentsComplete=true,result=12632,skill=165,yellow=290},
	[16728] = {count=1,grey=310,numSkillUps=1,rank=290,reagents={[8168]=60,[8170]=40,[12364]=2,[12799]=6,[12810]=4,[14341]=1},reagentsComplete=true,result=12636,skill=165,yellow=290},
	[16746] = {count=1,grey=310,numSkillUps=1,rank=295,reagents={[12364]=6,[12800]=6,[12810]=30,[14341]=2,[249427]=20,[249429]=10},reagentsComplete=true,result=12641,skill=165,yellow=295},
	[23628] = {count=1,grey=305,numSkillUps=1,rank=265,reagents={[7076]=3,[8170]=12,[12803]=3,[14341]=1},reagentsComplete=true,result=19043,skill=165,yellow=285},
	[23629] = {count=1,grey=320,numSkillUps=1,rank=295,reagents={[7076]=6,[8170]=20,[12803]=6,[14341]=1},reagentsComplete=true,result=19048,skill=165,yellow=300},
	-- The Stormcloth set has new patterns; the Classic ones are gone.
	[12062] = {grey=230,rank=185,recipeItems={254681},result=10010,skill=197,yellow=200}, -- Pants
	[12063] = {grey=230,rank=185,recipeItems={254682},result=10011,skill=197,yellow=200}, -- Gloves
	[12068] = {grey=235,rank=190,recipeItems={254683},result=10020,skill=197,yellow=205}, -- Vest
	[12083] = {grey=245,rank=200,recipeItems={254684},result=10032,skill=197,yellow=215}, -- Headband
	[12087] = {grey=245,rank=200,recipeItems={254685},result=10038,skill=197,yellow=215}, -- Shoulders
	[12090] = {grey=250,rank=205,recipeItems={254686},result=10039,skill=197,yellow=220}, -- Boots
}
for spellID, facts in pairs(crafts) do
	facts.source = SOURCE
	E.foreverData.crafts[spellID] = facts
end

E.goneCrafts = {
	[2337] = true,  -- Lesser Healing Potion (Alchemy)
	[3447] = true,  -- Healing Potion (Alchemy)
	[7181] = true,  -- Greater Healing Potion (Alchemy)
	[11457] = true, -- Superior Healing Potion (Alchemy)
	[17556] = true, -- Major Healing Potion (Alchemy)
	[6619] = true,  -- Cowardly Flight Potion
	[2336] = true,  -- Draught of Tongues, the old spell
	[5701] = true,  -- Create Greater Bloodstone
	[3964] = true,  -- Deprecated BKP "Impact" Shot
	[6651] = true,  -- Instant Toxin
	[10844] = true, -- Powerful Smelling Salts
	[30047] = true, -- Crystal Throat Lozenge
}
