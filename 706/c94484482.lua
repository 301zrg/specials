--スリップ・サモン
function c94484482.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_SUMMON_SUCCESS)
	e1:SetCondition(c94484482.condition)
	e1:SetTarget(c94484482.target)
	e1:SetOperation(c94484482.activate)
	c:RegisterEffect(e1)
	local e2=e1:Clone()
	e2:SetCode(EVENT_SPSUMMON_SUCCESS)
	e2:SetCondition(c94484482.condition2)
	c:RegisterEffect(e2)
	local e3=e1:Clone()
	e3:SetCode(EVENT_FLIP_SUMMON_SUCCESS)
	c:RegisterEffect(e3)
end
function c94484482.condition(e,tp,eg,ep,ev,re,r,rp)
	return ep~=tp
end
function c94484482.cfilter(c,tp)
	return c:IsSummonPlayer(1-tp)
end
function c94484482.condition2(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsExists(c94484482.cfilter,1,nil,tp)
end
function c94484482.spfilter(c,e,tp)
	return c:IsLevelBelow(4) and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP_DEFENSE)
end
function c94484482.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c94484482.spfilter,tp,LOCATION_HAND,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND)
end
function c94484482.activate(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c94484482.spfilter,tp,LOCATION_HAND,0,1,1,nil,e,tp)
	local tc=g:GetFirst()
	if tc and Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP_DEFENSE)~=0 then
		local fid=e:GetHandler():GetFieldID()
		tc:RegisterFlagEffect(94484482,RESET_EVENT+RESETS_STANDARD,0,1,fid)
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		e1:SetCode(EVENT_PHASE+PHASE_END)
		e1:SetCountLimit(1)
		e1:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
		e1:SetLabel(fid)
		e1:SetLabelObject(tc)
		e1:SetCondition(c94484482.retcon)
		e1:SetOperation(c94484482.retop)
		Duel.RegisterEffect(e1,tp)
	elseif not tc then
		aux.Proof.ConfirmHandSummonSamples(tp,{32864,62121,114932,131182,135598,168917,255998,293542,336369,402568,423585,423705,425934,487395,525110,564541,652362,759393,980973,984114,1281505,1347977,1474910,1533292,1557341,1571945,1596508,1784619,2009101,2067935,2326738,2732323,2792265,2830619,2863439,2906250,2986553,3370104,3431737,3549275,4252828,4941482,5257687,5265750,5519829,5763020,5780210,5975022,6103114,6142213,6979239,7093411,7183277,7264861,7736719,7805359,7914843,8316661,8581705,8594079,8687195,9264485,9837195,10321588,11125718,11232355,11747708,11813953,11954712,11987744,14261867,15042735,15090429,15960641,16008155,16197610,16241441,17444133,18482591,18489208,22587018,25920413,26293219,26381750,27126980,27671321,28877602,29947751,31242786,36227804,38041940,39091951,44877690,46534755,46848859,47349310,50621530,51554871,54493213,57839750,58071123,59575539,67316075,68670547,70307656,76203291,85060248,92065772,92755808},POS_FACEUP_DEFENSE)
	end
end
function c94484482.retcon(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if tc:GetFlagEffectLabel(94484482)~=e:GetLabel() then
		e:Reset()
		return false
	else return true end
end
function c94484482.retop(e,tp,eg,ep,ev,re,r,rp)
	Duel.SendtoHand(e:GetLabelObject(),nil,REASON_EFFECT)
end
