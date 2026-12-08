--エレキタリス
---@param c Card
function c23274061.initial_effect(c)
	--Extra attack
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_EXTRA_ATTACK)
	e1:SetValue(1)
	c:RegisterEffect(e1)
	--Disable
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(23274061,0))
	e2:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_F)
	e2:SetCode(EVENT_BATTLED)
	e2:SetCondition(c23274061.condition)
	e2:SetOperation(c23274061.operation)
	c:RegisterEffect(e2)
	--临时无效伤判阶段与自身战斗怪兽的反转效果 currently negate flip effects of battle target in PHASE_DAMAGE
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_CHAIN_SOLVING)
	e3:SetRange(LOCATION_MZONE)
	e3:SetCondition(c23274061.actcon)
	e3:SetOperation(c23274061.disable)
	c:RegisterEffect(e3)
end
function c23274061.condition(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local a=Duel.GetAttacker()
	if a==c then a=Duel.GetAttackTarget() end
	e:SetLabelObject(a)
	return a and a:IsType(TYPE_EFFECT) and a:IsRelateToBattle()
end
function c23274061.operation(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if tc:IsFacedown() or not tc:IsRelateToBattle() then return end
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetReset(RESET_EVENT+0x57a0000)
	tc:RegisterEffect(e1)
	local e2=Effect.CreateEffect(e:GetHandler())
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	e2:SetReset(RESET_EVENT+0x57a0000)
	tc:RegisterEffect(e2)
end
-- Do not bypass an applicable Light/Dark Mirror with the delayed FLIP workaround.
function c23274061.mirrorfilter(mc,c)
	if not (mc:IsFaceup() and mc:IsStatus(STATUS_EFFECT_ENABLED)
		and not mc:IsDisabled() and not mc:IsHasEffect(EFFECT_FORBIDDEN)) then return false end
	if not ((mc:IsCode(53341729) and c:IsAttribute(ATTRIBUTE_LIGHT))
		or (mc:IsCode(99735427) and c:IsAttribute(ATTRIBUTE_DARK))) then return false end
	local me=mc:GetActivateEffect()
	return me and not c:IsImmuneToEffect(me)
end
function c23274061.disable(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local bc=c:GetBattleTarget()
	if bc and re:GetHandler()==bc and re:GetCode()==EVENT_FLIP and tp~=rp then
		if Duel.IsExistingMatchingCard(c23274061.mirrorfilter,tp,LOCATION_SZONE,LOCATION_SZONE,1,nil,c) then return end
		Duel.NegateEffect(ev)
	end
end
function c23274061.actcon(e)
	return (Duel.GetAttacker()==e:GetHandler() or Duel.GetAttackTarget()==e:GetHandler())
		and Duel.GetCurrentPhase()==PHASE_DAMAGE
end
