--ウェポンチェンジ
function c10035717.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	c:RegisterEffect(e1)
	--
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(10035717,0))
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e2:SetCode(EVENT_PHASE+PHASE_STANDBY)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetRange(LOCATION_SZONE)
	e2:SetCountLimit(1)
	e2:SetCondition(c10035717.adcon)
	e2:SetCost(c10035717.adcost)
	e2:SetTarget(c10035717.adtg)
	e2:SetOperation(c10035717.adop)
	c:RegisterEffect(e2)
end
function c10035717.adcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()==tp
end
function c10035717.adcost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckLPCost(tp,700) end
	Duel.PayLPCost(tp,700)
end
function c10035717.filter(c)
	return c:IsFaceup() and c:IsRace(RACE_MACHINE+RACE_WARRIOR) and c:IsDefenseAbove(0)
end
function c10035717.adtg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(tp) and chkc:IsLocation(LOCATION_MZONE) and c10035717.filter(chkc) end
	if chk==0 then return Duel.IsExistingTarget(c10035717.filter,tp,LOCATION_MZONE,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,c10035717.filter,tp,LOCATION_MZONE,0,1,1,nil)
end
function c10035717.adop(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) then return end
	local tc=Duel.GetFirstTarget()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) and tc:IsRace(RACE_MACHINE+RACE_WARRIOR) then
		local atk=tc:GetAttack()
		local def=tc:GetDefense()
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_SET_ATTACK_FINAL)
		e1:SetValue(def)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		local token=aux.EP.RegisterCard(tc,e1,false)
		if not token then return end
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_SET_DEFENSE_FINAL)
		e2:SetValue(atk)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END,2)
		aux.EP.RegisterCard(tc,e2,false,token)
		c10035717.epregister(e,tp,tc,token)
		c10035717.leaveregister(e,tp,tc,token)
	end
end

local function epvalid(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
local epcodes={EFFECT_SET_ATTACK_FINAL,EFFECT_SET_DEFENSE_FINAL}
function c10035717.epregister(e,tp,tc,fid)
	aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,fid,epcodes,{
		reset=RESET_PHASE+PHASE_END, count=2, description=1162,
		labels={fid,Duel.GetTurnCount()+1}, valid=epvalid,
		due=function(h) local _,turn=h:GetLabel() return Duel.GetTurnCount()>=turn end
	})
end

function c10035717.leaveregister(e,tp,tc,fid)
	local le=Effect.CreateEffect(e:GetHandler())
	le:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	le:SetCode(EVENT_LEAVE_FIELD)
	le:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	le:SetReset(RESET_PHASE+PHASE_END,2)
	le:SetLabel(fid)
	le:SetLabelObject(tc)
	le:SetCondition(c10035717.leavecon)
	le:SetOperation(c10035717.leaveop)
	Duel.RegisterEffect(le,tp)
end
function c10035717.leavecon(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsContains(e:GetHandler())
end
function c10035717.leaveop(e,tp,eg,ep,ev,re,r,rp)
	aux.EP.ResetEffects(aux.EP.CardEffects(e,e:GetLabelObject(),epcodes,epvalid))
	e:Reset()
end
