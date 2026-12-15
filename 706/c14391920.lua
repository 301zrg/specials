--ヘル・テンペスト
function c14391920.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_REMOVE)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_BATTLE_DAMAGE)
	e1:SetCondition(c14391920.condition)
	e1:SetTarget(c14391920.target)
	e1:SetOperation(c14391920.activate)
	c:RegisterEffect(e1)
end
function c14391920.condition(e,tp,eg,ep,ev,re,r,rp)
	return ep==tp and ev>=3000
end
function c14391920.chkfilter(c)
	return c:IsType(TYPE_MONSTER) and not c:IsAbleToRemove()
end
function c14391920.filter(c)
	return c:IsType(TYPE_MONSTER) and c:IsAbleToRemove()
end
function c14391920.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		local loc=LOCATION_DECK+LOCATION_GRAVE
		if not Duel.IsPlayerCanRemove(tp) then return false end
		if Duel.IsExistingMatchingCard(c14391920.chkfilter,tp,loc,LOCATION_GRAVE,1,nil) then return false end
		if Duel.IsExistingMatchingCard(c14391920.filter,tp,loc,LOCATION_GRAVE,1,nil) then return true end
		-- Do not use hidden opponent deck identities to decide activation legality.
		if Duel.IsExistingMatchingCard(function(c) return c:IsPublic() and c14391920.filter(c) end,tp,0,LOCATION_DECK,1,nil) then return true end
		return aux.Proof.CanDeckRemovePred(1-tp,function(m) return (m.tp&TYPE_MONSTER)~=0 end,1,tp)
	end
	Duel.SetOperationInfo(0,CATEGORY_REMOVE,nil,1,tp,LOCATION_DECK+LOCATION_GRAVE)
end
function c14391920.activate(e,tp,eg,ep,ev,re,r,rp)
	local sg=Duel.GetMatchingGroup(c14391920.filter,tp,LOCATION_DECK+LOCATION_GRAVE,LOCATION_DECK+LOCATION_GRAVE,nil)
	if sg:GetCount()>0 then
		Duel.Remove(sg,POS_FACEUP,REASON_EFFECT)
	end
	local pred=function(m) return (m.tp&TYPE_MONSTER)~=0 end
	aux.Proof.ConfirmDeckRemovePred(tp,1-tp,pred,1,tp)
	aux.Proof.ConfirmDeckRemovePred(1-tp,tp,pred,1,tp)
end
