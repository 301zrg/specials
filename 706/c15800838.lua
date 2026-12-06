--マインドクラッシュ
function c15800838.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(0,TIMING_TOHAND)
	e1:SetCategory(CATEGORY_HANDES_SELF+CATEGORY_HANDES_OPPO)
	e1:SetTarget(c15800838.target)
	e1:SetOperation(c15800838.operation)
	c:RegisterEffect(e1)
end
--2011.3.1 禁限卡表（用于公开信息断定对方手卡不可能存在宣言卡时不确认手牌）
c15800838.forbid={
	[72989439]=true,[82301904]=true,[40737112]=true,[44910027]=true,[21593977]=true,
	[33184167]=true,[34853266]=true,[78010363]=true,[14878871]=true,[34124316]=true,
	[78706415]=true,[69015963]=true,[3078576]=true,[31560081]=true,[34206604]=true,
	[56570271]=true,[8131171]=true,[20663556]=true,[4031928]=true,[12580477]=true,
	[17375316]=true,[18144506]=true,[19613556]=true,[23557835]=true,[42829885]=true,
	[44763025]=true,[46411259]=true,[55144522]=true,[60682203]=true,[74191942]=true,
	[79571449]=true,[85602018]=true,[87910978]=true,[29762407]=true,[34906152]=true,
	[41482598]=true,[57953380]=true,[45986603]=true,[69243953]=true,[70828912]=true,
	[3280747]=true,[17484499]=true,[28566710]=true,[35316708]=true,[57728570]=true,
	[83555666]=true,[61740673]=true,[63519819]=true,[32646477]=true,[7391448]=true,
}
c15800838.limit={
	[7902349]=true,[8124921]=true,[44519536]=true,[70903634]=true,[98777036]=true,
	[65192027]=true,[44330098]=true,[40044918]=true,[92826944]=true,[41470137]=true,
	[28297833]=true,[37742478]=true,[423585]=true,[85215458]=true,[2009101]=true,
	[33396948]=true,[95503687]=true,[26202165]=true,[80344569]=true,[4906301]=true,
	[31305911]=true,[15341821]=true,[16226786]=true,[33508719]=true,[33420078]=true,
	[96782886]=true,[1475311]=true,[2295440]=true,[32807846]=true,[37520316]=true,
	[42703248]=true,[43040603]=true,[45809008]=true,[53129443]=true,[58577036]=true,
	[72302403]=true,[72892473]=true,[81439173]=true,[83764718]=true,[94886282]=true,
	[46052429]=true,[14087893]=true,[23171610]=true,[48976825]=true,[67723438]=true,
	[73915051]=true,[3136426]=true,[27970830]=true,[66957584]=true,[77565204]=true,
	[91351370]=true,[52687916]=true,[50321796]=true,[15800838]=true,[27174286]=true,
	[32723153]=true,[36468556]=true,[44095762]=true,[46652477]=true,[53582587]=true,
	[64697231]=true,[17078030]=true,[85742772]=true,[93016201]=true,[97077563]=true,
	[41420027]=true,
}
c15800838.semi={
	[57774843]=true,[59509952]=true,[9411399]=true,[14943837]=true,[48686504]=true,
	[85087012]=true,[23205979]=true,[3659803]=true,[72405967]=true,[98494543]=true,
	[5318639]=true,[91623717]=true,[22046459]=true,[29401950]=true,[29843091]=true,
	[53567095]=true,[62279055]=true,[84749824]=true,
}
function c15800838.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.GetFieldGroupCount(tp,0,LOCATION_HAND)>0
		and Duel.IsExistingMatchingCard(nil,tp,LOCATION_HAND,0,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_CODE)
	getmetatable(e:GetHandler()).announce_filter={TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ+TYPE_LINK,OPCODE_ISTYPE,OPCODE_NOT}
	local ac=Duel.AnnounceCard(tp,table.unpack(getmetatable(e:GetHandler()).announce_filter))
	Duel.SetTargetParam(ac)
	Duel.SetOperationInfo(0,CATEGORY_ANNOUNCE,nil,0,tp,0)
end
function c15800838.pubfilter(c,code,owner)
	return c:IsCode(code) and c:IsFaceup() and c:GetOwner()==owner
end
function c15800838.ovfilter(c,code,owner)
	return c:IsCode(code) and c:GetOwner()==owner
end
function c15800838.should_confirm(tp,ac)
	if c15800838.forbid[ac] then return false end
	local opp=1-tp
	local max_ct=3
	if c15800838.limit[ac] then max_ct=1
	elseif c15800838.semi[ac] then max_ct=2 end
	local ct=Duel.GetMatchingGroupCount(c15800838.pubfilter,tp,LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,nil,ac,opp)
	local xg=Duel.GetMatchingGroup(Card.IsType,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,nil,TYPE_XYZ)
	local xtc=xg:GetFirst()
	while xtc do
		ct=ct+xtc:GetOverlayGroup():FilterCount(c15800838.ovfilter,nil,ac,opp)
		xtc=xg:GetNext()
	end
	return ct<max_ct
end
function c15800838.operation(e,tp,eg,ep,ev,re,r,rp)
	local ac=Duel.GetChainInfo(0,CHAININFO_TARGET_PARAM)
	local g=Duel.GetMatchingGroup(Card.IsCode,tp,0,LOCATION_HAND,nil,ac)
	if g:GetCount()>0 then
		Duel.SendtoGrave(g,REASON_EFFECT+REASON_DISCARD)
		local hg=Duel.GetFieldGroup(tp,0,LOCATION_HAND)
		if hg:GetCount()>0 and c15800838.should_confirm(tp,ac) then
			Duel.ConfirmCards(tp,hg)
			Duel.ShuffleHand(1-tp)
		end
	else
		local hg=Duel.GetFieldGroup(tp,0,LOCATION_HAND)
		if hg:GetCount()>0 and c15800838.should_confirm(tp,ac) then
			Duel.ConfirmCards(tp,hg)
			Duel.ShuffleHand(1-tp)
		end
		local sg=Duel.GetFieldGroup(tp,LOCATION_HAND,0)
		if sg:GetCount()>0 then
			local dg=sg:RandomSelect(tp,1)
			Duel.SendtoGrave(dg,REASON_EFFECT+REASON_DISCARD)
		end
	end
end
