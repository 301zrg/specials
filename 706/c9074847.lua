--大騒動
function c9074847.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_TOHAND+CATEGORY_SPECIAL_SUMMON+CATEGORY_MSET)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_TO_HAND)
	e1:SetCondition(c9074847.condition)
	e1:SetTarget(c9074847.target)
	e1:SetOperation(c9074847.operation)
	c:RegisterEffect(e1)
end
function c9074847.confilter(c,tp)
	return c:IsControler(tp) and c:IsPreviousLocation(LOCATION_MZONE)
end
function c9074847.condition(e,tp,eg,ep,ev,re,r,rp)
	return rp==1-tp and eg:IsExists(c9074847.confilter,1,nil,tp)
end
function c9074847.thfilter(c,tp)
	return c:IsLocation(LOCATION_HAND) and c:IsControler(tp)
end
function c9074847.spfilter(c,e,tp)
	return c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEDOWN_DEFENSE)
end
function c9074847.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsAbleToHand,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil) end
	local g=Duel.GetMatchingGroup(Card.IsAbleToHand,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,g,g:GetCount(),0,0)
end
function c9074847.operation(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(Card.IsAbleToHand,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	if g:GetCount()==0 then return end
	local faceup_g=g:Filter(Card.IsFaceup,nil)
	Duel.SendtoHand(g,nil,REASON_EFFECT)
	Duel.BreakEffect()
	local og=Duel.GetOperatedGroup()
	local function do_sp(p)
		local ct=og:FilterCount(c9074847.thfilter,nil,p)
		if ct<=0 then return end
		local ft=Duel.GetLocationCount(p,LOCATION_MZONE)
		if ft<=0 then return end
		if ct>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return end
		local known_bounced=og:Filter(function(c) return faceup_g:IsContains(c) and c9074847.thfilter(c,p) end,nil)
		local avail=Duel.GetMatchingGroup(c9074847.spfilter,p,LOCATION_HAND,0,nil,e,p)
		if avail:GetCount()<ct then
			aux.Proof.ConfirmHandSummonNeedPred(p,aux.TRUE,POS_FACEDOWN_DEFENSE,ct,function(c) return c9074847.spfilter(c,e,p) end,false,p,known_bounced)
		end
		local sc=math.min(ct,ft,avail:GetCount())
		if sc>0 then
			Duel.Hint(HINT_SELECTMSG,p,HINTMSG_SPSUMMON)
			local sg=avail:Select(p,sc,sc,nil)
			local tc=sg:GetFirst()
			local cg=Group.CreateGroup()
			while tc do
				if tc:IsPublic() then cg:AddCard(tc) end
				Duel.SpecialSummonStep(tc,0,p,p,false,false,POS_FACEDOWN_DEFENSE)
				tc=sg:GetNext()
			end
			if cg:GetCount()>0 then
				Duel.ConfirmCards(1-p,cg)
			end
		end
	end
	do_sp(tp)
	do_sp(1-tp)
	Duel.SpecialSummonComplete()
end
