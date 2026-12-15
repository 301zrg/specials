--ソニックジャマー
function c84550200.initial_effect(c)
	--flip
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(84550200,0))
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_FLIP)
	e1:SetOperation(c84550200.operation)
	c:RegisterEffect(e1)
end
function c84550200.operation(e,tp,eg,ep,ev,re,r,rp)
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetCode(EFFECT_CANNOT_ACTIVATE)
	e1:SetTargetRange(0,1)
	e1:SetValue(c84550200.aclimit)
	e1:SetReset(RESET_PHASE+PHASE_END,2)
	Duel.RegisterEffect(e1,tp)
	c84550200.epregister(e,tp,e1,2)
end
function c84550200.aclimit(e,re,tp)
	return re:IsHasType(EFFECT_TYPE_ACTIVATE) and re:IsActiveType(TYPE_SPELL)
end

function c84550200.epregister(e,tp,e1,ct)
	-- These field-only effects and this hook have identical phase expiry;
	-- no independent removal path. Keep the handles within this invocation.
	local hook=aux.EP.NewPhase(e:GetHandler(),{
		reset=RESET_PHASE+PHASE_END, description=1162, count=ct, labels={Duel.GetTurnCount()+ct-1},
		condition=c84550200.epcon,
		operation=function(h,p)
			aux.EP.ResetEffects({e1})
			aux.EP.Hint(h,p)
		end
	})
	aux.EP.RegisterPhase(hook,tp)
end
function c84550200.epcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnCount()>=e:GetLabel()
end
