--受け継がれる力
function c98792570.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetLabel(0)
	e1:SetCost(c98792570.cost)
	e1:SetTarget(c98792570.target)
	e1:SetOperation(c98792570.activate)
	c:RegisterEffect(e1)
end
function c98792570.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	e:SetLabel(1)
	return true
end
function c98792570.cfilter(c,e,tp)
	return c:GetTextAttack()>0 and c:IsAbleToGraveAsCost()
		and Duel.IsExistingTarget(Card.IsFaceup,tp,LOCATION_MZONE,0,1,c)
end
function c98792570.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and chkc:IsFaceup() end
	if chk==0 then
		if e:GetLabel()~=1 then return false end
		e:SetLabel(0)
		return Duel.IsExistingMatchingCard(c98792570.cfilter,tp,LOCATION_MZONE,0,1,nil,e,tp)
	end
	e:SetLabel(0)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local g=Duel.SelectMatchingCard(tp,c98792570.cfilter,tp,LOCATION_MZONE,0,1,1,nil,e,tp)
	Duel.SendtoGrave(g,REASON_COST)
	Duel.SetTargetParam(g:GetFirst():GetTextAttack())
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,Card.IsFaceup,tp,LOCATION_MZONE,0,1,1,nil)
end
function c98792570.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetValue(Duel.GetChainInfo(0,CHAININFO_TARGET_PARAM))
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		c98792570.epregister(e,tp,tc,e1:GetLabel())
	end
end

-- 1103: these effects expire inside the End Phase, not at turn cleanup.
function c98792570.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END)
	re:SetCountLimit(1)
	re:SetLabel(fid)
	re:SetLabelObject(tc)
	re:SetCondition(c98792570.epcon)
	re:SetOperation(c98792570.epop)
	Duel.RegisterEffect(re,tp)
end
function c98792570.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not ((tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup())) then return t end
	for _,code in ipairs({EFFECT_UPDATE_ATTACK}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c98792570.epcon(e,tp,eg,ep,ev,re,r,rp)
	return #c98792570.epeffects(e)>0
end
function c98792570.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c98792570.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
