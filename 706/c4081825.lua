--カオス・インフィニティ
function c4081825.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_POSITION+CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(0,TIMING_END_PHASE)
	e1:SetTarget(c4081825.target)
	e1:SetOperation(c4081825.activate)
	c:RegisterEffect(e1)
end
--1103 卡池中在怪兽区表侧时具持续特召封锁/次数限制的 21 张怪兽
c4081825.ss_lock_cards={
	[42009836]=true, --化石恐龙 肿头龙 / フォッシル・ダイナ パキケファロ
	[59509952]=true, --大天使 克里斯提亚 / 大天使クリスティア
	[47084486]=true, --虚无魔人 / 虚無魔人
	[41855169]=true, --升灵术师 奘玄 / 昇霊術師 ジョウゲン
	[22386234]=true, --极光仙·阿诣罗 / オーロラ・アンギラス
	[86099788]=true, --异星的最终战士 / 異星の最終戦士
	[31615285]=true, --小仙人掌封闭者 / サボウ・クローザー
	[72634965]=true, --虚无之统括者 / 虚無の統括者
	[35984222]=true, --超魔神 本我 / 超魔神イド
	[81330115]=true, --No.30 破灭之酸液石人 / Ｎｏ．３０ 破滅のアシッド・ゴーレム
	[10963799]=true, --豪雨之结界像 / 豪雨の結界像
	[46145256]=true, --闪光之结界像 / 閃光の結界像
	[47961808]=true, --业火之结界像 / 業火の結界像
	[19740112]=true, --干旱之结界像 / 干ばつの結界像
	[73356503]=true, --烈风之结界像 / 烈風の結界像
	[84478195]=true, --深渊之结界像 / 深淵の結界像
	[12435193]=true, --核成龙 / コアキメイル・ドラゴ
	[2980764]=true,  --神圣之灯 / 聖なるあかり
	[74952447]=true, --曾被称为神的龟 / かつて神と呼ばれた亀
	[72845813]=true, --正义盟军 D.D.阻隔虫 / Ａ・Ｏ・Ｊ Ｄ．Ｄ．チェッカー
	[68087897]=true, --鳞粉蛾 / スケイルモース
}
function c4081825.spfilter(c,e,tp)
	return c:IsSetCard(0x13) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
end
function c4081825.spfilter2(c,e,tp,flip_att,flip_race)
	if flip_att~=0 and c:GetAttribute()~=flip_att then return false end
	if flip_race~=0 and c:GetRace()~=flip_race then return false end
	return c4081825.spfilter(c,e,tp)
end
function c4081825.proofpred(flip_att,flip_race)
	return function(m)
		if not aux.Proof.HasSet(m.sc,0x13) then return false end
		if flip_att~=0 and m.attr~=flip_att then return false end
		if flip_race~=0 and m.race~=flip_race then return false end
		return true
	end
end
function c4081825.limtrapfilter(c,code)
	return c:IsFaceup() and c:IsCode(code) and c:IsStatus(STATUS_EFFECT_ENABLED)
		and not c:IsDisabled() and not c:IsHasEffect(EFFECT_FORBIDDEN)
end
function c4081825.enabledmfilter(c)
	return c:IsFaceup() and c:IsStatus(STATUS_EFFECT_ENABLED)
end
function c4081825.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(Card.IsDefensePos,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil)
		and Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(c4081825.spfilter,tp,LOCATION_DECK+LOCATION_GRAVE,0,1,nil,e,tp) end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_DECK+LOCATION_GRAVE)
end
function c4081825.activate(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(Card.IsDefensePos,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
	if g:GetCount()==0 then return end
	--旧裁定/截止日后明文(18/02/01, 13/02/20)：处理中翻开的怪兽并非全部立即适用永续效果，
	--仅特召封锁/特召次数限制类在「その後」特召前立即适用；效果无效/不受影响/攻守等不立即适用。
	--两阶段处理：Pass 1 只读筛选命中 21 卡白名单且未被既有表侧卡无效/禁止的被翻怪兽；
	--Pass 2 批量临时置 STATUS_EFFECT_ENABLED=true 完成纯同步特召筛选后立即恢复 false，
	--保证 solve_chain 结束时 enable_field_effect(true) 正常执行。
	--同时对场上已表侧适用的御前试合(53334471)/群雄割据(90846359)做纯只读属性/种族过滤（覆盖发动前我方 0 表侧怪场景）。
	local fdg=g:Filter(Card.IsFacedown,nil)
	Duel.ChangePosition(g,POS_FACEUP_ATTACK)
	local en_g=Group.CreateGroup()
	for fc in aux.Next(fdg) do
		if c4081825.ss_lock_cards[fc:GetCode()]
			and fc:IsLocation(LOCATION_MZONE) and fc:IsFaceup()
			and not fc:IsStatus(STATUS_EFFECT_ENABLED)
			and not fc:IsHasEffect(EFFECT_FORBIDDEN)
			and not (fc:IsHasEffect(EFFECT_DISABLE) and not fc:IsHasEffect(EFFECT_CANNOT_DISABLE)) then
			en_g:AddCard(fc)
		end
	end
	local flip_att=0
	local flip_race=0
	if not Duel.IsExistingMatchingCard(c4081825.enabledmfilter,tp,LOCATION_MZONE,0,1,nil) then
		local gozen=Duel.IsExistingMatchingCard(c4081825.limtrapfilter,tp,LOCATION_SZONE,LOCATION_SZONE,1,nil,53334471)
		local rivalry=Duel.IsExistingMatchingCard(c4081825.limtrapfilter,tp,LOCATION_SZONE,LOCATION_SZONE,1,nil,90846359)
		if gozen or rivalry then
			for fc in aux.Next(fdg) do
				if fc:IsControler(tp) and fc:IsLocation(LOCATION_MZONE) and fc:IsFaceup() then
					if gozen then flip_att=bit.bor(flip_att,fc:GetAttribute()) end
					if rivalry then flip_race=bit.bor(flip_race,fc:GetRace()) end
				end
			end
		end
	end
	local sg=nil
	if en_g:GetCount()>0 then
		for fc in aux.Next(en_g) do
			fc:SetStatus(STATUS_EFFECT_ENABLED,true)
		end
		local ok,sg_cand,need_proof=pcall(function()
			if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return nil,false end
			local res=Duel.GetMatchingGroup(aux.NecroValleyFilter(c4081825.spfilter2),tp,LOCATION_DECK+LOCATION_GRAVE,0,nil,e,tp,flip_att,flip_race)
			if res:GetCount()==0 then
				return res,aux.Proof.DeckSummonPred(tp,c4081825.proofpred(flip_att,flip_race),1,POS_FACEUP)
			end
			return res,false
		end)
		for fc in aux.Next(en_g) do
			fc:SetStatus(STATUS_EFFECT_ENABLED,false)
		end
		if not ok then error(sg_cand,0) end
		if not sg_cand or sg_cand:GetCount()==0 then
			if need_proof then aux.Proof.Show(tp,1-tp,LOCATION_DECK) end
			return
		end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		sg=sg_cand:Select(tp,1,1,nil)
	else
		if Duel.GetLocationCount(tp,LOCATION_MZONE)<=0 then return end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		sg=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(c4081825.spfilter2),tp,LOCATION_DECK+LOCATION_GRAVE,0,1,1,nil,e,tp,flip_att,flip_race)
		if sg:GetCount()==0 then
			aux.Proof.ConfirmDeckSummonPred(tp,c4081825.proofpred(flip_att,flip_race),POS_FACEUP,1)
			return
		end
	end
	local tc=sg:GetFirst()
	if tc then
		Duel.BreakEffect()
		Duel.SpecialSummonStep(tc,0,tp,tp,false,false,POS_FACEUP)
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_DISABLE)
		e1:SetReset(RESET_EVENT+RESETS_STANDARD)
		tc:RegisterEffect(e1,true)
		local e2=Effect.CreateEffect(e:GetHandler())
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetCode(EFFECT_DISABLE_EFFECT)
		e2:SetValue(RESET_TURN_SET)
		e2:SetReset(RESET_EVENT+RESETS_STANDARD)
		tc:RegisterEffect(e2,true)
		Duel.SpecialSummonComplete()
		local fid=e:GetHandler():GetFieldID()
		tc:RegisterFlagEffect(4081825,RESET_EVENT+RESETS_STANDARD,0,1,fid)
		local e3=Effect.CreateEffect(e:GetHandler())
		e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		e3:SetCode(EVENT_PHASE+PHASE_END)
		e3:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
		e3:SetLabel(fid)
		e3:SetLabelObject(tc)
		e3:SetCondition(c4081825.descon)
		e3:SetDescription(aux.Stringid(4081825,0))
		e3:SetOperation(c4081825.desop)
		e3:SetCountLimit(1)
		Duel.RegisterEffect(e3,tp)
	end
end
function c4081825.descon(e,tp,eg,ep,ev,re,r,rp)
	local tc=e:GetLabelObject()
	if tc:GetFlagEffectLabel(4081825)==e:GetLabel() then
		return true
	else
		e:Reset()
		return false
	end
end
function c4081825.desop(e,tp,eg,ep,ev,re,r,rp)
	Duel.Destroy(e:GetLabelObject(),REASON_EFFECT)
end
