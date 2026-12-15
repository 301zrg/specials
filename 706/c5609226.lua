--チューナーズ・バリア
function c5609226.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c5609226.target)
	e1:SetOperation(c5609226.activate)
	c:RegisterEffect(e1)
end
function c5609226.filter(c)
	return c:IsFaceup() and c:IsType(TYPE_TUNER)
end
function c5609226.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and c5609226.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c5609226.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c5609226.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
function c5609226.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
		e1:SetValue(1)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		local token=aux.EP.RegisterCard(tc,e1,false)
		if not token then return end
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
		e2:SetValue(1)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		aux.EP.RegisterCard(tc,e2,false,token)
		c5609226.epregister(e,tp,tc,token)
	end
end

function c5609226.epregister(e,tp,tc,fid)
	aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,fid,{EFFECT_INDESTRUCTABLE_BATTLE,EFFECT_INDESTRUCTABLE_EFFECT},{
		reset=RESET_PHASE+PHASE_END, description=1162, valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end,
		count=2, labels={fid,Duel.GetTurnCount()+1},
		due=function(h) local _,turn=h:GetLabel() return Duel.GetTurnCount()>=turn end
	})
end
