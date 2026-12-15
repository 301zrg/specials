--コストダウン
function c23265313.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCost(c23265313.cost)
	e1:SetOperation(c23265313.activate)
	c:RegisterEffect(e1)
end
function c23265313.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsDiscardable,tp,LOCATION_HAND,0,1,e:GetHandler()) end
	Duel.DiscardHand(tp,Card.IsDiscardable,1,1,REASON_COST+REASON_DISCARD)
end
function c23265313.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetCode(EVENT_TO_HAND)
	e2:SetReset(RESET_PHASE+PHASE_END)
	e2:SetOperation(c23265313.hlvop)
	Duel.RegisterEffect(e2,tp)
	local fid=e2:GetFieldID()
	e2:SetLabel(fid)
	local hg=Duel.GetFieldGroup(tp,LOCATION_HAND,0):Filter(Card.IsLevelAbove,nil,1)
	for tc in aux.Next(hg) do c23265313.apply(c,tc,fid) end
	-- The two field-only listeners share the same natural expiry and have
	-- no independent removal path. Keep the event-listener handle local here.
	local re=aux.EP.NewPhase(c,{
		reset=RESET_PHASE+PHASE_END, description=1162, labels={fid},
		operation=c23265313.epop
	})
	re:SetLabelObject(e2)
	aux.EP.RegisterPhase(re,tp)
end
function c23265313.apply(c,tc,fid)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_LEVEL)
	e1:SetValue(-2)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD+RESET_PHASE+PHASE_END)
	aux.EP.RegisterCard(tc,e1,false,fid,true)
end
function c23265313.hlvfilter(c,tp)
	return c:IsLevelAbove(1) and c:IsControler(tp)
end
function c23265313.hlvop(e,tp,eg,ep,ev,re,r,rp)
	local hg=eg:Filter(c23265313.hlvfilter,nil,tp)
	for tc in aux.Next(hg) do c23265313.apply(e:GetHandler(),tc,e:GetLabel()) end
end
function c23265313.epop(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetFieldGroup(tp,LOCATION_HAND+LOCATION_MZONE,LOCATION_HAND+LOCATION_MZONE)
	local t=aux.EP.GroupEffects(e,g,{EFFECT_UPDATE_LEVEL})
	-- Stop affecting future draws in the same EP too, even if no monster remains.
	e:GetLabelObject():Reset()
	aux.EP.ResetEffects(t)
	aux.EP.Hint(e,tp)
end
