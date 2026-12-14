--コクーン・パーティ
function c80368942.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c80368942.target)
	e1:SetOperation(c80368942.activate)
	c:RegisterEffect(e1)
end
function c80368942.gfilter(c)
	return c:IsSetCard(0x1f) and c:IsType(TYPE_MONSTER)
end
function c80368942.spfilter(c,e,tp)
	return c:IsSetCard(0x1e) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c80368942.same_attr_race(g,gozen,rivalry)
	if gozen and g:GetClassCount(Card.GetAttribute)>1 then return false end
	if rivalry and g:GetClassCount(Card.GetRace)>1 then return false end
	return true
end
function c80368942.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		local g=Duel.GetMatchingGroup(c80368942.gfilter,tp,LOCATION_GRAVE,0,nil)
		local ct=c80368942.count_unique_code(g)
		if ct<=0 or Duel.GetLocationCount(tp,LOCATION_MZONE)<ct then return false end
		if ct>1 and Duel.IsPlayerAffectedByEffect(tp,59822133) then return false end
		local sg=Duel.GetMatchingGroup(c80368942.spfilter,tp,LOCATION_DECK,0,nil,e,tp)
		if sg:GetCount()<ct then return false end
		if ct>1 then
			local gozen=aux.Proof.Locked(53334471)
			local rivalry=aux.Proof.Locked(90846359)
			if (gozen or rivalry) and not sg:CheckSubGroup(c80368942.same_attr_race,ct,ct,gozen,rivalry) then
				return false
			end
		end
		e:SetLabel(ct)
		return true
	end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,e:GetLabel(),tp,LOCATION_DECK)
end
function c80368942.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(c80368942.gfilter,tp,LOCATION_GRAVE,0,nil)
	local ct=c80368942.count_unique_code(g)
	if ct==0 or Duel.GetLocationCount(tp,LOCATION_MZONE)<ct then return end
	if ct>1 and Duel.IsPlayerAffectedByEffect(tp,59822133) then return end
	local sg=Duel.GetMatchingGroup(c80368942.spfilter,tp,LOCATION_DECK,0,nil,e,tp)
	local gozen=ct>1 and aux.Proof.Locked(53334471)
	local rivalry=ct>1 and aux.Proof.Locked(90846359)
	local ok=sg:GetCount()>=ct
	if ok and (gozen or rivalry) then
		ok=sg:CheckSubGroup(c80368942.same_attr_race,ct,ct,gozen,rivalry)
	end
	if not ok then
		local pred=function(m) return aux.Proof.HasSet(m.sc,0x1e) end
		if gozen or rivalry then
			aux.Proof.ConfirmDeckSummonSameNamePred(tp,pred,ct,POS_FACEUP)
		else
			aux.Proof.ConfirmDeckSummonPred(tp,pred,POS_FACEUP,ct)
		end
		return
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local spg
	if gozen or rivalry then
		spg=sg:SelectSubGroup(tp,c80368942.same_attr_race,false,ct,ct,gozen,rivalry)
	else
		spg=sg:Select(tp,ct,ct,nil)
	end
	Duel.SpecialSummon(spg,0,tp,tp,false,false,POS_FACEUP)
end
function c80368942.count_unique_code(g)
	local check={}
	local count=0
	local tc=g:GetFirst()
	while tc do
		for i,code in ipairs({tc:GetCode()}) do
			if not check[code] then
				check[code]=true
				count=count+1
			end
		end
		tc=g:GetNext()
	end
	return count
end
