--超融合
function c48130397.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON+CATEGORY_FUSION_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(0,TIMINGS_CHECK_MONSTER+TIMING_END_PHASE)
	e1:SetCost(c48130397.cost)
	e1:SetTarget(c48130397.target)
	e1:SetOperation(c48130397.activate)
	c:RegisterEffect(e1)
end
function c48130397.filter0(c)
	return c:IsFaceup() and c:IsCanBeFusionMaterial()
end
function c48130397.filter1(c,e)
	return c:IsFaceup() and c:IsCanBeFusionMaterial() and not c:IsImmuneToEffect(e)
end
function c48130397.filter2(c,e,tp,m,f,chkf)
	return c:IsType(TYPE_FUSION) and (not f or f(c))
		and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_FUSION,tp,false,false) and c:CheckFusionMaterial(m,nil,chkf)
end
function c48130397.filter3(c,e)
	return c:IsOnField() and not c:IsImmuneToEffect(e)
end
function c48130397.discard_loses_chain_mat(c,tp)
	for _,ef in ipairs({c:IsHasEffect(EFFECT_TO_GRAVE_REDIRECT)}) do
		local v=ef:GetValue()
		if type(v)=="function" then v=v(ef,c) end
		if type(v)=="number" and bit.band(v,LOCATION_MZONE+LOCATION_GRAVE+LOCATION_HAND+LOCATION_DECK)==0 then
			return true
		end
	end
	if Duel.IsPlayerAffectedByEffect(tp,EFFECT_NECRO_VALLEY) then return true end
	if Duel.IsExistingMatchingCard(function(kc)
		return kc:IsFaceup() and kc:IsCode(88240808) and not kc:IsDisabled() and kc:IsStatus(STATUS_EFFECT_ENABLED)
	end,tp,0,LOCATION_MZONE,1,nil) then
		return true
	end
	return false
end
function c48130397.costfilter(c,e,tp,mg1,ce,mg3,mf,chkf,res1)
	if not c:IsDiscardable() then return false end
	if res1 then return true end
	if not ce then return false end
	if not mg3 or not mg3:IsContains(c) then
		return Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg3,mf,chkf)
	end
	if not c48130397.discard_loses_chain_mat(c,tp) then
		return Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg3,mf,chkf)
	end
	local mg3_sub=mg3:Clone()
	mg3_sub:RemoveCard(c)
	return Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg3_sub,mf,chkf)
end
function c48130397.cost(e,tp,eg,ep,ev,re,r,rp,chk)
	local kaiser_flag=Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)>0
	if kaiser_flag then
		Duel.RegisterFlagEffect(tp,35059553,RESET_PHASE+PHASE_END,0,1)
	end
	local chkf=tp
	local mg1=Duel.GetFusionMaterial(tp):Filter(Card.IsOnField,nil)
	local mg2=Duel.GetMatchingGroup(c48130397.filter0,tp,0,LOCATION_MZONE,nil)
	mg1:Merge(mg2)
	local res1=Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg1,nil,chkf)
	local ce=Duel.GetChainMaterial(tp)
	local mg3,mf=nil,nil
	if not res1 and ce~=nil then
		local fgroup=ce:GetTarget()
		mg3=fgroup(ce,e,tp)
		mf=ce:GetValue()
	end
	if chk==0 then
		local ok=Duel.IsExistingMatchingCard(c48130397.costfilter,tp,LOCATION_HAND,0,1,e:GetHandler(),e,tp,mg1,ce,mg3,mf,chkf,res1)
		if kaiser_flag then
			Duel.ResetFlagEffect(tp,35059553)
		end
		return ok
	end
	Duel.DiscardHand(tp,c48130397.costfilter,1,1,REASON_COST+REASON_DISCARD,e:GetHandler(),e,tp,mg1,ce,mg3,mf,chkf,res1)
	if kaiser_flag then
		Duel.ResetFlagEffect(tp,35059553)
	end
end
function c48130397.target(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then
		--发动条件判断时给斗技场传一个参去判断格子（仅对方场上有怪兽时，避免0怪时误封超融合）
		local kaiser_flag=Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)>0
		if kaiser_flag then
			Duel.RegisterFlagEffect(tp,35059553,RESET_PHASE+PHASE_END,0,1)
		end
		local chkf=tp
		local mg1=Duel.GetFusionMaterial(tp):Filter(Card.IsOnField,nil)
		local mg2=Duel.GetMatchingGroup(c48130397.filter0,tp,0,LOCATION_MZONE,nil)
		mg1:Merge(mg2)
		local res=Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg1,nil,chkf)
		if not res then
			local ce=Duel.GetChainMaterial(tp)
			if ce~=nil then
				local fgroup=ce:GetTarget()
				local mg3=fgroup(ce,e,tp)
				local mf=ce:GetValue()
				res=Duel.IsExistingMatchingCard(c48130397.filter2,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg3,mf,chkf)
			end
		end
		if kaiser_flag then
			Duel.ResetFlagEffect(tp,35059553)
		end
		return res
	end
	Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_EXTRA)
	if e:IsHasType(EFFECT_TYPE_ACTIVATE) then
		Duel.SetChainLimit(aux.FALSE)
	end
end
function c48130397.activate(e,tp,eg,ep,ev,re,r,rp)
	--效果处理时给斗技场传一个参去判断格子（仅对方场上有怪兽时，避免0怪时误封超融合）
	local kaiser_flag=Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)>0
	if kaiser_flag then
		Duel.RegisterFlagEffect(tp,35059553,RESET_PHASE+PHASE_END,0,1)
	end
	local chkf=tp
	local mg1=Duel.GetFusionMaterial(tp):Filter(c48130397.filter3,nil,e)
	local mg2=Duel.GetMatchingGroup(c48130397.filter1,tp,0,LOCATION_MZONE,nil,e)
	mg1:Merge(mg2)
	local sg1=Duel.GetMatchingGroup(c48130397.filter2,tp,LOCATION_EXTRA,0,nil,e,tp,mg1,nil,chkf)
	local mg3=nil
	local sg2=nil
	local ce=Duel.GetChainMaterial(tp)
	if ce~=nil then
		local fgroup=ce:GetTarget()
		mg3=fgroup(ce,e,tp)
		local mf=ce:GetValue()
		sg2=Duel.GetMatchingGroup(c48130397.filter2,tp,LOCATION_EXTRA,0,nil,e,tp,mg3,mf,chkf)
	end
	if sg1:GetCount()>0 or (sg2~=nil and sg2:GetCount()>0) then
		local sg=sg1:Clone()
		if sg2 then sg:Merge(sg2) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local tg=sg:Select(tp,1,1,nil)
		local tc=tg:GetFirst()
		if sg1:IsContains(tc) and (sg2==nil or not sg2:IsContains(tc) or not Duel.SelectYesNo(tp,ce:GetDescription())) then
			local mat1=Duel.SelectFusionMaterial(tp,tc,mg1,nil,chkf)
			tc:SetMaterial(mat1)
			Duel.SendtoGrave(mat1,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
			Duel.BreakEffect()
			Duel.SpecialSummon(tc,SUMMON_TYPE_FUSION,tp,tp,false,false,POS_FACEUP)
		else
			local mat2=Duel.SelectFusionMaterial(tp,tc,mg3,nil,chkf)
			local fop=ce:GetOperation()
			fop(ce,e,tp,tc,mat2)
		end
		tc:CompleteProcedure()
	else
		aux.Proof.Fusion(e,tp,mg1,mg3,nil,LOCATION_MZONE,false)
	end
	if kaiser_flag then
		Duel.ResetFlagEffect(tp,35059553)
	end
end
