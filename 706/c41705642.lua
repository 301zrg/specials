--サルベージ・ウォリアー
function c41705642.initial_effect(c)
	--special summon
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(41705642,0))
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_O)
	e1:SetCode(EVENT_SUMMON_SUCCESS)
	e1:SetCondition(c41705642.spcon)
	e1:SetTarget(c41705642.sptg)
	e1:SetOperation(c41705642.spop)
	c:RegisterEffect(e1)
end
function c41705642.spcon(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():IsSummonType(SUMMON_TYPE_ADVANCE)
end
function c41705642.filter(c,e,tp)
	return c:IsType(TYPE_TUNER) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c41705642.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c41705642.filter,tp,LOCATION_GRAVE+LOCATION_HAND,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_GRAVE+LOCATION_HAND)
end
function c41705642.spop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(c41705642.filter),tp,LOCATION_GRAVE+LOCATION_HAND,0,1,1,nil,e,tp)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
	else
		aux.Proof.ConfirmHandSummonSamples(tp,{135598,336369,487395,525110,652362,1281505,1315120,1557341,2009101,2377034,2986553,5519829,5554990,5780210,6142213,8233522,8316661,8594079,10178757,11287364,11747708,13361027,13708425,14983497,16638212,16825874,16940215,21159309,21454943,21615956,22318971,25866285,26381750,27416701,30276969,33420078,37953640,40048324,40583194,42303365,42685062,46609443,49080532,50732780,56704140,59575539,62154416,96099959,96182448,96782886},POS_FACEUP)
	end
end
