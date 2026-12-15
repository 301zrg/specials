--大樹海
function c80402389.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e1)
	--trigger
	local e3=Effect.CreateEffect(c)
	e3:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH)
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e3:SetRange(LOCATION_SZONE)
	e3:SetProperty(EFFECT_FLAG_DAMAGE_STEP+EFFECT_FLAG_EVENT_PLAYER)
	e3:SetCode(EVENT_CUSTOM+80402389)
	e3:SetCondition(c80402389.levelcon)
	e3:SetTarget(c80402389.target)
	e3:SetOperation(c80402389.operation)
	-- v4: str1 is the generic fallback; str2..str13 are levels 1..12.
	-- The same custom event and event player are preserved for every destroyed monster.
	for lv=1,12 do
		local el=e3:Clone()
		el:SetLabel(lv)
		el:SetDescription(aux.Stringid(80402389,lv))
		c:RegisterEffect(el)
	end
	e3:SetLabel(0)
	e3:SetDescription(aux.Stringid(80402389,0))
	c:RegisterEffect(e3)
	if not c80402389.global_check then
		c80402389.global_check=true
		local ge1=Effect.CreateEffect(c)
		ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge1:SetCode(EVENT_TO_GRAVE)
		ge1:SetOperation(c80402389.check)
		Duel.RegisterEffect(ge1,0)
	end
end
function c80402389.wasfaceup(c)
	-- This card's 2010-08-29 ruling also excludes a face-down Drillroid target.
	local re=c:GetReasonEffect()
	if re and re:GetCode()==EVENT_BATTLE_CONFIRM and re:GetHandler():IsCode(71218746)
		and c==Duel.GetAttackTarget() and re:GetHandler()==Duel.GetAttacker() then
		return bit.band(c:GetBattlePosition(),POS_FACEUP)~=0
	end
	if aux.WasFaceupBeforeLeaving then
		return aux.WasFaceupBeforeLeaving(c)
	end
	return c:IsPreviousPosition(POS_FACEUP)
end
function c80402389.check(e,tp,eg,ep,ev,re,r,rp)
	local tc=eg:GetFirst()
	while tc do
		if tc:IsPreviousLocation(LOCATION_MZONE) and tc:IsReason(REASON_DESTROY)
			and tc:IsRace(RACE_INSECT) and tc:IsLevelAbove(1) and c80402389.wasfaceup(tc) then
			Duel.RaiseEvent(tc,EVENT_CUSTOM+80402389,re,r,rp,tc:GetControler(),tc:GetLevel())
		end
		tc=eg:GetNext()
	end
end
function c80402389.levelcon(e,tp,eg,ep,ev,re,r,rp)
	local lv=e:GetLabel()
	return lv==ev or (lv==0 and (ev<1 or ev>12))
end
function c80402389.filter(c,lv)
	return c:IsRace(RACE_INSECT) and c:IsLevel(lv) and c:IsAbleToHand()
end
function c80402389.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(c80402389.filter,tp,LOCATION_DECK,0,1,nil,ev) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
end
function c80402389.operation(e,tp,eg,ep,ev,re,r,rp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,c80402389.filter,tp,LOCATION_DECK,0,1,1,nil,ev)
	if g:GetCount()>0 then
		Duel.SendtoHand(g,nil,REASON_EFFECT)
		Duel.ConfirmCards(1-tp,g)
	else
		aux.Proof.ConfirmDeckSearchPred(tp,1-tp,function(m) return (m.tp&TYPE_MONSTER)~=0 and m.race==RACE_INSECT and m.lv==ev end,1)
	end
end
