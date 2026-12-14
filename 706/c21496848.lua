--イビリチュア・テトラオーグル
function c21496848.initial_effect(c)
	c:EnableReviveLimit()
	--send to grave
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(21496848,0))
	e1:SetCategory(CATEGORY_TOGRAVE+CATEGORY_HANDES_OPPO)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCountLimit(1)
	e1:SetTarget(c21496848.target)
	e1:SetOperation(c21496848.operation)
	c:RegisterEffect(e1)
end
function c21496848.tgfilter(c,ty)
	return c:IsType(ty) and c:IsAbleToGrave()
end
function c21496848.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetFieldGroupCount(tp,LOCATION_DECK,0)>0 and Duel.GetFieldGroupCount(tp,0,LOCATION_DECK)>0
		and Duel.IsPlayerCanDiscardDeck(tp,1) and Duel.IsPlayerCanDiscardDeck(1-tp,1) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_CARDTYPE)
	local ac=Duel.AnnounceType(tp)
	e:SetLabel(ac)
	Duel.SetOperationInfo(0,CATEGORY_TOGRAVE,nil,1,PLAYER_ALL,LOCATION_DECK)
end
function c21496848.operation(e,tp,eg,ep,ev,re,r,rp)
	if Duel.GetFieldGroupCount(tp,0,LOCATION_HAND)>0 and Duel.IsChainDisablable(0)
		and Duel.SelectYesNo(1-tp,aux.Stringid(21496848,4)) then
		Duel.DiscardHand(1-tp,aux.TRUE,1,1,REASON_EFFECT+REASON_DISCARD)
		Duel.NegateEffect(0)
		return
	end
	local ty=TYPE_MONSTER
	if e:GetLabel()==1 then ty=TYPE_SPELL
	elseif e:GetLabel()==2 then ty=TYPE_TRAP end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TOGRAVE)
	local g1=Duel.SelectMatchingCard(tp,c21496848.tgfilter,tp,LOCATION_DECK,0,1,1,nil,ty)
	Duel.Hint(HINT_SELECTMSG,1-tp,HINTMSG_TOGRAVE)
	local g2=Duel.SelectMatchingCard(1-tp,c21496848.tgfilter,1-tp,LOCATION_DECK,0,1,1,nil,ty)
	local c1,c2=g1:GetCount(),g2:GetCount()
	g1:Merge(g2)
	if g1:GetCount()>0 then Duel.SendtoGrave(g1,REASON_EFFECT) end
	local pred=function(m) return (m.tp&ty)~=0 end
	if c1==0 then aux.Proof.ConfirmDeckGravePred(tp,1-tp,pred) end
	if c2==0 then aux.Proof.ConfirmDeckGravePred(1-tp,tp,pred) end
end
