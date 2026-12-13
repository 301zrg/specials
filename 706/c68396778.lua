--悪魔への貢物
function c68396778.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_TOGRAVE+CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c68396778.target)
	e1:SetOperation(c68396778.activate)
	c:RegisterEffect(e1)
end
function c68396778.filter(c)
	return c:IsSummonType(SUMMON_TYPE_SPECIAL)
end
function c68396778.spfilter(c,e,tp)
	return c:IsLevelBelow(4) and c:IsType(TYPE_NORMAL) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c68396778.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and c68396778.filter(chkc) end
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingTarget(c68396778.filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
		and Duel.IsExistingMatchingCard(c68396778.spfilter,tp,LOCATION_HAND,0,1,nil,e,tp) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local g=Duel.SelectTarget(tp,c68396778.filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,g,1,0,0)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND)
end
function c68396778.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsRelateToEffect(e) then
		Duel.SendtoGrave(tc,REASON_EFFECT)
		if tc:IsLocation(LOCATION_GRAVE) and Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
			local g=Duel.SelectMatchingCard(tp,c68396778.spfilter,tp,LOCATION_HAND,0,1,1,nil,e,tp)
			if g:GetCount()>0 then
				Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
			else
				aux.Proof.ConfirmHandSummonSamples(tp,{32864,487395,549481,756652,1784619,1929294,2311603,2468169,2830619,2863439,2906250,2957055,3134241,3170832,3606209,3985011,4920010,5265750,5388481,5434080,6103114,6400512,7805359,8471389,9430387,10262698,10992251,11321183,11813953,11987744,12482652,13193642,13429800,14181608,14898066,15042735,15367030,20721928,21615956,21844576,24530661,26976414,27126980,27324313,27671321,30325729,30655537,31242786,31987274,32269855,34460851,40196604,45042329,46247516,46534755,49258578,51934376,58932615,59983499,60715406,62113340,67724379,80234301,80825553,85639257,98075147},POS_FACEUP)
			end
		end
	end
end
