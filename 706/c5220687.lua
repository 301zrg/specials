--素早いビッグハムスター
---@param c Card
function c5220687.initial_effect(c)
	--flip
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(5220687,0))
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_FLIP+EFFECT_TYPE_TRIGGER_F)
	e1:SetProperty(EFFECT_FLAG_DELAY)
	e1:SetTarget(c5220687.target)
	e1:SetOperation(c5220687.operation)
	c:RegisterEffect(e1)
end
function c5220687.filter(c,e,tp)
	return c:IsLevelBelow(3) and c:IsRace(RACE_BEAST) and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEDOWN_DEFENSE)
end
function c5220687.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	--2011旧裁定：反转必发开连锁，发动时选择是否适用特殊召唤效果；选否时不挂CATEGORY_SPECIAL_SUMMON（神警/弹压不可连锁，天罚可连锁）
	if Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c5220687.filter,tp,LOCATION_DECK,0,1,nil,e,tp)
		and Duel.SelectYesNo(tp,aux.Stringid(5220687,1)) then
		e:SetLabel(1)
		e:SetCategory(CATEGORY_SPECIAL_SUMMON)
		Duel.Hint(HINT_OPSELECTED,1-tp,aux.Stringid(5220687,0))
		Duel.Hint(HINT_OPSELECTED,tp,aux.Stringid(5220687,0))
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK)
	else
		e:SetLabel(0)
		e:SetCategory(0)
		Duel.Hint(HINT_OPSELECTED,1-tp,1214)
		Duel.Hint(HINT_OPSELECTED,tp,1214)
	end
end
function c5220687.operation(e,tp,eg,ep,ev,re,r,rp)
	if e:GetLabel()~=1 then return end
	if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
	local g=Duel.GetMatchingGroup(c5220687.filter,tp,LOCATION_DECK,0,nil,e,tp)
	if g:GetCount()>0 then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local sg=g:Select(tp,1,1,nil)
		Duel.SpecialSummon(sg,0,tp,tp,false,false,POS_FACEDOWN_DEFENSE)
		Duel.ConfirmCards(1-tp,sg)
	elseif aux.Proof.DeckSummon(tp,c5220687.beasts,POS_FACEDOWN_DEFENSE) then
		aux.Proof.Show(tp,1-tp,LOCATION_DECK)
	end
end
-- 1103 主组的三星以下兽族，排除禁卡和特殊召唤怪兽。
c5220687.beasts={
	135598,1761063,2619149,3030892,6104968,6285791,6297941,7089711,
	7264861,7489323,8508055,8634636,9159938,9637706,9817927,11021521,
	11548522,12076263,12482652,13409151,13478040,14677495,15394083,16246527,
	18282103,21502796,22318971,22567609,22873798,24140059,25716180,28990150,
	29905795,29948642,30451366,30915572,32269855,32933942,37132349,38815069,
	42941100,43237273,43751755,48148828,49144107,49258578,49417509,52346240,
	53832650,55277252,56399890,56713552,57346400,57844634,58268433,64627453,
	68658728,69380702,69529567,69579761,71759912,75646173,75889523,79335209,
	80813021,82888408,83464209,86988864,87685879,88845345,90357090,90508760,
	90616316,92373006,93730409,94079037,94675535,94878265,96501677,
}
