--キラー・ラブカ
function c93830681.initial_effect(c)
	--disable attack
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(93830681,0))
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_BE_BATTLE_TARGET)
	e1:SetRange(LOCATION_GRAVE)
	e1:SetCountLimit(1,93830681)
	e1:SetCondition(c93830681.condition)
	e1:SetCost(aux.bfgcost)
	e1:SetTarget(c93830681.target)
	e1:SetOperation(c93830681.operation)
	c:RegisterEffect(e1)
end
function c93830681.condition(e,tp,eg,ep,ev,re,r,rp)
	local at=Duel.GetAttackTarget()
	return at and at:IsControler(tp) and at:IsFaceup() and at:IsRace(RACE_FISH+RACE_SEASERPENT+RACE_AQUA)
end
function c93830681.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local tg=Duel.GetAttacker()
	if chkc then return chkc==tg end
	if chk==0 then return tg:IsOnField() and tg:IsCanBeEffectTarget(e) end
	Duel.SetTargetCard(tg)
end
function c93830681.operation(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetAttacker()
	if tc:IsRelateToEffect(e) and tc:IsFaceup() then
		Duel.NegateAttack()
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetValue(-500)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		c93830681.epregister(e,tp,tc,e1:GetLabel())
	end
end

function c93830681.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END,2)
	re:SetCountLimit(1)
	re:SetLabel(fid,Duel.GetTurnCount()+1)
	re:SetLabelObject(tc)
	re:SetCondition(c93830681.epcon)
	re:SetOperation(c93830681.epop)
	Duel.RegisterEffect(re,tp)
end
function c93830681.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not (tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup()) then return t end
	for _,code in ipairs({EFFECT_UPDATE_ATTACK}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c93830681.epcon(e,tp,eg,ep,ev,re,r,rp)
	local _,turn=e:GetLabel()
	return Duel.GetTurnCount()>=turn and #c93830681.epeffects(e)>0
end
function c93830681.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c93830681.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
