--インフェルノクインデーモン
function c8581705.initial_effect(c)
	--maintain
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EVENT_PHASE+PHASE_STANDBY)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCountLimit(1)
	e1:SetCondition(c8581705.mtcon)
	e1:SetOperation(c8581705.mtop)
	c:RegisterEffect(e1)
	--disable and destroy
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetCategory(CATEGORY_DICE)
	e2:SetCode(EVENT_CHAIN_SOLVING)
	e2:SetRange(LOCATION_MZONE)
	e2:SetOperation(c8581705.disop)
	c:RegisterEffect(e2)
	--atkup
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(aux.Stringid(8581705,0))
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_F)
	e3:SetCode(EVENT_PHASE+PHASE_STANDBY)
	e3:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e3:SetCountLimit(1)
	e3:SetRange(LOCATION_MZONE)
	e3:SetTarget(c8581705.atktg)
	e3:SetOperation(c8581705.atkop)
	c:RegisterEffect(e3)
end
function c8581705.mtcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()==tp
end
function c8581705.mtop(e,tp,eg,ep,ev,re,r,rp)
	if Duel.CheckLPCost(tp,500) or Duel.IsPlayerAffectedByEffect(tp,94585852) then
		if not Duel.IsPlayerAffectedByEffect(tp,94585852)
			or not Duel.SelectEffectYesNo(tp,e:GetHandler(),aux.Stringid(94585852,1)) then
			Duel.PayLPCost(tp,500)
		end
	else
		Duel.Destroy(e:GetHandler(),REASON_COST)
	end
end
function c8581705.disop(e,tp,eg,ep,ev,re,r,rp)
	if ep==tp then return end
	if not re:IsHasProperty(EFFECT_FLAG_CARD_TARGET) then return false end
	local tg=Duel.GetChainInfo(ev,CHAININFO_TARGET_CARDS)
	if not tg or not tg:IsContains(e:GetHandler()) or not Duel.IsChainDisablable(ev) then return false end
	local rc=re:GetHandler()
	local dc=Duel.TossDice(tp,1)
	if dc~=2 and dc~=5 then return end
	if Duel.NegateEffect(ev,true) and rc:IsRelateToEffect(re) then
		Duel.Destroy(rc,REASON_EFFECT)
	end
end
function c8581705.filter(c)
	return c:IsFaceup() and c:IsSetCard(0x45)
end
function c8581705.atktg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and c8581705.filter(chkc) end
	if chk==0 then return true end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c8581705.filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
end
function c8581705.atkop(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc and tc:IsFaceup() and tc:IsRelateToEffect(e) then
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetValue(1000)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		if not tc:RegisterEffect(e1) then return end
		e1:SetLabel(e1:GetFieldID())
		c8581705.epregister(e,tp,tc,e1:GetLabel())
	end
end

-- 1103: these effects expire inside the End Phase, not at turn cleanup.
function c8581705.epregister(e,tp,tc,fid)
	local re=Effect.CreateEffect(e:GetHandler())
	re:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	re:SetCode(EVENT_PHASE+PHASE_END)
	re:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	re:SetReset(RESET_PHASE+PHASE_END)
	re:SetCountLimit(1)
	re:SetLabel(fid)
	re:SetLabelObject(tc)
	re:SetCondition(c8581705.epcon)
	re:SetOperation(c8581705.epop)
	Duel.RegisterEffect(re,tp)
end
function c8581705.epeffects(e)
	local tc=e:GetLabelObject()
	local t={}
	if not tc or not ((tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup())) then return t end
	for _,code in ipairs({EFFECT_UPDATE_ATTACK}) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if te:GetOwner()==e:GetOwner() and te:GetLabel()==e:GetLabel() then t[#t+1]=te end
		end
	end
	return t
end
function c8581705.epcon(e,tp,eg,ep,ev,re,r,rp)
	return #c8581705.epeffects(e)>0
end
function c8581705.epop(e,tp,eg,ep,ev,re,r,rp)
	local t=c8581705.epeffects(e)
	if #t==0 then return end
	for _,te in ipairs(t) do te:Reset() end
	Duel.HintSelection(Group.FromCards(e:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,1162)
end
