general_extension = sgs.Package("NewStandard", sgs.Package_GeneralPack)
sgs.LoadTranslationTable{
	["NewStandard"] = "单挑版新国标",
}
--------------------------------Helper funtions--------------------------------
math.randomseed(os.time())
local json = require ("json")
function contains(table, element)
    for _, value in pairs(table) do
        if value == element then
            return true
        end
    end
    return false
end
function targetsTable2QSPList(thetable)
	local theqlist = sgs.SPlayerList()
	for _, p in ipairs(thetable) do
		theqlist:append(p)
	end
	return theqlist
end
fake_attached_lord_skills = {"Xiansi_slash"}
function NonCompulsoryInvalidity(self, player, skill, isHas)  --isSkillValid函数
	if skill:getFrequency() == sgs.Skill_Compulsory or skill:isAttachedLordSkill() or table.contains(fake_attached_lord_skills, skill:objectName()) then return true end
	local reason = self:objectName()
	local invalid_list = player:property("NonCompulsoryInvalidity"):toString():split(",")
	local isHeadInvalid, isDeputyInvalid = false, false
	for i, str in ipairs(invalid_list) do
		local tab = str:split("+")
		if table.contains(tab, reason) then
			if tab[1] == "head" then
				isHeadInvalid = true
			elseif tab[1] == "deputy" then
				isDeputyInvalid = true
			end
		end
	end
	if isHeadInvalid then
		for _,headSkill in sgs.qlist(player:getHeadSkillList()) do
			if headSkill:objectName() == skill:objectName() then
				return false
			end
		end
	end
	if isDeputyInvalid then
		for _,depSkill in sgs.qlist(player:getDeputySkillList()) do
			if depSkill:objectName() == skill:objectName() then
				return false
			end
		end
	end
	return true
end
function doNonCompulsoryInvalidity(source, target, reason)  --一张武将牌的非锁定技无效
	if source:isDead() or target:isDead() then return false end
	local room = source:getRoom()
	local _data = sgs.QVariant()
	_data:setValue(target)
	local choices = {}
	local choice = "head_general"
	if source:getAI() then
		if not string.find(target:getGeneralName(), "sujiang") then
			table.insert(choices, "head_general")
		end
		if target:getGeneral2() and not string.find(target:getGeneral2Name(), "sujiang") then
			table.insert(choices, "deputy_general")
		end
		choice = room:askForChoice(source, reason, table.concat(choices, "+"), _data)
	else
		local generals = {}
		if not string.find(target:getGeneralName(), "sujiang") then
			local g = target:getGeneralName()
			if string.find(g, "anjiang") then
				g = "anjiang_head"
			end
			table.insert(generals, g)
		end
		if target:getGeneral2() and not string.find(target:getGeneral2Name(), "sujiang") then
			local g = target:getGeneral2Name()
			if string.find(g, "anjiang") then
				g = "anjiang_deputy"
			end
			table.insert(generals, g)
		end
		local general = generals[1]
		if #generals == 2 then
			general = room:askForGeneral(source, table.concat(generals, "+"), generals[1], true, reason, _data)
		end
		if (general == target:getGeneralName()) or (general == "anjiang_head") then
			choice = "head_general"
		else
			choice = "deputy_general"
		end
	end
	local msg = sgs.LogMessage()
	msg.type = (choice == "head_general") and "#NonCompulsoryInvalidityHead" or "#NonCompulsoryInvalidityDeputy"
	msg.arg = reason
	msg.arg2 = (choice == "head_general") and target:getGeneralName() or target:getGeneral2Name()
	msg.to:append(target)
	if msg.arg2 ~= "anjiang" then
		room:sendLog(msg)
	else
		for _,p in sgs.qlist(room:getOtherPlayers(target, true)) do
			room:doNotify(p, sgs.CommandType.S_COMMAND_LOG_SKILL, msg:toVariant())
		end
		msg.arg2 = (choice == "head_general") and target:getActualGeneral1Name() or target:getActualGeneral2Name()
		room:doNotify(target, sgs.CommandType.S_COMMAND_LOG_SKILL, msg:toVariant())
	end

	local skillName = reason
	local invalid_list = target:property("NonCompulsoryInvalidity"):toString():split(",")
	--格式：head+Yijue+Tieqi,deputy+Yijue（为以后非锁在回合结束后还有效果的技能做准备）
	local head_appeared, deputy_appeared = false, false
	for i, str in ipairs(invalid_list) do
		if str:startsWith("head") and (choice == "head_general") then
			head_appeared = true
			local tab = str:split("+")
			if not table.contains(tab, skillName) then
				table.insert(tab, skillName)
			end
			invalid_list[i] = table.concat(tab, "+")
		elseif str:startsWith("deputy") and (choice == "deputy_general") then
			deputy_appeared = true
			local tab = str:split("+")
			if not table.contains(tab, skillName) then
				table.insert(tab, skillName)
			end
			invalid_list[i] = table.concat(tab, "+")
		end
	end
	if not head_appeared and (choice == "head_general") then
		table.insert(invalid_list, "head+" .. skillName)
	elseif not deputy_appeared and (choice == "deputy_general") then
		table.insert(invalid_list, "deputy+" .. skillName)
	end
	room:setPlayerProperty(target, "NonCompulsoryInvalidity", sgs.QVariant(table.concat(invalid_list, ",")))

	updateSkillValidity(sgs.Sanguosha:getSkill(skillName), NonCompulsoryInvalidity)
end
function clearNonCompulsoryInvalidity(source, target, reason)
	local room = target:getRoom()
	local skillName = reason
	local invalid_list = target:property("NonCompulsoryInvalidity"):toString():split(",")
	for i, str in ipairs(invalid_list) do
		local tab = str:split("+")
		if table.contains(tab, skillName) then
			table.removeAll(tab, skillName)
			if #tab == 1 then
				invalid_list[i] = ""
			else
				invalid_list[i] = table.concat(tab, "+")
			end
		end
	end
	table.removeAll(invalid_list, "")
	room:setPlayerProperty(target, "NonCompulsoryInvalidity", sgs.QVariant(table.concat(invalid_list, ",")))
	updateSkillValidity(sgs.Sanguosha:getSkill(skillName), NonCompulsoryInvalidity)
end
function clearAllNonCompulsoryInvalidityForSpecificGeneral(source, target, isHead)
	local room = target:getRoom()
	local skillName = reason
	local invalid_list = target:property("NonCompulsoryInvalidity"):toString():split(",")
	table.removeAll(invalid_list, "")
	local invalidity_skills = {}
	for i, str in ipairs(invalid_list) do
		local tab = str:split("+")
		if (isHead and tab[1] == "head") or (not isHead and tab[1] == "deputy") then
			invalidity_skills = table.copyFrom(tab)
			table.remove(invalidity_skills, 1)
			invalid_list[i] = ""
		end
	end
	table.removeAll(invalid_list, "")
	room:setPlayerProperty(target, "NonCompulsoryInvalidity", sgs.QVariant(table.concat(invalid_list, ",")))
	for _,invSkillName in ipairs(invalidity_skills) do
		updateSkillValidity(sgs.Sanguosha:getSkill(invSkillName), NonCompulsoryInvalidity)
	end
end
function getKingdomCount(player)
	local players
	if type(player) == "ServerPlayer" then
		players = player:getRoom():getAllPlayers()
	else
		players = player:getAliveSiblings()
		players:append(player)
	end
	local kingdom_set = {}
	local careerists = 0
	for _, p in sgs.qlist(players) do
		local flag = true
		for _, k in ipairs(kingdom_set) do
			if p:getKingdom() == k then
				flag = false
				break
			end
		end
		if p:getRole() == "careerist" then
			careerists = careerists + 1
		elseif p:hasShownOneGeneral() and p:getKingdom() ~= "god" and flag then
			table.insert(kingdom_set, p:getKingdom())
		end
	end
	return #kingdom_set + careerists
end
function fetchCards(check_func, name_func, player)
	if type(check_func) == "string" then
		local check_strs = check_func:split(",")
		check_func = function(card, player)
			for _,typeid in ipairs(check_strs) do
				if card:isKindOf(typeid) or ((typeid == "NDTrick") and card:isNDTrick()) then
					return true
				end
			end
			return false
		end
	elseif type(check_func) ~= "function" then return {} end
	if not name_func or type(name_func) ~= "function" then
		name_func = function(card)
			return card:objectName()
		end
	end
	local result_table = {}
	local cardName = ""
	local card
	for cardid = 0, sgs.Sanguosha:getCardCount() - 1 do
		card = sgs.Sanguosha:getEngineCard(cardid)
		cardName = name_func(card)
		if not table.contains(sgs.Sanguosha:getBanPackages(), card:getPackage()) and not table.contains(result_table, cardName) then
			if check_func(card, player) then
				table.insert(result_table, cardName)
			end
		end
	end
	return result_table
end
InvaliditySkills = {}
InvaliditySkillFuncs = {}
function updateSkillValidity(inv_skill, func, players)
	local room = sgs.Sanguosha:currentRoom()
	if type(players) == "ServerPlayer" then
		local player_copy = players
		players = sgs.SPlayerList()
		players:append(player_copy)
	end
	players = players or room:getAllPlayers()
	for _,player in sgs.qlist(players) do
		local inv_skill_has = player:property("invalid_skill_has"):toString():split("+")  --可直接被源码读取
		table.removeAll(inv_skill_has, "")
		local inv_skill_has_reasons = player:property("invalid_skill_has_reasons"):toString():split("|")
		table.removeAll(inv_skill_has_reasons, "")
		local inv_skill_shown = player:property("invalid_skill_shown"):toString():split("+")  --可直接被源码读取
		table.removeAll(inv_skill_shown, "")
		local inv_skill_shown_reasons = player:property("invalid_skill_shown_reasons"):toString():split("|")
		table.removeAll(inv_skill_shown_reasons, "")
		local tobe_invalid_has, tobe_invalid_shown = {}, {}
		local tobe_valid_has, tobe_valid_shown = {}, {}

		local visible_skill_names = {}
		for _,skill in sgs.qlist(player:getVisibleSkillList()) do  --hasSkill/hasShownSkill的判断会自动跳转到主技能
			table.insert(visible_skill_names, skill:objectName())
			if func(inv_skill, player, skill, true) then  --valid_has
				table.insert(tobe_valid_has, skill:objectName())
			else
				table.insert(tobe_invalid_has, skill:objectName())
			end
			if func(inv_skill, player, skill, false) then  --valid_shown
				table.insert(tobe_valid_shown, skill:objectName())
			else
				table.insert(tobe_invalid_shown, skill:objectName())
			end
		end

		local reason = inv_skill:objectName()
		if sgs.Sanguosha:getMainSkill(inv_skill:objectName()) then
			reason = sgs.Sanguosha:getMainSkill(inv_skill:objectName()):objectName()
		end
		if not table.contains(InvaliditySkills, reason) then
			table.insert(InvaliditySkills, reason)
		end
		InvaliditySkillFuncs[reason] = func

		local hasRemoved = false  --for filterCards
		if #tobe_invalid_has > 0 then  --add
			for _,skillName in ipairs(tobe_invalid_has) do
				local existed = false
				for i, str in ipairs(inv_skill_has_reasons) do
					if str == "" then continue end
					local reasons = str:split("+")
					if reasons[1] == skillName then
						existed = true
						table.remove(reasons, 1)
						if not table.contains(reasons, reason) then
							table.insert(reasons, reason)
							inv_skill_has_reasons[i] = skillName .. "+" .. table.concat(reasons, "+")
						end
						break
					end
				end
				if not existed then
					table.insert(inv_skill_has, skillName)
					table.insert(inv_skill_has_reasons, skillName .. "+" .. reason)
				end
			end
		end
		if #tobe_valid_has > 0 then  --remove
			for _,skillName in ipairs(tobe_valid_has) do
				if table.contains(inv_skill_has, skillName) then
					local can_remove = true
					for i, str in ipairs(inv_skill_has_reasons) do
						if str == "" then continue end
						local reasons = str:split("+")
						if reasons[1] == skillName then
							table.remove(reasons, 1)
							if table.contains(reasons, reason) then
								table.removeAll(reasons, reason)
							end
							table.removeAll(reasons, "")
							if #reasons ~= 0 then
								can_remove = false
								inv_skill_has_reasons[i] = skillName .. "+" .. table.concat(reasons, "+")
							else
								can_remove = true
								table.remove(inv_skill_has_reasons, i)
							end
							break
						end
					end
					if can_remove then
						table.removeAll(inv_skill_has, skillName)
						table.removeAll(inv_skill_has_reasons, "")
						hasRemoved = true
					end
				end
			end
		end

		if #tobe_invalid_shown > 0 then  --add
			for _,skillName in ipairs(tobe_invalid_shown) do
				local existed = false
				for i, str in ipairs(inv_skill_shown_reasons) do
					if str == "" then continue end
					local reasons = str:split("+")
					if reasons[1] == skillName then
						existed = true
						table.remove(reasons, 1)
						if not table.contains(reasons, reason) then
							table.insert(reasons, reason)
							inv_skill_shown_reasons[i] = skillName .. "+" .. table.concat(reasons, "+")
						end
						break
					end
				end
				if not existed then
					table.insert(inv_skill_shown, skillName)
					table.insert(inv_skill_shown_reasons, skillName .. "+" .. reason)
				end
			end
		end
		if #tobe_valid_shown > 0 then  --remove
			for _,skillName in ipairs(tobe_valid_shown) do
				if table.contains(inv_skill_shown, skillName) then
					local can_remove = true
					for i, str in ipairs(inv_skill_shown_reasons) do
						if str == "" then continue end
						local reasons = str:split("+")
						if reasons[1] == skillName then
							table.remove(reasons, 1)
							if table.contains(reasons, reason) then
								table.removeAll(reasons, reason)
							end
							table.removeAll(reasons, "")
							if #reasons ~= 0 then
								can_remove = false
								inv_skill_shown_reasons[i] = skillName .. "+" .. table.concat(reasons, "+")
							else
								can_remove = true
								table.remove(inv_skill_shown_reasons, i)
							end
							break
						end
					end
					if can_remove then
						table.removeAll(inv_skill_shown, skillName)
						table.removeAll(inv_skill_shown_reasons, "")
						hasRemoved = true
					end
				end
			end
		end

		local function clearUnnecessarySkills(skills)  --清除已经失去的技能，避免再次获得后造成残留
			local skills_copy = table.copyFrom(skills)
			for _,skill_str in ipairs(skills_copy) do
				local skill = skill_str:split("+")[1]
				if not table.contains(visible_skill_names, skill) then
					table.removeAll(skills, skill_str)
				end
			end
		end
		clearUnnecessarySkills(inv_skill_has)
		clearUnnecessarySkills(inv_skill_has_reasons)
		clearUnnecessarySkills(inv_skill_shown)
		clearUnnecessarySkills(inv_skill_shown_reasons)

		room:setPlayerProperty(player, "invalid_skill_has", sgs.QVariant(table.concat(inv_skill_has, "+")))
		room:setPlayerProperty(player, "invalid_skill_has_reasons", sgs.QVariant(table.concat(inv_skill_has_reasons, "|")))
		room:setPlayerProperty(player, "invalid_skill_shown", sgs.QVariant(table.concat(inv_skill_shown, "+")))
		room:setPlayerProperty(player, "invalid_skill_shown_reasons", sgs.QVariant(table.concat(inv_skill_shown_reasons, "|")))

		room:filterCards(player, player:getCards("he"), hasRemoved)
		local arg = {8}
		room:doBroadcastNotify(sgs.CommandType.S_COMMAND_LOG_EVENT, json.encode(arg))
	end
end
updateInvalidityForNewSkills = sgs.CreateTriggerSkill{  --获得技能时刷新Invalidity
	name = "updateInvalidityForNewSkills",
	events = {sgs.EventAcquireSkill, sgs.GeneralShown},  --GeneralShown为变副将
	global = true,
	priority = 10,
	on_record = function(self, event, room, player, data)
		for _,skillName in ipairs(InvaliditySkills) do
			local skill = sgs.Sanguosha:getSkill(skillName)
			if skill then
				updateSkillValidity(skill, InvaliditySkillFuncs[skillName], player)
			end
		end
	end,
	can_trigger = function(self, event, room, player, data)
		return ""
	end
}
local skills = sgs.SkillList()
if not sgs.Sanguosha:getSkill("updateInvalidityForNewSkills") then skills:append(updateInvalidityForNewSkills) end
sgs.Sanguosha:addSkills(skills)
function broadcastSkillInvoke_lua(player, card)
	local room = player:getRoom()
	if card:getClassName() == "ZhihengCard" and player:hasFlag("JilyueZhihengAudio") then  --DIRTY HACK
		room:broadcastSkillInvoke("Jilyue", 4, player)
		return
	end
	if card:isMute() then return end
	local skill_name = card:getSkillName()
	local skill = sgs.Sanguosha:getSkill(skill_name)
	if not skill then
		if not card:getCommonEffectName() then
			player:broadcastSkillInvoke(card:objectName())
		else
			room:broadcastSkillInvoke(card:getCommonEffectName(), "common")
		end
	else
		local index = getAudioEffectIndex(player, card)
		if not index then
			index = skill:getEffectIndex(player, card)
		end
		if index == 0 then return end
		if (index == -1 and not next(skill:getSources())) or index == -2 then
			if card:getCommonEffectName() and card:getCommonEffectName() ~= "" then
				room:broadcastSkillInvoke(card:getCommonEffectName(), "common")
			else
				player:broadcastSkillInvoke(card:objectName())
			end
		else
			room:broadcastSkillInvoke(skill_name, index, player)
		end
	end
end
function sgs.CreateBuquRenewSkill(name)
	local buqu_skill = {
		name = "BuquRenew_" .. name,
		events = {sgs.AskForPeaches, sgs.EventLoseSkill},
		frequency = sgs.Skill_Compulsory,
		on_record = function(self, event, room, player, data)
			if event == sgs.EventLoseSkill and data:toString() == self:objectName() then
				player:clearOnePrivatePile("chuang_" .. name)
			end
		end,
		can_trigger = function(self, event, room, player, data)
			if not player or player:isDead() or not player:hasSkill(self:objectName()) then return "" end
			if event ~= sgs.AskForPeaches then return "" end
			local dying_data = data:toDying()
			if dying_data.who:objectName() ~= player:objectName() then
				return ""
			end
			if player:getHp() > 0 then return "" end
			return self:objectName()
		end,
		on_cost = function(self, event, room, player, data)
			if player:hasShownSkill(self:objectName()) or room:askForSkillInvoke(player, self:objectName(), data) then
				room:broadcastSkillInvoke(self:objectName(), player)
				return true
			end
			return false
		end,
		on_effect = function(self, event, room, player, data)
			room:sendCompulsoryTriggerLog(player, self:objectName(), true)
			if room:getCurrent() and room:getCurrent():objectName() == player:objectName() then
				player:setFlags("BuquRenew_" .. name .. "InMyTurn")
			end
			local id = room:drawCard()
			local num = sgs.Sanguosha:getCard(id):getNumber()
			local duplicate = false
			for _, card_id in sgs.qlist(player:getPile("chuang_" .. name)) do
				if sgs.Sanguosha:getCard(card_id):getNumber() == num then
					duplicate = true
					break
				end
			end
			player:addToPile("chuang_" .. name, id)
			if duplicate then
				local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_REMOVE_FROM_PILE, "", self:objectName(), "")
				room:throwCard(sgs.Sanguosha:getCard(id), reason, nil)
			else
				local recover = sgs.RecoverStruct()
				recover.who = player
				recover.recover = 1 - player:getHp()
				room:recover(player, recover)
			end
			return false
		end
	}
	return sgs.CreateTriggerSkill(buqu_skill)
end
function SuperTieqiLBInvalidity(self, player, skill, isHas)
	return (player:getMark("SuperTieqiLB") == 0) or (skill:getFrequency() == sgs.Skill_Compulsory) or skill:isAttachedLordSkill() or table.contains(fake_attached_lord_skills, skill:objectName())
end
local skills = sgs.SkillList()
sgs.Sanguosha:addSkills(skills)
-------------------------------------------------------------------------------
------------------------------------正片开始------------------------------------
-------------------------------------------------------------------------------

--------------------------------------蜀国--------------------------------------
--[[
	【刘备】——乱世的枭雄 体力上限 2（国-标）木美人 G.SHU 001 ♥关羽、张飞、甘夫人
	仁德——出牌阶段每名角色限一次，你可以将任意张手牌交给一名其他角色。当你以此法给出第二张牌时，你可以视为使用一张基本牌。
]]
liubei = sgs.General(general_extension, "liubei", "shu", 4 , true, false, true)
--[[
	仁德——出牌阶段每名角色限一次，你可以将任意张手牌交给一名其他角色。当你以此法给出第二张牌时，你可以视为使用一张基本牌。
]]
RendeLBCard = sgs.CreateSkillCard{
	name = "RendeLBCard",
	skill_name = "RendeLB",
	will_throw = false,
	handling_method = sgs.Card_MethodNone,
	filter = function(self, selected, to_select)
		return #selected == 0 and to_select:objectName() ~= sgs.Self:objectName() and to_select:getMark("RendeLBRecipient") == 0
	end,
	extra_cost = function(self,room,card_use)
		local target = card_use.to:first()
		local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_GIVE, card_use.from:objectName(), target:objectName(), "RendeLB", "")
		room:obtainCard(target, self, reason, false)
	end,
	on_use = function(self, room, source, targets)
		if source:isDead() then return end
		local old_value = source:getMark("RendeLB")
		room:addPlayerMark(source, "RendeLB", self:getSubcards():length())
		room:addPlayerMark(targets[1], "RendeLBRecipient")
		if (old_value < 2) and source:getMark("RendeLB") >= 2 then
			local basic = fetchCards("BasicCard", nil, player)
			table.insert(basic, "cancel")
			local done = false
			while not done do
				done = true
				for _, patt in ipairs(basic) do
					if patt == "cancel" then continue end
					local poi = sgs.Sanguosha:cloneCard(patt, sgs.Card_NoSuit, 0)
					if poi and not poi:isAvailable(source) then
						table.removeOne(basic, patt)
						if patt == "slash" then
							table.removeOne(basic, "thunder_slash")
							table.removeOne(basic, "fire_slash")
						end
						done = false
						break
					end
				end
			end
			local choice = room:askForChoice(source, "RendeLB", table.concat(basic, "+"))
			if choice ~= "cancel" then
				local card = sgs.Sanguosha:cloneCard(choice, sgs.Card_NoSuit, 0)
				if card:targetFixed() then
					card:setSkillName("_RendeLB")
					room:useCard(sgs.CardUseStruct(card, source, sgs.SPlayerList()))
				else
					room:setPlayerProperty(source, "RendeLBBasicCard", sgs.QVariant(choice))
					room:askForUseCard(source, "@@RendeLB", "@RendeLB:::" .. choice, -1, sgs.Card_MethodUse)
					room:setPlayerProperty(source, "RendeLBBasicCard", sgs.QVariant())
				end
			end
		end
	end,
}
RendeLBVS = sgs.CreateViewAsSkill{
	name = "RendeLB",
	n = 999,
	response_pattern = "@@RendeLB",
	view_filter = function(self, selected, to_select)
		if sgs.Sanguosha:getCurrentCardUsePattern() == "@@RendeLB" then return false end
		return not to_select:isEquipped()
	end,
	view_as = function(self, cards)
		if sgs.Sanguosha:getCurrentCardUsePattern() == "@@RendeLB" then
			if #cards == 0 then
				local name = sgs.Self:property("RendeLBBasicCard"):toString()
				local card = sgs.Sanguosha:cloneCard(name, sgs.Card_NoSuit, 0)
				card:setSkillName("_RendeLB")
				return card
			end
		else
			if #cards > 0 then
				local rende = RendeLBCard:clone()
				for _, c in ipairs(cards) do
					rende:addSubcard(c)
				end
				rende:setShowSkill(self:objectName())
				return rende
			end
		end
		return nil
	end,
	enabled_at_play = function(self, player)
		return not player:isKongcheng()
	end
}
RendeLB = sgs.CreateTriggerSkill{
	name = "RendeLB",
	events = {sgs.EventPhaseStart},
	priority = 8,
	view_as_skill = RendeLBVS,
	on_record = function(self, event, room, player, data)
		if player:getPhase() ~= sgs.Player_Play then return false end
		if player:getMark(self:objectName()) > 0 then
			room:setPlayerMark(player, self:objectName(), 0)
		end
		for _,p in sgs.qlist(room:getAllPlayers()) do
			if p:getMark("RendeLBRecipient") > 0 then
				room:setPlayerMark(p, "RendeLBRecipient", 0)
			end
		end
	end,
	can_trigger = function(self, event, room, player, data)
		return ""
	end,
}
liubei:addSkill(RendeLB)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【张飞】——万夫不当 体力上限 2（国-标）KayaK G.SHU 003
	咆哮——锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。
]]
zhangfei = sgs.General(general_extension, "zhangfei", "shu", 4 , true, false, true)
--[[
	咆哮——锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。
]]
paoxiao_2 = sgs.CreateTriggerSkill{
	--摸牌效果
	name = "#paoxiao_2",
	can_preshow = true,
	frequency = sgs.Compulsory,
	events = {sgs.EventPhaseEnd, sgs.PreCardUsed},
	on_record = function(self, event, room, player, data)
		if not (player and player:isAlive()) then return end
		if event == sgs.PreCardUsed then
			local card = data:toCardUse().card
			if card and card:getHandlingMethod() == sgs.Card_MethodUse and card:isKindOf("Slash") then
				player:addMark(self:objectName())
			end
		elseif event == sgs.EventPhaseEnd and (player:getPhase() == sgs.Player_Finish or player:getPhase() == sgs.Player_Start) then
			player:setMark(self:objectName(), 0)
			player:loseAllMarks("paoxiao")
		end
	end,
	can_trigger = function(self, event, room, player, data)
		if player and player:isAlive() and player:hasSkill(self:objectName()) and event == sgs.PreCardUsed then
			if player:getMark(self:objectName()) == 2 and player:getMark("paoxiao") == 0 then
				return self:objectName()
			end
		end
		return ""
	end,
	on_effect = function(self, event, room, player, data)
		player:drawCards(1, self:objectName())
		player:gainMark("paoxiao", 1)
		return false
	end,
}
paoxiao_1 = sgs.CreateTargetModSkill{
	--连杀效果
	name = "paoxiao_1" ,
	frequency = sgs.Skill_Compulsory,
	pattern = "Slash",
	residue_func = function(self, from, card)
		if not sgs.Sanguosha:matchExpPattern("Slash", from, card) then return 0 end
		if from:hasSkill(self:objectName()) then
			return 1000
		else
			return 0
		end
	end,

}
zhangfei:addSkill(paoxiao_1)
zhangfei:addSkill(paoxiao_2)
sgs.insertRelatedSkills(general_extension, "paoxiao_1", "#paoxiao_2")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【诸葛亮】——迟暮的丞相 体力上限 1.5（国-标）木美人 G.SHU 004 ♥黄月英、姜维、蒋琬费祎
	观星——准备阶段，你可以观看牌堆顶的X张牌（X为全场角色数且最多为5），然后以这些牌以任意顺序放置于牌堆顶或牌堆底。
	空城——锁定技，若你没有手牌：1.当你成为【杀】或【决斗】的目标时，取消之；2.你的回合外，其他角色交给你的牌置于你的武将牌上，摸牌阶段你获得武将牌上的牌。
]]
zhugeliang = sgs.General(general_extension, "zhugeliang", "shu", 3 , true, false, true)
zhugeliang:addSkill("guanxing")
--[[
	空城——锁定技，若你没有手牌：1.当你成为【杀】或【决斗】的目标时，取消之；2.你的回合外，其他角色交给你的牌置于你的武将牌上，摸牌阶段你获得武将牌上的牌。
]]
LuaKongcheng = sgs.CreateTriggerSkill{
	name = "LuaKongcheng",
	events = {sgs.TargetConfirming},
	frequency = sgs.Skill_Compulsory,

    can_trigger = function(self,event,room,player,data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
        if player:isKongcheng() then
            local use = data:toCardUse()
            if use.card and (use.card:isKindOf("Slash") or use.card:isKindOf("Duel")) and use.to:contains(player) then
                return self:objectName()
			end
		end
	end,
    on_cost = function(self,event,room,player,data)
        if player:hasShownSkill(self) or player:askForSkillInvoke(self) then
            room:broadcastSkillInvoke(self:objectName(), player)
            return true
		end
	end,
    on_effect = function(self,event,room,player,data)
        room:sendCompulsoryTriggerLog(player, self:objectName(),true)
        local use = data:toCardUse()
        sgs.Room_cancelTarget(use, player)
        data:setValue(use)
	end,
}
kongcheng_2 = sgs.CreateTriggerSkill{
	name = "kongcheng_2",
	frequency = sgs.Skill_Compulsory,
	events = {sgs.BeforeCardsMove},
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) or player:getPhase() ~= sgs.Player_NotActive
		 then return false end
		local move = data:toMoveOneTime()
		if not move.to and move.from:objectName() == player:objectName() then return false end
		if move.to:objectName() ~= player:objectName() then return false end
		if (move.to_place == sgs.Player_PlaceHand) and (move.reason.m_reason==sgs.CardMoveReason_S_REASON_PREVIEWGIVE
		or (move.from and (move.from:objectName()~=player:objectName()))) then
			for i = 0, move.card_ids:length()-1, 1 do
				local id = move.card_ids:at(i)
				card = sgs.Sanguosha:getCard(id)
				return self:objectName()
			end
		end
		return false
	end,
	on_cost = function(self,event,room,player,data)
        if player:hasShownSkill(self) or player:askForSkillInvoke(self) then
            room:broadcastSkillInvoke(self:objectName(), player)
            return true
		end
	end,
	on_effect = function(self, event, room, player, data)
		local move = data:toMoveOneTime()
		local card
		local dummy = sgs.Sanguosha:cloneCard("peach")
		for i = 0, move.card_ids:length()-1, 1 do
			local id = move.card_ids:at(i)
			if (move.to_place == sgs.Player_PlaceHand) and (move.reason.m_reason==sgs.CardMoveReason_S_REASON_PREVIEWGIVE
			or (move.from and(move.from:objectName()~=player:objectName()))) and player:isKongcheng() then
				dummy:addSubcard(id)
			end
		end
		for _,id in sgs.qlist(dummy:getSubcards()) do
			move.card_ids:removeOne(id)
		end
		data:setValue(move)
		player:addToPile("qin", dummy:getSubcards())
		dummy:deleteLater()
	end,
}
qinObtain = sgs.CreatePhaseChangeSkill{
	name = "#qin-obtain",
	frequency = sgs.Skill_Compulsory,
	can_trigger = function(self, event, room, player, data)
		if player:isAlive() and (player:getPhase() == sgs.Player_Draw) and not player:getPile("qin"):isEmpty() then return self:objectName() end
		return ""
	end,
	on_cost = function(self, event, room, player, data)
		return true
	end,
	on_phasechange = function(self, player)
		local room = player:getRoom()
		local dummy = sgs.DummyCard(player:getPile("qin"))
		local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_EXCHANGE_FROM_PILE, player:objectName(), "qin", "")
		room:obtainCard(player, dummy, reason, false)
		dummy:deleteLater()
	end,
}
sgs.insertRelatedSkills(general_extension,"kongcheng_2", "#qin-obtain")
zhugeliang:addSkill(kongcheng_2)
zhugeliang:addSkill(qinObtain)
zhugeliang:addSkill(LuaKongcheng)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【马超】——一骑当千 体力上限 2（国-标）木美人&张帅 G.SHU 006
	马术——锁定技，你计算与其他角色的距离-1。
	铁骑——当你使用【杀】指定一个目标后，你可以判定，然后令其本回合一张明置的武将牌的非锁定技失效，除非该角色弃置与结果花色相同的一张牌，否则不能使用【闪】。
]]
machao = sgs.General(general_extension, "machao", "shu", 4 , true, false, true)
--[[
	马术——锁定技，你计算与其他角色的距离-1。
]]
mashu_1 = sgs.CreateDistanceSkill{
	name = "mashu_1",
	correct_func = function(self, from, to)
		if from:hasSkill("mashu_1") and from:hasShownSkill(self:objectName()) then
			return -1
		end
	end,
}
machao:addSkill(mashu_1)
--[[
	铁骑——当你使用【杀】指定一个目标后，你可以判定，然后令其本回合一张明置的武将牌的非锁定技失效，除非该角色弃置与结果花色相同的一张牌，否则不能使用【闪】。
]]
SuperTieqiLB = sgs.CreateTriggerSkill{
	name = "SuperTieqiLB",
}
TieqiLB = sgs.CreateTriggerSkill{
	name = "TieqiLB",
	can_preshow = true,
	events = {sgs.TargetChosen, sgs.FinishJudge},
	frequency = sgs.Skill_Frequent,
	on_record = function(self, event, room, player, data)
		if event == sgs.FinishJudge then
			local judge = data:toJudge()
			if judge.reason == self:objectName() then
				judge.pattern = judge.card:getSuitString()
			end
		end
	end,
	can_trigger = function(self, event, room, player, data)
		if (event == sgs.TargetChosen) and (player and player:isAlive() and player:hasSkill(self:objectName())) then
			local use = data:toCardUse()
			if not use.card or not use.from then return false end
			if player:objectName() ~= use.from:objectName() or not use.card:isKindOf("Slash") then return false end
			local targets = {}
			for _, p in sgs.qlist(use.to) do
				table.insert(targets, p:objectName())
			end
			return self:objectName() .. "->" .. table.concat(targets,"+")
		end
		return ""
	end	,
	on_cost = function(self, event, room, player, data, ask_who)
		local d = sgs.QVariant()
		d:setValue(player)
		if room:askForSkillInvoke(ask_who, self:objectName(), d) then
			room:broadcastSkillInvoke(self:objectName(), ask_who)
			return true
		end
		return false
	end,
	on_effect = function(self, event, room, player, data, ask_who)
		local use = data:toCardUse()
		local jink_list = ask_who:getTag("Jink_"..use.card:toString()):toList()
		local index = use.to:indexOf(player)

		if player and player:isAlive() then
			local judge = sgs.JudgeStruct()
			local kingdom_num = getKingdomCount(player)
			judge.pattern = ".|.|."
			judge.reason = self:objectName()
			judge.who = ask_who
			judge.play_animation = false
			room:judge(judge)

			if kingdom_num == 2 then
				player:addMark("TieqiLB")
				doNonCompulsoryInvalidity(ask_who, player, "TieqiLB")
				room:addPlayerMark(player, "@skill_invalidity")
			end

			if ((player:isAlive() and not player:canDiscard(player, "he")) or not room:askForCard(player, ".|" .. judge.pattern, "@TieqiLB-discard:::" .. judge.pattern, --[[_data]]data, sgs.Card_MethodDiscard)) then
				local log = sgs.LogMessage()
				log.type = "#NoJink"
				log.from = player
				room:sendLog(log)
				jink_list:replace(index,sgs.QVariant(0))
			end
		end

		ask_who:setTag("Jink_"..use.card:toString(), sgs.QVariant(jink_list))
	end,
}
TieqiLBClear = sgs.CreateTriggerSkill {
	name = "#TieqiLB-clear",
	events = {sgs.EventPhaseStart},
	priority = 8,
	global = true,
	on_record = function(self, event, room, player, data)
		if player:getPhase() ~= sgs.Player_NotActive then return false end
		for _,p in sgs.qlist(room:getAllPlayers()) do
			if p:getMark("SuperTieqiLB") > 0 then
				room:removePlayerMark(p, "@skill_invalidity")
				room:setPlayerMark(p, "SuperTieqiLB", 0)
				updateSkillValidity(sgs.Sanguosha:getSkill("SuperTieqiLB"), SuperTieqiLBInvalidity)
			end
			if p:getMark("TieqiLB") > 0 then
				for i = 1, p:getMark("TieqiLB") do
					room:removePlayerMark(p, "@skill_invalidity")
				end
				room:setPlayerMark(p, "TieqiLB", 0)
				clearNonCompulsoryInvalidity(player, p, "TieqiLB")

			end
		end
	end,
	can_trigger = function(self, event, room, player, data)
		return ""
	end
}
machao:addSkill(TieqiLB)
machao:addSkill(TieqiLBClear)
local skillList = sgs.SkillList()
if not sgs.Sanguosha:getSkill("SuperTieqiLB") then skillList:append(SuperTieqiLB) end
sgs.Sanguosha:addSkills(skillList)
-------------------------------------------------------------------------------

--------------------------------------吴国--------------------------------------
--[[
	【吕蒙】——白衣渡江 体力上限 2（国-标）樱花闪乱 G.WU 003
	克己——锁定技，若你没有在出牌阶段内使用过颜色不同的牌，则你本回合手牌上限+4。
	谋断——结束阶段，若你于出牌阶段使用过四种花色或三种类别的牌，则你可以移动场上的一张牌。
]]
lvmeng = sgs.General(general_extension, "lvmeng", "wu", 4, true, false, true)
--[[
	克己——锁定技，若你没有在出牌阶段内使用过颜色不同的牌，则你本回合手牌上限+4。
]]
LuaKejiRecord = sgs.CreateTriggerSkill{
	name = "#LuaKejiRecord",
	events = {sgs.PreCardUsed},
	frequency = sgs.Compulsory;
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
		if not player:getPhase() == sgs.Player_Play then return false end
		local card
		if event == sgs.PreCardUsed then
			card = data:toCardUse().card
		end
		if card:isRed() then
			player:setFlags("red")
		elseif card:isBlack() then
			player:setFlags("black")
		end
	end,
}
LuaKeji = sgs.CreateTriggerSkill{
	name = "LuaKeji",
	events = {sgs.EventPhaseChanging},
	frequency = sgs.Skill_Frequent,
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
		local change = data:toPhaseChange()
		if not (player:hasFlag("red") and player:hasFlag("black")) and change.to == sgs.Player_Discard then
			return self:objectName()
		end
	end,
	on_cost = function(self, event, room, player, data)
		if player:askForSkillInvoke(self:objectName()) then
			if player:getHandcardNum() > player:getMaxCards() then
				room:broadcastSkillInvoke(self:objectName(), player)
			end
            return true
		end
	end,
	on_effect = function(self, event, room, player, data)
		player:setFlags("cankeji")
	end,
}
Keji_maxcard = sgs.CreateMaxCardsSkill{
	name = "#LuaKeji_maxcard",
	frequency = sgs.Skill_Compulsory,
	extra_func = function(self, target)
		if target:hasFlag("cankeji") then
			return 4
		else
			return 0
		end
	end,
}
sgs.insertRelatedSkills(general_extension, "LuaKeji", "#LuaKejiRecord", "#LuaKeji_maxcard")
lvmeng:addSkill(LuaKeji)
lvmeng:addSkill(LuaKejiRecord)
lvmeng:addSkill(Keji_maxcard)
--[[
	谋断——结束阶段，若你于出牌阶段使用过四种花色或三种类别的牌，则你可以移动场上的一张牌。
]]
luaMouduanCard = sgs.CreateSkillCard{
	name = "luaMouduanCard",
	target_fixed = false,
	will_throw = false,
	filter = function(self, targets, to_select)
		local phase = sgs.Self:getMark("MouduanPhase")
		if phase == sgs.Player_Draw then
			if to_select:objectName() ~= sgs.Self:objectName() then
				if not to_select:isKongcheng() then
					return #targets < 2
				end
			end
		elseif phase == sgs.Player_Finish then
			if #targets == 0 then
				if to_select:getJudgingArea():length() > 0 then
					return true
				end
				return to_select:getEquips():length() > 0
			end
		end
		return false
	end,

	feasible = function(self, targets)
		local phase = sgs.Self:getMark("MouduanPhase")
		if phase == sgs.Player_Draw then
			if #targets > 0 then
				return #targets <= 2
			end
		elseif phase == sgs.Player_Finish then
			return #targets == 1
		end
		return false
	end,

	on_use = function(self, room, source, targets)
		local phase = source:getMark("MouduanPhase")
		if phase == sgs.Player_Draw then
			if #targets == 0 then return end
			local moves = sgs.CardsMoveList()
			local move1 = sgs.CardsMoveStruct()
			move1.card_ids:append(room:askForCardChosen(source, targets[1], "h", "luaMouduan"))
			move1.to = source
			move1.to_place = sgs.Player_PlaceHand
			moves:append(move1)
			if #targets == 2 then
				local move2 = sgs.CardsMoveStruct()
				move2.card_ids:append(room:askForCardChosen(source, targets[2], "h", "luaMouduan"))
				move2.to = source
				move2.to_place = sgs.Player_PlaceHand
				moves:append(move2)
			end
			room:moveCardsAtomic(moves, false)

		elseif phase == sgs.Player_Finish then
			if #targets == 0 then return end

			local from = targets[1]
			if from:getCards("ej"):isEmpty() then return end

			local card_id = room:askForCardChosen(source, from, "ej", "luaMouduan")
			local card = sgs.Sanguosha:getCard(card_id)
			local place = room:getCardPlace(card_id)

			local equip_index = -1
			if place == sgs.Player_PlaceEquip then
				local equip = card:getRealCard():toEquipCard()
				equip_index = equip:location()
			end
			local tos = sgs.SPlayerList()
			for _,p in sgs.qlist(room:getAlivePlayers()) do
				if equip_index ~= -1 then
					if not p:getEquip(equip_index) then
						tos:append(p)
					end
				else
					if not source:isProhibited(p, card) and not p:containsTrick(card:objectName()) then
						tos:append(p)
					end
				end
			end

			local tag = sgs.QVariant()
			tag:setValue(from)
			room:setTag("MouduanTarget", tag)
			local to = room:askForPlayerChosen(source, tos, "luaMouduan", "@Mouduan-to:::" .. card:objectName())
			if to then
				room:doAnimate(1, from:objectName(), to:objectName())
				local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_TRANSFER, source:objectName(), "luaMouduan", "")
				room:moveCardTo(card, from, to, place, reason)

				if place == sgs.Player_PlaceDelayedTrick then
					local use = sgs.CardUseStruct()
					use.card = card
					use.from = nil
					use.to:append(to)
					local _data = sgs.QVariant()
					_data:setValue(use)
					room:getThread():trigger(sgs.TargetConfirming, room, to, _data)
					local new_use = _data:toCardUse()
					if new_use.to:isEmpty() then card:onNullified(to) end

					for _, p in sgs.qlist(room:getAllPlayers()) do
						room:getThread():trigger(sgs.TargetConfirmed, room, p, _data)
					end
				end
			end
			room:removeTag("MouduanTarget")
		end
	end,
}
luaMouduanVS = sgs.CreateZeroCardViewAsSkill{
	name = "luaMouduan",
	response_pattern = "@@luaMouduan",
	view_filter = function(self, selected, to_select)
		return false
	end ,
	view_as = function(self, cards)
		return luaMouduanCard:clone()
	end,
}
luaMouduanRecord = sgs.CreateTriggerSkill{
	name = "#luaMouduanRecord",
	events = {sgs.PreCardUsed},
	frequency = sgs.Compulsory;
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
		if not player:getPhase() == sgs.Player_Play then return false end
		local card
		if event == sgs.PreCardUsed then
			card = data:toCardUse().card
		end
		local suit = card:getSuitString()
		local type = card:getType()
		player:setFlags(suit)
		player:setFlags(type)
	end,
}
luaMouduan = sgs.CreateTriggerSkill{
	name = "luaMouduan",
	events = {sgs.EventPhaseChanging},
	view_as_skill = luaMouduanVS,
	can_preshow = true,
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
		if not ((player:hasFlag("spade") and player:hasFlag("heart") and player:hasFlag("diamond") and player:hasFlag("club")) or (player:hasFlag("equip") and player:hasFlag("basic") and player:hasFlag("trick"))) then return false end
		local change = data:toPhaseChange()
		local nextphase = change.to
		if nextphase ~= sgs.Player_Finish then return false end
		room:setPlayerMark(player, "MouduanPhase", nextphase)
		local index = 3
		if index > 0 and player:canDiscard(player, "h") then return self:objectName() end
	end,

	on_cost = function(self, event, room, player, data)
		local change = data:toPhaseChange()
		local nextphase = change.to
        local index = 3
        local discard_prompt = string.format("谋断")
        room:broadcastSkillInvoke(self:objectName())
		room:notifySkillInvoked(player, self:objectName())
        if not player:isAlive() then return false end
        if not player:isSkipped(change.to) then return true end
	end,

	on_effect = function(self, event, room, player, data)
		local change = data:toPhaseChange()
		local index = 3
        local use_prompt = string.format("谋断")
        room:askForUseCard(player, "@@luaMouduan", use_prompt, index)
        return false
    end,
}
lvmeng:addSkill(luaMouduanRecord)
lvmeng:addSkill(luaMouduan)
sgs.insertRelatedSkills(general_extension, "luaMouduan", "#luaMouduanRecord")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【黄盖】——轻身为国 体力上限 2（国-标）G.G.G. G.WU 004
	苦肉——出牌阶段限一次，你可以弃一张牌，然后你失去1点体力并摸三张牌，本回合你可以多使用一张【杀】。
]]
huanggai = sgs.General(general_extension, "huanggai", "wu", 4 , true, false, true)
--[[
	苦肉——出牌阶段限一次，你可以弃一张牌，然后你失去1点体力并摸三张牌，本回合你可以多使用一张【杀】。
]]
kurouCard = sgs.CreateSkillCard{
	name = "kurouCard",
	skill_name = "kurou_1",
	target_fixed = true,
	on_use = function(self, room, source)
		room:loseHp(source)
		room:setPlayerFlag(source, "zhaxiang")
		if source:isAlive() then
		    source:drawCards(3)
		end
	end,
}
KurouMod = sgs.CreateTargetModSkill{
	name = "#KurouMod",
	pattern = "Slash",
	residue_func = function(self, from, card)
        if from:hasFlag("zhaxiang") then
            return 1
        else
            return 0
		end
	end,
}
kurou_1 = sgs.CreateOneCardViewAsSkill{
	name = "kurou_1",
	filter_pattern = ".!",
	view_as = function(self, originalCard)
		local card = kurouCard:clone()
		card:addSubcard(originalCard)
		card:setShowSkill(self:objectName())
		return card
	end,
	enabled_at_play = function(self, player)
		return not player:hasUsed("#kurouCard") and player:getHp() > 0 and player:canDiscard(player, "he")
	end
}
huanggai:addSkill(kurou_1)
huanggai:addSkill(KurouMod)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【周瑜】——大都督 体力上限 1.5（国-标）绘聚艺堂 G.WU 005 ♥黄盖、小乔
	英姿——锁定技，摸牌阶段，你多摸一张牌；你的手牌上限与你的体力上限相等。
	反间——出牌阶段限一次，你可以展示一张手牌并交给一名其他角色，其选择一项：1.展示所有手牌，弃置与此牌同花色的牌；2.失去1点体力。
]]
zhouyu = sgs.General(general_extension, "zhouyu", "wu", 3 , true, false, true)
--[[
	反间——出牌阶段限一次，你可以展示一张手牌并交给一名其他角色，其选择一项：1.展示所有手牌，弃置与此牌同花色的牌；2.失去1点体力。
]]
fanjian_card = sgs.CreateSkillCard{
	name = "fanjian_card",
	skill_name = "fanjian_1",
	target_fixed = false,
	will_throw = false,
	extra_cost = function(self, room, card_use)
		local target = card_use.to:first()
		room:showCard(card_use.from, self:getSubcards():first())
		local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_GIVE, card_use.from:objectName(), target:objectName(), "fanjian_1", "")
		room:obtainCard(target, self, reason)
	end,
	on_effect = function(self, effect)
		local source = effect.from
		local target = effect.to
		local room = source:getRoom()
		local suit = self:getSuit()
		if not target:isAlive() then return end
		if target:isNude() then
			room:loseHp(target)
			return true
		elseif target:isKongcheng() then
			local a = 0
			for _,card in sgs.qlist(target:getCards("he")) do
				if (card:getSuit() == suit) and target:canDiscard(target, card:getEffectiveId()) then
					a = 1
					break
				end
			end
			if a == 0 then
				room:loseHp(target)
				return true
			end
		end
	    local choice = room:askForChoice(target, self:objectName(), "展示所有手牌，弃置与此牌同花色的牌+失去一点体力")
		if choice == "展示所有手牌，弃置与此牌同花色的牌" then
			room:showAllCards(target)
			for _,card in sgs.qlist(target:getCards("he")) do
				if (card:getSuit() == suit) and target:canDiscard(target, card:getEffectiveId()) then
					room:throwCard(card, target)
				end
			end
		else
			room:loseHp(target)
		end
	end,
}
fanjian_1 = sgs.CreateOneCardViewAsSkill{
	name = "fanjian_1",
	filter_pattern = ".|.|.|hand",
	view_as = function(self, originalCard)
		local card = fanjian_card:clone()
		card:addSubcard(originalCard)
		card:setShowSkill(self:objectName())
		return card
	end,
	enabled_at_play = function(self, player)
		return not player:hasUsed("#fanjian_card") and not player:isKongcheng()
	end
}
zhouyu:addSkill(fanjian_1)
--[[
	英姿——锁定技，摸牌阶段，你多摸一张牌；你的手牌上限与你的体力上限相等。
]]--
yingzi_first = sgs.CreateDrawCardsSkill{
	--摸牌效果
	name = "yingzi_first",
	frequency = sgs.Skill_Compulsory,
	can_preshow = true,
	on_cost = function(self,event,room,player,data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
			return true
	end,

	draw_num_func = function(self,player,n)
		if player:getMark("LuaHunshang") == 1 and player:hasSkill("fanjian_1") then
			return n + 2
		else
			return n + 1
		end
	end,
}
yingzi_second = sgs.CreateMaxCardsSkill{
	--锁手牌上限效果
	name = "#yingzi_second",
	frequency = sgs.Skill_Compulsory,
	fixed_func = function(self, target)
		if target:hasShownSkill("#yingzi_second") then
			return target:getMaxHp()
		else
			return -1
		end
	end,
}
sgs.insertRelatedSkills(general_extension, "yingzi_first", "#yingzi_second")
zhouyu:addSkill(yingzi_first)
zhouyu:addSkill(yingzi_second)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【孙坚】——武烈帝 体力上限 2.5（国-标）LiuHeng G.WU 009
	英魂——准备阶段，若你已受伤，你可以选择一名其他角色并选择一项：1.令其摸X张牌，然后弃置一张牌；2.令其摸一张牌，然后弃置X张牌。（X为你已损失的体力值）。
]]
sunjian = sgs.General(general_extension, "sunjian", "wu", 5 , true, false, true)
sunjian:addSkill("yinghun_sunjian")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【孙策】——江东小霸王 体力上限 2（国-势）木美人 G.WU 010
	激昂——当你使用【决斗】或红色【杀】指定目标后，或成为【决斗】或红色【杀】的目标后，你可以摸一张牌。
	鹰扬——你拼点的牌亮出后，你可以令此牌的点数+3或-3。
	魂殇——副将技，此武将牌减少半个阴阳鱼；准备阶段，若你的体力值不大于1，则你本回合获得“英姿”和“英魂”。
]]
sunce = sgs.General(general_extension, "sunce", "wu", 4, true, false, true)
--[[
	魂殇——副将技，此武将牌减少半个阴阳鱼；准备阶段，若你的体力值不大于1，则你本回合获得“英姿”和“英魂”。
	描述没有变化。主要问题是英姿改了，孙笨的魂殇也要跟着改。
]]
Newhunshang = sgs.CreatePhaseChangeSkill{
	name = "Newhunshang",
	relate_to_place = "deputy",
	frequency = sgs.Skill_Frequent,
	can_trigger = function(self,event,room,player)
		if not (player and player:isAlive() and player:hasSkill(self:objectName())) then return false end
		if player:getPhase() == sgs.Player_Start and player:getHp() == 1 then
			return self:objectName()
		end
	end,
	on_cost = function(self, event, room, player, data)
		return room:askForSkillInvoke(player, self:objectName(), data)
	end,
	on_phasechange = function(self, player)
		local room = player:getRoom()
		player:gainMark("LuaHunshang", 1)
		if player:hasSkill("yingzi_first") then
			room:handleAcquireDetachSkills(player, "yinghun")
		else
			room:handleAcquireDetachSkills(player, "yingzi_first|yinghun")
		end
		return false
	end,
}
Newhunshang_1 = sgs.CreatePhaseChangeSkill{
	name = "#Newhunshang_1",
	relate_to_place = "deputy",
	frequency = sgs.Skill_Compulsory,
	can_trigger = function(self,event,room,player)
		if not (player and player:isAlive() and player:hasSkill(self:objectName())) then return false end
		if player:getPhase() == sgs.Player_Finish and player:getMark("LuaHunshang") == 1 then
			return self:objectName()
		end
	end,
	on_cost = function(self,event,room,player,data)
		return true
	end,
	on_phasechange = function(self, player)
		local room = player:getRoom()
		if player:getGeneralName():match("sunjian") then
			room:detachSkillFromPlayer(player, "yingzi_first")
		elseif player:hasSkill(fanjian_1) then
			room:detachSkillFromPlayer(player, "yinghun")
		else
			room:detachSkillFromPlayer(player, "yingzi_first")
			room:detachSkillFromPlayer(player, "yinghun")
		end
		player:loseAllMarks("LuaHunshang")
	end,
}
sgs.insertRelatedSkills(general_extension, "Newhunshang", "#Newhunshang_1")
sunce:addSkill(Newhunshang)
sunce:addSkill(Newhunshang_1)
sunce:setDeputyMaxHpAdjustedValue(-1)
sunce:addSkill("jiang")
sunce:addSkill("yingyang")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【小乔】——矫情之花 体力上限 1.5（国-标）绘聚艺堂 G.WU 011
	天香——当你受到伤害时，你可以弃置一张红桃手牌，防止此次伤害并选择一名其他角色，你选择一项：令其受到1点伤害，然后摸X张牌（X为其已损失体力值且至多为5）；令其失去1点体力，然后其获得你弃置的牌。
	红颜——锁定技，你的黑桃牌视为红桃牌。
]]
xiaoqiao = sgs.General(general_extension, "xiaoqiao", "wu", 3, false, false, true)
--[[
	天香——当你受到伤害时，你可以弃置一张红桃手牌，防止此次伤害并选择一名其他角色，你选择一项：令其受到1点伤害，然后摸X张牌（X为其已损失体力值且至多为5）；令其失去1点体力，然后其获得你弃置的牌。
]]
LuaTianxiangCard = sgs.CreateSkillCard{
	name = "LuaTianxiangCard",
	on_effect = function(self,effect)
		effect.to:setFlags("tianxiang_target")
		effect.from:setFlags("tianxiang_invoke")
	end,
}
LuaTianxiangVS = sgs.CreateOneCardViewAsSkill{
	name = "LuaTianxiang",
	response_pattern = "@@LuaTianxiang",
	view_as = function(self, card)
		local tianxiangCard = LuaTianxiangCard:clone()
		tianxiangCard:addSubcard(card)
		tianxiangCard:setSkillName(self:objectName())
        return tianxiangCard
	end,

	view_filter = function(self, to_select)
		if sgs.Self:isJilei(to_select) then return false end
		local pat = ".|heart|.|hand"
		return sgs.Sanguosha:matchExpPattern(pat, sgs.Self, to_select)
    end,
}
LuaTianxiang = sgs.CreateTriggerSkill{
	name = "LuaTianxiang",
	events = {sgs.DamageInflicted},
	view_as_skill = LuaTianxiangVS,
	can_preshow = true,
	can_trigger = function(self,event,room,xiaoqiao,data)
		if not xiaoqiao or xiaoqiao:isDead() or not xiaoqiao:hasSkill(self:objectName()) then return false end
		local damage = data:toDamage()
		if damage.damage == 0 then return false end
		if xiaoqiao:canDiscard(xiaoqiao, "h") then
			return self:objectName()
		end
	end,
	on_cost = function(self,event,room,xiaoqiao,data)
		for _, p in sgs.qlist(room:getAlivePlayers()) do
            p:setFlags("-tianxiang_target")
		end
		xiaoqiao:setFlags("-tianxiang_invoke");
		xiaoqiao:setTag("TianxiangDamage",data)
		card_1 = room:askForUseCard(xiaoqiao, "@@LuaTianxiang", "@tianxiang-card", -1, sgs.Card_MethodDiscard)
		xiaoqiao:removeTag("TianxiangDamage")
		if xiaoqiao:hasFlag("tianxiang_invoke") then
			return true
		end
	end,
	on_effect = function(self,event,room,xiaoqiao,data)
		local target
		for _, p in sgs.qlist(room:getAlivePlayers()) do
			if p:hasFlag("tianxiang_target") then
				target = p
				break
			end
		end
		local choiceList = {"令其失去1点体力，然后其获得你弃置的牌"}
		table.insert(choiceList, 1, "令其受到1点伤害，然后摸X张牌")
		local choice = room:askForChoice(xiaoqiao, self:objectName(), table.concat(choiceList, "+"))
		if choice == "令其受到1点伤害，然后摸X张牌" then
			xiaoqiao:setFlags("-tianxiang_invoke")
			target:setFlags("-tianxiang_target")
			local damage = data:toDamage()
			damage.damage = 0
			damage.nature = sgs.DamageStruct_Normal
			room:damage(sgs.DamageStruct("LuaTianxiang", target, target))
			local d = sgs.QVariant()
			d:setValue(damage)
			xiaoqiao:setTag("TransferDamage", d)
			target:drawCards(target:getLostHp())
			return true
		elseif choice == "令其失去1点体力，然后其获得你弃置的牌" then
			xiaoqiao:setFlags("-tianxiang_invoke")
			target:setFlags("-tianxiang_target")
			local damage = data:toDamage()
			damage.damage = 0
			damage.nature = sgs.DamageStruct_Normal
			room:loseHp(target, 1)
			local d = sgs.QVariant()
			d:setValue(damage)
			xiaoqiao:setTag("TransferDamage", d)
			target:obtainCard(card_1)
			return true
		end
	end,
}
xiaoqiao:addSkill(LuaTianxiang)
xiaoqiao:addSkill("hongyan")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【周泰】——历战之躯 体力上限 2（国-标）Thinking G.WU 013
	不屈——锁定技，当你处于濒死状态时，你将牌堆顶的一张牌置于你的武将牌上，称为“创”：若此牌点数与已有的“创”点数均不同，你将体力回复至1点；若点数相同，将此牌置入弃牌堆。
	奋激——一名角色的结束阶段，若其没有手牌，你可令其摸两张牌，然后你失去1点体力。
]]
zhoutai = sgs.General(general_extension, "zhoutai", "wu", 4 , true, false, true)
--[[
	不屈——锁定技，当你处于濒死状态时，你将牌堆顶的一张牌置于你的武将牌上，称为“创”：若此牌点数与已有的“创”点数均不同，你将体力回复至1点；若点数相同，将此牌置入弃牌堆。
	写在helper function里，这里直接调用。
]]
BuquRenew_zhoutai = sgs.CreateBuquRenewSkill("zhoutai")
zhoutai:addSkill(BuquRenew_zhoutai)
--[[
	奋激——一名角色的结束阶段，若其没有手牌，你可令其摸两张牌，然后你失去1点体力。
]]
fenji = sgs.CreateTriggerSkill{
	name = "fenji" ,
	events = {sgs.EventPhaseStart} ,
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() then return false end
		local zhoutai = room:findPlayerBySkillName(self:objectName())
		if zhoutai and player:getPhase() == sgs.Player_Finish and player:isKongcheng() then
			return self:objectName(), zhoutai
		end
	end,
	on_cost = function(self, event, room, player, data, zhoutai)
		if zhoutai:askForSkillInvoke(self:objectName(), data) then
			room:loseHp(zhoutai, 1)
			return true
		end
	end,
	on_effect = function(self, event, room, player, data)
		room:drawCards(player, 2)
	end,
}
zhoutai:addSkill(fenji)
-------------------------------------------------------------------------------

--------------------------------------群雄--------------------------------------
--[[
	【华佗】——神医 体力上限 1.5（国-标）琛·美弟奇 G.QUN 001
	急救——你的回合外，你可以将一张红色牌当【桃】使用。
	除疠——出牌阶段限一次，你可以选择至多三名势力各不相同或未确定势力的角色，然后你弃置你和这些角色的各一张牌。因此失去黑桃牌的角色摸一张牌。
]]
huatuo = sgs.General(general_extension, "huatuo", "qun", 3 , true, false, true)
--[[
	除疠——出牌阶段限一次，你可以选择至多三名势力各不相同或未确定势力的角色，然后你弃置你和这些角色的各一张牌。因此失去黑桃牌的角色摸一张牌。
]]
ChuliCard = sgs.CreateSkillCard{
	name = "ChuliCard",
	skill_name = "Chuli",
	filter = function(self,selected,to_select,player)
		if to_select:objectName() == player:objectName() then return false end
		return true
	end,
	feasible = function(self,targets)
		if #targets == 0 then return false end
		for _, p in ipairs(targets) do
			for _, other in ipairs(targets) do
				if (p:objectName() ~= other:objectName()) then return false end
			end
		end
		return true
	end,
	on_use = function(self, room, source, targets)
		local targetlist = targetsTable2QSPList(targets)
		targetlist:append(source)
		room:sortByActionOrder(targetlist)
		local players = sgs.SPlayerList()
		for _, p in sgs.qlist(targetlist) do
			if not p:isAlive() or not source:isAlive() or not source:canDiscard(p, "he") then continue end
			if p:objectName() == source:objectName() then
				local card = room:askForCard(source, "..!", "请弃置一张牌", sgs.QVariant())
				if card:getSuit() == sgs.Card_Spade then players:append(source) end
			else
				local card_id = room:askForCardChosen(source, p, "he", "Chuli", false, sgs.Card_MethodDiscard)
				if sgs.Sanguosha:getCard(card_id):getSuit() == sgs.Card_Spade then
					players:append(p)
				end
				local reason = sgs.CardMoveReason(sgs.CardMoveReason_S_REASON_DISMANTLE, source:objectName(), p:objectName(), "Chuli", nil)
				room:throwCard(sgs.Sanguosha:getCard(card_id), reason, p, source)
			end
		end
		for _, p in sgs.qlist(players) do
			if p:isAlive() then p:drawCards(1) end
		end
	end,
}
Chuli = sgs.CreateZeroCardViewAsSkill{
	name = "Chuli",
	view_as = function(self)
		local card = ChuliCard:clone()
		card:setShowSkill(self:objectName())
		return card
	end,
	enabled_at_play = function(self, player)
		return not player:isNude() and not player:hasUsed("#ChuliCard")
	end
}
huatuo:addSkill(Chuli)
huatuo:addSkill("jijiu")
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【袁绍】——高贵的名门 体力上限 2（国-标）北辰菌 G.QUN 004 ♥颜良&文丑
	乱击——出牌阶段，你可以将两张手牌当【万箭齐发】使用（不能使用本回合发动此技能时已用过的花色） ，然后与你势力相同的角色打出【闪】后可以摸一张牌。
]]
yuanshao = sgs.General(general_extension, "yuanshao", "qun", 4 , true, false, true)
--[[
	乱击——出牌阶段，你可以将两张手牌当【万箭齐发】使用（不能使用本回合发动此技能时已用过的花色） ，然后与你势力相同的角色打出【闪】后可以摸一张牌
]]
LuaLuanji = sgs.CreateViewAsSkill{
	name = "LuaLuanji",
	response_or_use = true,
	view_filter = function(self,selected,to_select)
		local player = sgs.Self
		local diamond, spade, club, heart
		if player:hasFlag("diamond") then
			diamond = sgs.Card_Diamond
		end
		if player:hasFlag("club") then
			club = sgs.Card_Club
		end
		if player:hasFlag("heart") then
			heart = sgs.Card_Heart
		end
		if player:hasFlag("spade") then
			spade = sgs.Card_Spade
		end
		if #selected == 0 then
			return not to_select:isEquipped() and ((to_select:getSuit() ~= spade) and (to_select:getSuit() ~= diamond) and (to_select:getSuit() ~= club) and (to_select:getSuit() ~= heart))
        elseif #selected == 1 then
			local card = selected[1]
			return not to_select:isEquipped() and ((to_select:getSuit() ~= spade) and (to_select:getSuit() ~= diamond) and (to_select:getSuit() ~= club) and (to_select:getSuit() ~= heart))
		else
            return false
		end
	end,
	view_as = function(self,cards)
		local player = sgs.Self
		if #cards == 2 then
			local aa = sgs.Sanguosha:cloneCard("archery_attack", sgs.Card_SuitToBeDecided, 0)
			for _, c in ipairs(cards) do
				aa:addSubcard(c)
				local suit = c:getSuitString()
				player:setFlags(suit)
			end
			aa:setSkillName(self:objectName())
			aa:setShowSkill(self:objectName())
			return aa
		else
			return nil
		end
	end,
}
yuanshao:addSkill(LuaLuanji)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【庞德】——人马一体 体力上限 2（国-标）LiuHeng G.QUN 008
	马术——锁定技，你计算与其他角色的距离-1。
	鞬出——当你使用【杀】指定一个目标后，你可以弃置其一张牌，若弃置的牌：是装备牌，该角色不能使用【闪】；不是装备牌，该角色获得此【杀】。
]]
pangde = sgs.General(general_extension, "pangde", "qun", 4 , true, false, true)
--[[
	鞬出——当你使用【杀】指定一个目标后，你可以弃置其一张牌，若弃置的牌：是装备牌，该角色不能使用【闪】；不是装备牌，该角色获得此【杀】。
]]
jianchu = sgs.CreateTriggerSkill{
	name = "jianchu",
	frequency = sgs.Skill_NotFrequent,
	events = {sgs.TargetConfirmed},
	can_trigger = function(self, event, room, player, data)
		if not player or player:isDead() or not player:hasSkill(self:objectName()) then return false end
		local use = data:toCardUse()
		if not use.card or not use.from then return false end
		if player:objectName() ~= use.from:objectName() or not use.card:isKindOf("Slash") then return false end
		local targets = {}
		for _, p in sgs.qlist(use.to) do
			if not p:isNude() then table.insert(targets, p:objectName()) end
		end
		if #targets > 0 then
			return self:objectName().."->"..table.concat(targets,"+")
		else return false
		end
	end	,

	on_cost = function(self, event, room, player, data, ask_who)
		local d = sgs.QVariant()
		d:setValue(player)
		return room:askForSkillInvoke(ask_who, self:objectName(), d)
	end,

	on_effect = function(self, event, room, player, data, ask_who)
	    local room = player:getRoom()
		local use = data:toCardUse()
		local jink_list = ask_who:getTag("Jink_"..use.card:toString()):toList()
		local judge = sgs.JudgeStruct()
		local disc = room:askForCardChosen(ask_who, player, "he", self:objectName())
		room:notifySkillInvoked(ask_who,self:objectName())
		room:throwCard(disc, player, ask_who)
		if sgs.Sanguosha:getCard(disc):isKindOf("EquipCard") then
			local log = sgs.LogMessage()
			log.type = "#NoJink"
			log.from = player
			room:sendLog(log)
			local index = use.to:indexOf(player)
			jink_list:replace(index,sgs.QVariant(0))
			room:broadcastSkillInvoke(self:objectName(),2,ask_who)
		else
			player:obtainCard(use.card)
		end
		ask_who:setTag("Jink_"..use.card:toString(), sgs.QVariant(jink_list))


	end,
}
pangde:addSkill(jianchu)
pangde:addSkill(mashu_1)
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
--[[
	【邹氏】——惑心之魅 体力上限 1.5（国-标）Tuu. G.QUN 018
	祸水——锁定技，你的回合内，其他角色不能明置其武将牌。
	倾城——出牌阶段，你可以弃置一张黑色牌并选择一名武将牌均明置的其他角色，然后你暗置其一张武将牌。若你弃置的是装备牌，则你可以再选择另一名角色重复此操作。
]]
zoushi = sgs.General(general_extension, "zoushi", "qun", 3 , false, false, true)
--[[
	祸水——锁定技，你的回合内，其他角色不能明置其武将牌。
]]--
huoshui = sgs.CreateTriggerSkill{
	name = "huoshui_1",
	events = {sgs.GeneralShown, sgs.GeneralHidden, sgs.GeneralRemoved, sgs.EventPhaseStart, sgs.Death, sgs.EventAcquireSkill, sgs.EventLoseSkill},
	view_as_skill = huoshuiVS,

	can_trigger = function(self,event,room,player,data)
		local function doHuoshui(room, zoushi, set)
			if set and not zoushi:getTag("huoshui"):toBool() then
				for _, p in sgs.qlist(room:getOtherPlayers(zoushi)) do
					room:setPlayerDisableShow(p, "hd", "huoshui")
				end
				zoushi:setTag("huoshui", sgs.QVariant(true))
			elseif not set and zoushi:getTag("huoshui"):toBool() then
				for _, p in sgs.qlist(room:getOtherPlayers(zoushi)) do
					room:removePlayerDisableShow(p, "huoshui")
				end
				zoushi:setTag("huoshui", sgs.QVariant(false))
			end
		end
		if not player then return false end
		if event ~= sgs.Death and not player:isAlive() then return false end

		local c = room:getCurrent()
		if not c or (event ~= sgs.EventPhaseStart and c:getPhase() == sgs.Player_NotActive) or c:objectName() ~= player:objectName() then return false end

		if ((event == sgs.GeneralShown or event == sgs.EventPhaseStart or event == sgs.EventAcquireSkill) and not player:hasShownSkill(self:objectName())) then return false end
		if ((event == sgs.GeneralShown or event == sgs.GeneralHidden) and (not player:ownSkill(self:objectName()) or player:inHeadSkills(self:objectName()) ~= data:toBool())) then return false end
		if event == sgs.GeneralRemoved then
			local general = data:toString()
			local ok
			for _, sk in sgs.qlist(general:getSkillList()) do
				if sk:objectName() == self:objectName() then
					ok = true
					break
				end
			end
			if not ok then return false end
		end
		if (event == sgs.EventPhaseStart and not (player:getPhase() == sgs.Player_RoundStart or player:getPhase() == sgs.Player_NotActive)) then return false end
		if (event == sgs.Death and (data:toDeath().who:objectName() ~= player:objectName() or not player:hasShownSkill(self:objectName()))) then return false end
		if ((event == sgs.EventAcquireSkill or event == sgs.EventLoseSkill) and data:toString() ~= self:objectName()) then return false end

		local set = false
		if (event == sgs.GeneralShown or event == sgs.EventAcquireSkill or (event == sgs.EventPhaseStart and player:getPhase() == sgs.Player_RoundStart)) then
			set = true
		end
		doHuoshui(room, player, set)
	end,

}
zoushi:addSkill(huoshui)
--[[
	倾城——出牌阶段，你可以弃置一张黑色牌并选择一名武将牌均明置的其他角色，然后你暗置其一张武将牌。若你弃置的是装备牌，则你可以再选择另一名角色重复此操作。
	非装备暗人也可多次发动，因为单挑用不到就没改。
]]
qingcheng_card = sgs.CreateSkillCard{
	name = "qingcheng_card",
    handling_method = sgs.Card_MethodDiscard,
	filter = function(self, targets, to_select, Self)
		if (to_select:isLord() or to_select:getGeneralName():match("sujiang")) and to_select:getGeneral2() and to_select:getGeneral2Name():match("sujiang") then return false end
		return #targets == 0 and to_select:objectName() ~= Self:objectName() and to_select:hasShownAllGenerals()
	end,
	on_effect = function(self, effect)
		local player,to = effect.from, effect.to
		local room = player:getRoom()
		local choices = {}
		if not to:isLord() and not to:getGeneralName():match("sujiang") then
			table.insert(choices, to:getGeneral():objectName())
		end
		if to:getGeneral2() and not to:getGeneral2Name():match("sujiang") then
			table.insert(choices, to:getGeneral2():objectName())
		end
		if #choices == 0 then return end
		local choice = choices[1]
		if #choices == 2 then
			choice = room:askForGeneral(player, table.concat(choices,"+"), "", true, "qingcheng")
		end
		to:hideGeneral(choice == to:getGeneral():objectName())
	end,
}
qingcheng = sgs.CreateOneCardViewAsSkill{
	name = "qingcheng_1",
	filter_pattern = ".|black|.|hand",

	enabled_at_play = function(self, player)
		return player:canDiscard(player, "he")
	end,
	view_as = function(self, ocard)
		local card = qingcheng_card:clone()
		card:addSubcard(ocard)
		card:setShowSkill(self:objectName())
		return card
	end,
}
zoushi:addSkill(qingcheng)
-------------------------------------------------------------------------------

--------------------------------------魏国--------------------------------------
--[[
	【曹仁】——大将军 体力上限 2（国-标）KayaK G.WEI 011
	据守——结束阶段，你可以摸X张牌（X为亮明势力数），然后弃置一张手牌，若以此法弃置的是装备牌，则改为你使用之。若X大于2，则你将武将牌叠置。
	叠置效果没做，单挑用不到。
]]
caoren = sgs.General(general_extension, "caoren", "wei", 4 , true, false, true)
--[[
	据守——结束阶段，你可以摸X张牌（X为亮明势力数），然后弃置一张手牌，若以此法弃置的是装备牌，则改为你使用之。若X大于2，则你将武将牌叠置。
]]
jushou_1 = sgs.CreatePhaseChangeSkill{
	name = "jushou_1",
	frequency = sgs.Skill_Frequent,
	can_trigger = function(self,event,room,player)
		if player and player:isAlive() and player:hasSkill(self:objectName()) and player:getPhase() == sgs.Player_Finish then
			return self:objectName()
		end
	end,
	on_cost = function(self,event,room,player)
		if player:askForSkillInvoke(self:objectName()) then
			room:broadcastSkillInvoke(self:objectName(), player)
            return true
		end
	end,
	on_phasechange = function(self,player)
		local room = player:getRoom()
		local x = getKingdomCount(player)
		player:drawCards(x)
		local card = room:askForCard(player, ".|.|.|hand!", "@jushou", sgs.QVariant(), sgs.Card_MethodNone)
				if card then
					if card:isKindOf("EquipCard") and not player:isCardLimited(card, sgs.Card_MethodUse) then
						room:useCard(sgs.CardUseStruct(card, player, player))
					else
						room:throwCard(card, player, player)
					end
				end
	end,
}
caoren:addSkill(jushou_1)
-------------------------------------------------------------------------------

--[[
	珠联璧合添加
]]--
zhugeliang:addCompanion("jiangwei")
zhugeliang:addCompanion("jiangwanfeiyi")
zhugeliang:addCompanion("huangyueying")
liubei:addCompanion("guanyu")
liubei:addCompanion("zhangfei")
liubei:addCompanion("ganfuren")
zhouyu:addCompanion("huanggai")
zhouyu:addCompanion("xiaoqiao")
zhouyu:addCompanion("sunce")
sunce:addCompanion("daqiao")
sunce:addCompanion("taishici")
yuanshao:addCompanion("yanliangwenchou")
--[[
	翻译列表
]]--
sgs.LoadTranslationTable{
    ["#zhouyu"] = "大都督",
	["zhouyu"] = "周瑜",
	["yingzi_first"] = "英姿",
	[":yingziz_first"] = "锁定技，摸牌阶段，你多摸一张牌。你的手牌上限与你的体力上限相等。" ,
	["#yingzi_second"] = "英姿2",
	[":#yingziz_second"] = "锁定技，你的手牌上限与你的体力上限相等。" ,
	["fanjian_card"] = "反间",
	["fanjian_1"] = "反间",
	[":fanjian_1"] = "出牌阶段限一次，你可以展示一张手牌并交给一名其他角色，其选择一项：1.展示所有手牌，弃置与此牌同花色的牌；2.失去1点体力。",
    ["#sunjian"] = "武烈帝",
	["sunjian"] = "孙坚",
	["yinghun"] = "英魂",
	[":yinghun"] = "准备阶段，若你已受伤，你可以选择一名其他角色并选择一项：1.令其摸X张牌，然后弃置一张牌；2.令其摸一张牌，然后弃置X张牌。（X为你已损失的体力值）。" ,
	["#zoushi"] = "惑心之魅",
	["zoushi"] = "邹氏",
	["huoshui_1"] = "祸水",
	[":huoshui_1"] = "锁定技，你的回合内，其他角色不能明置其武将牌。",
	["qingcheng_1"] = "倾城",
	[":qingcheng_1"] = "出牌阶段，你可以弃置一张黑色牌并选择一名武将牌均明置的其他角色，然后你暗置其一张武将牌。若你弃置的是装备牌，则你可以再选择另一名角色重复此操作。" ,
	["#zhangfei"] = "万夫不当",
	["zhangfei"] = "张飞",
	["paoxiao_1"] = "咆哮",
	[":paoxiao_1"] = "锁定技，你使用【杀】无次数限制；你在一回合内使用第二张【杀】时，摸一张牌。" ,
	["#liubei"] = "乱世的枭雄",
	["liubei"] = "刘备",
    ["#caoren"] = "大将军",
	["caoren"] = "曹仁",
	["jushou_1"] = "据守",
	[":jushou_1"] = "结束阶段，你可以摸X张牌（X为亮明势力数），然后弃置一张手牌，若以此法弃置的是装备牌，则改为你使用之。若X大于2，则你将武将牌叠置。",
	["#huatuo"] = "神医",
	["huatuo"] = "华佗",
	["jijiu_1"] = "急救",
	[":jijiu_1"] = "你的回合外，你可以将一张红色牌当【桃】使用。",
	["Chuli"] = "除疠",
	[":Chuli"] = "出牌阶段限一次，你可以选择至多三名势力各不相同或未确定势力的角色，然后你弃置你和这些角色的各一张牌。因此失去黑桃牌的角色摸一张牌。",
	["#machao"] = "一骑当千",
	["machao"] = "马超",
	["mashu_1"] = "马术",
	[":mashu_1"] = "锁定技，你计算与其他角色的距离-1。",
	["#huanggai"] = "轻身为国",
	["huanggai"] = "黄盖",
	["kurou_1"] = "苦肉",
	[":kurou_1"] = "出牌阶段限一次，你可以弃一张牌，然后你失去1点体力并摸三张牌，本回合你可以多使用一张【杀】。",
	["#zhugeliang"] = "迟暮的丞相",
	["zhugeliang"] = "诸葛亮",
	["guanxing_1"] = "观星",
	[":guanxing_1"] = "准备阶段，你可以观看牌堆顶的X张牌（X为全场角色数且最多为5），然后以这些牌以任意顺序放置于牌堆顶或牌堆底。",
	["LuaKongcheng"] = "空城",
	[":LuaKongcheng"] = "锁定技，若你没有手牌：1.当你成为【杀】或【决斗】的目标时，取消之；2.你的回合外，其他角色交给你的牌置于你的武将牌上，摸牌阶段你获得武将牌上的牌。",
	["#zhoutai"] = "历战之躯",
	["zhoutai"] = "周泰",
	["BuquRenew_zhoutai"] = "不屈",
	[":BuquRenew_zhoutai"] = "不屈——锁定技，当你处于濒死状态时，你将牌堆顶的一张牌置于你的武将牌上，称为“创”：若此牌点数与已有的“创”点数均不同，你将体力回复至1点；若点数相同，将此牌置入弃牌堆。",
	["chuang_zhoutai"] = "创",
	["fenji"] = "奋激",
	[":fenji"] = "一名角色的结束阶段，若其没有手牌，你可令其摸两张牌，然后你失去1点体力。",
	["#liubei"] = "乱世的枭雄",
	["liubei"] = "刘备",
	["RendeLB"] = "仁德",
	[":RendeLB"] = "出牌阶段每名角色限一次，你可以将任意张手牌交给一名其他角色。当你以此法给出第二张牌时，你可以视为使用一张基本牌。",
	["#machao"] = "一骑当千",
	["machao"] = "马超",
	["TieqiLB"] = "铁骑",
	[":TieqiLB"] = "当你使用【杀】指定一个目标后，你可以判定，然后令其本回合一张明置的武将牌的非锁定技失效，除非该角色弃置与结果花色相同的一张牌，否则不能使用【闪】。",
	["@TieqiLB-discard"] = "请弃置一张 %arg 牌，否则你不能使用【闪】响应此【杀】",
	["#SuperTieqiLBInvalidity"] = "受到“%arg”及“%arg2”的影响，本回合 %to 的所有非锁定技无效",
	["@RendeLB"] = "请选择【%arg】的目标",
	["~RendeLB"] = "选择目标角色→点击确定",
	["#pangde"] = "人马一体",
	["pangde"] = "庞德",
	["jianchu"] = "鞬出",
	[":jianchu"] = "当你使用【杀】指定一个目标后，你可以弃置其一张牌，若弃置的牌：是装备牌，该角色不能使用【闪】；不是装备牌，该角色获得此【杀】。",
	["#xiaoqiao"] = "矫情之花",
	["xiaoqiao"] = "小乔",
	["Ranshang"] = "红颜",
	[":Ranshang"] = "锁定技，你的黑桃牌视为红桃牌。",
	["LuaTianxiang"] = "天香",
	[":LuaTianxiang"] = "当你受到伤害时，你可以弃置一张红桃手牌，防止此次伤害并选择一名其他角色，你选择一项：令其受到1点伤害，然后摸X张牌（X为其已损失体力值且至多为5）；令其失去1点体力，然后其获得你弃置的牌。",
	["#lvmeng"] = "白衣渡江",
	["lvmeng"] = "吕蒙",
	["@@luaMouduan"] = "谋断",
	[":Luakeji"] = "锁定技，若你没有在出牌阶段内使用过颜色不同的牌，则你本回合手牌上限+4。",
	["LuaKeji"] = "克己",
	["LuaKejiRecord"] = "克己",
	["Keji_maxcard"] = "克己",
	["luaMouduan"] = "谋断",
	[":luaMouduan"] = "结束阶段，若你于出牌阶段使用过四种花色或三种类别的牌，则你可以移动场上的一张牌。",
	["@jushou"] = "请弃置一张牌",
	["Newhunshang"] = "魂殇",
	[":Newhunshang"] = "副将技，此武将牌上单独的阴阳鱼个数-1；副将技，准备阶段开始时，若你的体力值为1，你拥有“英姿”和“英魂”，直到回合结束。",
	["LuaHunshang"] = "魂殇",
	[":LuaLuanji"] = "出牌阶段，你可以将两张手牌当【万箭齐发】使用（不能使用本回合发动此技能时已用过的花色） ，然后与你势力相同的角色打出【闪】后可以摸一张牌。",
	["LuaLuanji"] = "乱击",
	["kongcheng_2"] = "空城",
	["#qin-obtain"] = "空城",
	["qin"] = "琴",
}
return {general_extension}