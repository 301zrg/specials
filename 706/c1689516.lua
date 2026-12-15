--百獣大行進
function c1689516.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c1689516.target)
	e1:SetOperation(c1689516.activate)
	c:RegisterEffect(e1)
end
function c1689516.filter(c)
	return c:IsFaceup() and c:IsRace(RACE_BEAST)
end
function c1689516.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(c1689516.filter,tp,LOCATION_MZONE,0,1,nil) end
end
function c1689516.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(c1689516.filter,tp,LOCATION_MZONE,0,nil)
	local atk=g:GetCount()*200
	local c=e:GetHandler()
	if g:GetCount()>0 then
		local fid=c1689516.epregister(e,tp)
		local tc=g:GetFirst()
		while tc do
			local e1=Effect.CreateEffect(c)
			e1:SetType(EFFECT_TYPE_SINGLE)
			e1:SetCode(EFFECT_UPDATE_ATTACK)
			e1:SetValue(atk)
			e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
			e1:SetLabel(fid)
			tc:RegisterEffect(e1)
			tc=g:GetNext()
		end
	end
end

function c1689516.epregister(e,tp)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END)
	re:SetCountLimit(1)
	re:SetCondition(c1689516.epcon)
	re:SetOperation(c1689516.epop)
	Duel.RegisterEffect(re,tp)
	re:SetLabel(re:GetFieldID())
	return re:GetLabel()
end
function c1689516.epeffects(e,tp)
	local t={}
	local g=Duel.GetMatchingGroup(Card.IsFaceup,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	for tc in aux.Next(g) do
		for _,code in ipairs({EFFECT_UPDATE_ATTACK}) do
			for _,te in ipairs({tc:IsHasEffect(code)}) do
				if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
			end
		end
	end
	return t
end
function c1689516.epcon(e,tp,eg,ep,ev,re,r,rp)
	return #c1689516.epeffects(e,tp)>0
end
function c1689516.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c1689516.epeffects(e,tp)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
