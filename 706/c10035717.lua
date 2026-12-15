--ウェポンチェンジ
function c10035717.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e1)
	--
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(10035717,0))
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e2:SetCode(EVENT_PHASE+PHASE_STANDBY)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetRange(LOCATION_SZONE)
	e2:SetCountLimit(1)
	e2:SetCondition(c10035717.adcon)
	e2:SetCost(c10035717.adcost)
	e2:SetTarget(c10035717.adtg)
	e2:SetOperation(c10035717.adop)
	c:RegisterEffect(e2)
end
function c10035717.adcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()==tp
end
function c10035717.adcost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckLPCost(tp,700) end
	Duel.PayLPCost(tp,700)
end
function c10035717.filter(c)
	return c:IsFaceup() and c:IsRace(RACE_MACHINE+RACE_WARRIOR) and c:IsDefenseAbove(0)
end
function c10035717.adtg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(tp) and chkc:IsLocation(LOCATION_MZONE) and c10035717.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c10035717.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c10035717.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
function c10035717.adop(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) then return end
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) and tc:IsRace(RACE_MACHINE+RACE_WARRIOR) then
		local atk=tc:GetAttack()
		local def=tc:GetDefense()
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_SET_ATTACK_FINAL)
		e1:SetValue(def)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_SET_DEFENSE_FINAL)
		e2:SetValue(atk)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		if tc:RegisterEffect(e2) then e2:SetLabel(e1:GetLabel()) end
		c10035717.epregister(e,tp,tc,e1:GetLabel())
		c10035717.leaveregister(e,tp,tc,e1:GetLabel())
	end
end

function c10035717.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END,2)
	re:SetCountLimit(1)
	re:SetLabel(fid,Duel.GetTurnCount()+1)
	re:SetLabelObject(tc)
	re:SetCondition(c10035717.epcon)
	re:SetOperation(c10035717.epop)
	Duel.RegisterEffect(re,tp)
end
function c10035717.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not (tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup()) then return t end
	for _,code in ipairs({EFFECT_SET_ATTACK_FINAL,EFFECT_SET_DEFENSE_FINAL}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c10035717.epcon(e,tp,eg,ep,ev,re,r,rp)
	local _,turn=e:GetLabel()
	return Duel.GetTurnCount()>=turn and #c10035717.epeffects(e)>0
end
function c10035717.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c10035717.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end

function c10035717.leaveregister(e,tp,tc,fid)
	local le=Effect.CreateEffect(e:GetHandler())
	le:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	le:SetCode(EVENT_LEAVE_FIELD)
	le:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	le:SetReset(RESET_PHASE+PHASE_END,2)
	le:SetLabel(fid)
	le:SetLabelObject(tc)
	le:SetCondition(c10035717.leavecon)
	le:SetOperation(c10035717.leaveop)
	Duel.RegisterEffect(le,tp)
end
function c10035717.leavecon(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsContains(e:GetHandler())
end
function c10035717.leaveop(e,tp,eg,ep,ev,re,r,rp)
	for _,te in ipairs(c10035717.epeffects(e)) do te:Reset() end
	e:Reset()
end
