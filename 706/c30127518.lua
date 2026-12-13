--落とし大穴
function c30127518.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_TOGRAVE+CATEGORY_DECKDES)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetTarget(c30127518.target)
	e1:SetOperation(c30127518.activate)
	c:RegisterEffect(e1)
end
function c30127518.cfilter(c,sp,e)
	return c:IsFaceup() and c:IsSummonPlayer(sp) and (not e or c:IsRelateToEffect(e))
end
function c30127518.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return eg:IsExists(c30127518.cfilter,2,nil,1-tp) end
	local g=eg:Filter(c30127518.cfilter,nil,1-tp)
	Duel.SetTargetCard(g)
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,g,g:GetCount(),0,0)
end
function c30127518.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS):Filter(c30127518.cfilter,nil,1-tp,e)
	Duel.SendtoGrave(g,REASON_EFFECT)
	local exg=Group.CreateGroup()
	local g1=Duel.GetOperatedGroup()
	local codes={}
	local tc=g1:GetFirst()
	while tc do
		if tc:IsLocation(LOCATION_GRAVE) then
			local code=tc:GetCode()
			codes[code]=true
			local fg=Duel.GetMatchingGroup(Card.IsCode,tp,0,LOCATION_DECK+LOCATION_HAND,nil,code)
			exg:Merge(fg)
		end
		tc=g1:GetNext()
	end
	Duel.BreakEffect()
	Duel.SendtoGrave(exg,REASON_EFFECT)
	if next(codes)~=nil and Duel.IsPlayerCanSendtoGrave(1-tp) then
		local counts=aux.Proof.Counts(1-tp)
		local needProof=false
		for code in pairs(codes) do
			for _,m in ipairs(aux.Proof.GetCatalog()) do
				if aux.Proof.MatchCode(m.id,code) and aux.Proof.Left(counts,m.id)>0 then
					needProof=true
					break
				end
			end
			if needProof then break end
		end
		if needProof then
			if aux.Proof.Unknown(1-tp,LOCATION_HAND)>0 then
				aux.Proof.Show(1-tp,tp,LOCATION_HAND)
			end
			if not aux.Proof.Locked(1596508) and aux.Proof.Unknown(1-tp,LOCATION_DECK)>0 then
				aux.Proof.Show(1-tp,tp,LOCATION_DECK)
			end
		end
	end
end
