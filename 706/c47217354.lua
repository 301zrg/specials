--魔轟神レイヴン
---@param c Card
function c47217354.initial_effect(c)
	--lv atk up
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(47217354,0))
	e1:SetCategory(CATEGORY_HANDES_SELF+CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetCountLimit(1)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTarget(c47217354.tg)
	e1:SetOperation(c47217354.op)
	c:RegisterEffect(e1)
end
function c47217354.tg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetFieldGroupCount(tp,LOCATION_HAND,0)>0 end
	Duel.SetOperationInfo(0,CATEGORY_HANDES_SELF,nil,0,tp,1)
end
function c47217354.op(e,tp,eg,ep,ev,re,r,rp)
	local token=nil
	local c=e:GetHandler()
	local ct=Duel.DiscardHand(tp,aux.TRUE,1,60,REASON_EFFECT+REASON_DISCARD)
	if ct>0 and c:IsFaceup() and c:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_DISABLE+RESET_PHASE+PHASE_END)
		e1:SetValue(ct*400)
		token=aux.EP.RegisterCard(c,e1,false,token,true) or token
		local e2=Effect.CreateEffect(c)
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_UPDATE_LEVEL)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_DISABLE+RESET_PHASE+PHASE_END)
		e2:SetValue(ct)
		token=aux.EP.RegisterCard(c,e2,false,token,true) or token
		if token and not c:IsImmuneToEffect(e) then
			aux.EP.ScheduleSingle(e:GetHandler(),tp,c,token,{EFFECT_UPDATE_LEVEL,EFFECT_UPDATE_ATTACK},{
				reset=RESET_PHASE+PHASE_END, description=1162,
				valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
			})
		end
	end
end
