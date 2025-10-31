general_extension = sgs.Package("NewCuiMao", sgs.Package_GeneralPack)

cuiyanmaojie = sgs.General(general_extension, "cuiyanmaojie", "wei", 3 , true, false, true)

lua_fengyingCard = sgs.CreateSkillCard{
	name = "lua_fengyingCard",
	skill_name = "lua_fengying",
	filter = function(self,selected,to_select,player)
		if to_select:objectName() == player:objectName() then return false end
		return true
	end,
	on_effect = function(self, effect)
		local source = effect.from
		local target = effect.to
		local room = source:getRoom()
		local card
		source:throwAllHandCards()
		source:drawCards(source:getMaxHp())
		room:removePlayerMark(source, "@luafengying")
		if not target:isKongcheng() then
			card = room:askForDiscard(target, self:objectName(), 1, 1, true)
			if card and card:isKindOf("nullification") then
				return true end
		end
		source:changePhase(sgs.Player_Play, sgs.Player_Discard)
		if not source:isKongcheng() and room:askForDiscard(source, self:objectName(), 1, 1, true) then
			target:turnOver()
		end
		return true
	end,
}
lua_fengyingVS = sgs.CreateZeroCardViewAsSkill{
	name = "lua_fengying",
	view_as = function(self)
		local card = lua_fengyingCard:clone()
		card:setSkillName(self:objectName())
		card:setShowSkill(self:objectName())
		return card
	end,
	enabled_at_play = function(self, player)
		return player:getMark("@luafengying") >= 1
	end,
}
lua_fengying = sgs.CreateTriggerSkill{
	name = "lua_fengying",
	frequency = sgs.Skill_Limited,
	limit_mark = "@luafengying",
	view_as_skill = lua_fengyingVS,
}
cuiyanmaojie:addSkill(lua_fengying)
cuiyanmaojie:addSkill("zhengbi")
cuiyanmaojie:addCompanion("caopi")
return {general_extension}