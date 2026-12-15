--またたびキャット
function c96501677.initial_effect(c)
	--cannot be battle target
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCode(EFFECT_CANNOT_BE_BATTLE_TARGET)
	e1:SetCondition(c96501677.ccon)
	e1:SetValue(aux.imval1)
	c:RegisterEffect(e1)
	--defdown
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(96501677,0))
	e2:SetCategory(CATEGORY_DEFCHANGE)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_MZONE)
	e2:SetCountLimit(1)
	e2:SetTarget(c96501677.deftg)
	e2:SetOperation(c96501677.defop)
	c:RegisterEffect(e2)
end
function c96501677.cfilter(c)
	return c:IsFaceup() and c:IsRace(RACE_BEAST)
end
function c96501677.ccon(e)
	return Duel.IsExistingMatchingCard(c96501677.cfilter,e:GetHandlerPlayer(),LOCATION_MZONE,0,1,e:GetHandler())
end
function c96501677.deftg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return aux.nzdef(chkc) and chkc:IsControler(1-tp) and chkc:IsLocation(LOCATION_MZONE) end
	if chk==0 then return Duel.IsExistingTarget(aux.nzdef,tp,0,LOCATION_MZONE,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,aux.nzdef,tp,0,LOCATION_MZONE,1,1,nil)
end
function c96501677.defop(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_SET_DEFENSE_FINAL)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e1:SetValue(0)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		c96501677.epregister(e,tp,tc,e1:GetLabel())
	end
end

-- 1103: these effects expire inside the End Phase, not at turn cleanup.
function c96501677.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END)
	re:SetCountLimit(1)
	re:SetLabel(fid)
	re:SetLabelObject(tc)
	re:SetCondition(c96501677.epcon)
	re:SetOperation(c96501677.epop)
	Duel.RegisterEffect(re,tp)
end
function c96501677.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not ((tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup())) then return t end
	for _,code in ipairs({EFFECT_SET_DEFENSE_FINAL}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c96501677.epcon(e,tp,eg,ep,ev,re,r,rp)
	return #c96501677.epeffects(e)>0
end
function c96501677.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c96501677.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
