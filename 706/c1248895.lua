--連鎖破壊
---@param c Card
function c1248895.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DESTROY)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCode(EVENT_SUMMON_SUCCESS)
	e1:SetTarget(c1248895.target)
	e1:SetOperation(c1248895.activate)
	c:RegisterEffect(e1)
	local e2=e1:Clone()
	e2:SetCode(EVENT_FLIP_SUMMON_SUCCESS)
	c:RegisterEffect(e2)
	local e3=e1:Clone()
	e3:SetCode(EVENT_SPSUMMON_SUCCESS)
	c:RegisterEffect(e3)
end
function c1248895.filter1(c,e)
	return c:IsFaceup() and c:IsAttackBelow(2000) and c:IsCanBeEffectTarget(e)
end
function c1248895.target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return eg:IsContains(chkc) end
	if chk==0 then return eg:IsExists(c1248895.filter1,1,nil,e) end
	if eg:GetCount()==1 then
		Duel.SetTargetCard(eg)
	else
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
		local g=eg:FilterSelect(tp,c1248895.filter1,1,1,nil,e)
		Duel.SetTargetCard(g)
	end
end
function c1248895.activate(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if not tc or tc:GetOriginalType()&TYPE_TOKEN~=0 then return end
	-- 11/08/25 看处理时控制者。盖回不使破坏失效，离场取最后的场上控制者。
	local p=tc:GetControler()
	local id=tc:GetCode()
	if not tc:IsRelateToEffect(e) then
		p=tc:GetPreviousControler()
		id=tc:GetPreviousCodeOnField()
	end
	if (p==0 or p==1) and id and id~=0 then
		aux.Proof.Copies(p,1-p,{[id]=aux.Proof.CopyZone(id)},false)
	end
end
