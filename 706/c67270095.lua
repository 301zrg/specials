--ターボ・シンクロン
function c67270095.initial_effect(c)
	--pos
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(67270095,0))
	e1:SetCategory(CATEGORY_POSITION)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_O)
	e1:SetCode(EVENT_ATTACK_ANNOUNCE)
	e1:SetTarget(c67270095.postg)
	e1:SetOperation(c67270095.posop)
	c:RegisterEffect(e1)
	--spsummon
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(67270095,1))
	e2:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e2:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e2:SetRange(LOCATION_MZONE)
	e2:SetCode(EVENT_DAMAGE)
	e2:SetCondition(c67270095.spcon)
	e2:SetTarget(c67270095.sptg)
	e2:SetOperation(c67270095.spop)
	c:RegisterEffect(e2)
end
function c67270095.postg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local d=Duel.GetAttackTarget()
	if chkc then return chkc==d end
	if chk==0 then return d and d:IsAttackPos() and d:IsCanChangePosition() and d:IsCanBeEffectTarget(e) end
	Duel.SetTargetCard(d)
	Duel.SetOperationInfo(0,CATEGORY_POSITION,d,1,0,0)
end
function c67270095.posop(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc and tc:IsRelateToEffect(e) and tc:IsAttackPos() then
		Duel.ChangePosition(tc,POS_FACEUP_DEFENSE)
	end
end
function c67270095.spcon(e,tp,eg,ep,ev,re,r,rp)
	return r==REASON_BATTLE and ep==tp and Duel.GetAttacker()==e:GetHandler()
end
function c67270095.filter(c,e,tp,dam)
	return c:IsAttackBelow(dam) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c67270095.sptg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c67270095.filter,tp,LOCATION_HAND,0,1,nil,e,tp,ev) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND)
end
function c67270095.spop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c67270095.filter,tp,LOCATION_HAND,0,1,1,nil,e,tp,ev)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
	else
		aux.Proof.ConfirmHandSummonSamples(tp,{32864,62121,114932,123709,131182,135598,168917,255998,293542,336369,402568,423585,423705,425934,487395,525110,564541,652362,759393,876330,984114,1281505,1287123,1347977,1474910,1533292,1571945,1596508,1784619,1834753,2009101,2326738,2732323,2792265,2830619,2863439,2906250,2986553,3370104,3431737,3549275,3643300,3954901,4179849,4252828,4941482,5257687,5519829,5763020,5780210,5975022,6103114,6142213,6544078,6614221,6631034,7093411,7183277,7264861,7736719,7805359,7914843,8316661,8581705,8594079,8687195,9264485,9391354,9837195,10000000,10321588,11232355,11260714,11747708,11813953,11954712,11987744,12146024,13846680,14261867,14778250,16008155,16197610,16241441,17286057,17444133,18489208,22790789,23116808,23558733,25920413,26381750,27126980,29947751,31242786,31571902,36227804,39091951,44877690,45023678,46534755,47349310,48202661,50532786,50621530,51554871,58071123,59575539,69931927,70307656,76203291,85520851,92065772,92755808},POS_FACEUP)
	end
end
