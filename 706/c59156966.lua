--????????????
---@param c Card
function c59156966.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_ATKCHANGE+CATEGORY_DEFCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET+EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c59156966.target)
	e1:SetOperation(c59156966.activate)
	c:RegisterEffect(e1)
end
function c59156966.filter(c)
	return c:IsFaceup() and c:IsSetCard(0x11)
end
function c59156966.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and c59156966.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c59156966.filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c59156966.filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
end
function c59156966.activate(e,tp,eg,ep,ev,re,r,rp)
	local token=nil
	local tc=Duel.GetFirstTarget()
	if tc:IsRelateToEffect(e) and tc:IsFaceup() then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e1:SetValue(500)
		token=aux.EP.RegisterCard(tc,e1,false,token,true) or token
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_UPDATE_DEFENSE)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e2:SetValue(1500)
		token=aux.EP.RegisterCard(tc,e2,false,token,true) or token
		if token and not tc:IsImmuneToEffect(e) then
			aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,token,{EFFECT_UPDATE_DEFENSE,EFFECT_UPDATE_ATTACK},{
				reset=RESET_PHASE+PHASE_END, description=1162,
				valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
			})
		end
	end
end
