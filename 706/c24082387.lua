--ミステリーサークル
function c24082387.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON+CATEGORY_DAMAGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(0,TIMING_END_PHASE)
	e1:SetLabel(0)
	e1:SetCost(c24082387.cost)
	e1:SetTarget(c24082387.target)
	e1:SetOperation(c24082387.activate)
	c:RegisterEffect(e1)
end
function c24082387.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	e:SetLabel(100)
	return true
end
function c24082387.spfilter(c,e,tp)
	return c:IsSetCard(0xc) and c:GetLevel()>0 and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c24082387.cgfilter(c)
	return c:GetLevel()>0 and c:IsAbleToGraveAsCost() and bit.band(c:GetOriginalType(),TYPE_MONSTER)~=0
end
function c24082387.deck_levels(e,tp)
	local lvs={}
	local dg=Duel.GetMatchingGroup(c24082387.spfilter,tp,LOCATION_DECK,0,nil,e,tp)
	for tc in aux.Next(dg) do
		lvs[tc:GetLevel()]=true
	end
	return lvs
end
function c24082387.fselect(g,tp,lvs)
	return Duel.GetMZoneCount(tp,g)>0 and lvs[g:GetSum(Card.GetLevel)]==true
end
function c24082387.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local cg=Duel.GetMatchingGroup(c24082387.cgfilter,tp,LOCATION_MZONE,0,nil)
	local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
	local minc=-ft+1
	if minc<=0 then minc=1 end
	if chk==0 then
		if e:GetLabel()~=100 then return false end
		e:SetLabel(0)
		if cg:GetCount()<minc then return false end
		local lvs=c24082387.deck_levels(e,tp)
		if next(lvs)==nil then return false end
		return cg:CheckSubGroup(c24082387.fselect,minc,cg:GetCount(),tp,lvs)
	end
	local lvs=c24082387.deck_levels(e,tp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local sg=cg:SelectSubGroup(tp,c24082387.fselect,false,minc,cg:GetCount(),tp,lvs)
	local lv=sg:GetSum(Card.GetLevel)
	local lock=aux.Proof.TagLockCost(tp,sg)
	e:SetLabel(lv,lock)
	Duel.SendtoGrave(sg,REASON_COST)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
end
function c24082387.filter2(c,e,tp,lv)
	return c:IsSetCard(0xc) and c:IsLevel(lv) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c24082387.activate(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then Duel.Damage(tp,2000,REASON_EFFECT) return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local lv,lock=e:GetLabel()
	local g=Duel.SelectMatchingCard(tp,c24082387.filter2,tp,LOCATION_DECK,0,1,1,nil,e,tp,lv)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
		aux.Proof.TagLockConfirm(tp,lock,g)
	else
		aux.Proof.ConfirmDeckSummonPred(tp,function(m) return aux.Proof.HasSet(m.sc,0xc) and m.lv==lv end,POS_FACEUP,1)
		Duel.Damage(tp,2000,REASON_EFFECT)
	end
end
