--未来融合－フューチャー・フュージョン
function c77565204.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(c77565204.target)
	e1:SetOperation(c77565204.activate)
	c:RegisterEffect(e1)
	--Destroy
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_CONTINUOUS+EFFECT_TYPE_SINGLE)
	e2:SetCode(EVENT_LEAVE_FIELD)
	e2:SetOperation(c77565204.desop)
	c:RegisterEffect(e2)
	--Destroy2
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_CONTINUOUS+EFFECT_TYPE_FIELD)
	e3:SetRange(LOCATION_SZONE)
	e3:SetCode(EVENT_LEAVE_FIELD)
	e3:SetCondition(c77565204.descon2)
	e3:SetOperation(c77565204.desop2)
	c:RegisterEffect(e3)
end
function c77565204.filter1(c,e)
	return c:IsType(TYPE_MONSTER) and c:IsAbleToGrave() and not c:IsImmuneToEffect(e)
end
--1103 无法存在于主卡组的记名融合素材（融合/同调怪兽）
c77565204.extra_mat={
	[1641882]=true,  --融合体
	[2956282]=true,  --自然木鳞龙
	[23995346]=true, --青眼究极龙
	[33198837]=true, --自然兽
	[35809262]=true, --元素英雄 火焰翼侠
	[41436536]=true, --元素英雄 凤凰人
	[45231177]=true, --炎之剑士
	[58859575]=true, --VW-强击虎
	[78734254]=true, --新空间侠·海洋海豚
	[91998119]=true, --XYZ-神龙炮
	[97204936]=true, --大地之骑士 盖亚骑士
}
--1103 需复数张同名素材的融合怪兽（AddFusionProcCodeRep 在 mt.material 中仅记录卡号集合）
c77565204.rep_req={
	[1546123]=3,  --电子终结龙（电子龙×3）
	[9910360]=3,  --三死青蛙（死亡青蛙×3）
	[13803864]=3, --悠悠王（悠悠×3）
	[23995346]=3, --青眼究极龙（青眼白龙×3）
	[37057012]=2, --电子食人魔2（电子食人魔×2）
	[54752875]=2, --双头雷龙（雷龙×2）
	[74157028]=2, --电子双生龙（电子龙×2）
}
--2011.3.1 禁限卡表下记名融合素材的投入上限（未列出的均为 3）
c77565204.mat_limit={
	[78010363]=0, --黑森林的魔女（禁止）
	[26202165]=1, --三眼怪（限制）
	[41470137]=1, --剑斗兽 枪斗（限制）
	[80344569]=1, --新空间侠·大地鼹鼠（限制）
	[23205979]=2, --削魂的死灵（准限制）
}
function c77565204.pubfilter(c,code,owner,main_only)
	return c:IsOriginalCodeRule(code) and c:IsFaceup() and c:GetOwner()==owner
		and (not main_only or (c:GetOriginalType()&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ))==0)
end
function c77565204.handpubfilter(c,code,owner,main_only)
	return c:IsOriginalCodeRule(code) and c:IsPublic() and c:GetOwner()==owner
		and (not main_only or (c:GetOriginalType()&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ))==0)
end
function c77565204.hasovfilter(c)
	return c:GetOverlayCount()>0
end
function c77565204.ovfilter(c,code,owner,main_only)
	return c:IsOriginalCodeRule(code) and c:GetOwner()==owner
		and (not main_only or (c:GetOriginalType()&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ))==0)
end
function c77565204.pub_count(tp,code,main_only)
	local ct=Duel.GetMatchingGroupCount(c77565204.pubfilter,tp,LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,nil,code,tp,main_only)
	ct=ct+Duel.GetMatchingGroupCount(c77565204.handpubfilter,tp,LOCATION_HAND,LOCATION_HAND,nil,code,tp,main_only)
	local xg=Duel.GetMatchingGroup(c77565204.hasovfilter,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,nil)
	local xtc=xg:GetFirst()
	while xtc do
		ct=ct+xtc:GetOverlayGroup():FilterCount(c77565204.ovfilter,nil,code,tp,main_only)
		xtc=xg:GetNext()
	end
	return ct
end
function c77565204.exfilter(c,tp,dct)
	if not c:IsFusionSummonableCard() or c:IsForbidden() then return false end
	local mt=getmetatable(c)
	local mc=c.material_count or (mt and mt.material_count)
	local minc=(mc and mc[1]) or 2
	if dct<minc then return false end
	local mtype=c.material_type or (mt and mt.material_type)
	if mtype and (mtype&(TYPE_FUSION+TYPE_SYNCHRO+TYPE_XYZ))~=0 then return false end
	local mat=c.material or (mt and mt.material)
	if mat then
		local fcode=c:GetOriginalCodeRule()
		local req=c77565204.rep_req[fcode] or 1
		for mcode,_ in pairs(mat) do
			if type(mcode)=="number" then
				if c77565204.extra_mat[mcode] then return false end
				local max_ct=c77565204.mat_limit[mcode]
				if max_ct==nil then max_ct=3 end
				if max_ct-c77565204.pub_count(tp,mcode,true)<req then return false end
			end
		end
	end
	return true
end
function c77565204.filter2(c,m)
	--旧裁定(12/04/10)：未来融合送墓的卡在融合怪兽特招后才视为融合素材，送墓时不检查能否作为融合素材（如被禁止令宣言）
	--修复上游旧Bug：使用IsFusionSummonableCard()排除接触融合怪兽（如剑斗兽 凯撒）
	return c:IsFusionSummonableCard() and c:CheckFusionMaterial(m,nil,PLAYER_NONE,true) and not c:IsForbidden()
end
function c77565204.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		local mg=Duel.GetMatchingGroup(c77565204.filter1,tp,LOCATION_DECK,0,nil,e)
		return Duel.IsExistingMatchingCard(c77565204.filter2,tp,LOCATION_EXTRA,0,1,nil,mg)
	end
	e:GetHandler():SetTurnCounter(0)
end
function c77565204.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) then return end
	local mg=Duel.GetMatchingGroup(c77565204.filter1,tp,LOCATION_DECK,0,nil,e)
	local sg=Duel.GetMatchingGroup(c77565204.filter2,tp,LOCATION_EXTRA,0,nil,mg)
	if sg:GetCount()>0 then
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local tg=sg:Select(tp,1,1,nil)
		local tc=tg:GetFirst()
		Duel.ConfirmCards(1-tp,tc)
		local code=tc:GetCode()
		--标记已选定融合怪兽，禁止令据此判断"禁止令处理前已选定"的例外（12/03/08、12/04/10）
		c:RegisterFlagEffect(77565204,RESET_EVENT+RESETS_STANDARD,0,1)
		local mat=Duel.SelectFusionMaterial(tp,tc,mg,nil,PLAYER_NONE,true)
		local fg=Duel.GetMatchingGroup(Card.IsCode,tp,LOCATION_EXTRA,0,nil,code)
		local tc=fg:GetFirst()
		while tc do
			tc:SetMaterial(mat)
			tc=fg:GetNext()
		end
		Duel.SendtoGrave(mat,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
		--special summon
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		e1:SetCode(EVENT_PHASE+PHASE_STANDBY)
		e1:SetCountLimit(1)
		e1:SetReset(RESET_EVENT+0x1ff0000+RESET_PHASE+PHASE_STANDBY+RESET_SELF_TURN,2)
		e1:SetRange(LOCATION_SZONE)
		e1:SetCondition(c77565204.proccon)
		e1:SetDescription(aux.Stringid(77565204,0))
		e1:SetOperation(c77565204.procop)
		e1:SetLabel(code)
		e1:SetLabelObject(e)
		c:RegisterEffect(e1)
	else
		--旧裁定(10/10/28)与实卡非公开信息证明义务（与 706/c24094653.lua 融合同源）：
		--1) 额外为0张或主卡组<2张（公开张数已足以证伪）：均不公开；
		--2) 主卡组>=2且额外非空：先公开额外；仅当额外存在至少1张在当前公开信息下仍可能从主卡组凑齐合法素材的正规融合怪时，才向对方公开主卡组并洗切；
		--   若额外已无正规融合怪（全同调/超量/接触融合），或剩余正规融合怪均已被公开信息证伪（最少素材数>主卡组张数、要求额外怪兽作素材、或记名素材按1103卡表上限扣除公开区已见张数后不足所需张数），则不再公开/洗切主卡组。
		local dg=Duel.GetFieldGroup(tp,LOCATION_DECK,0)
		local dct=dg:GetCount()
		local exg=Duel.GetFieldGroup(tp,LOCATION_EXTRA,0)
		if dct>=2 and exg:GetCount()>0 then
			Duel.ConfirmCards(1-tp,exg)
			if exg:IsExists(c77565204.exfilter,1,nil,tp,dct) then
				Duel.ConfirmCards(1-tp,dg)
				Duel.ShuffleDeck(tp)
			end
		end
	end
end
function c77565204.procfilter(c,code,e,tp)
	return c:IsCode(code) and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_FUSION,tp,false,false)
end
function c77565204.proccon(e,tp,eg,ep,ev,re,r,rp)
	return tp==Duel.GetTurnPlayer()
end
function c77565204.procop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local ct=c:GetTurnCounter()
	ct=ct+1
	c:SetTurnCounter(ct)
	if ct==2 then
		local code=e:GetLabel()
		--先区分额外卡组是否真的没有该融合怪兽（被肿头龙/群雄等封锁时不应公开额外卡组）
		if not Duel.IsExistingMatchingCard(Card.IsCode,tp,LOCATION_EXTRA,0,1,nil,code) then
			local pub_ct=c77565204.pub_count(tp,code,false)
			local exg=Duel.GetFieldGroup(tp,LOCATION_EXTRA,0)
			if pub_ct<3 and exg:GetCount()>0 then
				Duel.ConfirmCards(1-tp,exg)
			end
			return
		end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local tc=Duel.SelectMatchingCard(tp,c77565204.procfilter,tp,LOCATION_EXTRA,0,1,1,nil,code,e,tp):GetFirst()
		if not tc then return end
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then
			Duel.SendtoGrave(tc,REASON_EFFECT)
			tc:CompleteProcedure()
		else
			Duel.SpecialSummon(tc,SUMMON_TYPE_FUSION,tp,tp,false,false,POS_FACEUP)
			tc:CompleteProcedure()
			c:SetCardTarget(tc)
		end
	end
end
function c77565204.desop(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetHandler():GetFirstCardTarget()
	if tc and tc:IsLocation(LOCATION_MZONE) then
		Duel.Destroy(tc,REASON_EFFECT)
	end
end
function c77565204.descon2(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetHandler():GetFirstCardTarget()
	return tc and eg:IsContains(tc) and tc:IsReason(REASON_DESTROY)
end
function c77565204.desop2(e,tp,eg,ep,ev,re,r,rp)
	Duel.Destroy(e:GetHandler(),REASON_EFFECT)
end
