--シンクロ・バリアー
function c21879581.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCost(c21879581.cost)
	e1:SetOperation(c21879581.activate)
	c:RegisterEffect(e1)
end
function c21879581.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckReleaseGroup(tp,Card.IsType,1,nil,TYPE_SYNCHRO) end
	local g=Duel.SelectReleaseGroup(tp,Card.IsType,1,1,nil,TYPE_SYNCHRO)
	Duel.Release(g,REASON_COST)
end
function c21879581.activate(e,tp,eg,ep,ev,re,r,rp)
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_CHANGE_DAMAGE)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetTargetRange(1,0)
	e1:SetValue(0)
	e1:SetReset(RESET_PHASE+PHASE_END,2)
	Duel.RegisterEffect(e1,tp)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_NO_EFFECT_DAMAGE)
	e2:SetReset(RESET_PHASE+PHASE_END,2)
	Duel.RegisterEffect(e2,tp)
	c21879581.epregister(e,tp,e1,e2,2)
end

function c21879581.epregister(e,tp,e1,e2,ct)
	-- These field-only effects and this hook have identical phase expiry;
	-- no independent removal path. Keep the handles within this invocation.
	local hook=aux.EP.NewPhase(e:GetHandler(),{
		reset=RESET_PHASE+PHASE_END, description=1162, count=ct, labels={Duel.GetTurnCount()+ct-1},
		condition=c21879581.epcon,
		operation=function(h,p)
			aux.EP.ResetEffects({e2,e1})
			aux.EP.Hint(h,p)
		end
	})
	aux.EP.RegisterPhase(hook,tp)
end
function c21879581.epcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnCount()>=e:GetLabel()
end
