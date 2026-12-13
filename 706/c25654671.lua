--ナチュル・スパイダーファング
function c25654671.initial_effect(c)
	--atk limit
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_CANNOT_ATTACK_ANNOUNCE)
	e1:SetCondition(c25654671.atkcon)
	c:RegisterEffect(e1)
	Duel.AddCustomActivityCounter(25654671,ACTIVITY_CHAIN,aux.FALSE)
end
function c25654671.atkcon(e)
	local opp=1-e:GetHandlerPlayer()
	return Duel.GetCustomActivityCount(25654671,opp,ACTIVITY_CHAIN)==0 and Duel.GetFlagEffect(opp,7165085)==0
end
