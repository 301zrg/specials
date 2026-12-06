--浅すぎた墓穴
function c43434803.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON+CATEGORY_MSET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetTarget(c43434803.target)
	e1:SetOperation(c43434803.operation)
	c:RegisterEffect(e1)
end
function c43434803.filter(c,e,tp)
	return c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEDOWN_DEFENSE)
end
function c43434803.opp_filter(c,e,tp)
	local op=1-tp
	if c:IsCanBeSpecialSummoned(e,0,op,false,false,POS_FACEDOWN_DEFENSE) then
		return true
	end
	--2011旧裁定(age=82)：对方场上有「超魔神 本我」封锁特召时仍可发动并指定对方墓地可苏生怪兽
	--仅忽略来自对方场上「超魔神 本我」(35984222)的 EFFECT_CANNOT_SPECIAL_SUMMON，其余固有卡片类型、苏生条件与特召/盖放封锁照常检查
	if not c:IsType(TYPE_MONSTER) then
		return false
	end
	local sumpos=POS_FACEDOWN_DEFENSE
	if Duel.IsPlayerAffectedByEffect(op,EFFECT_DIVINE_LIGHT) then
		sumpos=POS_FACEUP_DEFENSE
	end
	if not c:IsCanBeSpecialSummoned(e,0,PLAYER_NONE,true,false,sumpos,op) then
		return false
	end
	for _,eff in ipairs({c:IsHasEffect(EFFECT_SPSUMMON_CONDITION)}) do
		local val=eff:GetValue()
		if type(val)=="function" then
			if not val(eff,e,op,SUMMON_TYPE_SPECIAL,sumpos,op) then return false end
		elseif not val or val==0 then
			return false
		end
	end
	for _,eff in ipairs({Duel.IsPlayerAffectedByEffect(op,EFFECT_LIMIT_SPECIAL_SUMMON_POSITION)}) do
		local tg=eff:GetTarget()
		if tg and tg(eff,c,op,SUMMON_TYPE_SPECIAL,sumpos,op,e) then
			return false
		end
	end
	local has_ido=false
	for _,eff in ipairs({Duel.IsPlayerAffectedByEffect(op,EFFECT_CANNOT_SPECIAL_SUMMON)}) do
		local h=eff:GetHandler()
		if h and h:IsCode(35984222) and h:IsControler(op) and h:IsLocation(LOCATION_MZONE) then
			has_ido=true
		else
			local tg=eff:GetTarget()
			if not tg or tg(eff,c,op,SUMMON_TYPE_SPECIAL,sumpos,op,e) then
				return false
			end
		end
	end
	return has_ido
end
function c43434803.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return false end
	if chk==0 then
		--2011旧裁定(age=82)：
		--1) 对方因《地盘沉下》封格无可用格但实际怪兽<5时仍可发动
		--2) 对方场上有《超魔神 本我》时仍可发动（仅己方特召，对方不特召）
		return Duel.IsExistingTarget(c43434803.filter,tp,LOCATION_GRAVE,0,1,nil,e,tp)
			and Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and Duel.IsExistingTarget(c43434803.opp_filter,1-tp,LOCATION_GRAVE,0,1,nil,e,tp)
			and Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)<5
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local sg=Duel.SelectTarget(tp,c43434803.filter,tp,LOCATION_GRAVE,0,1,1,nil,e,tp)
	Duel.Hint(HINT_SELECTMSG,1-tp,HINTMSG_SPSUMMON)
	local og=Duel.SelectTarget(1-tp,c43434803.opp_filter,1-tp,LOCATION_GRAVE,0,1,1,nil,e,tp)
	local sc=sg:GetFirst()
	local oc=og:GetFirst()
	local g=Group.FromCards(sc,oc)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,g,2,0,0)
	e:SetLabelObject(sc)
end
function c43434803.operation(e,tp,eg,ep,ev,re,r,rp)
	local sc=e:GetLabelObject()
	local g=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	local oc=g:GetFirst()
	if oc==sc then oc=g:GetNext() end
	if sc and sc:IsRelateToEffect(e) and Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then
		Duel.SpecialSummonStep(sc,0,tp,tp,false,false,POS_FACEDOWN_DEFENSE)
	end
	if oc and oc:IsRelateToEffect(e) and Duel.GetLocationCount(1-tp,LOCATION_MZONE,1-tp)>0 then
		Duel.SpecialSummonStep(oc,0,1-tp,1-tp,false,false,POS_FACEDOWN_DEFENSE)
	end
	Duel.SpecialSummonComplete()
end
