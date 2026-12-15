--???????????
---@param c Card
function c27243130.initial_effect(c)
	local elast = nil
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET+EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c27243130.target)
	e1:SetOperation(c27243130.activate)
	e1:SetLabelObject(elast)
	elast=e1
	c:RegisterEffect(e1)
end
function c27243130.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsFaceup() end
	if chk==0 then return Duel.IsExistingTarget(Card.IsFaceup,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,Card.IsFaceup,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
end
function c27243130.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local tc=Duel.GetFirstTarget()
	if tc:IsRelateToEffect(e) and tc:IsFaceup() then
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_ATTACK)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e1:SetValue(-800)
		local token=aux.EP.RegisterCard(tc,e1,false)
		local e2=Effect.CreateEffect(c)
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
		e2:SetRange(LOCATION_MZONE)
		e2:SetCode(EFFECT_IMMUNE_EFFECT)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
		e2:SetValue(c27243130.efilter)
		local immuneToken=aux.EP.RegisterCard(tc,e2,false,token,true)
		token=token or immuneToken
		-- The immunity itself can be temporarily hidden by another immunity.
		-- A private single marker has the same owner, handler and reset mask,
		-- so the exact immunity handle is only touched while its marker lives.
		local markerCode=EFFECT_FLAG_EFFECT+27243130
		local guarded=false
		if immuneToken then
			local marker=Effect.CreateEffect(c)
			marker:SetType(EFFECT_TYPE_SINGLE)
			marker:SetCode(markerCode)
			marker:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
			marker:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
			guarded=aux.EP.RegisterCard(tc,marker,true,token,true)~=nil
		end
		if token and not tc:IsImmuneToEffect(e) then
			local function markers(h)
				return aux.EP.CardEffects(h,h:GetLabelObject(),{markerCode},function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end)
			end
			local function attacks(h)
				return aux.EP.CardEffects(h,h:GetLabelObject(),{EFFECT_UPDATE_ATTACK},function(c) return c:IsLocation(LOCATION_MZONE) and c:IsFaceup() end)
			end
			local hook=aux.EP.NewPhase(c,{
				reset=RESET_PHASE+PHASE_END, description=0, labels={token}, card=tc,
				condition=function(h) return (guarded and #markers(h)>0) or #attacks(h)>0 end,
				operation=function(h,p)
					local ms=markers(h)
					local n=0
					if guarded and #ms>0 then
						e2:Reset()
						aux.EP.ResetEffects(ms)
						n=1
					end
					n=n+aux.EP.ResetEffects(attacks(h))
					if n>0 then aux.EP.Hint(h,p) end
				end
			})
			hook:SetOwnerPlayer(tp)
			aux.EP.RegisterPhase(hook,tp)
		end
	end
end
function c27243130.efilter(e,te)
	return te:IsActiveType(TYPE_SPELL+TYPE_TRAP) and te:GetOwner()~=e:GetOwner()
end
