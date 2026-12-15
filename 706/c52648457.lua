--ゴーゴンの眼
function c52648457.initial_effect(c)
	--activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetOperation(c52648457.activate)
	c:RegisterEffect(e1)
end
function c52648457.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	--disable
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	e1:SetTarget(c52648457.distg)
	e1:SetReset(RESET_PHASE+PHASE_END)
	Duel.RegisterEffect(e1,tp)
	c52648457.epregister(e,tp,e1)
end
function c52648457.distg(e,c)
	return c:IsDefensePos()
end

function c52648457.epregister(e,tp,e1)
	-- These field-only effects and this hook have identical phase expiry;
	-- no independent removal path. Keep the handles within this invocation.
	local hook=aux.EP.NewPhase(e:GetHandler(),{
		reset=RESET_PHASE+PHASE_END, description=1162,
		operation=function(h,p)
			aux.EP.ResetEffects({e1})
			aux.EP.Hint(h,p)
		end
	})
	aux.EP.RegisterPhase(hook,tp)
end
