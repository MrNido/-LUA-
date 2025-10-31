general_extension = sgs.Package("NewMaDai", sgs.Package_GeneralPack)
madai = sgs.General(general_extension, "madai", "shu", 4, true, false, true)
madai:addCompanion("machao")
lua_qianxi = sgs.CreatePhaseChangeSkill{
	name = "lua_qianxi",
	can_preshow = false,
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self) then return false end
		if player:getPhase() == sgs.Player_Start then
			return self:objectName()
		end
		return ""
	end,
	on_cost = function(self, event, room, player, data)
		if room:askForSkillInvoke(player, self:objectName(), data) then
			room:broadcastSkillInvoke(self:objectName(), player)
			return true
		end
		return false
	end,
	on_phasechange = function(self, player)
		local room = player:getRoom()
		player:drawCards(1, self:objectName())
		if player:isDead() or not player:canDiscard(player, "he") then return false end
		local c = room:askForCard(player, "..!", "@lua_qianxi")
		if not c then
			c = player:getCards("he"):at(math.random(0, player:getCardCount(true) - 1))
			room:throwCard(c, player)
		end
		if player:isDead() then return false end
		
		local color = c:isBlack() and "black" or (c:isRed() and "red")
		if not color then return false end
		player:setTag(self:objectName(), sgs.QVariant(color))
		local to_choose = sgs.SPlayerList()
		for _,p in sgs.qlist(room:getOtherPlayers(player)) do
			if player:distanceTo(p) == 1 then
				to_choose:append(p)
			end
		end
		if to_choose:isEmpty() then return false end
		
		local victim = room:askForPlayerChosen(player, to_choose, self:objectName())
		room:doAnimate(1, player:objectName(), victim:objectName())
		local pattern = ".|" .. color .. "|.|hand$0"
		room:setPlayerFlag(victim, "lua_qianxiTarget")
		room:addPlayerMark(victim, "@qianxi_" .. color)
		room:setPlayerCardLimitation(victim, "use,response", pattern, false)
		local msg = sgs.LogMessage()
		msg.type, msg.from, msg.arg = "#Qianxi", victim, "no_suit_" .. color
		room:sendLog(msg)
		return false
	end,
}
lua_qianxiClear = sgs.CreateTriggerSkill{
	name = "#lua_qianxi-clear",
	events = {sgs.EventPhaseStart},
	priority = 8,
	global = true,
	on_record = function(self, event, room, player, data)
		if player:getPhase() ~= sgs.Player_NotActive then return false end
		local color = player:getTag("lua_qianxi"):toString()
		player:removeTag("lua_qianxi")
		if not color or color == "" then return end
		for _,p in sgs.qlist(room:getOtherPlayers(player)) do
			if p:hasFlag("lua_qianxiTarget") then
				room:removePlayerCardLimitation(p, "use,response", ".|" .. color .. "|.|hand$0")
				room:setPlayerMark(p, "@qianxi_" .. color, 0)
			end
		end
	end,
	can_trigger = function(self, event, room, player, data)
		return ""
	end
}
lua_mashu = sgs.CreateDistanceSkill{
	name = "lua_mashu",
	correct_func = function(self, from, to)
		if from:hasSkill("lua_mashu") and from:hasShownSkill(self:objectName()) then
			return -1
		end
	end,
}
madai:addSkill(lua_mashu)
madai:addSkill(lua_qianxi)
madai:addSkill(lua_qianxiClear)
sgs.insertRelatedSkills(general_extension, "lua_qianxi", "#lua_qianxi-clear")
sgs.LoadTranslationTable{
	["NewMaDai"] = "新马岱",
                 ["#madai"] = "临危受命",
	["madai"] = "马岱",
	[":lua_qianxi"] = "准备阶段，你可以摸一张牌，并弃置一张牌，然后令距离为1的一名角色本回合不能使用或打出与你以此法弃置的牌颜色相同的手牌。",
	["lua_qianxi"] = "潜袭",
	["lua_mashu"] = "马术",
	[":lua_mashu"] = "锁定技，你计算与其他角色的距离-1。",
}
return {general_extension}