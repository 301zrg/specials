--深淵の指名者
function c89801755.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetCost(c89801755.cost)
	e1:SetTarget(c89801755.target)
	e1:SetOperation(c89801755.activate)
	c:RegisterEffect(e1)
end
function c89801755.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.CheckLPCost(tp,1000) end
	Duel.PayLPCost(tp,1000)
end
function c89801755.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATTRIBUTE)
	local att=Duel.AnnounceAttribute(tp,1,ATTRIBUTE_ALL)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RACE)
	local rc=Duel.AnnounceRace(tp,1,RACE_ALL)
	e:SetLabel(att)
	Duel.SetTargetPlayer(1-tp)
	Duel.SetTargetParam(rc)
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,nil,1,1-tp,LOCATION_HAND+LOCATION_DECK)
end
function c89801755.filter(c,rc,att)
	return c:IsRace(rc) and c:IsAttribute(att) and c:IsAbleToGrave()
end
function c89801755.activate(e,tp,eg,ep,ev,re,r,rp)
	local att=e:GetLabel()
	local p,rc=Duel.GetChainInfo(0,CHAININFO_TARGET_PLAYER,CHAININFO_TARGET_PARAM)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local g=Duel.SelectMatchingCard(p,c89801755.filter,p,LOCATION_HAND+LOCATION_DECK,0,1,1,nil,rc,att)
	if g:GetCount()>0 then
		Duel.SendtoGrave(g,REASON_EFFECT)
	elseif Duel.IsPlayerCanSendtoGrave(p) and c89801755.possible(p,att,rc) then
		aux.Proof.Show(p,tp,LOCATION_HAND)
		if not aux.Proof.Locked(1596508) then aux.Proof.Show(p,tp,LOCATION_DECK) end
	end
end
-- v3 主组按属性和种族位序汇总的构筑张数上限。同名卡合算，禁卡、衍生物、额外不计。
c89801755.copies={
	[1]={495,72,30,51,61,338,6,6,275,9,190,243,21,39,330,138,84,6,0,60,60,0,0,0},
	[2]={60,69,33,15,3,21,372,0,0,0,21,3,12,15,9,6,9,132,81,78,3,0,0,0},
	[4]={66,33,6,39,12,48,3,219,3,15,17,12,0,69,15,21,54,0,0,18,0,0,0,0},
	[8]={70,63,33,24,3,90,9,0,0,217,18,60,24,134,9,6,6,6,9,9,33,0,0,0},
	[16]={180,211,382,60,9,165,3,9,12,12,12,18,129,77,84,18,3,3,3,99,10,0,0,0},
	[32]={210,279,36,745,190,300,6,0,12,89,27,39,6,103,54,24,3,3,0,54,3,0,0,0},
	[64]={0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,0,0},
}
function c89801755.possible(p,att,rc)
	local row=c89801755.copies[att]
	if not row then return false end
	local col=1
	while 1<<(col-1)<rc do col=col+1 end
	local left=row[col] or 0
	for c in aux.Next(aux.Proof.Public(p)) do
		if c:GetOriginalType()&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ)==0
			and c:GetOriginalAttribute()==att and c:GetOriginalRace()==rc then left=left-1 end
	end
	return left>0
end
