extension = sgs.Package("newguozhan", sgs.Package_GeneralPack)
--------------------------------------通用--------------------------------------
--[[
	【阴阳鱼】——出牌阶段，你可弃置此标记，摸1张牌；或弃牌阶段，你可以弃置此标记，令本回合手牌上限+2。
yyy_spsx2 = sgs.CreateMaxCardsSkill{
	name = "#yyy_spsx2",
	frequency = sgs.Skill_Compulsory,
	events = {sgs.EventPhaseStart},
	extra_func = function(self, target)
		if target:hasFlag("yyyspsx") and target:hasSkill(self:objectName()) then
			return 2
		end
		return 0
	end
}
yyy_spsx = sgs.CreatePhaseChangeSkill{
	name = "#yyy_spsx",
	frequency = sgs.Skill_Compulsory,
	can_trigger = function(self, target)
		if target and target:hasSkill(self:objectName()) then
			return true
		end
		return false
	end,
	on_phasechange = function (self, player)
		local room = player:getRoom()
		if player and player:hasSkill(self:objectName()) and player:getMark("@yinyangyu22") >= 1 and player:getPhase() == sgs.Player_Discard and room:askForSkillInvoke(player, self:objectName()) then
			player:setFlags("yyyspsx")
			room:removePlayerMark(player, "@yinyangyu22")
		end
	end
}
yinyangyu22Card = sgs.CreateSkillCard{
	name = "yinyangyu22Card",
	target_fixed = true,
	on_use = function(self, room, source, targets)
		room:removePlayerMark(source, "@yinyangyu22")
		source:drawCards(1)
	end
}
yinyangyu22VS = sgs.CreateZeroCardViewAsSkill{
	name = "yinyangyu22",
	view_as = function(self, cards)
		return yinyangyu22Card:clone()
	end,
	enabled_at_play = function(self, player)
		return player:getMark("@yinyangyu22") >= 1
	end
}
yinyangyu22 = sgs.CreateTriggerSkill{
	name = "yinyangyu22",
	frequency = sgs.Skill_Limited,
	view_as_skill = yinyangyu22VS,
	limit_mark = "@yinyangyu22",
	on_trigger = function()
	end
}
]]
--[[
	【珠联璧合】——出牌阶段，你可以弃置此标记，摸2张牌。你可以将此标记当桃使用。
zlbh_binsi = sgs.CreateTriggerSkill{
	name = "#zlbh_binsi",
	frequency = sgs.Skill_Compulsory,
	events = {sgs.AskForPeaches},
	on_trigger = function(self, event, player, data)
		local room = player:getRoom()
		local dying_data = data:toDying()
		local source = dying_data.who
		if player:askForSkillInvoke(self:objectName(), data) then
			player:loseMark("@zlbh")
			room:recover(source, sgs.RecoverStruct())
		end
		return false
	end,
	can_trigger = function(self, target)
		if target then
			if target:hasSkill(self:objectName()) then
				if target:isAlive() then
					return target:getMark("@zlbh") > 0
				end
			end
		end
		return false
	end
}
zlbhCard = sgs.CreateSkillCard{
	name = "zlbhCard",
	target_fixed = true,
	on_use = function(self, room, source, targets)
		room:removePlayerMark(source, "@zlbh")
		room:cardEffect(self, source, source)
	end,
	on_effect = function(self, effect)
	local room = effect.to:getRoom()
	if effect.to:isWounded() then
		local choice = room:askForChoice(effect.from, self:objectName(), "huixue+mopai")
		if choice == "huixue" then
			room:recover(effect.to, sgs.RecoverStruct())
		else
			effect.to:drawCards(2, self:objectName())
		end
	else
		effect.to:drawCards(2, self:objectName())
	end
end
}
zhulianbiheVS = sgs.CreateViewAsSkill{
	name = "zhulianbihe",
	view_as = function(self, cards)
		return zlbhCard:clone()
	end,
	enabled_at_play = function(self, player)
		return player:getMark("@zlbh") >= 1
	end
}
zhulianbihe = sgs.CreateTriggerSkill{
	name = "zhulianbihe",
	frequency = sgs.Skill_Limited,
	limit_mark = "@zlbh",
	view_as_skill = zhulianbiheVS,
	on_trigger = function()
	end
}
]]
--------------------------------------蜀国--------------------------------------
--[[
	【张飞】——万夫不当 体力上限 2（国-标）KayaK G.SHU 003
	咆哮——锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。
]]
newstandard_zhangfei = sgs.General(extension, "newstandard_zhangfei", "shu", 4)

paoxiao_2 = sgs.CreateTriggerSkill{
	name = "#paoxiao_2",
	global = true,
	frequency = sgs.Skill_Compulsory,
	events = {sgs.CardUsed},
	on_trigger = function(self, event, player, data, room)
		local card = data:toCardUse().card
		if card and card:isKindOf("Slash") then
			room:addPlayerMark(player, self:objectName().."-Clear")
			if player:getMark(self:objectName().."-Clear") == 2 and player:hasSkill(self:objectName()) then
				player:drawCards(1, self:objectName())
			end
		end
	end
}
paoxiao_1 = sgs.CreateTargetModSkill{
	name = "paoxiao_1" ,
	frequency = sgs.Skill_Compulsory,
	residue_func = function(self, player)
		if player:hasSkill(self:objectName()) then
			return 1000
		else
			return 0
		end
	end
}
newstandard_zhangfei:addSkill(paoxiao_1)
newstandard_zhangfei:addSkill(paoxiao_2)
extension:insertRelatedSkills("paoxiao_1", "#paoxiao_2")
--------------------------------------群雄--------------------------------------
--
--[[
	【张绣】——北地枪王 体力上限 4
	从谏：锁定技，当你于回合外造成伤害时或于回合内受到伤害时，伤害值+1。
	附敌：当你受到伤害后，你可以交给伤害来源一张手牌。若如此做，你对与其势力相同的角色中体力值最多且不小于你的一名角色造成1点伤害。
]]
quan_zhangxiu = sgs.General(extension, "quan_zhangxiu", "qun", 4)
quan_fudi = sgs.CreateTriggerSkill{
	name = "quan_fudi",
	events = {sgs.Damaged},
	frequency = sgs.Skill_Frequent,
	on_trigger = function(self, event, player, data)
	local room = player:getRoom()
	if event == sgs.Damaged then
		local damage = data:toDamage()
		local source = damage.from
		if source and (source:objectName() ~= player:objectName()) then
			if room:askForSkillInvoke(player, self:objectName()) then
				local card = room:askForCard(player, "..", "abaaba", data, sgs.Card_MethodNone)
				if card then
					source:obtainCard(card)
					if source:getHp() < player:getHp() then
						return false
					end
					room:damage(sgs.DamageStruct(self:objectName(), player, source))
				end
			end
		end
	end
	return false
end
}
quan_congjian2 = sgs.CreateTriggerSkill{
	name = "#quan_congjian2",
	events = {sgs.DamageInflicted},
	frequency = sgs.Skill_Compulsory, 
	can_trigger = function(self, target)
		return target ~= nil and target:isAlive()
	end,
	on_trigger = function(self, event, player, data)
		local room = player:getRoom()
		if player and player:hasSkill(self:objectName()) and player:getPhase() ~= sgs.Player_NotActive then
			room:sendCompulsoryTriggerLog(player, self:objectName(), true)
			local damage = data:toDamage()
			damage.damage = damage.damage + 1
			data:setValue(damage)
		end
		return false
	end
}
quan_congjian = sgs.CreateTriggerSkill{
	name = "quan_congjian",
	events = {sgs.DamageCaused}, 
	frequency = sgs.Skill_Compulsory,
	on_trigger = function(self, event, player, data)
		local room = player:getRoom()
		local damage = data:toDamage()
		local source = damage.from
		local target = damage.to
		if source and source:hasSkill(self:objectName()) and source:getPhase() == sgs.Player_NotActive then
			room:sendCompulsoryTriggerLog(player, self:objectName(), true)
			damage.damage = damage.damage + 1
			data:setValue(damage)
			return false
		end
		return false
	end
}
quan_zhangxiu:addSkill(quan_congjian)
quan_zhangxiu:addSkill(quan_fudi)
quan_zhangxiu:addSkill(quan_congjian2)
sgs.LoadTranslationTable{
	["newguozhan"] = "新国战身份版",
	
	["yyy"] = "阴阳鱼",
	["yinyangyu22"] = "阴阳鱼",
	["#yyy_spsx"] = "阴阳鱼",
	["#yyy_spsx2"] = "阴阳鱼",
	[":yinyangyu22"] = "出牌阶段，你可弃置此标记，摸1张牌；或弃牌阶段，你可以弃置此标记，令本回合手牌上限+2。",
	
	["#zlbh_binsi"] = "珠联璧合",
	["huixue"] = "视为使用一张桃",
	["mopai"] = "摸2张牌",
	["zhulianbihe"] = "珠联璧合",
	["zlbh"] = "珠联璧合",
	[":zhulianbihe"] = "出牌阶段，你可以弃置此标记，摸2张牌。你可以将此标记当桃使用。",
	
	["quan_zhangxiu"] = "张绣",
	["#quan_zhangxiu"] = "北地枪王",
	["quan_congjian"] = "从谏",
	["#quan_congjian2"] = "从谏",
	[":quan_congjian"] = "锁定技，当你于回合外造成伤害时或于回合内受到伤害时，伤害值+1。",
	["quan_fudi"] = "附敌",
	[":quan_fudi"] = "当你受到伤害后，你可以交给伤害来源一张手牌。若如此做，你对与其势力相同的角色中体力值最多且不小于你的一名角色造成1点伤害。",
	["abaaba"] = "请选择一张手牌",
	
	["newstandard_zhangfei"] = "张飞",
	["#newstandard_zhangfei"] = "万夫不当",
	["paoxiao_1"] = "咆哮",
	["paoxiao_2"] = "咆哮",
	[":paoxiao_1"] = "锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。",
}
return {extension}