--紫炎の道場
function c47436247.initial_effect(c)
	c:EnableCounterPermit(0x3)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e1)
	--add counter
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetRange(LOCATION_SZONE)
	e2:SetCode(EVENT_SUMMON_SUCCESS)
	e2:SetOperation(c47436247.ctop)
	c:RegisterEffect(e2)
	local e3=e2:Clone()
	e3:SetCode(EVENT_SPSUMMON_SUCCESS)
	c:RegisterEffect(e3)
	--special summon
	local e4=Effect.CreateEffect(c)
	e4:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e4:SetDescription(aux.Stringid(47436247,0))
	e4:SetType(EFFECT_TYPE_IGNITION)
	e4:SetRange(LOCATION_SZONE)
	e4:SetCost(c47436247.spcost)
	e4:SetTarget(c47436247.sptg)
	e4:SetOperation(c47436247.spop)
	c:RegisterEffect(e4)
end
c47436247.counter_add_list={0x3}
c47436247.mentioned_counter={
	[0x3]=true,
}
function c47436247.ctfilter(c)
	return c:IsFaceup() and c:IsSetCard(0x103d)
end
function c47436247.ctop(e,tp,eg,ep,ev,re,r,rp)
	if eg:IsExists(c47436247.ctfilter,1,nil) then
		e:GetHandler():AddCounter(0x3,1)
	end
end
function c47436247.spcost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return e:GetHandler():IsAbleToGraveAsCost() end
	local ct=e:GetHandler():GetCounter(0x3)
	e:SetLabel(ct)
	Duel.SendtoGrave(e:GetHandler(),REASON_COST)
end
function c47436247.filter(c,ct,e,tp)
	return c:IsLevelBelow(ct) and c:IsSetCard(0x103d,0x20)
		and c:IsType(TYPE_EFFECT) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c47436247.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c47436247.filter,tp,LOCATION_DECK,0,1,nil,e:GetHandler():GetCounter(0x3),e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
end
function c47436247.spop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	local ct=e:GetLabel()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c47436247.filter,tp,LOCATION_DECK,0,1,1,nil,ct,e,tp)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
	else
		aux.Proof.ConfirmDeckSummonSamples(tp,{62121,114932,123709,131182,135598,168917,255998,293542,336369,402568,423585,423705,425934,525110,564541,612115,652362,759393,876330,984114,1281505,1287123,1347977,1474910,1533292,1571945,1596508,1834753,2009101,2326738,2671330,2732323,2792265,2986553,3072077,3370104,3431737,3493978,3549275,3643300,3954901,4252828,4941482,5257687,5519829,5763020,5780210,5975022,6142213,6544078,6614221,6979239,7093411,7183277,7264861,7736719,7914843,8316661,8581705,8594079,8687195,9264485,9284723,9391354,9837195,10000000,10321588,11232355,11260714,11747708,11954712,13846680,14261867,14778250,16008155,16197610,16241441,17286057,17444133,18430390,18489208,22587018,22790789,23116808,23297235,23558733,25920413,26381750,29590752,29947751,31571902,36227804,36472900,39091951,44877690,45023678,45662855,47349310,50532786,50621530,51554871,58071123,59575539,69155991,69931927,70307656,74530899,76203291,85520851,86361354,92065772,92755808},POS_FACEUP)
	end
end
