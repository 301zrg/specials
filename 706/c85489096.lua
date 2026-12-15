--ウェポンサモナー
function c85489096.initial_effect(c)
	--flip
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(aux.Stringid(85489096,0))
	e1:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_FLIP)
	e1:SetTarget(c85489096.target)
	e1:SetOperation(c85489096.operation)
	c:RegisterEffect(e1)
end
function c85489096.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
end
function c85489096.filter(c)
	return c:IsSetCard(0x52) and c:IsAbleToHand()
end
function c85489096.operation(e,tp,eg,ep,ev,re,r,rp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,c85489096.filter,tp,LOCATION_DECK,0,1,1,nil)
	if g:GetCount()>0 then
		Duel.SendtoHand(g,nil,REASON_EFFECT)
		Duel.ConfirmCards(1-tp,g)
	else
		aux.Proof.ConfirmDeckSearch(tp,1-tp,{3627449,9633505,10755153,22419772,23535429,25833572,34022290,40659562,45041488,45871897,46037213,47150851,47879985,51566770,68007326,68339286,71799173,73544866,74367458,75209824,80555116,87319876})
	end
end
