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
	local re=Effect.CreateEffect(c)
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END)
	re:SetCountLimit(1)
	re:SetLabel(fid)
	re:SetLabelObject(e2)
	re:SetOperation(c23265313.epop)
	Duel.RegisterEffect(re,tp)
end
function c23265313.apply(c,tc,fid)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_LEVEL)
	e1:SetValue(-2)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD+RESET_PHASE+PHASE_END)
	e1:SetLabel(fid)
	tc:RegisterEffect(e1)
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
	local t={}
	for tc in aux.Next(g) do
		for _,te in ipairs({tc:IsHasEffect(EFFECT_UPDATE_LEVEL)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	-- Stop affecting future draws in the same EP too, even if no monster remains.
	e:GetLabelObject():Reset()
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
