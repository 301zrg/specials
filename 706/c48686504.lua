--ローンファイア・ブロッサム
function c48686504.initial_effect(c)
	--spsummon
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(48686504,0))
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCountLimit(1)
	e1:SetCost(c48686504.cost)
	e1:SetTarget(c48686504.target)
	e1:SetOperation(c48686504.operation)
	c:RegisterEffect(e1)
end
function c48686504.costfilter(c,tp)
	return c:IsFaceup() and c:IsRace(RACE_PLANT)
		and Duel.GetMZoneCount(tp,c,tp)>0
end
function c48686504.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckReleaseGroup(tp,c48686504.costfilter,1,nil,tp) end
	local g=Duel.SelectReleaseGroup(tp,c48686504.costfilter,1,1,nil,tp)
	e:SetLabel(aux.Proof.TagLockCost(tp,g:GetFirst(),53334471))
	Duel.Release(g,REASON_COST)
end
function c48686504.filter(c,e,tp)
	return c:IsRace(RACE_PLANT) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c48686504.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(c48686504.filter,tp,LOCATION_DECK,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,0,LOCATION_DECK)
end
function c48686504.operation(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c48686504.filter,tp,LOCATION_DECK,0,1,1,nil,e,tp)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
		aux.Proof.TagLockConfirm(tp,e:GetLabel(),g,true)
	else
		aux.Proof.ConfirmDeckSummon(tp,c48686504.plants,POS_FACEUP)
	end
end

c48686504.plants={
	525110,4179849,5592689,6979239,7478431,8687195,11747708,11819616,
	12469386,12965761,13193642,14181608,14708569,15341821,16940215,17732278,
	18489208,19505896,20174189,20546916,21051977,21347810,22910685,23087070,
	23558733,23635815,24644634,24694698,29246354,29802344,30069398,31440542,
	31615285,31986288,34320307,37349495,38041940,39180960,39703254,40320754,
	40387124,40410110,41061625,41160533,41201555,41249545,42591472,43500484,
	44125452,44789585,45425051,46571052,47795344,48686504,49127943,49674183,
	50164989,51119924,53257892,53293545,55099248,59042331,60668166,60715406,
	61049315,62107981,62543393,65064143,66457407,67441435,67445676,67841515,
	70261145,74440055,74983881,75252099,75673220,78780140,80555116,82116191,
	82994509,83011277,84824601,84990171,85431040,86421986,87649699,91559748,
	93553943,95744531,96470883,96553688,96653775,98437424,99000151,
}
