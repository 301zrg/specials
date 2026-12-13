--財宝への隠し通路
function c77876207.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c77876207.target)
	e1:SetOperation(c77876207.activate)
	c:RegisterEffect(e1)
end
function c77876207.filter(c)
	return c:IsFaceup() and c:IsAttackBelow(1000)
end
function c77876207.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and c77876207.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c77876207.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c77876207.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
-- Only restrict an attack which actually requires Hidden Passage.
function c77876207.depends(c)
	if Duel.GetAttacker()~=c or Duel.GetAttackTarget() or Duel.GetFieldGroupCount(c:GetControler(),0,LOCATION_MZONE)==0 then return false end
	for _,eff in ipairs({c:IsHasEffect(EFFECT_DIRECT_ATTACK)}) do
		if not eff:GetOwner() or not eff:GetOwner():IsCode(77876207) then return false end
	end
	return true
end
function c77876207.over(c,amount)
	if not amount then return false end
	if c:IsHasEffect(EFFECT_REVERSE_UPDATE) then return false end
	return c:GetAttack()+amount>1000
end
function c77876207.aclimit(e,re,tp)
	local c=e:GetHandler()
	local rc=re:GetHandler()
	if not rc or tp~=c:GetControler() then return false end
	local code=rc:GetOriginalCode()
	if not c77876207.depends(c) or c:IsImmuneToEffect(re) then return false end
	if code==23171610 and c:IsRace(RACE_MACHINE) then return c:GetAttack()>500 end
	if code==95507060 and c:IsRace(RACE_PLANT) then
		return c77876207.over(c,300*Duel.GetMatchingGroupCount(Card.IsRace,tp,LOCATION_GRAVE,0,nil,RACE_PLANT))
	end
	if code==11224934 then return c77876207.over(c,300*c:GetOverlayCount()) end
	if code==79575620 and rc==c then return c77876207.over(c,3000) end
	if code==85215458 then return c77876207.over(c,1400) end
	if code==53408006 then return c77876207.over(c,1000) end
	return false
end
-- Fixed boosts only. Do not block other modes, e.g. Blast with Chain's destruction.
c77876207.boost={[70046172]=700,[25789292]=400,[3244563]=400,[17814387]=500,
	[68540058]=300,[78211862]=1500,[98239899]=500,[97168905]=1000}
function c77876207.tglimit(e,re,tp)
	local c=e:GetHandler()
	if not re or not re:GetHandler() or not c77876207.depends(c) or c:IsImmuneToEffect(re) then return false end
	local code=re:GetHandler():GetOriginalCode()
	if code==73729209 then return c77876207.over(c,re:GetLabel()) end
	return re:IsHasType(EFFECT_TYPE_ACTIVATE) and c77876207.over(c,c77876207.boost[code])
end
function c77876207.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if not tc:IsRelateToEffect(e) or not c77876207.filter(tc) then return end
	local reset=RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END
	local direct=Effect.CreateEffect(e:GetHandler())
	direct:SetType(EFFECT_TYPE_SINGLE)
	direct:SetCode(EFFECT_DIRECT_ATTACK)
	direct:SetReset(reset)
	tc:RegisterEffect(direct)
	local ac=Effect.CreateEffect(e:GetHandler())
	ac:SetType(EFFECT_TYPE_FIELD)
	ac:SetCode(EFFECT_CANNOT_ACTIVATE)
	ac:SetRange(LOCATION_MZONE)
	ac:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	ac:SetTargetRange(1,0)
	ac:SetValue(c77876207.aclimit)
	ac:SetReset(reset)
	tc:RegisterEffect(ac)
	local tg=Effect.CreateEffect(e:GetHandler())
	tg:SetType(EFFECT_TYPE_SINGLE)
	tg:SetCode(EFFECT_CANNOT_BE_EFFECT_TARGET)
	tg:SetValue(c77876207.tglimit)
	tg:SetReset(reset)
	tc:RegisterEffect(tg)
	-- Latch the first excess, even if ATK falls again before the Damage Step ends.
	local expired=false
	local check=Effect.CreateEffect(e:GetHandler())
	check:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	check:SetRange(LOCATION_MZONE)
	check:SetCode(EVENT_ADJUST)
	check:SetReset(reset)
	check:SetOperation(function(ef)
		if tc:GetAttack()>1000 then expired=true end
		if not expired then return end
		local phase=Duel.GetCurrentPhase()
		if Duel.GetAttacker()==tc and (phase==PHASE_DAMAGE or phase==PHASE_DAMAGE_CAL) then return end
		direct:Reset()
		ac:Reset()
		tg:Reset()
		ef:Reset()
	end)
	tc:RegisterEffect(check)
end
