--能力調整
---@param c Card
function c74741494.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c74741494.target)
	e1:SetOperation(c74741494.activate)
	c:RegisterEffect(e1)
end
function c74741494.filter(c)
	return c:IsFaceup() and c:IsLevelAbove(2)
end
function c74741494.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(c74741494.filter,tp,LOCATION_MZONE,0,1,nil) end
end
function c74741494.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(c74741494.filter,tp,LOCATION_MZONE,0,nil)
	local token=nil
	local tc=g:GetFirst()
	while tc do
		if not tc:IsImmuneToEffect(e) then
			local e1=Effect.CreateEffect(e:GetHandler())
			e1:SetType(EFFECT_TYPE_SINGLE)
			e1:SetCode(EFFECT_UPDATE_LEVEL)
			e1:SetValue(-1)
			e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
			token=aux.EP.RegisterCard(tc,e1,false,token,true) or token
		end
		tc=g:GetNext()
	end
	if token then
		aux.EP.ScheduleGroup(e:GetHandler(),tp,token,{EFFECT_UPDATE_LEVEL},{
			reset=RESET_PHASE+PHASE_END, property=0, description=1162,
			cards=function(p) return Duel.GetMatchingGroup(Card.IsFaceup,p,LOCATION_MZONE,LOCATION_MZONE,nil) end
		})
	end
end
