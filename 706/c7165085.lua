--おとり人形
function c7165085.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DESTROY)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetTarget(c7165085.target)
	e1:SetOperation(c7165085.activate)
	c:RegisterEffect(e1)
end
function c7165085.filter(c)
	return c:IsFacedown() and c:GetSequence()~=5
end
function c7165085.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_SZONE) and c7165085.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c7165085.filter,tp,LOCATION_SZONE,LOCATION_SZONE,1,e:GetHandler()) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEDOWN)
	local g=Duel.SelectTarget(tp,c7165085.filter,tp,LOCATION_SZONE,LOCATION_SZONE,1,1,e:GetHandler())
	Duel.SetOperationInfo(0,CATEGORY_DESTROY,g,1,0,0)
end
function c7165085.canactivate(tc,te,tep)
	if not te or te:GetCode()~=EVENT_FREE_CHAIN then return false end
	-- A successfully opened trap is no longer locked. Fake Trap may save a failed one face-down.
	local locks={}
	for _,eff in ipairs({tc:IsHasEffect(EFFECT_CANNOT_TRIGGER)}) do
		local owner=eff:GetHandler()
		if owner and owner:IsCode(76515293) then
			table.insert(locks,owner)
			owner:CancelCardTarget(tc)
		end
	end
	local ok=te:IsActivatable(tep)
	if not ok then
		for _,owner in ipairs(locks) do owner:SetCardTarget(tc) end
	end
	return ok
end
function c7165085.force(e,tc,eg,ep,ev,re,r,rp)
	local te=tc:GetActivateEffect()
	local tep=tc:GetControler()
	local code=tc:GetCode()
	Duel.Hint(HINT_CARD,0,code)
	if c7165085.canactivate(tc,te,tep) then
		Duel.ClearTargetCard()
		e:SetProperty(te:GetProperty())
		Duel.ChangePosition(tc,POS_FACEUP)
		if tc:GetType()==TYPE_TRAP then tc:CancelToGrave(false) end
		tc:CreateEffectRelation(te)
		local cost=te:GetCost()
		local target=te:GetTarget()
		local operation=te:GetOperation()
		if cost then cost(te,tep,eg,ep,ev,re,r,rp,1) end
		if target then target(te,tep,eg,ep,ev,re,r,rp,1) end
		local g=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
		if g then
			for tg in aux.Next(g) do tg:CreateEffectRelation(te) end
		end
		if operation and not tc:IsDisabled() then operation(te,tep,eg,ep,ev,re,r,rp) end
		tc:ReleaseEffectRelation(te)
		if g then
			for tg in aux.Next(g) do tg:ReleaseEffectRelation(te) end
		end
		e:SetProperty(EFFECT_FLAG_CARD_TARGET)
	else
		-- Keep the card set for Fake Trap and Imperial Custom.
		Duel.Destroy(tc,REASON_EFFECT)
	end
	Duel.RegisterFlagEffect(tep,7165085,RESET_PHASE+PHASE_END,0,1)
	Duel.RaiseEvent(tc,EVENT_CUSTOM+7165085,e,REASON_EFFECT,tep,tep,code)
end
function c7165085.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local tc=Duel.GetFirstTarget()
	if tc and tc:IsRelateToEffect(e) and tc:IsFacedown() then
		if tc:IsType(TYPE_TRAP) then
			c7165085.force(e,tc,eg,ep,ev,re,r,rp)
		else
			Duel.ConfirmCards(1-tc:GetControler(),tc)
		end
	end
	if c:IsRelateToEffect(e) and e:IsHasType(EFFECT_TYPE_ACTIVATE) and c:IsLocation(LOCATION_SZONE) then
		Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_EFFECT,tp,true)
	end
end
