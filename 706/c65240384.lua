--ビッグ・シールド・ガードナー
function c65240384.initial_effect(c)
	--to attack
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_DAMAGE_STEP_END)
	e1:SetOperation(c65240384.posop)
	c:RegisterEffect(e1)
	if not c65240384.global_check then
		c65240384.global_check=true
		local e2=Effect.GlobalEffect()
		e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		e2:SetCode(EVENT_CHAIN_ACTIVATING)
		e2:SetOperation(c65240384.negop)
		Duel.RegisterEffect(e2,0)
	end
end
function c65240384.posop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c==Duel.GetAttackTarget() and c:IsDefensePos() and c:IsRelateToBattle() then
		Duel.ChangePosition(c,POS_FACEUP_ATTACK)
	end
end
function c65240384.negop(e,tp,eg,ep,ev,re,r,rp)
	if not re:IsActiveType(TYPE_SPELL) or not re:IsHasType(EFFECT_TYPE_ACTIVATE)
		or not re:IsHasProperty(EFFECT_FLAG_CARD_TARGET) then return end
	local tg=Duel.GetChainInfo(ev,CHAININFO_TARGET_CARDS)
	if not tg or tg:GetCount()~=1 then return end
	local tc=tg:GetFirst()
	if tc:IsCode(65240384) and tc:IsLocation(LOCATION_MZONE) and tc:IsFacedown()
		and tc:IsRelateToEffect(re) and Duel.NegateActivation(ev) then
		Duel.ChangePosition(tc,POS_FACEUP_DEFENSE)
	end
end
