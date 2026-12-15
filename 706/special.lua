-- 解决光道武僧踢反转怪的问题跟反转召唤被神警不算场上送墓的问题
Auxiliary.__flip_effect_list = Auxiliary.__flip_effect_list or {}
Auxiliary.__dserod_seq = Auxiliary.__dserod_seq or 0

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
	base.GetLocationCountFromEx = Duel.GetLocationCountFromEx
	base.GetMZoneCount = Duel.GetMZoneCount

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

	-- 硫酸のたまった落とし穴 (10/12/29)：同一连锁中反转后又盖回，原诱发仍可发动。
	local function allowResetFlipTrigger(e)
		if not e:IsHasType(EFFECT_TYPE_SINGLE) or not e:IsHasType(EFFECT_TYPE_TRIGGER_F|EFFECT_TYPE_TRIGGER_O)
			or e:IsHasProperty(EFFECT_FLAG_SET_AVAILABLE) then return end
		local prop,prop2 = e:GetProperty()
		e:SetProperty(prop|EFFECT_FLAG_SET_AVAILABLE,prop2)
		-- SET_AVAILABLE 也会放行里侧除外。仅在核对原反转效果的发动资格时检查区域与关联。
		local target = e:GetTarget()
		e:SetTarget(function(te,tp,eg,ep,ev,re,r,rp,chk,chkc)
			if chk==0 and not chkc and te:GetCode()==EVENT_FLIP then
				local tc = te:GetHandler()
				if tc:IsFacedown() and (not tc:IsLocation(LOCATION_MZONE) or not tc:IsRelateToEffect(te)) then
					return false
				end
			end
			if target then return target(te,tp,eg,ep,ev,re,r,rp,chk,chkc) end
			return chk==0 and not chkc
		end)
	end

	--hook RegisterEffect 以将注册的反转效果全部放进自行维护的数组中并且将离场不去原区域的效果全部加上反转召唤被神警则不触发的条件
    Card.RegisterEffect = function(c, e, forced)
		--召唤被无效计次的全局监听，第一次有卡注册效果时登记一次
		Auxiliary.NegActRegister()
		if e and e.GetCode then
			local e_code = e:GetCode()
			if e_code == EVENT_FLIP then
				allowResetFlipTrigger(e)
				local cid = c:GetCode()
				flip_effect_list[cid] = flip_effect_list[cid] or {}
				table.insert(flip_effect_list[cid], e)
			elseif e_code == EVENT_PHASE+PHASE_END then
				local condition = e:GetCondition()
				if condition and (condition == Auxiliary.SpiritReturnConditionForced
						or condition == Auxiliary.SpiritReturnConditionOptional) then
					-- Retain the standard Spirit return effect through temporary banishment (09/01/13).
					e:SetReset(RESET_EVENT+RESETS_WITHOUT_TEMP_REMOVE+RESET_MSCHANGE+RESET_PHASE+PHASE_END)
				end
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
			elseif e_code == EVENT_DAMAGE_STEP_END
				and e:GetLabel() == 65703851
				and e:IsHasType(EFFECT_TYPE_SINGLE)
				and e:IsHasType(EFFECT_TYPE_TRIGGER_O + EFFECT_TYPE_TRIGGER_F) then
				--旧裁定：相杀时视为在场上发动的 aux.dserodcon 类效果，控制权转移后进对方墓地/表侧除外区时应由离场前控制者发动
				Auxiliary.__dserod_seq = Auxiliary.__dserod_seq + 1
				local custom_code = EVENT_CUSTOM + 0x08000000 + Auxiliary.__dserod_seq
				local old_cond = e:GetCondition()
				local old_tg = e:GetTarget()
				local e3 = e:Clone()
				local p1, p2 = e:GetProperty()
				local add_flag = EFFECT_FLAG_EVENT_PLAYER
				if e:IsHasType(EFFECT_TYPE_TRIGGER_O) then
					add_flag = add_flag | EFFECT_FLAG_DELAY
				end
				e3:SetProperty((p1 or 0) | add_flag, p2 or 0)
				e3:SetCode(custom_code)
				e3:SetCondition(aux.TRUE)
				if old_tg then
					e3:SetTarget(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2, chk, chkc)
						if chkc or chk == 0 then
							return old_tg(e2, tp2, eg2, ep2, ev2, re2, r2, rp2, chk, chkc)
						end
						local res = old_tg(e2, tp2, eg2, ep2, ev2, re2, r2, rp2, chk, chkc)
						local np1, np2 = e2:GetProperty()
						e2:SetProperty((np1 or 0) | add_flag, np2 or 0)
						return res
					end)
				end
				local e_relay = e:Clone()
				e_relay:SetDescription(0)
				e_relay:SetCategory(0)
				e_relay:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_CONTINUOUS)
				e_relay:SetProperty(EFFECT_FLAG_CANNOT_DISABLE + EFFECT_FLAG_UNCOPYABLE)
				e_relay:SetCode(EVENT_DAMAGE_STEP_END)
				e_relay:SetRange(0)
				e_relay:SetLabel(0)
				e_relay:SetTarget(aux.TRUE)
				e_relay:SetCondition(function(re_e, tp2, eg2, ep2, ev2, re2, r2, rp2)
					local hc = re_e:GetHandler()
					if not hc:IsLocation(LOCATION_GRAVE + LOCATION_REMOVED) then return false end
					if hc:IsLocation(LOCATION_REMOVED) and not hc:IsFaceup() then return false end
					local p = hc:GetPreviousControler()
					if p == hc:GetControler() then return false end
					return old_cond == nil or old_cond(e3, p, eg2, ep2, ev2, re2, r2, rp2)
				end)
				e_relay:SetOperation(function(re_e, tp2, eg2, ep2, ev2, re2, r2, rp2)
					local hc = re_e:GetHandler()
					local p = hc:GetPreviousControler()
					Duel.RaiseSingleEvent(hc, custom_code, re2, r2, rp2, p, ev2)
				end)
				e:SetCondition(function(e2, tp2, eg2, ep2, ev2, re2, r2, rp2)
					local hc = e2:GetHandler()
					if not (hc:IsOnField() or hc:IsPreviousControler(hc:GetControler())) then return false end
					return old_cond == nil or old_cond(e2, tp2, eg2, ep2, ev2, re2, r2, rp2)
				end)
				base.RegisterEffect(c, e3, forced)
				base.RegisterEffect(c, e_relay, forced)
				return base.RegisterEffect(c, e, forced)
			end
		end
        return base.RegisterEffect(c, e, forced)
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

	--皇帝斗技场(35059553)旧裁定：记录 GetLocationCountFromEx / GetMZoneCount 临时 swap 前双方怪兽数，
	--避免嵌合要塞龙等以对方怪兽为素材时把斗技场控制者怪兽数临时置 0 误判为斗技场不适用
	Duel.GetLocationCountFromEx = function(tp, rp, mg, ...)
		if mg ~= nil and Auxiliary.__kaiser_orig_mzone == nil and Duel.IsPlayerAffectedByEffect(tp, EFFECT_KAISER_COLOSSEUM) then
			local prev = Auxiliary.__kaiser_orig_mzone
			Auxiliary.__kaiser_orig_mzone = {
				[0] = Duel.GetFieldGroupCount(0, LOCATION_MZONE, 0),
				[1] = Duel.GetFieldGroupCount(1, LOCATION_MZONE, 0),
			}
			local ok, r1, r2 = pcall(base.GetLocationCountFromEx, tp, rp, mg, ...)
			Auxiliary.__kaiser_orig_mzone = prev
			if not ok then error(r1, 0) end
			return r1, r2
		end
		return base.GetLocationCountFromEx(tp, rp, mg, ...)
	end
	Duel.GetMZoneCount = function(tp, mg, ...)
		if mg ~= nil and Auxiliary.__kaiser_orig_mzone == nil and Duel.IsPlayerAffectedByEffect(tp, EFFECT_KAISER_COLOSSEUM) then
			local prev = Auxiliary.__kaiser_orig_mzone
			Auxiliary.__kaiser_orig_mzone = {
				[0] = Duel.GetFieldGroupCount(0, LOCATION_MZONE, 0),
				[1] = Duel.GetFieldGroupCount(1, LOCATION_MZONE, 0),
			}
			local ok, r1, r2 = pcall(base.GetMZoneCount, tp, mg, ...)
			Auxiliary.__kaiser_orig_mzone = prev
			if not ok then error(r1, 0) end
			return r1, r2
		end
		return base.GetMZoneCount(tp, mg, ...)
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
