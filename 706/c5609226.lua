--チューナーズ・バリア
function c5609226.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c5609226.target)
	e1:SetOperation(c5609226.activate)
	c:RegisterEffect(e1)
end
function c5609226.filter(c)
	return c:IsFaceup() and c:IsType(TYPE_TUNER)
end
function c5609226.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and c5609226.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c5609226.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c5609226.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
function c5609226.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
		e1:SetValue(1)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
		e2:SetValue(1)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		if tc:RegisterEffect(e2) then e2:SetLabel(e1:GetLabel()) end
		c5609226.epregister(e,tp,tc,e1:GetLabel())
	end
end

function c5609226.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END,2)
	re:SetCountLimit(1)
	re:SetLabel(fid,Duel.GetTurnCount()+1)
	re:SetLabelObject(tc)
	re:SetCondition(c5609226.epcon)
	re:SetOperation(c5609226.epop)
	Duel.RegisterEffect(re,tp)
end
function c5609226.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not (tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup()) then return t end
	for _,code in ipairs({EFFECT_INDESTRUCTABLE_BATTLE,EFFECT_INDESTRUCTABLE_EFFECT}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c5609226.epcon(e,tp,eg,ep,ev,re,r,rp)
	local _,turn=e:GetLabel()
	return Duel.GetTurnCount()>=turn and #c5609226.epeffects(e)>0
end
function c5609226.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c5609226.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
