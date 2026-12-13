--魂の綱
function c37383714.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_TO_GRAVE)
	e1:SetCondition(c37383714.condition)
	e1:SetCost(c37383714.cost)
	e1:SetTarget(c37383714.target)
	e1:SetOperation(c37383714.activate)
	c:RegisterEffect(e1)
end
function c37383714.cfilter(c,tp)
	return c:IsReason(REASON_EFFECT) and c:IsReason(REASON_DESTROY) and c:IsType(TYPE_MONSTER)
		and c:IsPreviousControler(tp) and c:IsPreviousLocation(LOCATION_MZONE)
end
function c37383714.condition(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsExists(c37383714.cfilter,1,nil,tp)
end
function c37383714.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckLPCost(tp,1000) end
	Duel.PayLPCost(tp,1000)
end
function c37383714.spfilter(c,e,tp)
	return c:IsLevel(4) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c37383714.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c37383714.spfilter,tp,LOCATION_DECK,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
end
function c37383714.activate(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c37383714.spfilter,tp,LOCATION_DECK,0,1,1,nil,e,tp)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
	else
		aux.Proof.ConfirmDeckSummonSamples(tp,{62121,168917,255998,402568,423585,423705,425934,549481,732302,984114,1557341,1571945,1596508,1784619,2067935,2118022,2525268,2851070,2863439,2906250,3134241,3204467,3370104,3431737,4253484,4376658,4404099,4732017,4941482,5265750,6061630,6256844,6924874,7093411,7180418,8581705,9603356,9666558,9837195,10209545,10321588,11012887,11125718,11232355,11321183,11813953,11987744,12235475,12469386,12965761,13429800,14785765,14898066,15090429,15480588,15960641,16135253,16197610,16909657,16984449,17444133,19041767,20351153,22587018,24432029,25920413,27126980,28066831,31242786,31987274,34961968,36227804,38538445,39091951,40320754,40410110,40473581,41201555,41741922,44877690,46534755,46848859,50621530,54493213,57839750,58071123,67316075,68670547,75252099,76203291,78868776,84569017,86361354,90464188,91070115,91731841,92065772,92755808},POS_FACEUP)
	end
end
