--あまのじゃくの呪い
function c77622396.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetOperation(c77622396.activate)
	c:RegisterEffect(e1)
end
function c77622396.activate(e,tp,eg,ep,ev,re,r,rp)
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_REVERSE_UPDATE)
	e1:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetReset(RESET_PHASE+PHASE_END)
	e1:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	Duel.RegisterEffect(e1,tp)
	c77622396.epregister(e,tp,e1,1)
end

function c77622396.epregister(e,tp,e1,ct)
	-- These field-only effects and this hook have identical phase expiry;
	-- no independent removal path. Keep the handles within this invocation.
	local hook=aux.EP.NewPhase(e:GetHandler(),{
		reset=RESET_PHASE+PHASE_END, description=1162, count=ct, labels={Duel.GetTurnCount()+ct-1},
		condition=c77622396.epcon,
		operation=function(h,p)
			aux.EP.ResetEffects({e1})
			aux.EP.Hint(h,p)
		end
	})
	aux.EP.RegisterPhase(hook,tp)
end
function c77622396.epcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnCount()>=e:GetLabel()
end
