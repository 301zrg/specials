--二重魔法
function c24096228.initial_effect(c)
	--copy spell
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCost(c24096228.cost)
	e1:SetTarget(c24096228.target)
	e1:SetOperation(c24096228.operation)
	c:RegisterEffect(e1)
end
function c24096228.cfilter(c)
	return c:IsDiscardable() and c:IsType(TYPE_SPELL)
end
function c24096228.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(c24096228.cfilter,tp,LOCATION_HAND,0,1,e:GetHandler()) end
	Duel.DiscardHand(tp,c24096228.cfilter,1,1,REASON_COST+REASON_DISCARD)
end
function c24096228.filter1(c,e,tp,eg,ep,ev,re,r,rp)
	local te=c:CheckActivateEffect(false,false,false)
	if c:IsType(TYPE_SPELL) and te then
		if c:IsSetCard(0x95) then
			local tg=te:GetTarget()
			return not tg or tg(e,tp,eg,ep,ev,re,r,rp,0)
		else
			return true
		end
	end
	return false
end
function c24096228.filter2(c,e,tp,eg,ep,ev,re,r,rp)
	local te=c:CheckActivateEffect(false,false,false)
	if c:IsType(TYPE_SPELL) and not c:IsType(TYPE_EQUIP+TYPE_CONTINUOUS) and te then
		if c:IsSetCard(0x95) then
			local tg=te:GetTarget()
			return not tg or tg(e,tp,eg,ep,ev,re,r,rp,0)
		else
			return true
		end
	end
	return false
end
function c24096228.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return false end
	if chk==0 then
		local b=e:GetHandler():IsLocation(LOCATION_HAND)
		local ft=Duel.GetLocationCount(tp,LOCATION_SZONE)
		if (b and ft>1) or (not b and ft>0) then
			return Duel.IsExistingTarget(c24096228.filter1,tp,0,LOCATION_GRAVE,1,e:GetHandler(),e,tp,eg,ep,ev,re,r,rp)
		else
			return Duel.IsExistingTarget(c24096228.filter2,tp,0,LOCATION_GRAVE,1,e:GetHandler(),e,tp,eg,ep,ev,re,r,rp)
		end
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	local g
	if Duel.GetLocationCount(tp,LOCATION_SZONE)>0 then
		g=Duel.SelectTarget(tp,c24096228.filter1,tp,0,LOCATION_GRAVE,1,1,nil,e,tp,eg,ep,ev,re,r,rp)
	else
		g=Duel.SelectTarget(tp,c24096228.filter2,tp,0,LOCATION_GRAVE,1,1,nil,e,tp,eg,ep,ev,re,r,rp)
	end
	local tc=g:GetFirst()
	if tc and (tc:IsType(TYPE_FIELD+TYPE_EQUIP+TYPE_CONTINUOUS) or tc:IsHasEffect(EFFECT_REMAIN_FIELD)) then
		Duel.SetOperationInfo(0,CATEGORY_LEAVE_GRAVE,g,1,0,0)
	end
end
function c24096228.nvcheck(category,nv0,nv1)
	local ex,tg,ct,p,v=Duel.GetOperationInfo(0,category)
	if not ex then return false end
	if v==LOCATION_GRAVE then
		if p==0 then return nv0
		elseif p==1 then return nv1
		elseif p==PLAYER_ALL then return nv0 and nv1
		end
	end
	if tg and tg:GetCount()>0 then
		return tg:IsExists(Card.IsHasEffect,1,nil,EFFECT_NECRO_VALLEY)
	end
	return false
end
function c24096228.is_necro_negated(e)
	if not Duel.IsChainDisablable(0) or e:GetHandler():IsHasEffect(EFFECT_NECRO_VALLEY_IM) then return false end
	local nv0=Duel.IsPlayerAffectedByEffect(0,EFFECT_NECRO_VALLEY)
	local nv1=Duel.IsPlayerAffectedByEffect(1,EFFECT_NECRO_VALLEY)
	if not nv0 and not nv1 then return false end
	return c24096228.nvcheck(CATEGORY_SPECIAL_SUMMON,nv0,nv1)
		or c24096228.nvcheck(CATEGORY_REMOVE,nv0,nv1)
		or c24096228.nvcheck(CATEGORY_TOHAND,nv0,nv1)
		or c24096228.nvcheck(CATEGORY_TODECK,nv0,nv1)
		or c24096228.nvcheck(CATEGORY_TOEXTRA,nv0,nv1)
		or c24096228.nvcheck(CATEGORY_LEAVE_GRAVE,nv0,nv1)
end
function c24096228.operation(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if not tc or not tc:IsRelateToEffect(e) then return end
	local tpe=tc:GetType()
	local te=tc:GetActivateEffect()
	local tg=te:GetTarget()
	local co=te:GetCost()
	local op=te:GetOperation()
	e:SetCategory(te:GetCategory())
	e:SetProperty(te:GetProperty())
	Duel.ClearTargetCard()
	if bit.band(tpe,TYPE_EQUIP+TYPE_CONTINUOUS)~=0 or tc:IsHasEffect(EFFECT_REMAIN_FIELD) then
		if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
		Duel.MoveToField(tc,tp,tp,LOCATION_SZONE,POS_FACEUP,true)
	elseif bit.band(tpe,TYPE_FIELD)~=0 then
		aux.Proof.PlaceField(tc,tp)
	end
	tc:CreateEffectRelation(te)
	if co then co(te,tp,eg,ep,ev,re,r,rp,1) end
	if tg then
		if tc:IsSetCard(0x95) then
			tg(e,tp,eg,ep,ev,re,r,rp,1)
		else
			tg(te,tp,eg,ep,ev,re,r,rp,1)
		end
	end
	Duel.BreakEffect()
	local g=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	local etc=g:GetFirst()
	while etc do
		etc:CreateEffectRelation(te)
		etc=g:GetNext()
	end
	if op then
		if c24096228.is_necro_negated(e) then
			Duel.NegateEffect(0)
		elseif tc:IsSetCard(0x95) then
			op(e,tp,eg,ep,ev,re,r,rp)
		else
			op(te,tp,eg,ep,ev,re,r,rp)
		end
	end
	tc:ReleaseEffectRelation(te)
	etc=g:GetFirst()
	while etc do
		etc:ReleaseEffectRelation(te)
		etc=g:GetNext()
	end
end
