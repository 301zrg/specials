--生け贄人形
function c2903036.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCost(c2903036.cost)
	e1:SetTarget(c2903036.target)
	e1:SetOperation(c2903036.activate)
	c:RegisterEffect(e1)
end
function c2903036.cfilter(c,tp)
	return Duel.GetMZoneCount(tp,c)>0
end
function c2903036.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	e:SetLabel(1)
	if chk==0 then return Duel.CheckReleaseGroup(tp,c2903036.cfilter,1,nil,tp) end
	local g=Duel.SelectReleaseGroup(tp,c2903036.cfilter,1,1,nil,tp)
	Duel.Release(g,REASON_COST)
end
function c2903036.filter(c,e,tp)
	return c:IsLevel(7) and c:IsSummonableCard() and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c2903036.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local res=e:GetLabel()==1 or Duel.GetLocationCount(tp,LOCATION_MZONE)>0
	if chk==0 then
		e:SetLabel(0)
		return res and Duel.IsExistingMatchingCard(c2903036.filter,tp,LOCATION_HAND,0,1,nil,e,tp)
	end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_HAND)
end
function c2903036.activate(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c2903036.filter,tp,LOCATION_HAND,0,1,1,nil,e,tp)
	if g:GetCount()>0 and Duel.SpecialSummonStep(g:GetFirst(),0,tp,tp,false,false,POS_FACEUP) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_CANNOT_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		g:GetFirst():RegisterEffect(e1,true)
	elseif g:GetCount()==0 then
		aux.Proof.ConfirmHandSummonSamples(tp,{2088870,2964201,3167573,3797883,5186893,5556499,6614221,6740720,7369217,8794435,11366199,12510878,13846680,14047624,14989021,15605085,16589042,19877898,22996376,25955164,29424328,29590752,31986288,37721209,38670435,40732515,42685062,44689688,45023678,49674183,49888191,50781944,50957346,52040216,53921056,58098303,59235795,62340868,64382839,68171737,68722455,70969517,75292259,81919143,86229493,86442081,87322377,88307361,89943723,98745000},POS_FACEUP)
	end
	Duel.SpecialSummonComplete()
end
