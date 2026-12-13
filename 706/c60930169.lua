--ブロークン・ブロッカー
function c60930169.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_BATTLE_DESTROYED)
	e1:SetCondition(c60930169.condition)
	e1:SetTarget(c60930169.target)
	e1:SetOperation(c60930169.activate)
	c:RegisterEffect(e1)
	if not c60930169.global_check then
		c60930169.global_check=true
		local ge1=Effect.CreateEffect(c)
		ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge1:SetCode(EVENT_BATTLED)
		ge1:SetOperation(c60930169.checkop)
		Duel.RegisterEffect(ge1,0)
	end
end
function c60930169.checkop(e,tp,eg,ep,ev,re,r,rp)
	local a=Duel.GetAttacker()
	local t=Duel.GetAttackTarget()
	if a and a:IsDefensePos() and a:GetDefense()>a:GetAttack() and a:IsStatus(STATUS_BATTLE_DESTROYED) then
		a:RegisterFlagEffect(60930169,RESET_PHASE+PHASE_DAMAGE,0,1)
	end
	if t and t:IsDefensePos() and t:GetDefense()>t:GetAttack() and t:IsStatus(STATUS_BATTLE_DESTROYED) then
		t:RegisterFlagEffect(60930169,RESET_PHASE+PHASE_DAMAGE,0,1)
	end
end
function c60930169.filter(c,e,tp)
	if c:GetFlagEffect(60930169)~=0 and c:IsPreviousControler(tp) then
		e:SetLabel(c:GetCode())
		return true
	else return false end
end
function c60930169.condition(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsExists(c60930169.filter,1,nil,e,tp)
end
function c60930169.spfilter(c,e,tp,code)
	return c:IsCode(code) and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP_DEFENSE)
end
function c60930169.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c60930169.spfilter,tp,LOCATION_DECK,0,1,nil,e,tp,e:GetLabel()) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
end
function c60930169.activate(e,tp,eg,ep,ev,re,r,rp)
	local ft=math.min((Duel.GetLocationCount(tp,LOCATION_MZONE)),2)
	if ft<=0 then return end
	if Duel.IsPlayerAffectedByEffect(tp,59822133) then ft=1 end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c60930169.spfilter,tp,LOCATION_DECK,0,1,ft,nil,e,tp,e:GetLabel())
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP_DEFENSE)
	else
		aux.Proof.ConfirmDeckSummonSamples(tp,{32864,62121,114932,123709,131182,135598,168917,255998,293542,336369,402568,423585,423705,425934,487395,525110,564541,652362,759393,876330,984114,1281505,1287123,1347977,1474910,1533292,1571945,1596508,1784619,1834753,2009101,2326738,2732323,2792265,2830619,2863439,2906250,2986553,3370104,3431737,3549275,3643300,3954901,4179849,4252828,4941482,5257687,5519829,5763020,5780210,5975022,6103114,6142213,6544078,6614221,6631034,7093411,7183277,7264861,7736719,7805359,7914843,8316661,8581705,8594079,8687195,9264485,9391354,9837195,10000000,10321588,11232355,11260714,11747708,11813953,11954712,11987744,12146024,13846680,14261867,14778250,16008155,16197610,16241441,17286057,17444133,18489208,22790789,23116808,23558733,25920413,26381750,27126980,29947751,31242786,31571902,36227804,39091951,44877690,45023678,46534755,47349310,48202661,50532786,50621530,51554871,58071123,59575539,69931927,70307656,76203291,85520851,92065772,92755808},POS_FACEUP_DEFENSE)
	end
end
