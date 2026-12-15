--悪魔のサイコロ
---@param c Card
function c126218.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DICE+CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c126218.target)
	e1:SetOperation(c126218.activate)
	c:RegisterEffect(e1)
end
function c126218.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsFaceup,tp,0,LOCATION_MZONE,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_DICE,nil,0,tp,1)
end
function c126218.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(Card.IsFaceup,tp,0,LOCATION_MZONE,nil)
	if g:GetCount()>0 then
		local d=Duel.TossDice(tp,1)*100
		local sc=g:GetFirst()
		local token=nil
		while sc do
			if not sc:IsImmuneToEffect(e) then
				local e1=Effect.CreateEffect(e:GetHandler())
				e1:SetType(EFFECT_TYPE_SINGLE)
				e1:SetCode(EFFECT_UPDATE_ATTACK)
				e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
				e1:SetValue(-d)
				token=aux.EP.RegisterCard(sc,e1,false,token,true) or token
				local e2=e1:Clone()
				e2:SetCode(EFFECT_UPDATE_DEFENSE)
				token=aux.EP.RegisterCard(sc,e2,false,token,true) or token
			end
			sc=g:GetNext()
		end
		if token then
			aux.EP.ScheduleGroup(e:GetHandler(),tp,token,{EFFECT_UPDATE_DEFENSE,EFFECT_UPDATE_ATTACK},{
				reset=RESET_PHASE+PHASE_END, property=0, description=1162,
				cards=function(p) return Duel.GetMatchingGroup(Card.IsFaceup,p,LOCATION_MZONE,LOCATION_MZONE,nil) end
			})
		end
	end
end
