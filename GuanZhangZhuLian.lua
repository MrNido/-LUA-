general_extension = sgs.Package("guanzhang", sgs.Package_GeneralPack)
sgs.LoadTranslationTable{
	["guanzhang"] = "二三珠联璧合",
}

guanyu = sgs.General(general_extension, "guanyu", "shu", 5 , true, false, true)

guanyu:addSkill("wusheng")
guanyu:addCompanion("liubei")
guanyu:addCompanion("zhangfei")
return {general_extension}