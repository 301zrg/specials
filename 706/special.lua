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

	-- Core 在复制期间以接收卡执行来源脚本的 initial_effect，GetOwner 也可能是接收卡。
	-- 仅在此同步调用内保留来源，返回后恢复外层复制上下文。
	local copySource = {}
	local function trackCopy(fn)
		return function(c, code, ...)
			local previous = copySource[c]
			copySource[c] = code
			local ok, result = pcall(fn, c, code, ...)
			copySource[c] = previous
			if not ok then error(result, 0) end
			return result
		end
	end
	Card.CopyEffect = trackCopy(Card.CopyEffect)
	Card.ReplaceEffect = trackCopy(Card.ReplaceEffect)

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
        local res = base.RegisterEffect(c, e, forced)
		--旧裁定（2012-09-21改判前）：公开区域满足条件的自身必发诱发，发动前移入非公开区域仍按原位置发动
		if e and e.GetCode and e:IsHasType(EFFECT_TYPE_SINGLE) and e:IsHasType(EFFECT_TYPE_TRIGGER_F)
			and not Auxiliary.__nonpub_relay_meta[e] and e:GetOwner() == c and e:GetHandler() == c then
			local cid = copySource[c]
			if not cid and not c:IsStatus(STATUS_COPYING_EFFECT) then cid = c:GetOriginalCode() end
			local ev_map = Auxiliary.__nonpub_optin[cid]
			if ev_map and ev_map[e:GetCode()] then
				Auxiliary.NonPublicTriggerAttach(c, e, cid)
			elseif cid == 84926738 and e:GetCode() == EVENT_FLIP then
				Auxiliary.NonPublicSenninFlip(c, e)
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

--非公开区域自身必发诱发补偿（2012-09-21改判前旧裁定，见 _docs/old-rulings/非公开区域诱发核查/IMPLEMENTATION-PLAN.md）
--显式白名单：仅作用于已核对的具体卡号+事件，不全局劫持所有诱发
Auxiliary.__nonpub_optin = Auxiliary.__nonpub_optin or {
	-- EVENT_TO_GRAVE
	[1804528] = { [EVENT_TO_GRAVE] = true }, -- 诅咒之棺
	[3891471] = { [EVENT_TO_GRAVE] = true }, -- 念力调整
	[4941482] = { [EVENT_TO_GRAVE] = true }, -- 密探蜘蛛
	[6903857] = { [EVENT_TO_GRAVE] = true }, -- 强力破坏者
	[7623640] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的导师 塞鲁利
	[8730435] = { [EVENT_TO_GRAVE] = true }, -- 剑斗兽的斗器 恶魔之盾
	[9373534] = { [EVENT_TO_GRAVE] = true }, -- 风魔手里剑
	[10489311] = { [EVENT_TO_GRAVE] = true }, -- 英雄奖章
	[11021521] = { [EVENT_TO_GRAVE] = true }, -- 招财猫王
	[11159464] = { [EVENT_TO_GRAVE] = true }, -- 霍普异虫
	[11324436] = { [EVENT_TO_GRAVE] = true }, -- 电蛇
	[11548522] = { [EVENT_TO_GRAVE] = true }, -- 迷犬 小栗子
	[12160911] = { [EVENT_TO_GRAVE] = true }, -- 灾厄之像
	[13108445] = { [EVENT_TO_GRAVE] = true }, -- 宝石骑士·蓝玉
	[13314457] = { [EVENT_TO_GRAVE] = true }, -- 深海大鳗
	[13455953] = { [EVENT_TO_GRAVE] = true }, -- 极星灵 矮人
	[13944422] = { [EVENT_TO_GRAVE] = true }, -- 贪食龙
	[14730606] = { [EVENT_TO_GRAVE] = true }, -- 常春藤束缚
	[15169262] = { [EVENT_TO_GRAVE] = true }, -- 熔岩炎树海的妖女
	[15341821] = { [EVENT_TO_GRAVE] = true }, -- 蒲公英狮
	[16226786] = { [EVENT_TO_GRAVE] = true }, -- 深渊的暗杀者
	[17589298] = { [EVENT_TO_GRAVE] = true }, -- 纳祭之剑
	[18282103] = { [EVENT_TO_GRAVE] = true }, -- 魔轰神兽 甘纳许
	[19439119] = { [EVENT_TO_GRAVE] = true }, -- 魔轰神 克露丝
	[19959742] = { [EVENT_TO_GRAVE] = true }, -- 遗式贝
	[23558733] = { [EVENT_TO_GRAVE] = true }, -- 凤凰石蒜花
	[24221808] = { [EVENT_TO_GRAVE] = true }, -- 精神超载恶魔
	[24643836] = { [EVENT_TO_GRAVE] = true }, -- 扰乱魔术
	[25343017] = { [EVENT_TO_GRAVE] = true }, -- 寡默的念力祭司
	[25407406] = { [EVENT_TO_GRAVE] = true }, -- 剑斗兽的斗器 短剑
	[25847467] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的刺客 卡其
	[26202165] = { [EVENT_TO_GRAVE] = true }, -- 三眼怪
	[26533075] = { [EVENT_TO_GRAVE] = true }, -- 保安球
	[28143906] = { [EVENT_TO_GRAVE] = true }, -- 霞谷的大怪鸟
	[32539892] = { [EVENT_TO_GRAVE] = true }, -- 伊比
	[32619583] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的军神 希尔瓦
	[33413638] = { [EVENT_TO_GRAVE] = true }, -- 蟑螂骑士
	[33731070] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的尖兵 贝基
	[34004470] = { [EVENT_TO_GRAVE] = true }, -- 大土星
	[34193084] = { [EVENT_TO_GRAVE] = true }, -- 来自黑暗的恐怖
	[34230233] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的龙神 格拉法
	[34664411] = { [EVENT_TO_GRAVE] = true }, -- 幸运之铁斧
	[35618486] = { [EVENT_TO_GRAVE] = true }, -- 侵入魔鬼的先锐
	[36039163] = { [EVENT_TO_GRAVE] = true }, -- 企鹅骑士
	[36042004] = { [EVENT_TO_GRAVE] = true }, -- 小角龙
	[36484016] = { [EVENT_TO_GRAVE] = true }, -- 奇迹同调融合
	[36870345] = { [EVENT_TO_GRAVE] = true }, -- 龙骑兵团-小标枪龙
	[37457534] = { [EVENT_TO_GRAVE] = true }, -- 古代的机械战车
	[41160595] = { [EVENT_TO_GRAVE] = true }, -- 神召魔法
	[41859700] = { [EVENT_TO_GRAVE] = true }, -- 燃藻
	[43002864] = { [EVENT_TO_GRAVE] = true }, -- 爬虫妖女守卫者
	[43906884] = { [EVENT_TO_GRAVE] = true }, -- 黑羽-地雷
	[46037213] = { [EVENT_TO_GRAVE] = true }, -- 守护者·特莱斯
	[46710683] = { [EVENT_TO_GRAVE] = true }, -- 黑羽-银盾之密史脱拉
	[46967601] = { [EVENT_TO_GRAVE] = true }, -- 诅咒纸符
	[47297616] = { [EVENT_TO_GRAVE] = true }, -- 光与暗之龙
	[47766694] = { [EVENT_TO_GRAVE] = true }, -- 荒野的大龙卷
	[48716139] = { [EVENT_TO_GRAVE] = true }, -- 草薙剑
	[48948935] = { [EVENT_TO_GRAVE] = true }, -- 假面魔兽 死亡护法师
	[50278554] = { [EVENT_TO_GRAVE] = true }, -- 废铁双生龙
	[50418970] = { [EVENT_TO_GRAVE] = true }, -- 灵魂火阵
	[51232472] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的策士 格林
	[52496105] = { [EVENT_TO_GRAVE] = true }, -- 剑斗兽的斗器 护臂
	[52824910] = { [EVENT_TO_GRAVE] = true }, -- 帝王翔风龙
	[56223084] = { [EVENT_TO_GRAVE] = true }, -- 针弹翻车鱼
	[56399890] = { [EVENT_TO_GRAVE] = true }, -- 魔轰神兽 凯希
	[56460688] = { [EVENT_TO_GRAVE] = true }, -- 异次元隔离机
	[57116033] = { [EVENT_TO_GRAVE] = true }, -- 羽翼栗子球
	[57793869] = { [EVENT_TO_GRAVE] = true }, -- 邪神 抹灭者
	[58324930] = { [EVENT_TO_GRAVE] = true }, -- 破戒僧 鸾亲
	[58551308] = { [EVENT_TO_GRAVE] = true }, -- 暗黑使魔
	[58996430] = { [EVENT_TO_GRAVE] = true }, -- 光道兽 沃尔夫
	[59965151] = { [EVENT_TO_GRAVE] = true }, -- 死体守卫者
	[60228941] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的术师 丝诺
	[62499965] = { [EVENT_TO_GRAVE] = true }, -- Z-ONE
	[62950604] = { [EVENT_TO_GRAVE] = true }, -- 沉默的念力男巫
	[63665875] = { [EVENT_TO_GRAVE] = true }, -- 哥布林僵尸
	[64047146] = { [EVENT_TO_GRAVE] = true }, -- 独角兽之角
	[64306248] = { [EVENT_TO_GRAVE] = true }, -- 骷髅颜瓢虫
	[64379430] = { [EVENT_TO_GRAVE] = true }, -- 终焉之精灵
	[65169794] = { [EVENT_TO_GRAVE] = true }, -- 黑项链
	[65810489] = { [EVENT_TO_GRAVE] = true }, -- 黄金邪神像
	[67048711] = { [EVENT_TO_GRAVE] = true }, -- 7
	[67227834] = { [EVENT_TO_GRAVE] = true }, -- 魔术咒文书
	[69750546] = { [EVENT_TO_GRAVE] = true }, -- 火山鹿弹
	[70054514] = { [EVENT_TO_GRAVE] = true }, -- 暗海救生圈
	[70821187] = { [EVENT_TO_GRAVE] = true }, -- 再生木乃伊
	[70969517] = { [EVENT_TO_GRAVE] = true }, -- 幻兽 巨岩蜥
	[71200730] = { [EVENT_TO_GRAVE] = true }, -- 出于黑暗的绝望
	[71616908] = { [EVENT_TO_GRAVE] = true }, -- 宝石骑士·紫晶
	[73648243] = { [EVENT_TO_GRAVE] = true }, -- 沙沼怪
	[74115234] = { [EVENT_TO_GRAVE] = true }, -- 八尺勾玉
	[75041269] = { [EVENT_TO_GRAVE] = true }, -- 幽狱之时计塔
	[75043725] = { [EVENT_TO_GRAVE] = true }, -- 冥界的使者
	[75560629] = { [EVENT_TO_GRAVE] = true, [EVENT_REMOVE] = true }, -- 打火石
	[75673220] = { [EVENT_TO_GRAVE] = true }, -- 龙口花
	[76614003] = { [EVENT_TO_GRAVE] = true }, -- 暗黑修理师
	[76774528] = { [EVENT_TO_GRAVE] = true }, -- 废铁龙
	[77330185] = { [EVENT_TO_GRAVE] = true }, -- XX-剑士 加尔塞姆
	[78004197] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的武神 高尔德
	[79080761] = { [EVENT_TO_GRAVE] = true }, -- 巨石终极龙
	[79126789] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的狩人 布劳
	[79718768] = { [EVENT_TO_GRAVE] = true }, -- 急转直下
	[79814787] = { [EVENT_TO_GRAVE] = true }, -- 传说的白石
	[82888408] = { [EVENT_TO_GRAVE] = true }, -- 魔轰神兽 刻耳柏拉
	[83239739] = { [EVENT_TO_GRAVE] = true }, -- 牡蛎大王
	[84177693] = { [EVENT_TO_GRAVE] = true }, -- 神圣天使
	[84926738] = { [EVENT_TO_GRAVE] = true }, -- 雷仙人
	[84932271] = { [EVENT_TO_GRAVE] = true }, -- 贾特里克普斯异虫
	[85087012] = { [EVENT_TO_GRAVE] = true }, -- 卡片炮击士
	[85166216] = { [EVENT_TO_GRAVE] = true }, -- 恩惠之像
	[85771019] = { [EVENT_TO_GRAVE] = true }, -- 堕天使 阿斯蒙蒂斯
	[90654356] = { [EVENT_TO_GRAVE] = true }, -- 暗黑翼龙
	[91250514] = { [EVENT_TO_GRAVE] = true }, -- 绕舌怪
	[91580102] = { [EVENT_TO_GRAVE] = true }, -- 爬虫妖怒
	[92361635] = { [EVENT_TO_GRAVE] = true }, -- 原子废铁龙
	[92450185] = { [EVENT_TO_GRAVE] = true }, -- 限速解除
	[94667532] = { [EVENT_TO_GRAVE] = true }, -- 机械犬 小栗子
	[95453143] = { [EVENT_TO_GRAVE] = true }, -- 百眼龙
	[95750695] = { [EVENT_TO_GRAVE] = true }, -- 超二重召唤
	[97651498] = { [EVENT_TO_GRAVE] = true }, -- 魔轰神 路里
	[98495314] = { [EVENT_TO_GRAVE] = true }, -- 执念之剑
	[99013397] = { [EVENT_TO_GRAVE] = true }, -- 剑斗兽的斗器 长戟
	[99070951] = { [EVENT_TO_GRAVE] = true }, -- 念之少女
	[99458769] = { [EVENT_TO_GRAVE] = true }, -- 暗黑界的魔神 雷恩
	-- EVENT_DESTROYED
	[131182] = { [EVENT_DESTROYED] = true }, -- 奇迹反转士
	[7736719] = { [EVENT_DESTROYED] = true }, -- 空气循环机
	[13995824] = { [EVENT_DESTROYED] = true }, -- 流电双角兽
	[15935204] = { [EVENT_DESTROYED] = true }, -- 风暴召唤师
	[16751086] = { [EVENT_DESTROYED] = true }, -- 暖虫
	[21908319] = { [EVENT_DESTROYED] = true }, -- 平庸鬼的自爆装置
	[39892082] = { [EVENT_DESTROYED] = true }, -- 气球蜥蜴
	[41517968] = { [EVENT_DESTROYED] = true }, -- 元素英雄 暗辉侠
	[45801022] = { [EVENT_DESTROYED] = true }, -- 电气狐猴
	[46897277] = { [EVENT_DESTROYED] = true }, -- 电气狐
	[64163367] = { [EVENT_DESTROYED] = true }, -- 「A」细胞培养装置
	[79798060] = { [EVENT_DESTROYED] = true }, -- 地缚神 卡拉伊瓦
	[83039729] = { [EVENT_DESTROYED] = true }, -- 六武众的师范
	-- EVENT_LEAVE_FIELD
	[2377034] = { [EVENT_LEAVE_FIELD] = true }, -- 新炎狱刺猬
	[4404099] = { [EVENT_LEAVE_FIELD] = true }, -- 潜伏海底的深海龙
	[10875327] = { [EVENT_LEAVE_FIELD] = true }, -- 地缚神 阿斯利亚·皮斯科
	[18096222] = { [EVENT_LEAVE_FIELD] = true }, -- 二重推进器
	[20686759] = { [EVENT_LEAVE_FIELD] = true }, -- 变形斗士·老式发动机
	[24943456] = { [EVENT_LEAVE_FIELD] = true }, -- 科技属 强力角斗士
	[29612557] = { [EVENT_LEAVE_FIELD] = true }, -- 旋风回力镖
	[40854197] = { [EVENT_LEAVE_FIELD] = true }, -- 元素英雄 绝对零度侠
	[43642620] = { [EVENT_LEAVE_FIELD] = true }, -- 猛犸僵尸
	[47126872] = { [EVENT_LEAVE_FIELD] = true }, -- 时空警察
	[58185394] = { [EVENT_LEAVE_FIELD] = true }, -- 巨大平庸鬼
	[63789924] = { [EVENT_LEAVE_FIELD] = true }, -- 盗贼的烟玉
	[94303232] = { [EVENT_LEAVE_FIELD] = true }, -- 阻碍星
	[98239899] = { [EVENT_LEAVE_FIELD] = true }, -- 附锁链的爆弹
	[98558751] = { [EVENT_LEAVE_FIELD] = true }, -- 科技属 奇妙魔术师
	-- EVENT_RELEASE
	[16268841] = { [EVENT_RELEASE] = true }, -- 卓尔加
	[48505422] = { [EVENT_RELEASE] = true }, -- 真六武众-竹刀
	[55818463] = { [EVENT_RELEASE] = true }, -- 死王 巫妖大君
	[72237166] = { [EVENT_RELEASE] = true }, -- 帝王的牲祭
	-- EVENT_BE_MATERIAL
	[11287364] = { [EVENT_BE_MATERIAL] = true }, -- 速攻扳手骑士
	[15653824] = { [EVENT_BE_MATERIAL] = true }, -- 骷髅骑士
	[25652655] = { [EVENT_BE_MATERIAL] = true }, -- 变更同调士
	[31175914] = { [EVENT_BE_MATERIAL] = true }, -- 攻击吸取者
	[34659866] = { [EVENT_BE_MATERIAL] = true }, -- 暗海救生艇
	[37300735] = { [EVENT_BE_MATERIAL] = true }, -- 科技属 喷气猎鹰
	[40348946] = { [EVENT_BE_MATERIAL] = true }, -- 高超同调士
	[43014054] = { [EVENT_BE_MATERIAL] = true }, -- 恶狂战士
	[49808196] = { [EVENT_BE_MATERIAL] = true }, -- 代谢吸食怪
	[52900379] = { [EVENT_BE_MATERIAL] = true }, -- 黑羽-追风之艾莉婕
	[58685438] = { [EVENT_BE_MATERIAL] = true }, -- 二角兽
	[73837870] = { [EVENT_BE_MATERIAL] = true }, -- 阳光妖精
	[92676637] = { [EVENT_BE_MATERIAL] = true }, -- 调和支援士
	[94079037] = { [EVENT_BE_MATERIAL] = true }, -- 采矿鼹鼠
	[96182448] = { [EVENT_BE_MATERIAL] = true }, -- 氮素同调士
	-- EVENT_REMOVE
	[28297833] = { [EVENT_REMOVE] = true }, -- 死灵之颜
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
		-- 雷仙人只在反转效果实际处理后获得资格。公开除外由原生送墓诱发处理。
		if rec.sennin and rec.had_flag and c:IsLocation(LOCATION_REMOVED) and c:IsFaceup() then
			c:RegisterFlagEffect(84926738, RESET_EVENT + RESETS_STANDARD + RESET_CHAIN + RESET_PHASE + PHASE_END, 0, 1)
		elseif (not rec.sennin or rec.had_flag) and Auxiliary.NonPublicIsHidden(c) then
			local cur_loc = c:GetLocation()
			local relay_code = (cur_loc == LOCATION_HAND) and EVENT_TO_HAND or EVENT_TO_DECK
			Auxiliary.__nonpub_seq = Auxiliary.__nonpub_seq + 1
			local token = Auxiliary.__nonpub_seq
			local orig_eff = rec.orig_eff
			local te = orig_eff:Clone()
			Auxiliary.__nonpub_relay_meta[te] = rec
			te:SetCode(relay_code)
			te:SetLabel(table.unpack(rec.labels))
			te:SetLabelObject(rec.label_object)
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
				local result = Auxiliary.NonPublicTarget(rec, orig_tg, e2, tp2, chk, chkc)
				if chk == 0 then return result end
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

-- 雷仙人 C1 反转，C2 解放，C3 移出墓地。此时原 flipop 会回复但已不能挂原标记。
function Auxiliary.NonPublicSenninFlip(c, e)
	if Auxiliary.__nonpub_probed[e] then return end
	Auxiliary.__nonpub_probed[e] = true
	local operation = e:GetOperation()
	e:SetOperation(function(te, ...)
		operation(te, ...)
		for _, rec in ipairs(Auxiliary.__nonpub_pending) do
			if rec.sennin and rec.card == c then
				rec.had_flag = true
				break
			end
		end
	end)
end

-- 移区会清除翻转标记、装备和素材信息。仅在用到这些数据的中继上替换相应检查。
function Auxiliary.NonPublicSnapshot(rec, cid)
	local c = rec.card
	if cid == 84926738 then
		if not c:IsPreviousLocation(LOCATION_ONFIELD) then return false end
		rec.sennin = true
		rec.had_flag = c:GetFlagEffect(cid) ~= 0
	elseif cid == 94667532 then
		rec.victim = c:IsReason(REASON_BATTLE) and PLAYER_ALL or 1 - rec.orig_tp
		rec.damage = 1000
	elseif cid == 3891471 or cid == 84932271 or cid == 58551308 then
		if c:GetFlagEffect(cid) == 0 then return false end
		rec.had_flag = true
		if cid == 3891471 then rec.damage = c:GetFlagEffectLabel(cid) * 400 end
	elseif cid == 15935204 or cid == 43642620 or cid == 58185394 then
		rec.victim = c:GetPreviousControler()
		rec.damage = cid == 15935204 and c:GetAttack() or (cid == 43642620 and 1900 or 2500)
	elseif cid == 20686759 then
		rec.equip_damage = math.max(0, c:GetPreviousEquipTarget():GetBaseAttack())
	elseif cid == 40348946 or cid == 43014054 then
		rec.sync = c:GetReasonCard()
		-- 里侧再翻开会刷新 FieldID，真正离场重入才需要丢弃原关联。
		rec.sync_id = rec.sync:GetRealFieldID()
		rec.requires_sync = cid == 40348946
	elseif cid == 16268841 then
		rec.tribute = c:GetReasonCard()
		if not rec.tribute then return false end
	end
	return true
end

function Auxiliary.NonPublicTarget(rec, target, e, tp, chk, chkc)
	if rec.sync then
		local tc = rec.sync
		local valid = tc:GetRealFieldID() == rec.sync_id and tc:IsFaceup() and tc:IsLocation(LOCATION_MZONE)
		if chk == 0 then return not rec.requires_sync or valid end
		if valid then Duel.SetTargetCard(tc) end
		if not rec.requires_sync then
			Duel.SetTargetPlayer(rec.rp)
			Duel.SetTargetParam(2000)
			Duel.SetOperationInfo(0, CATEGORY_DAMAGE, nil, 0, rec.rp, 2000)
		end
	elseif rec.damage then
		if chk == 0 then return true end
		local p = rec.victim or tp
		Duel.SetTargetPlayer(p)
		Duel.SetTargetParam(rec.damage)
		Duel.SetOperationInfo(0, CATEGORY_DAMAGE, nil, 0, p, rec.damage)
	elseif rec.equip_damage then
		if chk == 0 then return true end
		e:SetLabel(rec.equip_damage)
		Duel.SetOperationInfo(0, CATEGORY_DAMAGE, nil, 0, PLAYER_ALL, rec.equip_damage)
	elseif chk == 0 and not chkc and (rec.had_flag or rec.tribute) then
		return rec.had_flag or rec.success
	elseif target then
		return target(e, tp, rec.eg, rec.ep, rec.ev, rec.re, rec.r, rec.rp, chk, chkc)
	else
		return true
	end
end

-- 卓尔加的原检查依赖本次上级召唤成功或盖放事件，连锁结束时 CheckEvent 已失效。
function Auxiliary.NonPublicWatchTribute()
	if Auxiliary.__nonpub_tribute then return end
	Auxiliary.__nonpub_tribute = true
	for _, code in ipairs({EVENT_SUMMON_SUCCESS, EVENT_MSET}) do
		local watch = Effect.GlobalEffect()
		watch:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
		watch:SetCode(code)
		watch:SetOperation(function(e, tp, eg)
			for _, rec in ipairs(Auxiliary.__nonpub_pending) do
				if rec.tribute and eg and eg:IsContains(rec.tribute) then rec.success = true end
			end
		end)
		Duel.RegisterEffect(watch, 0)
	end
end

-- 只在原生条件成立时记录一次。念力祭司等的条件会消费标签，不能在第二个探针里再调用。
function Auxiliary.NonPublicTriggerAttach(c, orig_eff, cid)
	if Auxiliary.__nonpub_probed[orig_eff] then return end
	Auxiliary.__nonpub_probed[orig_eff] = true
	Auxiliary.NonPublicEnsureGlobal()
	if cid == 16268841 then Auxiliary.NonPublicWatchTribute() end
	local condition = orig_eff:GetCondition()
	orig_eff:SetCondition(function(e, tp, eg, ep, ev, re, r, rp)
		if condition and not condition(e, tp, eg, ep, ev, re, r, rp) then return false end
		-- 单卡后续 Clone 可能沿用这个条件，不能替副本登记本次事件。
		if e ~= orig_eff or Duel.GetCurrentChain() == 0 or Auxiliary.NonPublicIsHidden(c) then
			return true
		end
		if e:IsHasProperty(EFFECT_FLAG_EVENT_PLAYER) and (ep == 0 or ep == 1) then
			tp = ep
		elseif c:IsReason(REASON_TEMPORARY) then
			tp = c:GetPreviousControler()
		end
		local rec = {
			card = c, orig_eff = e, orig_loc = c:GetLocation(), orig_tp = tp,
			eg = eg, ep = ep, ev = ev, re = re, r = r, rp = rp,
			labels = {e:GetLabel()}, label_object = e:GetLabelObject(),
		}
		if Auxiliary.NonPublicSnapshot(rec, cid) then
			Auxiliary.__nonpub_pending[#Auxiliary.__nonpub_pending + 1] = rec
		end
		return true
	end)
end
