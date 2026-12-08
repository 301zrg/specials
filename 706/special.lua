-- 解决光道武僧踢反转怪的问题跟反转召唤被神警不算场上送墓的问题
Auxiliary.__flip_effect_list = Auxiliary.__flip_effect_list or {}

function Auxiliary.PreloadUds()

    local flip_effect_list = Auxiliary.__flip_effect_list
    local base = {}
	
	base.IsForbidden = Card.IsForbidden
	base.GetActivityCount = Duel.GetActivityCount
	base.AddCustomActivityCounter = Duel.AddCustomActivityCounter
	base.GetCustomActivityCount = Duel.GetCustomActivityCount
	--不含"召唤被无效"记录的原始计数（召唤限制器等例外用）
	Auxiliary.GetActivityCountRaw = base.GetActivityCount
	base.IsPreviousLocation = Card.IsPreviousLocation
	base.GetPreviousLocation = Card.GetPreviousLocation
	base.IsFaceup = Card.IsFaceup
	base.GetPosition = Card.GetPosition
	base.NegateSummon = Duel.NegateSummon
	base.RegisterEffect = Card.RegisterEffect
	base.ChangePosition = Duel.ChangePosition
	base.GetChainInfo = Duel.GetChainInfo
	base.GetActivateLocation = Effect.GetActivateLocation
	Auxiliary.__nonpub_base_register = base.RegisterEffect

	base.redirect_effects = {
		[EFFECT_LEAVE_FIELD_REDIRECT] = true,
		[EFFECT_TO_HAND_REDIRECT] = true,
		[EFFECT_TO_DECK_REDIRECT] = true,
		[EFFECT_TO_GRAVE_REDIRECT] = true,
		[EFFECT_REMOVE_REDIRECT] = true,
	}

	--hook下面这四个方法使涉及反转召唤被召唤无效的卡的位置按旧裁定显示
	Card.IsPreviousLocation = function(c,location)
		local re = c:GetReasonEffect()
		if base.IsPreviousLocation(c,LOCATION_ONFIELD) and c:IsSummonType(SUMMON_TYPE_FLIP) and c:IsReason(REASON_EFFECT) and re~=nil and re:GetCode() == EVENT_FLIP_SUMMON and re:GetCategory()&CATEGORY_DISABLE_SUMMON ~= 0 then
			return false
		end
		return base.IsPreviousLocation(c,location)
	end
	Card.GetPreviousLocation = function(c)
		local re = c:GetReasonEffect()
		if base.IsPreviousLocation(c,LOCATION_ONFIELD) and c:IsSummonType(SUMMON_TYPE_FLIP) and c:IsReason(REASON_EFFECT) and re~=nil and re:GetCode() == EVENT_FLIP_SUMMON and re:GetCategory()&CATEGORY_DISABLE_SUMMON ~= 0 then
			return 0
		end
		return base.GetPreviousLocation(c)
	end
	Card.IsFaceup = function(c)
		local re = Duel.GetChainInfo(1, CHAININFO_TRIGGERING_EFFECT)
		if c:IsLocation(LOCATION_ONFIELD) and c:IsSummonType(SUMMON_TYPE_FLIP) and re~=nil and re:GetCode() == EVENT_FLIP_SUMMON and re:GetCategory()&CATEGORY_DISABLE_SUMMON ~= 0 then
			return false
		end
		return base.IsFaceup(c)
	end
	Card.GetPosition = function(c)
		local re = Duel.GetChainInfo(1, CHAININFO_TRIGGERING_EFFECT)
		if c:IsLocation(LOCATION_ONFIELD) and c:IsSummonType(SUMMON_TYPE_FLIP) and re~=nil and re:GetCode() == EVENT_FLIP_SUMMON and re:GetCategory()&CATEGORY_DISABLE_SUMMON ~= 0 then
			return POS_FACEDOWN
		end
		return base.GetPosition(c)
	end

	--book NegateSummon给反转召唤被无效的怪兽取消完成苏生限制使其不能被苏生
	Duel.NegateSummon = function(eg)
		if eg.GetCount==nil or eg:GetCount() == 1 then
			local re = Duel.GetChainInfo(0, CHAININFO_TRIGGERING_EFFECT)
			if re.GetCode(re) == EVENT_FLIP_SUMMON then 
				eg:GetFirst():SetStatus(STATUS_PROC_COMPLETE, false)
			end
		end
		return base.NegateSummon(eg)
	end

	--hook RegisterEffect 以将注册的反转效果全部放进自行维护的数组中并且将离场不去原区域的效果全部加上反转召唤被神警则不触发的条件
    Card.RegisterEffect = function(c, e, forced)
		--召唤被无效计次的全局监听，第一次有卡注册效果时登记一次
		Auxiliary.NegActRegister()
		if e and e.GetCode then
			local e_code = e:GetCode()
			if e_code == EVENT_FLIP then
				local cid = c:GetCode()
				flip_effect_list[cid] = flip_effect_list[cid] or {}
				table.insert(flip_effect_list[cid], e)
			elseif base.redirect_effects[e_code] then
				local cid = c:GetCode()
				--非大宇宙类对全场起作用的效果才执行以避免bug
				if not e:IsHasProperty(EFFECT_FLAG_IGNORE_RANGE) then
					local old_condition = e:GetCondition()
					e:SetCondition(function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
						local re = Duel.GetChainInfo(1, CHAININFO_TRIGGERING_EFFECT)
						if c:IsLocation(LOCATION_ONFIELD) and c:IsSummonType(SUMMON_TYPE_FLIP) and re~=nil and re:GetCode() == EVENT_FLIP_SUMMON and re:GetCategory()&CATEGORY_DISABLE_SUMMON ~= 0 then
							return false
						end
                        return old_condition == nil or old_condition(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
					end)
				end
			elseif (e_code == EFFECT_CHANGE_CODE or e_code == EFFECT_ADD_CODE) and e:IsHasType(EFFECT_TYPE_SINGLE) then
				--禁止令旧裁定：禁止令适用后出现的卡不能变成被宣言的卡名（08/09/29、08/12/11）
				local old_condition = e:GetCondition()
				e:SetCondition(function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
					if Auxiliary.KinshiNameBlocked(e2) then return false end
					return old_condition == nil or old_condition(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
				end)
			end
		end
        local res = base.RegisterEffect(c, e, forced)
		--旧裁定（2012-09-21改判前）：公开区域满足条件的自身必发诱发，发动前移入非公开区域仍按原位置发动
		if e and e.GetCode and not Auxiliary.__nonpub_relay_meta[e] and not Auxiliary.__nonpub_probed[e] then
			local cid = c:GetOriginalCode()
			local ev_map = Auxiliary.__nonpub_optin[cid]
			local e_code = e:GetCode()
			if ev_map and ev_map[e_code]
				and e:IsHasType(EFFECT_TYPE_SINGLE)
				and e:IsHasType(EFFECT_TYPE_TRIGGER_F) then
				Auxiliary.NonPublicTriggerAttach(c, e, base.RegisterEffect)
			end
		end
        return res
    end

	--非公开区域诱发中继的原始发动位置还原（仅命中中继弱表时替换 CHAININFO_TRIGGERING_LOCATION，其余透传）
	Duel.GetChainInfo = function(chainc, ...)
		local n = select("#", ...)
		if n == 0 then return base.GetChainInfo(chainc) end
		local has_loc = false
		for i = 1, n do
			if select(i, ...) == CHAININFO_TRIGGERING_LOCATION then
				has_loc = true
				break
			end
		end
		if not has_loc then
			return base.GetChainInfo(chainc, ...)
		end
		local res = { base.GetChainInfo(chainc, ...) }
		local eff = base.GetChainInfo(chainc, CHAININFO_TRIGGERING_EFFECT)
		local meta = eff and Auxiliary.__nonpub_relay_meta and Auxiliary.__nonpub_relay_meta[eff]
		if meta and meta.orig_loc then
			for i = 1, n do
				if select(i, ...) == CHAININFO_TRIGGERING_LOCATION then
					res[i] = meta.orig_loc
				end
			end
		end
		return table.unpack(res, 1, n)
	end

	--非公开区域诱发中继的原始发动位置还原（供暴君的暴言等发动前检查 Effect.GetActivateLocation 的效果使用）
	Effect.GetActivateLocation = function(e)
		local meta = e and Auxiliary.__nonpub_relay_meta and Auxiliary.__nonpub_relay_meta[e]
		if meta and meta.orig_loc then
			return meta.orig_loc
		end
		return base.GetActivateLocation(e)
	end

	--禁止令旧裁定：被禁止令禁止化的卡也视为 IsForbidden（影响未来融合选择、宝玉兽放置等）
	Card.IsForbidden = function(c)
		return base.IsForbidden(c) or Auxiliary.KinshiForbidden(c)
	end

	--旧裁定：被无效的召唤也算"本回合进行过召唤"（说明见 ygopro_old/召唤无效计次旧裁定整理.md）
	Duel.GetActivityCount = function(p,...)
		local res = {base.GetActivityCount(p,...)}
		local types = {...}
		for i=1,#types do
			if res[i] then res[i] = res[i] + Auxiliary.NegActExtra(p,types[i]) end
		end
		return table.unpack(res)
	end
	Duel.AddCustomActivityCounter = function(id,atype,f)
		Auxiliary.__custom_act_filter = Auxiliary.__custom_act_filter or {}
		Auxiliary.__custom_act_filter[id] = Auxiliary.__custom_act_filter[id] or {}
		--Core用emplace保留同一ID／类型首次注册的过滤器。
		if not Auxiliary.__custom_act_filter[id][atype] then
			Auxiliary.__custom_act_filter[id][atype] = f
		end
		return base.AddCustomActivityCounter(id,atype,f)
	end
	Duel.GetCustomActivityCount = function(id,p,atype)
		return base.GetCustomActivityCount(id,p,atype) + Auxiliary.NegActCustomExtra(id,p,atype)
	end

	--2011旧裁定(24/09/19改判前，还原ocgcore提交6558610删除的card::reset(RESET_TURN_SET)逻辑)：
	--被装备/持续取对象/带条件的控制权夺取效果控制中的怪兽变为里侧表示时，维持当前控制权不归还原持有者
	Duel.ChangePosition = function(targets, ...)
		local pending
		local function record(tc)
			if tc and tc:IsLocation(LOCATION_MZONE) and tc:IsFaceup()
				and not tc:IsHasEffect(EFFECT_REMOVE_BRAINWASHING) then
				local eset = {tc:IsHasEffect(EFFECT_SET_CONTROL)}
				local peffect = eset[#eset]
				if peffect and (not peffect:IsHasType(EFFECT_TYPE_SINGLE) or peffect:GetCondition()~=nil) then
					pending = pending or {}
					pending[#pending+1] = {card = tc, controler = tc:GetControler()}
				end
			end
		end
		local ttype = Auxiliary.GetValueType(targets)
		if ttype == "Card" then
			record(targets)
		elseif ttype == "Group" then
			for tc in Auxiliary.Next(targets) do
				record(tc)
			end
		end
		local res = base.ChangePosition(targets, ...)
		if pending then
			for i = 1, #pending do
				local entry = pending[i]
				local tc = entry.card
				if tc:IsLocation(LOCATION_MZONE) and tc:IsFacedown() and tc:IsControler(entry.controler) then
					local e1 = Effect.CreateEffect(tc)
					e1:SetType(EFFECT_TYPE_SINGLE)
					e1:SetCode(EFFECT_SET_CONTROL)
					e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
					e1:SetValue(entry.controler)
					e1:SetReset(RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD-RESET_TEMP_REMOVE-RESET_TURN_SET)
					base.RegisterEffect(tc, e1, true)
				end
			end
		end
		return res
	end

	-- provide Card.GetFlipEffect to retrieve the registered flip effect of a card
    Card.GetFlipEffect = function(c)
        local cid = c:GetCode()
        local list = flip_effect_list[cid]
        if not list then return nil end
        for _, e in ipairs(list) do
            if e:GetHandler() == c then
                return e
            end
        end
        return nil
    end

end	

--condition of EVENT_DAMAGE_STEP_END + this monster is releate to battle + opponent monster destroyed by battle
function Auxiliary.dserodcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local bc=c:GetBattleTarget()
	if bc==nil then return false end
	if bc:IsReason(REASON_BATTLE) then return true end
	--旧裁定：战斗破坏确定后在伤害步骤结束前被异次元的女战士/异次元的战士等效果移走（非破坏），仍视为战斗破坏了对方怪兽
	return bc:IsStatus(STATUS_BATTLE_DESTROYED) and not bc:IsReason(REASON_DESTROY)
end

--禁止令(43711255)旧裁定公共方法，说明见 ygopro_old/禁止令旧裁定整理.md
--每次禁止令处理时登记 {card=禁止令, code=宣言卡号, fid=其效果的FieldID}
Auxiliary.__kinshi_list = Auxiliary.__kinshi_list or {}
function Auxiliary.KinshiHasLabel(c,code,label)
	for _,l in ipairs({c:GetFlagEffectLabel(code)}) do
		if l==label then return true end
	end
	return false
end
function Auxiliary.KinshiRegister(kc,code,fid)
	kc:RegisterFlagEffect(43711255,RESET_EVENT+RESETS_STANDARD,0,1,fid)
	table.insert(Auxiliary.__kinshi_list,{card=kc,code=code,fid=fid})
end
--该次禁止令是否仍在场上生效
function Auxiliary.KinshiAlive(en)
	local kc=en.card
	return kc:IsLocation(LOCATION_SZONE) and kc:IsFaceup() and not kc:IsDisabled()
		and Auxiliary.KinshiHasLabel(kc,43711255,en.fid)
end
--c 相对于某次禁止令的状态：0=不受影响 1=禁止化 2=禁止令处理时在场、之后回到手卡或卡组（仅离场时的诱发可发动）
function Auxiliary.KinshiStatus(en,c)
	if not c:IsOriginalCodeRule(en.code) then return 0 end
	if c:IsOnField() then
		return c:GetRealFieldID()>en.fid and 1 or 0
	end
	--禁止令处理时已在场的卡：直接送去墓地后不受影响（10/10/23、08/06/19、08/06/20），回手卡或卡组时的诱发有效（13/04/12）
	if Auxiliary.KinshiHasLabel(c,43711255,en.fid) and c:IsPreviousLocation(LOCATION_ONFIELD) then
		if c:IsLocation(LOCATION_GRAVE) then return 0 end
		if c:IsLocation(LOCATION_HAND+LOCATION_DECK+LOCATION_EXTRA) then return 2 end
	end
	return 1
end
--由禁止令卡本身查它当前这次生效对 c 的状态
function Auxiliary.KinshiStatusByHandler(kc,c)
	local list=Auxiliary.__kinshi_list
	for i=#list,1,-1 do
		local en=list[i]
		if en.card==kc and Auxiliary.KinshiAlive(en) then
			return Auxiliary.KinshiStatus(en,c)
		end
	end
	return 0
end
--c 是否被任一生效中的禁止令禁止化
function Auxiliary.KinshiForbidden(c)
	for _,en in ipairs(Auxiliary.__kinshi_list) do
		if Auxiliary.KinshiAlive(en) and Auxiliary.KinshiStatus(en,c)>=1 then return true end
	end
	return false
end
--改卡名效果 e 是否因禁止令而不适用：要变成的卡名正被宣言，且该卡不是禁止令处理前就在场
function Auxiliary.KinshiNameBlocked(e)
	local list=Auxiliary.__kinshi_list
	if #list==0 then return false end
	local c=e:GetHandler()
	local v=e:GetValue()
	if type(v)=="function" then v=v(e,c) end
	if type(v)~="number" then return false end
	for _,en in ipairs(list) do
		if en.code==v and Auxiliary.KinshiAlive(en) and not (c:IsOnField() and c:GetRealFieldID()<en.fid) then
			return true
		end
	end
	return false
end
--离场时的诱发效果对应的事件
function Auxiliary.KinshiLeaveEvent(code)
	return code==EVENT_LEAVE_FIELD or code==EVENT_TO_HAND or code==EVENT_TO_DECK
end

--召唤被无效计次（旧裁定），说明见 ygopro_old/召唤无效计次旧裁定整理.md
--每个玩家本回合：sum=被无效的通常召唤 flip=被无效的反转召唤 sp=被无效的召唤规则特招+发动成功但没特招出来的效果
--custom[计数器ID][活动类型]=事件发生时已判定的次数，不保留可变Card对象
function Auxiliary.NegActState(p)
	local s=Auxiliary.__neg_act
	local turn=Duel.GetTurnCount()
	if not s or s.turn~=turn then
		s={turn=turn}
		for i=0,1 do
			s[i]={sum=0,flip=0,sp=0,custom={}}
		end
		Auxiliary.__neg_act=s
	end
	return s[p]
end
function Auxiliary.NegActExtra(p,atype)
	if p~=0 and p~=1 then return 0 end
	local st=Auxiliary.NegActState(p)
	if atype==ACTIVITY_SUMMON or atype==ACTIVITY_NORMALSUMMON then return st.sum end
	if atype==ACTIVITY_FLIPSUMMON then return st.flip end
	if atype==ACTIVITY_SPSUMMON then return st.sp end
	return 0
end
--自定义计数器：查询只读已固定的历史结果，不再次运行过滤器
function Auxiliary.NegActCustomExtra(id,p,atype)
	if p~=0 and p~=1 then return 0 end
	local counts=Auxiliary.NegActState(p).custom[id]
	return counts and counts[atype] or 0
end
function Auxiliary.NegActAddCards(st,atype,eg)
	--与Core一样，在活动发生时对已注册的过滤器判定；后注册不追溯。
	for id,filters in pairs(Auxiliary.__custom_act_filter or {}) do
		local f=filters[atype]
		if f then
			for tc in aux.Next(eg) do
				if not f(tc) then
					st.custom[id]=st.custom[id] or {}
					st.custom[id][atype]=(st.custom[id][atype] or 0)+1
				end
			end
		end
	end
end
function Auxiliary.NegActRegister()
	if Auxiliary.__neg_act_registered then return end
	Auxiliary.__neg_act_registered=true
	Auxiliary.__neg_act_pending={}
	local function reg(code,op)
		local ge=Effect.GlobalEffect()
		ge:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge:SetCode(code)
		ge:SetOperation(op)
		Duel.RegisterEffect(ge,0)
	end
	--通常召唤被无效：算进行过召唤、通常召唤（真红眼飞龙 09/02/11）
	reg(EVENT_SUMMON_NEGATED,function(e,tp,eg,ep,ev,re,r,rp)
		local st=Auxiliary.NegActState(ep)
		st.sum=st.sum+1
		Auxiliary.NegActAddCards(st,ACTIVITY_SUMMON,eg)
		Auxiliary.NegActAddCards(st,ACTIVITY_NORMALSUMMON,eg)
	end)
	reg(EVENT_FLIP_SUMMON_NEGATED,function(e,tp,eg,ep,ev,re,r,rp)
		local st=Auxiliary.NegActState(ep)
		st.flip=st.flip+1
		Auxiliary.NegActAddCards(st,ACTIVITY_FLIPSUMMON,eg)
	end)
	--召唤规则的特殊召唤被无效：算进行过特殊召唤（壶 11/02/09、后援战士 10/01/06）
	reg(EVENT_SPSUMMON_NEGATED,function(e,tp,eg,ep,ev,re,r,rp)
		local st=Auxiliary.NegActState(ep)
		st.sp=st.sp+1
		Auxiliary.NegActAddCards(st,ACTIVITY_SPSUMMON,eg)
	end)
	--带特殊召唤的效果：发动被无效不算（壶 11/02/09、11/02/11）；发动成功但没特招出来（效果被无效、处理失败）算（壶 11/02/09、11/01/16）
	reg(EVENT_CHAINING,function(e,tp,eg,ep,ev,re,r,rp)
		if Duel.GetOperationInfo(ev,CATEGORY_SPECIAL_SUMMON) then
			Auxiliary.__neg_act_pending[ev]={p=rp,before=Auxiliary.GetActivityCountRaw(rp,ACTIVITY_SPSUMMON)}
		else
			Auxiliary.__neg_act_pending[ev]=nil
		end
	end)
	reg(EVENT_CHAIN_NEGATED,function(e,tp,eg,ep,ev,re,r,rp)
		Auxiliary.__neg_act_pending[ev]=nil
	end)
	reg(EVENT_CHAIN_SOLVED,function(e,tp,eg,ep,ev,re,r,rp)
		local pd=Auxiliary.__neg_act_pending[ev]
		if not pd then return end
		Auxiliary.__neg_act_pending[ev]=nil
		--真的特招成功了，核心本身已计数，不重复计
		if Auxiliary.GetActivityCountRaw(pd.p,ACTIVITY_SPSUMMON)<=pd.before then
			local st=Auxiliary.NegActState(pd.p)
			st.sp=st.sp+1
		end
	end)
end

--非公开区域自身必发诱发补偿（2012-09-21改判前旧裁定，见 _docs/old-rulings/非公开区域诱发核查/IMPLEMENTATION-PLAN.md）
--阶段1显式白名单：仅作用于已核对的具体卡号+事件，不全局劫持所有诱发
Auxiliary.__nonpub_optin = Auxiliary.__nonpub_optin or {
	[15341821] = { [EVENT_TO_GRAVE] = true }, -- 蒲公英狮
	[26202165] = { [EVENT_TO_GRAVE] = true }, -- 三眼怪
	[58996430] = { [EVENT_TO_GRAVE] = true }, -- 光道兽 沃尔夫（自体特召对照）
}
Auxiliary.__nonpub_relay_meta = Auxiliary.__nonpub_relay_meta or setmetatable({}, { __mode = "k" })
Auxiliary.__nonpub_probed = Auxiliary.__nonpub_probed or setmetatable({}, { __mode = "k" })
Auxiliary.__nonpub_pending = Auxiliary.__nonpub_pending or {}
Auxiliary.__nonpub_seq = Auxiliary.__nonpub_seq or 0

function Auxiliary.NonPublicIsHidden(c)
	local loc = c:GetLocation()
	if loc == LOCATION_DECK then return true end
	if (loc == LOCATION_HAND or loc == LOCATION_EXTRA) and not c:IsPosition(POS_FACEUP) then
		return true
	end
	return false
end

function Auxiliary.NonPublicEnsureGlobal()
	if Auxiliary.__nonpub_global_registered then return end
	Auxiliary.__nonpub_global_registered = true
	local ge = Effect.GlobalEffect()
	ge:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
	ge:SetCode(EVENT_CHAIN_END)
	ge:SetOperation(Auxiliary.NonPublicDispatch)
	Duel.RegisterEffect(ge, 0)
	--回合边界兜底清空，防止异常中断遗留
	local ge2 = Effect.GlobalEffect()
	ge2:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
	ge2:SetCode(EVENT_PHASE_START + PHASE_DRAW)
	ge2:SetOperation(function()
		Auxiliary.__nonpub_pending = {}
	end)
	Duel.RegisterEffect(ge2, 0)
end

function Auxiliary.NonPublicDispatch(e, tp, eg, ep, ev, re, r, rp)
	local batch = Auxiliary.__nonpub_pending
	if not batch or #batch == 0 then return end
	Auxiliary.__nonpub_pending = {}
	local raw_reg = Auxiliary.__nonpub_base_register or Card.RegisterEffect
	for i = 1, #batch do
		local rec = batch[i]
		local c = rec.card
		if c and Auxiliary.NonPublicIsHidden(c) then
			local cur_loc = c:GetLocation()
			local relay_code = (cur_loc == LOCATION_HAND) and EVENT_TO_HAND or EVENT_TO_DECK
			Auxiliary.__nonpub_seq = Auxiliary.__nonpub_seq + 1
			local token = Auxiliary.__nonpub_seq
			local orig_eff = rec.orig_eff
			local te = orig_eff:Clone()
			Auxiliary.__nonpub_relay_meta[te] = rec
			te:SetCode(relay_code)
			local p1, p2 = orig_eff:GetProperty()
			te:SetProperty(bit.bor(p1 or 0, EFFECT_FLAG_EVENT_PLAYER), p2 or 0)
			te:SetCondition(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2)
				return ev2 == token
			end)
			local orig_cost = orig_eff:GetCost()
			if orig_cost then
				te:SetCost(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2, chk)
					return orig_cost(e2, tp2, rec.eg, rec.ep, rec.ev, rec.re, rec.r, rec.rp, chk)
				end)
			end
			local orig_tg = orig_eff:GetTarget()
			te:SetTarget(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2, chk, chkc)
				if chk == 0 then
					if orig_tg then
						return orig_tg(e2, tp2, rec.eg, rec.ep, rec.ev, rec.re, rec.r, rec.rp, chk, chkc)
					end
					return true
				end
				if orig_tg then
					orig_tg(e2, tp2, rec.eg, rec.ep, rec.ev, rec.re, rec.r, rec.rp, chk, chkc)
				end
				--释放人工卡片关联：防止透破拔/天罚误操作非公开区卡片，并使自体特召类结算时 IsRelateToEffect 为 false
				e2:GetHandler():ReleaseEffectRelation(e2)
			end)
			local orig_op = orig_eff:GetOperation()
			if orig_op then
				te:SetOperation(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2)
					return orig_op(e2, tp2, rec.eg, rec.ep, rec.ev, rec.re, rec.r, rec.rp)
				end)
			end
			te:SetReset(RESET_CHAIN)
			raw_reg(c, te, true)
			Duel.RaiseSingleEvent(c, relay_code, rec.re, rec.r, rec.rp, rec.orig_tp, token)
		end
	end
end

function Auxiliary.NonPublicTriggerAttach(c, orig_eff, raw_reg)
	Auxiliary.__nonpub_probed[orig_eff] = true
	local e_code = orig_eff:GetCode()
	local probe = Effect.CreateEffect(c)
	probe:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_CONTINUOUS)
	probe:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	probe:SetCode(e_code)
	probe:SetOperation(function(pe, tp, eg, ep, ev, re, r, rp)
		if Duel.GetCurrentChain() == 0 then return end
		local hc = pe:GetHandler()
		--触发瞬间已在非公开区的原生已放行，无需补偿
		if Auxiliary.NonPublicIsHidden(hc) then return end
		local orig_tp
		if orig_eff:IsHasProperty(EFFECT_FLAG_EVENT_PLAYER) and (ep == 0 or ep == 1) then
			orig_tp = ep
		elseif hc:IsReason(REASON_TEMPORARY) then
			orig_tp = hc:GetPreviousControler()
		else
			orig_tp = hc:GetControler()
		end
		local orig_con = orig_eff:GetCondition()
		if orig_con and not orig_con(orig_eff, orig_tp, eg, ep, ev, re, r, rp) then
			return
		end
		Auxiliary.NonPublicEnsureGlobal()
		Auxiliary.__nonpub_pending[#Auxiliary.__nonpub_pending + 1] = {
			card = hc,
			orig_eff = orig_eff,
			orig_loc = hc:GetLocation(),
			orig_tp = orig_tp,
			eg = eg,
			ep = ep,
			ev = ev,
			re = re,
			r = r,
			rp = rp,
		}
	end)
	raw_reg(c, probe, true)
end
