--地獄の暴走召喚
function c12247206.initial_effect(c)
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetCondition(c12247206.condition)
	e1:SetTarget(c12247206.target)
	e1:SetOperation(c12247206.activate)
	c:RegisterEffect(e1)
end
function c12247206.condition(e,tp,eg,ep,ev,re,r,rp)
	local tc=eg:GetFirst()
	return eg:GetCount()==1 and tc:IsLocation(LOCATION_MZONE) and tc:IsControler(tp)
		and tc:IsFaceup() and tc:IsAttackBelow(1500)
		and Duel.IsExistingMatchingCard(Card.IsFaceup,tp,0,LOCATION_MZONE,1,nil)
end
function c12247206.nfilter(c,tc)
	return c:IsCode(tc:GetCode())
end
function c12247206.spfilter1(c,tc,e,tp)
	return c12247206.nfilter(c,tc) and c:IsCanBeSpecialSummoned(e,0,tp,false,false,POS_FACEUP_ATTACK)
end
function c12247206.spfilter2(c,tc,e,tp)
	return c12247206.nfilter(c,tc) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c12247206.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local tc=eg:GetFirst()
	if chk==0 then
		local g=Duel.GetMatchingGroup(c12247206.spfilter1,tp,LOCATION_HAND+LOCATION_DECK+LOCATION_GRAVE,0,nil,tc,e,tp)
		return Duel.GetLocationCount(tp,LOCATION_MZONE)>0 and g:GetCount()>0
	end
	tc:CreateEffectRelation(e)
	local g=Duel.GetMatchingGroup(c12247206.spfilter1,tp,LOCATION_HAND+LOCATION_DECK+LOCATION_GRAVE,0,nil,tc,e,tp)
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,g,g:GetCount(),PLAYER_ALL,LOCATION_HAND+LOCATION_DECK+LOCATION_GRAVE)
end
function c12247206.sp(g,tp,pos)
	local sc=g:GetFirst()
	while sc do
		Duel.SpecialSummonStep(sc,0,tp,tp,false,false,pos)
		sc=g:GetNext()
	end
end
function c12247206.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=eg:GetFirst()
	local own,other
	local ft1=Duel.GetLocationCount(tp,LOCATION_MZONE)
	if ft1>1 and Duel.IsPlayerAffectedByEffect(tp,59822133) then ft1=1 end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(c12247206.spfilter1),tp,LOCATION_HAND+LOCATION_DECK+LOCATION_GRAVE,0,nil,tc,e,tp)
	if ft1>0 and tc:IsFaceup() and tc:IsRelateToEffect(e) then
		if g:GetCount()<ft1 then own=tc end
		if g:GetCount()<=ft1 then
			c12247206.sp(g,tp,POS_FACEUP_ATTACK)
		else
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
			local fg=g:Select(tp,ft1,ft1,nil)
			c12247206.sp(fg,tp,POS_FACEUP_ATTACK)
		end
	end
	local ft2=Duel.GetLocationCount(1-tp,LOCATION_MZONE)
	if ft2>1 and Duel.IsPlayerAffectedByEffect(1-tp,59822133) then ft2=1 end
	Duel.Hint(HINT_SELECTMSG,1-tp,HINTMSG_FACEUP)
	local sg=Duel.SelectMatchingCard(1-tp,Card.IsFaceup,1-tp,LOCATION_MZONE,0,1,1,nil)
	if ft2>0 and sg:GetCount()>0 then
		local g2=Duel.GetMatchingGroup(aux.NecroValleyFilter(c12247206.spfilter2),1-tp,LOCATION_HAND+LOCATION_DECK+LOCATION_GRAVE,0,nil,sg:GetFirst(),e,1-tp)
		if g2:GetCount()<ft2 then other=sg:GetFirst() end
		if g2:GetCount()>0 then
			if g2:GetCount()<=ft2 then
				c12247206.sp(g2,1-tp,POS_FACEUP)
			else
				Duel.Hint(HINT_SELECTMSG,1-tp,HINTMSG_SPSUMMON)
				local fg=g2:Select(1-tp,ft2,ft2,nil)
				c12247206.sp(fg,1-tp,POS_FACEUP)
			end
		end
	end
	Duel.SpecialSummonComplete()
	c12247206.check(tp,own,POS_FACEUP_ATTACK)
	c12247206.check(1-tp,other,POS_FACEUP)
end
-- v3 中非特殊召唤怪兽自带的出场限制。公开的同名不能由本卡从手或主组特召时免查。
c12247206.blocked={
	[1834753]=true,[2134346]=true,[2356994]=true,[3078576]=true,[3954901]=true,
	[10000010]=true,[10509340]=true,[14936691]=true,[14989021]=true,[17720747]=true,
	[19847532]=true,[20193924]=true,[21208154]=true,[22835145]=true,[23558733]=true,
	[28355718]=true,[29424328]=true,[31053337]=true,[31615285]=true,[31975743]=true,
	[32485518]=true,[34004470]=true,[34853266]=true,[35638627]=true,[38538445]=true,
	[38975369]=true,[39751093]=true,[40189917]=true,[40473581]=true,[40695128]=true,
	[41160533]=true,[42592719]=true,[42685062]=true,[43543777]=true,[43708640]=true,
	[44877690]=true,[44910027]=true,[45452224]=true,[47084486]=true,[47297616]=true,
	[50532786]=true,[50866755]=true,[51402908]=true,[55690251]=true,[57793869]=true,
	[58098303]=true,[62180201]=true,[64681432]=true,[69933858]=true,[70676581]=true,
	[71438011]=true,[72634965]=true,[73551138]=true,[74841885]=true,[75745607]=true,
	[76862289]=true,[77084837]=true,[78700060]=true,[79580323]=true,[83104731]=true,
	[83604828]=true,[85028288]=true,[88071625]=true,[89111398]=true,[93709215]=true,
	[94092230]=true,[94215860]=true,
}
c12247206.guardians={
	[9633505]=95515060,[10755153]=95638658,[46037213]=21900719,
	[47150851]=32022366,[73544866]=68427465,[74367458]=69243953,
}
function c12247206.check(p,c,pos)
	if not c or Duel.GetLocationCount(p,LOCATION_MZONE)<=0 or not Duel.IsPlayerCanSpecialSummon(p) then return end
	local id=c:GetCode()
	if c:GetOriginalType()&TYPE_TOKEN~=0 or c12247206.blocked[id] then return end
	if id==c:GetOriginalCode() and c:GetOriginalType()&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ+TYPE_RITUAL+TYPE_SPSUMMON)~=0 then return end
	local equip=c12247206.guardians[id]
	if equip and not Duel.IsExistingMatchingCard(function(tc)
		return tc:IsFaceup() and tc:IsCode(equip)
	end,p,LOCATION_ONFIELD,0,1,nil) then return end
	if not aux.Proof.Possible(p,id) or not aux.Proof.CanSummon(p,id,pos) then return end
	aux.Proof.Show(p,1-p,LOCATION_HAND)
	if not aux.Proof.Locked(1149109) and not c:IsCode(41753322,74530899,85138716,85771019) then
		aux.Proof.Show(p,1-p,LOCATION_DECK)
	end
end
