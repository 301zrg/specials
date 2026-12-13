--限定解除
function c65450690.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCountLimit(1,65450690+EFFECT_COUNT_CODE_OATH)
	e1:SetCost(c65450690.cost)
	e1:SetTarget(c65450690.target)
	e1:SetOperation(c65450690.activate)
	c:RegisterEffect(e1)
end
function c65450690.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckLPCost(tp,1000) end
	Duel.PayLPCost(tp,1000)
end
function c65450690.filter(c,e,tp)
	return bit.band(c:GetType(),0x81)==0x81 and c:IsCanBeSpecialSummoned(e,0,tp,false,true)
end
function c65450690.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c65450690.filter,tp,LOCATION_HAND,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,0,LOCATION_HAND)
end
function c65450690.activate(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c65450690.filter,tp,LOCATION_HAND,0,1,1,nil,e,tp)
	local tc=g:GetFirst()
	if tc then
		Duel.SpecialSummon(tc,0,tp,tp,false,true,POS_FACEUP)
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
		e1:SetCode(EFFECT_CANNOT_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD)
		tc:RegisterEffect(e1,true)
		tc:RegisterFlagEffect(65450690,RESET_EVENT+RESETS_STANDARD,0,1)
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		e2:SetCode(EVENT_PHASE+PHASE_END)
		e2:SetCountLimit(1)
		e2:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
		e2:SetLabelObject(tc)
		e2:SetCondition(c65450690.descon)
		e2:SetOperation(aux.EPDestroyOperation)
		Duel.RegisterEffect(e2,tp)
	else
		aux.Proof.ConfirmHandSummonSamples(tp,{32864,62121,114932,123709,131182,135598,168917,255998,293542,336369,402568,423585,423705,425934,487395,525110,564541,652362,759393,876330,984114,1281505,1287123,1347977,1474910,1533292,1571945,1596508,1784619,1834753,2009101,2326738,2732323,2792265,2830619,2863439,2906250,2986553,3370104,3431737,3549275,3643300,3954901,4179849,4252828,4941482,5257687,5519829,5763020,5780210,5975022,6103114,6142213,6544078,6614221,6631034,7093411,7183277,7264861,7736719,7805359,7914843,8316661,8581705,8594079,8687195,9264485,9391354,9837195,10000000,10321588,11232355,11260714,11747708,11813953,11954712,11987744,12146024,13846680,14261867,14778250,16008155,16197610,16241441,17286057,17444133,18489208,22790789,23116808,23558733,25920413,26381750,27126980,29947751,31242786,31571902,36227804,39091951,44877690,45023678,46534755,47349310,48202661,50532786,50621530,51554871,58071123,59575539,69931927,70307656,76203291,85520851,92065772,92755808},POS_FACEUP)
	end
end
function c65450690.descon(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if tc:GetFlagEffect(65450690)~=0 then
		return true
	else
		e:Reset()
		return false
	end
end
