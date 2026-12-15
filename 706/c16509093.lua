--王族親衛隊
function c16509093.initial_effect(c)
	--turn set
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(16509093,0))
	e1:SetCategory(CATEGORY_POSITION+CATEGORY_MSET)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTarget(c16509093.target)
	e1:SetOperation(c16509093.operation)
	c:RegisterEffect(e1)
	--adup
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(16509093,1))
	e2:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_F)
	e2:SetCode(EVENT_FLIP)
	e2:SetOperation(c16509093.adop)
	c:RegisterEffect(e2)
end
function c16509093.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsCanTurnSet() and c:GetFlagEffect(16509093)==0 end
	c:RegisterFlagEffect(16509093,RESET_EVENT+RESETS_STANDARD-RESET_TURN_SET+RESET_PHASE+PHASE_END,0,1)
	Duel.SetOperationInfo(0,CATEGORY_POSITION,c,1,0,0)
end
function c16509093.operation(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) and c:IsFaceup() then
		Duel.ChangePosition(c,POS_FACEDOWN_DEFENSE)
	end
end
function c16509093.adop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) and c:IsFaceup() then
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetValue(300)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_DISABLE+RESET_PHASE+PHASE_END)
		local token=aux.EP.RegisterCard(c,e1,false)
		if not token then return end
		local e2=e1:Clone()
		e2:SetCode(EFFECT_UPDATE_DEFENSE)
		aux.EP.RegisterCard(c,e2,false,token)
		c16509093.epregister(e,tp,c,token)
	end
end

-- 1103: these effects expire inside the End Phase, not at turn cleanup.
function c16509093.epregister(e,tp,tc,fid)
	aux.EP.ScheduleSingle(e:GetHandler(),tp,tc,fid,{EFFECT_UPDATE_ATTACK,EFFECT_UPDATE_DEFENSE},{
		reset=RESET_PHASE+PHASE_END, description=1162, valid=function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end
	})
end
