--収縮
---@param c Card
function c55713623.initial_effect(c)
	local elast = nil
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_ATKCHANGE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetHintTiming(TIMING_DAMAGE_STEP)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET+EFFECT_FLAG_DAMAGE_STEP)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCondition(aux.dscon)
	e1:SetTarget(c55713623.target)
	e1:SetOperation(c55713623.activate)
	e1:SetLabelObject(elast)
	elast=e1
	c:RegisterEffect(e1)
end
function c55713623.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsFaceup() end
	if chk==0 then return Duel.IsExistingTarget(Card.IsFaceup,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
	Duel.SelectTarget(tp,Card.IsFaceup,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil)
end
-- 召唤时定值、复制及攻守交换另有处理，不能按普通倍攻或减攻永久清除。
c55713623.keepFinal={
	[7845138]=true,[26376390]=true,[38522377]=true,[52512994]=true,[82670878]=true,
	[75198893]=true,[90440725]=true,[10035717]=true,[36407615]=true,[79161790]=true
}
function c55713623.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if not tc or not tc:IsRelateToEffect(e) or tc:IsFacedown() or tc:IsImmuneToEffect(e) then return end
	-- 先确定已有装备的生效次序，再把本次改攻挂到目标自身。
	tc:GetAttack()
	local e1=Effect.CreateEffect(e:GetHandler())
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SET_ATTACK)
	e1:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetCondition(aux.TRUE)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTarget(function(ef,c) return c==tc and c:IsFaceup() end)

	-- 记住已有增攻的效果对象，原卡的结束阶段处理仍然指向它们。
	local kept={}
	for _,eff in ipairs({tc:IsHasEffect(EFFECT_UPDATE_ATTACK)}) do
		local o=eff:GetOwner()
		if (o==tc or (o and o:GetOriginalCode()==75498415)) and eff:IsHasType(EFFECT_TYPE_SINGLE)
			and not eff:IsHasProperty(EFFECT_FLAG_SINGLE_RANGE) then
			kept[eff]=true
		end
	end
	e1:SetValue(function(ef,c)
		local val=math.ceil(c:GetBaseAttack()/2)
		-- 纳祭之魔保留装备值，邪龙阿难陀按特殊召唤时的数值减半。
		for _,candidate in ipairs({c:IsHasEffect(EFFECT_SET_ATTACK)}) do
			if candidate:GetOwner()==c and candidate:IsHasType(EFFECT_TYPE_SINGLE) then
				if c:GetOriginalCode()==64631466 then val=candidate:GetValue()(candidate,c) end
				if c:GetOriginalCode()==8400623 then val=math.ceil(candidate:GetValue()/2) end
			end
		end
		for _,eff in ipairs({c:IsHasEffect(EFFECT_UPDATE_ATTACK)}) do
			if kept[eff] then
				local v=eff:GetValue()
				if type(v)=="function" then v=v(eff,c) end
				val=val+(c:IsHasEffect(EFFECT_REVERSE_UPDATE) and -v or v)
			end
		end
		return val
	end)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
	tc:RegisterEffect(e1)
	tc:GetAttack()

	-- 清理两种加泽特的锁定攻击。
	for _,eff in ipairs({tc:IsHasEffect(EFFECT_SET_ATTACK)}) do
		if eff:GetOwner()==tc and (tc:GetOriginalCode()==47942531 or tc:GetOriginalCode()==8794435)
			and eff:IsHasType(EFFECT_TYPE_SINGLE) and not eff:IsHasProperty(EFFECT_FLAG_SINGLE_RANGE) then
			eff:Reset()
		end
	end
	for _,eff in ipairs({tc:IsHasEffect(EFFECT_SET_ATTACK_FINAL)}) do
		local owner=eff:GetOwner()
		if owner and not c55713623.keepFinal[owner:GetOriginalCode()]
			and eff:IsHasType(EFFECT_TYPE_SINGLE) and not eff:IsHasProperty(EFFECT_FLAG_SINGLE_RANGE) then
			-- 只取消先前的一次性设攻，保留守备及限制解除等独立的结束阶段处理。
			eff:Reset()
		end
	end

	local e_reset=Effect.CreateEffect(e:GetHandler())
	e_reset:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e_reset:SetCode(EVENT_PHASE+PHASE_END)
	e_reset:SetReset(RESET_PHASE+PHASE_END)
	e_reset:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e_reset:SetCountLimit(1)
	e_reset:SetLabelObject(e1)
	e_reset:SetCondition(function(ef)
		if tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup() then
			for _,eff in ipairs({tc:IsHasEffect(EFFECT_SET_ATTACK)}) do
				if eff==e1 then return true end
			end
		end
		return false
	end)
	e_reset:SetOperation(function(ef,tp)
		ef:GetLabelObject():Reset()
		Duel.HintSelection(Group.FromCards(ef:GetHandler()))
		Duel.Hint(HINT_OPSELECTED,1-tp,1162)
	end)
	Duel.RegisterEffect(e_reset,tp)
end
