--強引な安全協定
function c97806240.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCost(c97806240.cost)
	e1:SetOperation(c97806240.activate)
	c:RegisterEffect(e1)
end
function c97806240.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsDiscardable,tp,LOCATION_HAND,0,1,e:GetHandler()) end
	Duel.DiscardHand(tp,Card.IsDiscardable,1,1,REASON_COST+REASON_DISCARD)
end
function c97806240.activate(e,tp,eg,ep,ev,re,r,rp)
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetCode(EFFECT_CANNOT_ACTIVATE)
	e1:SetTargetRange(1,1)
	e1:SetValue(c97806240.aclimit)
	e1:SetReset(RESET_PHASE+PHASE_END)
	Duel.RegisterEffect(e1,tp)
	local token=e1:GetFieldID()
	e1:SetLabel(token)
	local hook=aux.EP.NewPhase(e:GetHandler(),{
		reset=RESET_PHASE+PHASE_END, description=1162, labels={token},
		condition=function(h) return #aux.EP.PlayerEffects(h,{0,1},{EFFECT_CANNOT_ACTIVATE})>0 end,
		operation=function(h,p)
			if aux.EP.ResetEffects(aux.EP.PlayerEffects(h,{0,1},{EFFECT_CANNOT_ACTIVATE}))>0 then
				aux.EP.Hint(h,p)
			end
		end
	})
	aux.EP.RegisterPhase(hook,tp)
end
function c97806240.aclimit(e,re,tp)
	return re:IsHasType(EFFECT_TYPE_ACTIVATE) and re:IsActiveType(TYPE_TRAP)
end
