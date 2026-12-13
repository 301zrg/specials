--ロード・ウォリアー
function c2322421.initial_effect(c)
	aux.AddMaterialCodeList(c,71971554)
	--synchro summon
	aux.AddSynchroProcedure(c,c2322421.tfilter,aux.NonTuner(nil),2)
	c:EnableReviveLimit()
	--spsummon
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(2322421,0))
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetCountLimit(1)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTarget(c2322421.tg)
	e1:SetOperation(c2322421.op)
	c:RegisterEffect(e1)
end
c2322421.material_setcode=0x1017
function c2322421.tfilter(c)
	return c:IsCode(71971554) or c:IsHasEffect(20932152)
end
function c2322421.filter(c,e,tp)
	return c:IsLevelBelow(2) and c:IsRace(RACE_WARRIOR+RACE_MACHINE) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c2322421.tg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c2322421.filter,tp,LOCATION_DECK,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
end
function c2322421.op(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	local g=Duel.SelectMatchingCard(tp,c2322421.filter,tp,LOCATION_DECK,0,1,1,nil,e,tp)
	if g:GetCount()>0 then
		Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP)
	else
		aux.Proof.ConfirmDeckSummonSamples(tp,{131182,135598,336369,487395,525110,564541,652362,756652,1281505,1434352,1474910,1929294,2407147,2694423,2732323,2830619,3773196,5257687,5763020,6142213,7478431,7802006,8316661,8687195,9109991,9264485,9365703,10110717,11548522,11747708,12472242,13026402,13314457,13582837,14261867,14983497,15042735,16008155,16241441,18407024,18489208,21159309,21239280,22171591,24140059,25988873,26381750,26976414,27416701,28877602,32362575,34796454,36042004,36262024,36472900,40048324,43332022,45593005,47985614,51616747,53776525,54455435,55063681,56597272,59575539,59983499,68658728,71759912,73219648,76348260,76573247,82099401,89959682,96553688,96782886},POS_FACEUP)
	end
end
