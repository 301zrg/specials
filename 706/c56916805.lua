--??????????????
---@param c Card
function c56916805.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET+EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c56916805.target)
	e1:SetOperation(c56916805.activate)
	c:RegisterEffect(e1)
end
function c56916805.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsFaceup() end
	if chk==0 then return Duel.IsExistingTarget(Card.IsFaceup,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,Card.IsFaceup,tp,LOCATION_MZONE,0,1,1,nil)
end
function c56916805.activate(e,tp,eg,ep,ev,re,r,rp)
	local token=nil
	local tc=Duel.GetFirstTarget()
	local val=Duel.GetFieldGroupCount(1-tp,LOCATION_HAND,0)*200
	if val~=0 and tc:IsRelateToEffect(e) and tc:IsFaceup() then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e1:SetValue(val)
		token=aux.EP.RegisterCard(tc,e1,false,token,true) or token
		local e2=e1:Clone()
		e2:SetCode(EFFECT_UPDATE_DEFENSE)
		token=aux.EP.RegisterCard(tc,e2,false,token,true) or token
		if token and not tc:IsImmuneToEffect(e) then
			aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,token,{EFFECT_UPDATE_DEFENSE,EFFECT_UPDATE_ATTACK},{
				reset=RESET_PHASE+PHASE_END, description=1162,
				valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
			})
		end
	end
end
