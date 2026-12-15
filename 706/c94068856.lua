--????????????
---@param c Card
function c94068856.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c94068856.target)
	e1:SetOperation(c94068856.activate)
	c:RegisterEffect(e1)
end
function c94068856.filter(c)
	return c:IsFaceup() and c:IsSetCard(0x31)
end
function c94068856.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and c94068856.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c94068856.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c94068856.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
function c94068856.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsFacedown() or not tc:IsRelateToEffect(e) then return end
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_LEVEL)
	e1:SetValue(3)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
	local token=aux.EP.RegisterCard(tc,e1,false)
	if token and not tc:IsImmuneToEffect(e) then
		aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,token,{EFFECT_UPDATE_LEVEL},{
			reset=RESET_PHASE+PHASE_END, description=1162,
			valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
		})
	end
end
