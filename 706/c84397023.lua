--レベル変換実験室
---@param c Card
function c84397023.initial_effect(c)
	--activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DICE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c84397023.tg)
	e1:SetOperation(c84397023.op)
	c:RegisterEffect(e1)
end
function c84397023.tg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsType,tp,LOCATION_HAND,0,1,nil,TYPE_MONSTER) end
end
function c84397023.op(e,tp,eg,ep,ev,re,r,rp)

	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_CONFIRM)
	local g=Duel.SelectMatchingCard(tp,Card.IsType,tp,LOCATION_HAND,0,1,1,nil,TYPE_MONSTER)
	if g:GetCount()>0 then
		Duel.ConfirmCards(1-tp,g)
		local ct=Duel.TossDice(tp,1)
		if ct==1 then Duel.SendtoGrave(g,REASON_EFFECT)
		elseif ct>=2 and ct<=6 then
			local e1=Effect.CreateEffect(e:GetHandler())
			e1:SetType(EFFECT_TYPE_SINGLE)
			e1:SetCode(EFFECT_CHANGE_LEVEL)
			e1:SetValue(ct)
			e1:SetReset(RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD+RESET_PHASE+PHASE_END)

			local tc=g:GetFirst()
			tc:RegisterEffect(e1)
			e1:SetLabel(e1:GetFieldID())
			-- g:GetFirst():RegisterEffect(e1)
			Duel.ShuffleHand(tp)
			if not tc:IsImmuneToEffect(e) then
				local e_reset=Effect.CreateEffect(e:GetHandler())
				e_reset:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
				e_reset:SetCode(EVENT_PHASE+PHASE_END)
				e_reset:SetReset(RESET_PHASE+PHASE_END)
				e_reset:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
				e_reset:SetCountLimit(1)
				e_reset:SetLabel(e1:GetLabel())
				e_reset:SetLabelObject(tc)
				e_reset:SetCondition(c84397023.rstcon)
				e_reset:SetOperation(c84397023.rstop)
				Duel.RegisterEffect(e_reset,tp)
			end
		end
	else
		aux.Proof.ConfirmHandActionPred(tp,1-tp,nil,function(m) return (m.tp&TYPE_MONSTER)~=0 end)
	end
end

function c84397023.rstcon(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if not tc or not (tc:IsLocation(LOCATION_HAND) or (tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup())) then return false end
	return #c84397023.reseteffects(e,tc)>0
end
function c84397023.reseteffects(e,tc)
	local t={}
	for _,code in ipairs({EFFECT_CHANGE_LEVEL}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then
				t[#t+1]=te
			end
		end
	end
	return t
end
function c84397023.rstop(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	local t=c84397023.reseteffects(e,tc)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
