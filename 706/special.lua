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
	base.CreateEffect = Effect.CreateEffect
	-- 一次性懒挂载仪式工厂包装：AddRitualProcUltimate 内先调 Effect.CreateEffect 再调 RitualUltimateOperation，
	-- 首次创建效果时 procedure.lua 已加载完毕，立刻包装 Auxiliary.RitualUltimateOperation 并还原原函数，
	-- 彻底保证 31 张通用仪式魔法无论首卡或常规加载均 100% 参数等价且零重复包装。
	Effect.CreateEffect = function(c)
		Effect.CreateEffect = base.CreateEffect
		if Auxiliary.ProofRitualHook then Auxiliary.ProofRitualHook() end
		return base.CreateEffect(c)
	end

	-- CalculateDamage skips the Core's normal pre-flip battle-position snapshot.
	local calculateDamage, getBattlePosition = Duel.CalculateDamage, Card.GetBattlePosition
	-- Both flags survive this battle's trip to the grave/banishment, but expire
	-- at the real end of the damage step or when a card returns to the field.
	local reset = RESET_EVENT+RESET_TOFIELD+RESET_TEMP_REMOVE+RESET_OVERLAY+RESET_MSCHANGE
		+RESET_PHASE+PHASE_DAMAGE+PHASE_BATTLE+PHASE_END
	local forcedPosition, attackPosition = 8687195, 60406591
	local calculating = false
	local tracking = false
	local function markAttack(c)
		if not c then return end
		c:ResetFlagEffect(attackPosition)
		if c:IsPosition(POS_FACEUP_ATTACK) then
			c:RegisterFlagEffect(attackPosition, reset+RESET_TURN_SET, 0, 1)
		end
	end
	local function listen(code, operation)
		local effect = Effect.GlobalEffect()
		effect:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		effect:SetCode(code)
		effect:SetOperation(operation)
		Duel.RegisterEffect(effect, 0)
	end

	-- Only Velo and Sinister Seeds need the declaration and subsequent changes.
	function Auxiliary.TrackBattleAttackPosition()
		if tracking then return end
		tracking = true
		listen(EVENT_ATTACK_ANNOUNCE, function()
			markAttack(Duel.GetAttacker())
		end)
		listen(EVENT_BE_BATTLE_TARGET, function()
			markAttack(Duel.GetAttackTarget())
		end)
		local function check(c)
			if c and not c:IsPosition(POS_FACEUP_ATTACK) then c:ResetFlagEffect(attackPosition) end
		end
		listen(EVENT_BATTLE_START, function()
			check(Duel.GetAttacker())
			check(Duel.GetAttackTarget())
		end)
		listen(EVENT_CHANGE_POS, function(e,tp,eg)
			for c in Auxiliary.Next(eg) do check(c) end
		end)
		listen(EVENT_ATTACK_DISABLED, function()
			local a, d = Duel.GetAttacker(), Duel.GetAttackTarget()
			if a then a:ResetFlagEffect(attackPosition) end
			if d then d:ResetFlagEffect(attackPosition) end
		end)
	end

	local function snapshot(c, fresh)
		if c then
			local pos = base.GetPosition(c)
			local marker
			if tracking and fresh and pos == POS_FACEUP_ATTACK and c:GetFlagEffect(attackPosition)==0 then
				marker = c:RegisterFlagEffect(attackPosition, reset+RESET_TURN_SET, 0, 1)
			end
			return c:RegisterFlagEffect(forcedPosition, reset, 0, 1, pos), marker
		end
	end
	Duel.CalculateDamage = function(attacker, ...)
		local target, newAttack = ...
		if select("#", ...) == 0 or Auxiliary.GetValueType(attacker) ~= "Card"
			or (target ~= nil and Auxiliary.GetValueType(target) ~= "Card") then
			return calculateDamage(attacker, ...)
		end
		local current = Duel.GetAttacker()
		if attacker == target or (not newAttack and (calculating or current and current:GetFlagEffect(forcedPosition)>0))
			or not attacker:IsLocation(LOCATION_MZONE) or (target and not target:IsLocation(LOCATION_MZONE)) then
			return calculateDamage(attacker, target, newAttack)
		end
		local outer = calculating
		local a, attackMarker = snapshot(attacker, newAttack or attacker ~= current)
		local d, targetMarker = snapshot(target, newAttack or target ~= Duel.GetAttackTarget())
		calculating = true
		local ok, err = pcall(calculateDamage, attacker, target, newAttack)
		calculating = outer
		if not ok then
			a:Reset()
			if d then d:Reset() end
			if attackMarker then attackMarker:Reset() end
			if targetMarker then targetMarker:Reset() end
			error(err, 0)
		end
	end
	Card.GetBattlePosition = function(c)
		local phase = Duel.GetCurrentPhase()
		if (phase == PHASE_DAMAGE or phase == PHASE_DAMAGE_CAL)
			and (c == Duel.GetAttacker() or c == Duel.GetAttackTarget())
			and (c:IsLocation(LOCATION_MZONE) or c:IsReason(REASON_BATTLE) and c:IsPreviousLocation(LOCATION_MZONE)) then
			local pos = select(-1, c:GetFlagEffectLabel(forcedPosition))
			if pos then return pos end
		end
		return getBattlePosition(c)
	end

	function Auxiliary.WasInAttackThroughoutBattle(c)
		return c:GetFlagEffect(attackPosition)>0 and c:GetBattlePosition() == POS_FACEUP_ATTACK
			and c:IsPreviousPosition(POS_FACEUP_ATTACK)
	end

	function Auxiliary.WasFaceupBeforeLeaving(c)
		if c:IsReason(REASON_BATTLE) then
			return bit.band(c:GetBattlePosition(), POS_FACEUP) ~= 0
		end
		return c:IsPreviousPosition(POS_FACEUP)
	end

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

-- 1103 结算时的证明。只在单卡确定本步骤必须处理后调用，不接管选卡或查询。
Auxiliary.Proof=Auxiliary.Proof or {}
do
local P=Auxiliary.Proof
-- 1103-201103-v3, !2011.3.1。按构筑名算上限，效果是否命中仍由单卡用当前名判断。
local limits={
	[72989439]=0,[82301904]=0,[40737112]=0,[44910027]=0,[21593977]=0,[33184167]=0,[34853266]=0,[78010363]=0,
	[14878871]=0,[34124316]=0,[78706415]=0,[69015963]=0,[3078576]=0,[31560081]=0,[34206604]=0,[56570271]=0,
	[8131171]=0,[20663556]=0,[4031928]=0,[12580477]=0,[17375316]=0,[18144506]=0,[19613556]=0,[23557835]=0,
	[42829885]=0,[44763025]=0,[46411259]=0,[55144522]=0,[60682203]=0,[74191942]=0,[79571449]=0,[85602018]=0,
	[87910978]=0,[29762407]=0,[34906152]=0,[41482598]=0,[57953380]=0,[45986603]=0,[69243953]=0,[70828912]=0,
	[3280747]=0,[17484499]=0,[28566710]=0,[35316708]=0,[57728570]=0,[83555666]=0,[61740673]=0,[63519819]=0,
	[32646477]=0,[7391448]=0,[7902349]=1,[8124921]=1,[44519536]=1,[70903634]=1,[98777036]=1,[65192027]=1,
	[44330098]=1,[40044918]=1,[92826944]=1,[41470137]=1,[28297833]=1,[37742478]=1,[423585]=1,[85215458]=1,
	[2009101]=1,[33396948]=1,[95503687]=1,[26202165]=1,[80344569]=1,[4906301]=1,[31305911]=1,[15341821]=1,
	[16226786]=1,[33508719]=1,[33420078]=1,[96782886]=1,[1475311]=1,[2295440]=1,[32807846]=1,[37520316]=1,
	[42703248]=1,[43040603]=1,[45809008]=1,[53129443]=1,[58577036]=1,[72302403]=1,[72892473]=1,[81439173]=1,
	[83764718]=1,[94886282]=1,[46052429]=1,[14087893]=1,[23171610]=1,[48976825]=1,[67723438]=1,[73915051]=1,
	[3136426]=1,[27970830]=1,[66957584]=1,[77565204]=1,[91351370]=1,[52687916]=1,[50321796]=1,[15800838]=1,
	[27174286]=1,[32723153]=1,[36468556]=1,[44095762]=1,[46652477]=1,[53582587]=1,[64697231]=1,[17078030]=1,
	[85742772]=1,[93016201]=1,[97077563]=1,[41420027]=1,[57774843]=2,[59509952]=2,[9411399]=2,[14943837]=2,
	[48686504]=2,[85087012]=2,[23205979]=2,[3659803]=2,[72405967]=2,[98494543]=2,[5318639]=2,[91623717]=2,
	[22046459]=2,[29401950]=2,[29843091]=2,[53567095]=2,[62279055]=2,[84749824]=2,
}
local aliases={[295517]=22702055,[13857930]=17732278,[27927359]=76812113,[54415063]=76812113,[78734254]=17955766,[80316585]=76812113,[91932350]=76812113}
local function name(code)
	return aliases[code] or code
end
function P.Known(c)
	return c:IsPublic() or (c:IsLocation(LOCATION_HAND) and c:IsHasEffect(EFFECT_PUBLIC))
end
function P.Public(p)
	local loc=LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED+LOCATION_HAND+LOCATION_EXTRA
	local g=Duel.GetFieldGroup(p,loc,loc)
	local hosts=Duel.GetFieldGroup(p,LOCATION_MZONE,LOCATION_MZONE)
	for c in aux.Next(hosts) do
		if c:GetOverlayCount()>0 then g:Merge(c:GetOverlayGroup()) end
	end
	return g:Filter(function(c)
		return c:GetOwner()==p and c:GetOriginalType()&TYPE_TOKEN==0
			and (c:IsLocation(LOCATION_OVERLAY) or P.Known(c))
	end,nil)
end
function P.CountCopy(counts,p,c)
	if c:GetOwner()~=p or c:GetOriginalType()&TYPE_TOKEN~=0 then return end
	local id=name(c:GetOriginalCode())
	counts[id]=(counts[id] or 0)+1
end
function P.Counts(p)
	local counts={}
	for c in aux.Next(P.Public(p)) do P.CountCopy(counts,p,c) end
	return counts
end
function P.Left(counts,id)
	id=name(id)
	return (limits[id] or 3)-(counts[id] or 0)
end
function P.Possible(p,id)
	return P.Left(P.Counts(p),id)>0
end
function P.Unknown(p,loc)
	local g=Duel.GetFieldGroup(p,loc,0)
	return g:GetCount()-g:FilterCount(P.Known,nil)
end
-- 持牌者与查看者分开指定。主组只发给查看者，盖怪不翻面、不洗。
function P.Show(p,viewer,loc,shuffleExtra)
	local g=Duel.GetFieldGroup(p,loc,0)
	if not g:IsExists(function(c) return not P.Known(c) end,1,nil) then return end
	if loc==LOCATION_MZONE then g=g:Filter(Card.IsFacedown,nil) end
	Duel.ConfirmCards(viewer,g)
	if loc==LOCATION_HAND then Duel.ShuffleHand(p)
	elseif loc==LOCATION_DECK then Duel.ShuffleDeck(p)
	elseif loc==LOCATION_EXTRA and shuffleExtra then Duel.ShuffleExtra(p) end
end
function P.HandDeck(p,viewer)
	P.Show(p,viewer,LOCATION_HAND)
	P.Show(p,viewer,LOCATION_DECK)
end
-- 连锁破坏、连锁除外：全部移动结束后再按实际公开副本判定，同一区域只发一次。
function P.Copies(p,viewer,names,remove)
	local g=Group.CreateGroup()
	for id,loc in pairs(names) do
		g:Merge(Duel.GetMatchingGroup(Card.IsCode,p,loc,0,nil,name(id)))
	end
	if g:GetCount()>0 then
		if remove then
			Duel.BreakEffect()
			Duel.Remove(g,POS_FACEUP,REASON_EFFECT)
		else
			Duel.Destroy(g,REASON_EFFECT)
		end
	end
	local counts=P.Counts(p)
	local show=0
	for id,loc in pairs(names) do
		if P.Left(counts,id)>0 then show=show|loc end
	end
	if show&LOCATION_EXTRA~=0 then P.Show(p,viewer,LOCATION_EXTRA,true) end
	if show&LOCATION_HAND~=0 then P.HandDeck(p,viewer) end
end
-- 11/04/14 两卡均处理额外同名。按本次效果使用的名称判断，不按改名前的实体种类。
-- v3 中仅存在于额外的构筑名。海洋海豚、闪烁青苔各与一张主组卡同名。
local extraNames={}
for _,id in ipairs({
	698785,900787,1412158,1546123,1641882,1945387,2111707,2203790,
	2322421,2403771,2504891,2766877,2772236,2956282,3366982,3429238,
	3642509,3897065,3989465,4290468,4796100,5014629,5128859,5309481,
	5368615,5600127,6021033,6150044,6588580,6602300,6840573,7243511,
	7391448,7841112,8310162,8327462,8611007,9012916,9293977,9653271,
	9888196,9910360,10002346,10248389,10365322,10526791,10755984,10920352,
	11411223,11502550,11901678,12533811,12652643,12986807,13108445,13293158,
	13574687,13722870,13756293,13803864,13995824,14017402,14225239,15237615,
	16304628,16507828,16527176,17032740,17548456,17760003,17881964,18013090,
	19066538,19204398,19974580,20374351,21113684,21175632,21249921,21947653,
	22061412,22160245,22858242,23693634,23874409,23995346,24221808,24696097,
	24943456,25119460,25132288,25165047,25366484,25655502,25682811,25862681,
	25958491,26304459,26593852,27134689,27315304,27346636,28593363,28677304,
	29071332,29343734,29552709,29765339,29929832,29981921,30604579,30757396,
	31111109,31339260,31385077,31386180,31632536,31919988,31924889,32003338,
	32355828,32485271,32646477,32751480,32752319,33198837,33236860,33413279,
	33574806,33691040,33972299,34109611,34116027,35752363,35809262,35952884,
	36256625,36407615,37057012,37421579,37474917,37926346,37993923,38354937,
	39402797,39477584,39823987,39987164,40101111,40173854,40391316,40418351,
	40529384,40854197,41436536,41462083,41517968,41544074,42810973,43366227,
	43378048,43385557,43925870,43932460,44155002,44508094,45037489,45170821,
	45215453,45231177,45298492,45379225,45500495,46195773,46696593,46759931,
	47395382,47421985,47506081,47737087,47805931,48156348,48370501,48928529,
	48996569,49352945,49389523,49597193,49868263,50091196,50278554,50282757,
	50321796,51447164,51828629,52031567,52352005,52687916,52709508,53539634,
	53714009,54048462,54541900,54622031,54702678,54719828,54752875,55171412,
	55615891,55935416,56413937,56768355,56907389,58147549,58332301,58528964,
	58601383,58859575,59036972,59771339,59969392,60181553,60493189,60634565,
	60800381,61204971,62560742,62873545,63101919,63465535,63519819,63612442,
	64463828,64599569,65749035,65961683,66165755,66235877,66818682,66889139,
	66976526,67030233,67098114,67904682,67985943,68319538,68597372,68745629,
	69031175,69069911,69461394,69514125,69610924,70583986,70681994,70780151,
	70902743,71594310,71616908,71628381,72869010,72896720,72926163,73483491,
	73580471,74157028,74294676,74416224,74506079,74703140,74711057,74860293,
	75326861,75779210,75923050,75991898,76263644,76372778,76614340,76774528,
	76891401,76913983,77506119,78512663,79229522,80032567,80071763,80108118,
	80117527,80159717,80516007,80727036,81003500,81197327,81330115,81566151,
	83121692,83810690,84013237,84243274,84766279,85507811,85684223,86099788,
	86137485,86164529,86346643,86676862,86805855,87259077,87751584,88643579,
	88820235,89112729,89194103,89310929,90140980,90660762,90953320,90957527,
	91998119,92361635,93157004,93353691,93379652,93483212,94515289,94566432,
	94905343,95144193,95453143,95526884,95952802,95992081,96029574,97170107,
	97204936,97489701,97836203,98502113,98558751,98927491,99267150,99551425,
	99724761,99916754,
}) do extraNames[id]=true end
function P.CopyZone(id)
	id=name(id)
	if id==17955766 or id==17732278 then return LOCATION_HAND+LOCATION_DECK+LOCATION_EXTRA end
	if extraNames[id] then return LOCATION_EXTRA end
	return LOCATION_HAND+LOCATION_DECK
end

-- Core 以固定池卡号试算种族、属性、表示形式等限制，不创建实体或查询暗牌。
function P.IsKinshi(id)
	for _,en in ipairs(aux.__kinshi_list or {}) do
		if en.code==id and aux.KinshiAlive(en) then return true end
	end
	return false
end
function P.MatchCode(id,target)
	return id==target or name(id)==target or name(id)==name(target)
end
function P.CanSummon(p,id,pos,st,targetp)
	targetp=targetp or p
	-- 奇迹反转士已有表侧同名时不能再出。
	if id==131182 and Duel.IsExistingMatchingCard(function(c)
		return c:IsFaceup() and c:IsCode(id)
	end,targetp,LOCATION_ONFIELD,0,1,nil) then return false end
	if P.IsKinshi(id) then return false end
	return Duel.IsPlayerCanSpecialSummonMonster(p,id,nil,nil,nil,nil,nil,nil,nil,pos or POS_FACEUP,targetp,st or 0)
end
-- 卡组封锁和次元要塞兵器是区域效果，无法用没有位置的试算卡判断。
function P.Locked(code)
	local loc=code==1596508 and LOCATION_MZONE or LOCATION_SZONE
	return Duel.IsExistingMatchingCard(function(c)
		return c:IsFaceup() and c:IsCode(code) and not c:IsDisabled() and c:IsStatus(STATUS_EFFECT_ENABLED)
	end,0,loc,loc,1,nil)
end
function P.DeckSummon(p,ids,pos,exclude)
	if P.Locked(1149109) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<=0 or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	local counts=P.Counts(p)
	for _,id in ipairs(ids) do
		if id~=exclude and P.Left(counts,id)>0 and P.CanSummon(p,id,pos) then return true end
	end
	return false
end
end


-- 隐藏额外中的可能配方，仅用于判断还需要证明哪些区域。
-- 真正融合始终走各卡的 CheckFusionMaterial 和选材过程。
do
local P=Auxiliary.Proof
local function set(s) return function(c) return c:IsFusionSetCard(s) end end
local function attr(a) return function(c) return c:IsFusionAttribute(a) end end
local function race(r) return function(c) return c:IsRace(r) end end
local function synchro(r) return function(c) return c:IsFusionType(TYPE_SYNCHRO) and c:IsRace(r) end end
local syncDragon,syncPsychic,syncMage=synchro(RACE_DRAGON),synchro(RACE_PSYCHO),synchro(RACE_SPELLCASTER)
local function normalSync(c) return c:IsFusionType(TYPE_SYNCHRO) and not c:IsFusionType(TYPE_EFFECT) end
local function dual(c) return c:IsFusionType(TYPE_DUAL) end
local function fiend(c) return c:IsRace(RACE_FIEND) and c:IsLevelAbove(6) end
local function worm(c) return c:IsFusionSetCard(0x3e) and c:IsRace(RACE_REPTILE) end
local function roid(c) return c:IsFusionSetCard(0x16) and c:IsRace(RACE_MACHINE) end
local function neos(c) return c:IsFusionSetCard(0x9,0x1f,0x8) end
-- v3 的常规融合手续。数字是记名，函数是非记名。可变数量取能成立的最小组。
local recipes={
	[1412158]={92421852,38916461},
	[1546123]={70095154,70095154,70095154},
	[1641882]={38142739,83464209},
	[1945387]={set(0x3008),attr(ATTRIBUTE_FIRE)},
	[2504891]={28725004,42431843},
	[3366982]={88819587,64428736},
	[3642509]={set(0x3008),attr(ATTRIBUTE_WIND)},
	[3897065]={61538782,98049038,71218746,984114},
	[4796100]={5818798,77207191},
	[5368615]={18325492,44729197},
	[5600127]={73216412,46821314},
	[6150044]={25652259,90876561,64788463},
	[6602300]={race(RACE_MACHINE),race(RACE_PYRO)},
	[6840573]={98818516,15303296},
	[7243511]={87685879,71759912},
	[8327462]={3170832,732302},
	[9293977]={29172562,55444629},
	[9653271]={86088138,21817254},
	[9910360]={84451804,84451804,84451804},
	[10248389]={97023549,11460577},
	[10365322]={race(RACE_MACHINE),race(RACE_PYRO)},
	[10526791]={86188410,59793705},
	[11901678]={70781052,74677422},
	[12652643]={83104731,set(0x7),set(0x7)},
	[13108445]={27126980,set(0x1047)},
	[13293158]={21844576,86188410},
	[13722870]={46986414,45231177},
	[13756293]={17985575,62113340},
	[13803864]={27288416,27288416,27288416},
	[14017402]={syncDragon,race(RACE_WARRIOR)},
	[14225239]={79979666,21844576},
	[15237615]={5901497,64501875},
	[16304628]={set(0x3008),attr(ATTRIBUTE_EARTH)},
	[16507828]={94119974,38289717},
	[17881964]={53293545,75356564},
	[19066538]={98049915,2118022},
	[21113684]={syncMage,race(RACE_SPELLCASTER)},
	[21175632]={84080938,57579381},
	[21947653]={20721928,84327329},
	[22061412]={set(0x3008),attr(ATTRIBUTE_LIGHT)},
	[22160245]={58932615,21844576},
	[23995346]={89631139,89631139,89631139},
	[25366484]={35809262,20721928},
	[25655502]={93889755,13215230},
	[27134689]={42129512,78613627},
	[28593363]={81386177,69572024},
	[29343734]={21844576,58932615,84327329,79979666},
	[29929832]={93343894,94022093},
	[31111109]={set(0x9),set(0x1f),set(0x8),neos,neos},
	[31339260]={32274490,55550921},
	[32355828]={29491031,87564352},
	[32485271]={41392891,29802344},
	[32751480]={13039848,93221206},
	[32752319]={7602840,race(RACE_WARRIOR)},
	[33574806]={set(0x3008),attr(ATTRIBUTE_DARK)},
	[33691040]={42348802,2830619},
	[35752363]={62403074,71407486},
	[35809262]={21844576,58932615},
	[36256625]={44729197,71218746,99861526},
	[37057012]={64268668,64268668},
	[37421579]={36121917,96851799},
	[40101111]={syncPsychic,race(RACE_PSYCHO)},
	[40173854]={58314394,85448931},
	[40391316]={set(0xf),set(0xf)},
	[40418351]={41230939,77625948,3019642},
	[40854197]={set(0x8),attr(ATTRIBUTE_WATER)},
	[41436536]={21844576,58932615},
	[41462083]={71625222,88819587},
	[41517968]={20721928,89252153},
	[41544074]={15025844,22026707},
	[45170821]={set(0x8),set(0x8)},
	[45231177]={34460851,44287299},
	[46696593]={75582395,10202894},
	[46759931]={set(0x8),set(0x8),set(0x8)},
	[47737087]={58932615,84327329},
	[49597193]={54620698,set(0x1047)},
	[49868263]={75953262,67957315},
	[50282757]={84327329,58932615},
	[51828629]={89272878,10071456},
	[52031567]={79979666,84327329},
	[53539634]={78010363,26202165},
	[54541900]={56342351,92731455},
	[54622031]={29491031,66672569},
	[54702678]={roid,roid,roid,roid,roid},
	[54752875]={31786629,31786629},
	[55615891]={86188410,21844576},
	[56413937]={38942059,16899564},
	[56907389]={78010363,17358176},
	[58332301]={race(RACE_FIEND),race(RACE_ROCK)},
	[58528964]={32274490,40826495},
	[58601383]={97204936,normalSync},
	[59036972]={72842870,92944626},
	[60493189]={20721928,59793705},
	[61204971]={20721928,84327329},
	[62873545]={5405694,23995346},
	[63519819]={64631466,27125110},
	[64463828]={dual,dual},
	[64599569]={70095154,race(RACE_MACHINE)},
	[66235877]={93220472,16475472},
	[66889139]={6368038,28279543},
	[67985943]={set(0x1047),race(RACE_PYRO)},
	[68745629]={98266377,95362816},
	[70681994]={53153481,33064647},
	[71616908]={set(0x1047),race(RACE_AQUA)},
	[71628381]={25247218,58843503},
	[72869010]={99510761,28450915},
	[72926163]={89943723,race(RACE_WARRIOR)},
	[74157028]={70095154,70095154},
	[74506079]={worm,worm},
	[74703140]={41396436,7805359},
	[74711057]={37195861,75434695},
	[75923050]={92421852,38916461},
	[76263644]={83965310,17132130},
	[76614340]={91731841,set(0x1047)},
	[80071763]={52860176,38742075},
	[80516007]={1641882,75376965},
	[80727036]={71746462,65623423,17968114},
	[81003500]={86188410,89252153},
	[81197327]={58932615,79979666},
	[83121692]={21844576,20721928,79979666},
	[85684223]={23205979,59290628},
	[86099788]={71466592,88472456},
	[86164529]={20315854,17968114,86100785},
	[86346643]={89943723,set(0x2034)},
	[86676862]={58554959,fiend},
	[86805855]={11321183,47415292},
	[87751584]={81480460,25551951},
	[88820235]={41436536,20721928},
	[89112729]={70138455,94119974},
	[90140980]={12482652,42941100,79335209},
	[90660762]={74677422,64271667},
	[93379652]={set(0x1047),race(RACE_THUNDER)},
	[94566432]={87796900,20315854},
	[94905343]={5053103,68516705},
	[95144193]={60802233,52584282},
	[95952802]={90357090,43500484},
	[98502113]={46986414,78193831},
	[98927491]={24311595,36378213},
	[99267150]={race(RACE_DRAGON),race(RACE_DRAGON),race(RACE_DRAGON),race(RACE_DRAGON),race(RACE_DRAGON)},
	[99551425]={8471389,11384280},
	[99916754]={33198837,2956282},
}
local function index(ids)
	local t={}
	for _,id in ipairs(ids) do t[id]=true end
	return t
end
local targets={
	hero=index({
		1945387,3642509,10526791,14225239,16304628,22061412,25366484,29343734,
		31111109,33574806,35809262,40854197,41436536,41517968,47737087,52031567,
		55615891,60493189,61204971,68745629,72926163,74711057,81003500,81197327,
		83121692,88820235,
	}),
	gem=index({13108445,49597193,67985943,71616908,76614340,93379652}),
	machine=index({
		1412158,1546123,3897065,5368615,9293977,10365322,12652643,32752319,
		36256625,37057012,40418351,54702678,64599569,74157028,75923050,87751584,
		89112729,98927491,99551425,
	}),
	overload=index({40418351,64599569,87751584,99551425}),
	roid=index({3897065,36256625}),
	dragon=index({
		3366982,11901678,13756293,14017402,17881964,23995346,41462083,62873545,
		64463828,66235877,66889139,90660762,94566432,99267150,
	}),
	sync=index({14017402,21113684,40101111,58601383,99916754}),
	dark=index({
		6840573,13293158,21947653,22160245,25655502,50282757,58332301,72869010,
		80071763,86676862,
	}),
	calling=index({13293158,21947653,22160245,50282757,58332301,86676862}),
	instant=index({
		1641882,3366982,6840573,9653271,14225239,17881964,28593363,29929832,
		31339260,33691040,35752363,37421579,40173854,40391316,41544074,45231177,
		51828629,54541900,56907389,58528964,59036972,63519819,70681994,80516007,
		80727036,81197327,85684223,89112729,95952802,
	}),
	cyber=index({40418351}),
	named=index({
		732302,984114,2118022,2830619,3019642,3170832,5053103,5818798,
		5901497,6368038,7602840,7805359,8471389,10071456,10202894,11321183,
		11384280,11460577,12482652,13039848,13215230,15025844,15303296,16475472,
		16899564,17358176,17732278,17955766,17968114,17985575,18325492,20315854,
		20721928,21817254,21844576,22026707,23205979,24311595,25247218,25551951,
		25652259,26202165,27125110,27126980,27288416,28279543,28450915,28725004,
		29172562,29491031,29802344,31786629,32274490,33064647,34460851,36121917,
		36378213,37195861,38142739,38289717,38742075,38916461,38942059,40826495,
		41230939,41392891,41396436,41470137,42129512,42348802,42431843,42941100,
		43237273,43500484,44287299,44729197,46821314,46986414,47415292,51638941,
		52584282,52860176,53153481,53293545,54620698,54959865,55444629,55550921,
		56342351,57579381,58314394,58554959,58843503,58932615,59290628,59793705,
		60802233,61538782,62113340,62403074,62651957,64268668,64271667,64428736,
		64500000,64501875,64788463,65622692,65623423,66672569,67957315,68516705,
		69572024,70095154,70138455,70781052,71218746,71407486,71466592,71625222,
		71746462,71759912,72842870,73216412,74677422,75356564,75376965,75434695,
		75582395,75953262,77207191,77625948,78193831,78613627,78868776,79335209,
		79979666,80344569,81386177,81480460,83464209,84080938,84327329,84451804,
		85448931,86088138,86100785,86188410,87564352,87685879,87796900,88472456,
		88819587,89252153,89272878,89621922,89631139,89943723,90357090,90876561,
		91731841,92421852,92731455,92944626,93220472,93221206,93343894,93889755,
		94022093,94119974,95362816,96300057,96851799,97023549,98049038,98049915,
		98266377,98818516,99510761,99861526,
	}),
}
local noSub=index({1546123,6150044,9910360,10248389,13108445,32752319,36256625,37057012,49597193,49868263,66235877,74157028,76263644,76614340,80071763,86346643,99916754})
local extraOnly=index({1641882,2956282,23995346,33198837,35809262,41436536,45231177,58859575,78734254,91998119,97204936})
local function requiresExtra(f)
	return extraOnly[f] or f==normalSync or f==syncDragon or f==syncPsychic or f==syncMage
end

-- 每个位置只能用一张实体，记名代替最多一次。未知素材只计数量，不按身份挑出盖怪。
local function fits(p,slots,known,hand,deck,sets,counts,canSub)
	local hidden=hand+deck
	if #known+hidden+#sets<#slots then return false end
	local used,need={},{}
	local chosen=Group.CreateGroup()
	local room=Duel.GetLocationCountFromEx(p,p)>0
	local function match(k,rest,sub)
		if k>#slots then return room or Duel.GetLocationCountFromEx(p,p,chosen)>0 end
		local f=slots[k]
		local named=type(f)=="number"
		for _,c in ipairs(known) do
			if not used[c] then
				local ok=(named and c:IsFusionCode(f)) or (not named and f(c))
				if ok or (named and sub and c:IsHasEffect(EFFECT_FUSION_SUBSTITUTE)) then
					used[c]=true
					chosen:AddCard(c)
					if match(k+1,rest,sub and ok) then return true end
					chosen:RemoveCard(c)
					used[c]=nil
				end
			end
		end
		-- 只根据公开的持有者分配名额。借来的盖怪不占己方构筑上限。
		local function unseen(c)
			local own=named and (not c or c:GetOwner()==p)
			local left=c and rest or rest-1
			if (c or not requiresExtra(f)) and (not own or (need[f] or 0)<P.Left(counts,f)) then
				if own then need[f]=(need[f] or 0)+1 end
				if match(k+1,left,sub) then return true end
				if own then need[f]=need[f]-1 end
			end
			-- 代替素材的效果不能在卡组中适用。
			return named and sub and (c or hand>0) and match(k+1,left,false)
		end
		if rest>0 and unseen(nil) then return true end
		for _,c in ipairs(sets) do
			if not used[c] then
				used[c]=true
				chosen:AddCard(c)
				if unseen(c) then return true end
				chosen:RemoveCard(c)
				used[c]=nil
			end
		end
		return false
	end
	return match(1,hidden,canSub)
end
local function materials(p,mg,mask,shown)
	local known,sets={},{}
	for c in aux.Next(mg) do
		if c:IsLocation(LOCATION_GRAVE+LOCATION_REMOVED) or P.Known(c) or c:IsLocation(shown) then
			if c:IsCanBeFusionMaterial() then table.insert(known,c) end
		end
	end
	if mask&LOCATION_MZONE~=0 and shown&LOCATION_MZONE==0 then
		for c in aux.Next(Duel.GetMatchingGroup(Card.IsFacedown,p,LOCATION_MZONE,0,nil)) do table.insert(sets,c) end
	end
	local hand=mask&LOCATION_HAND~=0 and shown&LOCATION_HAND==0 and P.Unknown(p,LOCATION_HAND) or 0
	local deck=mask&LOCATION_DECK~=0 and shown&LOCATION_DECK==0 and P.Unknown(p,LOCATION_DECK) or 0
	return known,hand,deck,sets
end
function P.Fusion(e,p,mg,chain,kind,mask,remove)
	if not Duel.IsPlayerCanSpecialSummon(p) or P.Unknown(p,LOCATION_EXTRA)==0 then return end
	local banish=Duel.IsPlayerCanRemove(p)
	local normal=not remove or banish
	if not banish then chain=nil end
	if not normal and not chain then return end
	local counts=P.Counts(p)
	local st=kind=="calling" and SUMMON_VALUE_DARK_FUSION or SUMMON_TYPE_FUSION
	local shown=0
	local candidates={}
	local function possible(material,loc,visible)
		local known,hand,deck,sets=materials(p,material,loc,shown)
		if visible and hand+deck+#sets==0 then return false end
		local function test(id,fc)
			local slots=recipes[id]
			if not slots or (targets[kind] and not targets[kind][id]) then return false end
			if targets.calling[id] and kind~="calling" and kind~="dark" then return false end
			if fc then
				if not fc:IsCanBeSpecialSummoned(e,st,p,false,false) then return false end
			elseif P.Left(counts,id)<=0 or not P.CanSummon(p,id,POS_FACEUP,st) then return false end
			return fits(p,slots,known,hand,deck,sets,counts,kind~="cyber" and not noSub[id])
		end
		if visible then
			for _,fc in ipairs(candidates) do
				if test(fc:GetOriginalCode(),fc) then return true end
			end
		else
			for id in pairs(targets[kind] or recipes) do
				if test(id) then return true end
			end
		end
		return false
	end
	local all=LOCATION_HAND+LOCATION_MZONE+LOCATION_DECK
	if not ((normal and possible(mg,mask,false)) or (chain and possible(chain,all,false))) then return end
	P.Show(p,1-p,LOCATION_EXTRA)
	for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_EXTRA,0)) do
		if c:IsType(TYPE_FUSION) then table.insert(candidates,c) end
	end
	for _,loc in ipairs({LOCATION_HAND,LOCATION_MZONE,LOCATION_DECK}) do
		if P.Unknown(p,loc)>0 and ((normal and mask&loc~=0 and possible(mg,mask,true))
			or (chain and possible(chain,all,true))) then
			P.Show(p,1-p,loc)
			shown=shown|loc
			for c in aux.Next(Duel.GetFieldGroup(p,loc,0)) do
				if not P.Known(c) then P.CountCopy(counts,p,c) end
			end
		end
	end
end
-- 简易融合只可能从剩余的额外选怪。
function P.Instant(p)
	if Duel.GetLocationCountFromEx(p,p)<=0 or not Duel.IsPlayerCanSpecialSummon(p) then return end
	local counts=P.Counts(p)
	for id in pairs(targets.instant) do
		if P.Left(counts,id)>0 and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_FUSION) then
			P.Show(p,1-p,LOCATION_EXTRA)
			return
		end
	end
end
-- 融合破弃不进行融合，不允许以代替素材补记名。先看额外，再决定手牌能否改变结论。
function P.DiscardFusion(e,p,hand)
	if not Duel.IsPlayerCanSpecialSummon(p) or not Duel.IsPlayerCanSendtoGrave(p)
		or Duel.GetFieldGroupCount(p,LOCATION_HAND,0)==0 or P.Unknown(p,LOCATION_EXTRA)==0 then return end
	local counts=P.Counts(p)
	local unknown=P.Unknown(p,LOCATION_HAND)>0
	local function material(id)
		return targets.named[id] and ((unknown and P.Left(counts,id)>0 and P.CanSummon(p,id))
			or hand:IsExists(function(c) return P.Known(c) and c:IsCode(id) end,1,nil))
	end
	local function named(fc)
		if not fc:IsType(TYPE_FUSION) or not fc:IsAbleToGrave() then return false end
		for id in pairs(fc.material or {}) do if material(id) then return true end end
		return false
	end
	local possible=false
	for id in pairs(targets.named) do
		if material(id) then possible=true break end
	end
	if not possible then return end
	P.Show(p,1-p,LOCATION_EXTRA)
	if unknown and Duel.IsExistingMatchingCard(named,p,LOCATION_EXTRA,0,1,nil) then P.Show(p,1-p,LOCATION_HAND) end
end
end


-- 效果同调：全部实有目标均失败后，按公开素材检查 v3 池中的可能目标。
-- 不拿当前额外的内容推断对手已知的事实，也不为试算生成临时卡片。
do
local P=Auxiliary.Proof
local function set(s) return function(c) return c:IsSetCard(s) end end
local function attr(a) return function(c) return c:IsAttribute(a) end end
local function race(r) return function(c) return c:IsRace(r) end end
local function code(id) return function(c) return c:IsCode(id) end end
local function stype(t) return function(c) return c:IsSynchroType(t) end end
local function synchron(id) return function(c) return c:IsCode(id) or c:IsHasEffect(20932152) end end
local function nordic(s) return function(c) return c:IsSetCard(s) or c:IsHasEffect(61777313) end end
local function lv3(c) return c:IsLevel(3) end
-- 卡号、等级、调整条件、非调整条件、最少及最多非调整数。五种混合手续另判。
local synchros={
	{900787,6,race(RACE_DRAGON),race(RACE_WINDBEAST),1,5},
	{2203790,6,nil,set(0x100d),1,5},
	{2322421,8,synchron(71971554),nil,2,7},
	{2403771,7,nil,nil,1,6},
	{2772236,6,set(0xe),race(RACE_THUNDER),1,5},
	{2956282,6,attr(ATTRIBUTE_EARTH),attr(ATTRIBUTE_EARTH),1,5},
	{3429238,6,synchron(56286179),nil,1,5},
	{4290468,6,nil,nil,1,5},
	{5309481,6,code(33420078),race(RACE_ZOMBIE),1,5},
	{6021033,6,code(33420078),race(RACE_ZOMBIE),1,5},
	{6588580,8,code(68505803),attr(ATTRIBUTE_FIRE),1,7},
	{7841112,10,code(21159309),nil,2,2},
	{8310162,10,code(74509280),set(0x23),1,1},
	{8611007,6,nil,attr(ATTRIBUTE_FIRE),1,5},
	{9012916,8,nil,nil,1,7},
	{9888196,10,nil,nil,2,9},
	{10755984,7,nil,set(0x10),1,6},
	{12986807,6,nil,attr(ATTRIBUTE_FIRE),1,5},
	{13574687,3,code(6142213),nil,1,1},
	{13995824,7,race(RACE_BEAST),nil,1,6},
	{16527176,9,attr(ATTRIBUTE_EARTH),attr(ATTRIBUTE_EARTH),1,8},
	{17548456,10,set(0x22),race(RACE_DINOSAUR),2,9},
	{17760003,6,code(68505803),nil,1,5},
	{18013090,7,synchron(96182448),nil,1,6},
	{19204398,8,nil,nil,1,7},
	{19974580,6,nil,nil,1,5},
	{20374351,7,nil,attr(ATTRIBUTE_FIRE),1,6},
	{21249921,6,race(RACE_DRAGON),race(RACE_WINDBEAST),1,5},
	{22858242,7,attr(ATTRIBUTE_DARK),race(RACE_BEAST),1,1},
	{23693634,8,nil,nil,1,7},
	{23874409,7,nil,race(RACE_MACHINE),1,6},
	{24221808,9,race(RACE_PSYCHO),race(RACE_PSYCHO),2,8},
	{24696097,10,stype(TYPE_SYNCHRO),code(44508094),1,1},
	{24943456,5,nil,set(0x27),1,4},
	{25132288,8,nil,attr(ATTRIBUTE_LIGHT),1,7},
	{25165047,8,nil,code(2403771),1,1},
	{25682811,8,race(RACE_DRAGON),race(RACE_WINDBEAST),1,7},
	{25862681,7,nil,nil,1,6},
	{25958491,7,attr(ATTRIBUTE_LIGHT),nil,1,6},
	{26304459,7,attr(ATTRIBUTE_FIRE),race(RACE_PYRO),1,6},
	{26593852,5,nil,nil,1,4},
	{27315304,9,nil,nil,2,8},
	{29071332,4,nil,nil,1,3},
	{29552709,6,nil,set(0x10),1,5},
	{29765339,7,set(0xe),race(RACE_THUNDER),1,6},
	{29981921,5,race(RACE_WARRIOR),set(0x103d),1,4},
	{30604579,10,nordic(0x6042),nil,2,9},
	{30757396,8,nil,nil,1,7},
	{31385077,8,attr(ATTRIBUTE_LIGHT),attr(ATTRIBUTE_DARK),2,7},
	{31632536,5,nil,attr(ATTRIBUTE_FIRE),1,4},
	{31919988,4,attr(ATTRIBUTE_DARK),race(RACE_INSECT),1,1},
	{31924889,7,nil,race(RACE_SPELLCASTER),1,6},
	{33198837,5,attr(ATTRIBUTE_EARTH),attr(ATTRIBUTE_EARTH),1,4},
	{33236860,8,set(0x33),nil,2,7},
	{33413279,6,nil,race(RACE_SPELLCASTER),1,5},
	{33972299,6,code(68505803),attr(ATTRIBUTE_EARTH),1,5},
	{34109611,4,nil,set(0x10),1,3},
	{34116027,6,race(RACE_DRAGON),race(RACE_WINDBEAST),1,5},
	{35952884,12,stype(TYPE_SYNCHRO),stype(TYPE_SYNCHRO),2,11},
	{36407615,7,race(RACE_FIEND),nil,1,6},
	{37474917,5,nil,nil,1,4},
	{37993923,6,synchron(63977008),nil,1,5},
	{38354937,9,set(0x2),attr(ATTRIBUTE_DARK),1,8},
	{39402797,10,race(RACE_DRAGON),race(RACE_DRAGON),1,9},
	{39477584,10,set(0x35),nil,1,9},
	{39823987,8,code(78275321),nil,1,7},
	{40529384,7,nil,race(RACE_DRAGON),1,6},
	{42810973,7,synchron(63977008),nil,1,6},
	{43366227,7,nil,nil,1,6},
	{43385557,5,nil,nil,1,4},
	{43925870,7,code(68505803),attr(ATTRIBUTE_WIND),1,6},
	{43932460,7,attr(ATTRIBUTE_EARTH),attr(ATTRIBUTE_EARTH),1,6},
	{44155002,4,set(0x35),nil,1,3},
	{44508094,8,nil,nil,1,7},
	{45037489,8,synchron(19642774),nil,1,7},
	{45215453,7,nil,attr(ATTRIBUTE_LIGHT),1,6},
	{45298492,5,nil,nil,1,4},
	{45379225,7,nil,nil,1,6},
	{45500495,6,nil,race(RACE_PLANT),1,5},
	{46195773,6,synchron(67270095),nil,1,5},
	{47395382,5,set(0x35),nil,1,4},
	{47421985,6,code(68505803),attr(ATTRIBUTE_WATER),1,5},
	{48370501,7,attr(ATTRIBUTE_LIGHT),attr(ATTRIBUTE_LIGHT),1,6},
	{49389523,8,nil,race(RACE_BEAST),1,7},
	{50091196,2,nil,nil,1,1},
	{50278554,9,set(0x24),nil,1,8},
	{50321796,6,nil,nil,1,5},
	{51447164,10,stype(TYPE_SYNCHRO),stype(TYPE_SYNCHRO),1,9},
	{52352005,9,nil,attr(ATTRIBUTE_EARTH),1,8},
	{52687916,9,nil,nil,2,8},
	{52709508,7,set(0x2),nil,1,6},
	{53714009,6,nil,nil,1,5},
	{54048462,8,set(0x35),nil,1,7},
	{56768355,9,set(0x30),nil,1,8},
	{59771339,7,synchron(63977008),nil,1,6},
	{59969392,6,code(33420078),race(RACE_ZOMBIE),2,5},
	{60634565,6,set(0x3c),nil,1,5},
	{60800381,5,synchron(63977008),nil,1,4},
	{62560742,2,nil,nil,1,1},
	{63101919,6,nil,race(RACE_SPELLCASTER),1,5},
	{63465535,6,attr(ATTRIBUTE_DARK),race(RACE_INSECT),1,1},
	{63612442,7,nil,set(0x100d),1,6},
	{65749035,7,nil,attr(ATTRIBUTE_WATER),1,6},
	{65961683,5,nil,race(RACE_DINOSAUR),1,4},
	{66165755,8,set(0x2),nil,1,7},
	{66818682,6,code(78552773),nil,1,5},
	{66976526,8,nil,race(RACE_MACHINE),1,7},
	{67030233,10,code(21159309),nil,2,2},
	{67098114,10,nordic(0xa042),nil,2,9},
	{67904682,8,attr(ATTRIBUTE_DARK),race(RACE_MACHINE),1,7},
	{68319538,5,code(652362),set(0xc),1,4},
	{69031175,7,set(0x33),nil,1,6},
	{69461394,9,nil,nil,2,8},
	{69514125,8,nil,attr(ATTRIBUTE_LIGHT),1,7},
	{70583986,6,nil,attr(ATTRIBUTE_WATER),1,5},
	{70780151,8,nil,nil,1,7},
	{70902743,8,nil,nil,1,7},
	{72896720,8,attr(ATTRIBUTE_DARK),nil,1,7},
	{73483491,8,set(0x2),attr(ATTRIBUTE_WIND),1,7},
	{73580471,7,nil,nil,1,6},
	{74860293,8,synchron(63977008),nil,1,7},
	{75326861,7,race(RACE_FIEND),race(RACE_FIEND),1,6},
	{75779210,8,attr(ATTRIBUTE_LIGHT),nil,1,7},
	{75991898,5,nil,attr(ATTRIBUTE_FIRE),1,4},
	{76774528,8,nil,nil,1,7},
	{76891401,5,nil,lv3,1,1},
	{76913983,6,set(0x33),nil,1,5},
	{77506119,5,race(RACE_BEAST),nil,1,4},
	{80032567,7,nil,race(RACE_DINOSAUR),1,6},
	{80108118,7,nil,nil,1,6},
	{80159717,7,race(RACE_DRAGON),race(RACE_WINDBEAST),1,6},
	{83810690,5,nil,nil,1,4},
	{84766279,5,nil,set(0x10),1,4},
	{86137485,5,race(RACE_FIEND),nil,1,4},
	{87259077,7,nil,nil,1,6},
	{88643579,8,nil,attr(ATTRIBUTE_DARK),1,7},
	{89194103,4,set(0x35),nil,1,3},
	{89310929,7,nil,set(0x37),1,6},
	{90953320,5,nil,nil,1,4},
	{92361635,10,set(0x24),nil,2,9},
	{93157004,10,nil,set(0x30),2,2},
	{93353691,7,race(RACE_WARRIOR),race(RACE_WARRIOR),1,6},
	{93483212,10,nordic(0x3042),nil,2,9},
	{94515289,5,attr(ATTRIBUTE_DARK),race(RACE_BEAST),1,1},
	{95453143,8,attr(ATTRIBUTE_DARK),race(RACE_FIEND),1,7},
	{95526884,9,nil,race(RACE_PSYCHO),1,8},
	{96029574,8,nil,stype(TYPE_DUAL),1,7},
	{97204936,6,nil,nil,1,5},
	{97489701,12,nil,code(70902743),2,2},
	{97836203,12,stype(TYPE_SYNCHRO),stype(TYPE_SYNCHRO),2,11},
	{98558751,5,nil,set(0x27),1,4},
}
local double={[93157004]=true,[97489701]=true}
local majestic={[7841112]=44508094,[67030233]=70902743}
local restrictions={
	[10178757]={
		6588580,17760003,33972299,38354937,43925870,47421985,52709508,66165755,
		73483491,
	},
	[14943837]={
		900787,2956282,7841112,8310162,8611007,9012916,19974580,21249921,
		24696097,25132288,25165047,25682811,25862681,34116027,35952884,39402797,
		39823987,40529384,44508094,50278554,52687916,65749035,66818682,67030233,
		70902743,72896720,73580471,75991898,76774528,80159717,88643579,92361635,
		95453143,96029574,97489701,
	},
	[20932152]={
		2322421,3429238,18013090,37993923,42810973,45037489,46195773,59771339,
		60800381,74860293,
	},
	[21159309]={
		7841112,67030233,
	},
	[56746202]={
		50278554,76774528,92361635,
	},
	[65503206]={
		50278554,76774528,92361635,
	},
	[83370323]={
		2203790,2322421,3429238,12986807,18013090,23693634,24943456,29981921,
		31632536,37474917,37993923,42810973,43366227,45037489,45298492,46195773,
		59771339,60800381,63612442,74860293,80108118,83810690,87259077,93353691,
		97204936,
	},
	[89258906]={
		33236860,69031175,76913983,
	},
	[92035412]={
		45215453,48370501,56768355,75779210,93157004,
	},
	[96930127]={
		13995824,16527176,22858242,33198837,44155002,49389523,70583986,77506119,
		89194103,
	},
}
-- 无条件限制先由 IsCanBeSynchroMaterial 排除。条件限制按各效果来源取交集，
-- 包括大日元素和五棱星之咒缚施加在其他怪兽上的效果。
local function allowsEffect(e,p,id,lv,tuner)
	local k=e:GetOwner():GetOriginalCode()
	if k==12863633 then return e:GetOwnerPlayer()==p end
	if k==87319876 then return lv>6 end
	if k==56746202 and tuner and not tuner:IsSetCard(0x24) then return false end
	for _,target in ipairs(restrictions[k] or {}) do if target==id then return true end end
	return false
end
local function allows(c,p,id,lv,tuner)
	for _,e in ipairs({c:IsHasEffect(EFFECT_CANNOT_BE_SYNCHRO_MATERIAL)}) do
		if not allowsEffect(e,p,id,lv,tuner) then return false end
	end
	return true
end
local function fits(p,row,t,others,required)
	local id,lv,tf,nf,min,max=table.unpack(row)
	if (tf and not tf(t)) or not allows(t,p,id,lv) then return false end
	local tl=t:GetLevel()
	if t:IsHasEffect(EFFECT_SYNCHRO_LEVEL) and t:IsCode(71971554) and id~=2322421 then tl=tl-2 end
	if tl<=0 or tl>=lv then return false end
	local lim=t:IsHasEffect(EFFECT_TUNER_MATERIAL_LIMIT)
	if lim and lim:GetValue()==LOCATION_HAND then
		if required or min~=1 or P.Unknown(p,LOCATION_HAND)==0 then return false end
		if t:IsCode(74509280) then return lv-tl==7 or lv-tl==8 or lv-tl==10 end
		return true
	end
	if not required and t:IsHasEffect(EFFECT_HAND_SYNCHRO) and P.Unknown(p,LOCATION_HAND)>0
		and (id==62560742 or id==24943456 or id==98558751 or id==90953320) then return true end
	local chosen=Group.FromCards(t)
	local function add(j,rest,n,special)
		if rest==0 then
			return n>=min and (not (double[id] or majestic[id]) or special)
				and (not required or chosen:IsContains(required)) and Duel.GetLocationCountFromEx(p,p,chosen)>0
				and aux.MustMaterialCheck(chosen,p,EFFECT_MUST_BE_SMATERIAL)
		end
		if rest<0 or n>=max then return false end
		for i=j,#others do
			local c=others[i]
			local tuner=c:IsSynchroType(TYPE_TUNER)
			local second=not special and ((double[id] and tuner) or (majestic[id] and c:IsCode(majestic[id])))
			local ok=second or ((not tuner or id==52352005) and (not nf or nf(c)))
			if ok and lim and lim:GetTarget() then ok=lim:GetTarget()(lim,c) end
			if c~=t and ok and allows(c,p,id,lv,t) then
				chosen:AddCard(c)
				if add(i+1,rest-c:GetLevel(),n+1,special or second) then return true end
				if c:IsCode(92676637) and c:IsHasEffect(EFFECT_SYNCHRO_LEVEL) and add(i+1,rest-2,n+1,special or second) then return true end
				chosen:RemoveCard(c)
			end
		end
		return false
	end
	return add(1,lv-tl,0,false)
end
function P.Synchro(p,required)
	if not Duel.IsPlayerCanSpecialSummon(p) or P.Unknown(p,LOCATION_EXTRA)==0 then return end
	local tuners,others={},{}
	for c in aux.Next(Duel.GetSynchroMaterial(p)) do
		if c:IsLocation(LOCATION_MZONE) and c:IsFaceup() and c:GetLevel()>0 and c:IsCanBeSynchroMaterial() then
			if c:IsSynchroType(TYPE_TUNER) then table.insert(tuners,c) end
			table.insert(others,c)
		end
	end
	local counts=P.Counts(p)
	for _,t in ipairs(tuners) do
		for _,row in ipairs(synchros) do
			local id=row[1]
			if P.Left(counts,id)>0 and fits(p,row,t,others,required) and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_SYNCHRO) then
				P.Show(p,1-p,LOCATION_EXTRA)
				return
			end
		end
	end
end
end

-- 1103 非公开信息确认阶段二：通用检索/特召/送墓/手牌/换出/仪式辅助。
do
local P=Auxiliary.Proof
P.Pools=P.Pools or {}

-- 1103 常规可被剑斗兽换出的 15 只主卡组剑斗兽（亚历山大仅双斗、斯巴达克斯仅重斗可出）。
P.GBBase={
	612115,2067935,2619149,4253484,5975022,25924653,29590752,31247589,
	41470137,50893987,57731460,65984457,77642288,78868776,90582719,
}

-- 1103 全池 33 张仪式怪兽及其原本等级，以及 31 张通用仪式魔法映射。
local ritualLv={
	[3627449]=7,[4849037]=6,[5405694]=8,[10789972]=4,[11877465]=6,[21496848]=6,
	[26932788]=8,[30208479]=8,[30243636]=6,[30646525]=7,[31890399]=6,[33951077]=7,
	[44665365]=6,[45222299]=6,[46427957]=8,[49064413]=8,[57272170]=8,[60258960]=7,
	[61757117]=7,[62337487]=7,[62420419]=8,[64631466]=1,[65393205]=7,[69123138]=8,
	[72426662]=8,[73398797]=4,[84385264]=6,[86327225]=8,[90844184]=7,[91782219]=8,
	[97642679]=8,[99414168]=3,[99721536]=6,
}
local allRituals={
	3627449,4849037,5405694,10789972,11877465,21496848,26932788,30208479,
	30243636,30646525,31890399,33951077,44665365,45222299,46427957,49064413,
	57272170,60258960,61757117,62337487,62420419,64631466,65393205,69123138,
	72426662,73398797,84385264,86327225,90844184,91782219,97642679,99414168,
	99721536,
}
P.AllRituals=allRituals
local ritualMap={
	[8198712]={72426662,46427957},
	[9786492]={73398797},
	[9845733]={10789972},
	[23965037]={99414168},
	[27383110]={44665365},
	[31066283]={99721536},
	[33031674]={60258960},
	[39399168]={65393205},
	[41182875]={26932788},
	[41426869]={64631466},
	[43417563]={4849037},
	[43694075]={3627449},
	[46159582]={11877465,21496848,45222299,57272170},
	[52913738]={30646525},
	[54539105]={33951077},
	[55761792]={5405694},
	[59820352]={4849037,5405694,26932788,33951077,84385264},
	[60234913]={61757117},
	[60365591]={86327225},
	[60369732]={62420419},
	[69035382]={30208479,30243636,30646525,31890399,49064413,64631466,65393205,69123138,72426662,90844184,97642679,99721536},
	[72446038]={84385264},
	[76792184]={30208479},
	[76806714]={91782219},
	[77454922]={62337487},
	[78577570]={90844184},
	[80811661]={30243636},
	[81756897]={69123138},
	[81933259]={31890399},
	[94377247]={49064413},
	[96420087]={97642679},
}
local ritualCmp={
	[8198712]="Equal",[27383110]="Equal",[46159582]="Equal",[59820352]="Equal",[69035382]="Equal",
}

local function hasRemaining(p,ids,exclude,need)
	if not ids then return true end
	need=need or 1
	local counts=P.Counts(p)
	local total=0
	for _,id in ipairs(ids) do
		if id~=exclude then
			local left=P.Left(counts,id)
			if left>0 then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end

function P.CanSearch(p,ids,exclude,need)
	need=need or 1
	if Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_TO_HAND) or P.Locked(1149109) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	return hasRemaining(p,ids,exclude,need)
end
function P.ConfirmDeckSearch(p,viewer,ids,exclude,need)
	if P.CanSearch(p,ids,exclude,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end

function P.CanDeckGrave(p,ids,exclude,need)
	need=need or 1
	if not Duel.IsPlayerCanSendtoGrave(p) or P.Locked(1596508) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	return hasRemaining(p,ids,exclude,need)
end
function P.ConfirmDeckGrave(p,viewer,ids,exclude,need)
	if P.CanDeckGrave(p,ids,exclude,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end

function P.CanDeckRemove(p,ids,exclude,need)
	need=need or 1
	if not Duel.IsPlayerCanRemove(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	return hasRemaining(p,ids,exclude,need)
end
function P.ConfirmDeckRemove(p,viewer,ids,exclude,need)
	if P.CanDeckRemove(p,ids,exclude,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end

function P.CanDeckSSet(p,ids,exclude,need)
	need=need or 1
	if Duel.GetLocationCount(p,LOCATION_SZONE)<need then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	return hasRemaining(p,ids,exclude,need)
end
function P.ConfirmDeckSSet(p,viewer,ids,exclude,need)
	if P.CanDeckSSet(p,ids,exclude,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end

-- 主卡组特召（完整精确集合）：支持指定数量 need 与异名排除 exclude。
function P.DeckSummonCount(p,ids,need,pos,exclude,targetp)
	need=need or 1
	targetp=targetp or p
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	local mz=targetp==p and Duel.GetLocationCount(p,LOCATION_MZONE) or Duel.GetLocationCount(targetp,LOCATION_MZONE,p)
	if mz<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	if not ids then return true end
	local counts=P.Counts(p)
	local total=0
	for _,id in ipairs(ids) do
		if id~=exclude then
			local left=P.Left(counts,id)
			if left>0 and P.CanSummon(p,id,pos,nil,targetp) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckSummon(p,ids,pos,exclude,need,targetp)
	if P.DeckSummonCount(p,ids,need or 1,pos,exclude,targetp) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 主卡组同名多体特召（如救援兔）：必须存在某单一卡名剩余副本 >= need 且可特召。
function P.DeckSummonSameName(p,ids,need,pos)
	need=need or 2
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	for _,id in ipairs(ids) do
		if P.Left(counts,id)>=need and P.CanSummon(p,id,pos) then return true end
	end
	return false
end
function P.ConfirmDeckSummonSameName(p,ids,need,pos)
	if P.DeckSummonSameName(p,ids,need,pos) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 主卡组不同名多体特召：必须存在至少 need 个不同卡名各自剩余 >= 1 且可特召。
function P.DeckSummonDistinct(p,ids,need,pos,exclude)
	need=need or 2
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local kinds=0
	for _,id in ipairs(ids) do
		if id~=exclude and P.Left(counts,id)>0 and P.CanSummon(p,id,pos) then
			kinds=kinds+1
			if kinds>=need then return true end
		end
	end
	return false
end
function P.ConfirmDeckSummonDistinct(p,ids,need,pos,exclude)
	if P.DeckSummonDistinct(p,ids,need,pos,exclude) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 手牌特召（完整精确集合）。
function P.HandSummon(p,ids,pos,exclude,need,targetp)
	need=need or 1
	targetp=targetp or p
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	local mz=targetp==p and Duel.GetLocationCount(p,LOCATION_MZONE) or Duel.GetLocationCount(targetp,LOCATION_MZONE,p)
	if mz<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_HAND)<need then return false end
	if not ids then return true end
	local counts=P.Counts(p)
	local total=0
	for _,id in ipairs(ids) do
		if id~=exclude then
			local left=P.Left(counts,id)
			if left>0 and P.CanSummon(p,id,pos,nil,targetp) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmHandSummon(p,ids,pos,exclude,need,targetp)
	if P.HandSummon(p,ids,pos,exclude,need,targetp) then P.Show(p,1-p,LOCATION_HAND) end
end

-- 手牌+主卡组跨区特召：分别判断两区（如卡组封锁只封主组不封手牌），分开确认不混发。
function P.ConfirmHandDeckSummon(p,ids,pos,exclude,targetp)
	if P.HandSummon(p,ids,pos,exclude,1,targetp) then P.Show(p,1-p,LOCATION_HAND) end
	if P.DeckSummonCount(p,ids,1,pos,exclude,targetp) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 手牌非特召动作（送墓/除外/盖放/回卡组）。
function P.ConfirmHandAction(p,viewer,act,ids,need)
	need=need or 1
	if P.Unknown(p,LOCATION_HAND)<need then return end
	if act=="grave" and not Duel.IsPlayerCanSendtoGrave(p) then return end
	if act=="remove" and not Duel.IsPlayerCanRemove(p) then return end
	if act=="sset" and Duel.GetLocationCount(p,LOCATION_SZONE)<need then return end
	if hasRemaining(p,ids,nil,need) then P.Show(p,viewer or (1-p),LOCATION_HAND) end
end

-- 群雄割据(90846359) / 御前试合(53334471) 支付离场费用解除限制：
-- 支付离场费用前同时记录受限种族与属性（打包为 attr | (race<<8)）；
-- 结算实际成功特召后若出现异族或异属性，合并仅确认主卡组一次、洗切一次。
function P.TagLockCost(p,c,trapCode)
	if not c then return 0 end
	local function isLockHost(tc)
		return tc:IsLocation(LOCATION_MZONE) and tc:IsControler(p)
			and tc:IsFaceup() and tc:IsStatus(STATUS_EFFECT_ENABLED)
	end
	local ex,ref
	if aux.GetValueType(c)=="Group" then
		ex=c
		ref=c:Filter(isLockHost,nil):GetFirst()
	else
		ex=Group.FromCards(c)
		if isLockHost(c) then ref=c end
	end
	if not ref then return 0 end
	local other=Duel.IsExistingMatchingCard(function(tc)
		return tc:IsFaceup() and tc:IsStatus(STATUS_EFFECT_ENABLED)
	end,p,LOCATION_MZONE,0,1,ex)
	if other then return 0 end
	if trapCode==90846359 then
		return P.Locked(90846359) and (ref:GetRace()<<8) or 0
	elseif trapCode==53334471 then
		return P.Locked(53334471) and (ref:GetAttribute()&0xff) or 0
	end
	local val=0
	if P.Locked(53334471) then val=val|(ref:GetAttribute()&0xff) end
	if P.Locked(90846359) then val=val|(ref:GetRace()<<8) end
	return val
end
function P.TagLockConfirm(p,lockVal,g,legacyIsAttr,loc)
	if not lockVal or lockVal==0 or not g then return end
	local oldAttr,oldRace
	if legacyIsAttr==true then
		oldAttr,oldRace=lockVal&0xff,0
	elseif legacyIsAttr==false then
		oldAttr,oldRace=0,lockVal>>8
		if oldRace==0 then oldRace=lockVal end
	else
		oldAttr,oldRace=lockVal&0xff,lockVal>>8
	end
	local diff=false
	local function chk(tc)
		-- 仅依据实际成功特召留在怪兽区的结果判断
		if not tc or not tc:IsLocation(LOCATION_MZONE) then return end
		if oldAttr~=0 and tc:GetAttribute()~=oldAttr then diff=true end
		if oldRace~=0 and tc:GetRace()~=oldRace then diff=true end
	end
	if aux.GetValueType(g)=="Card" then
		chk(g)
	else
		for tc in aux.Next(g) do chk(tc) end
	end
	if diff then P.Show(p,1-p,loc or LOCATION_DECK) end
end

local ritualAttr={
	[3627449]=0x10,[4849037]=0x01,[5405694]=0x01,[10789972]=0x10,[11877465]=0x02,[21496848]=0x02,
	[26932788]=0x01,[30208479]=0x20,[30243636]=0x20,[30646525]=0x20,[31890399]=0x20,[33951077]=0x01,
	[44665365]=0x10,[45222299]=0x02,[46427957]=0x10,[49064413]=0x20,[57272170]=0x02,[60258960]=0x04,
	[61757117]=0x10,[62337487]=0x02,[62420419]=0x10,[64631466]=0x20,[65393205]=0x20,[69123138]=0x20,
	[72426662]=0x20,[73398797]=0x10,[84385264]=0x01,[86327225]=0x10,[90844184]=0x20,[91782219]=0x02,
	[97642679]=0x20,[99414168]=0x10,[99721536]=0x20,
}

-- 提取单张公开素材针对目标仪式怪兽（已知 Card 对象 rc，或未知潜在卡号 rid+目标等级 lv）的合法仪式等级选项表。
-- 正确处理 Card.GetRitualLevel（含高低 16 位双等级）及 1103 全部 3 张 EFFECT_RITUAL_LEVEL 供物（34334692/29888389/47106439）。
local function ritualMatOptions(c,rc,rid,targetLv)
	if rc then
		if not c:IsCanBeRitualMaterial(rc) then return nil end
		local raw=c:GetRitualLevel(rc)
		local lv1=raw&0xffff
		local lv2=raw>>16
		if lv2>0 and lv2~=lv1 then
			return lv1>0 and {lv1,lv2} or {lv2}
		end
		return lv1>0 and {lv1} or nil
	end
	local baseLv=c:GetLevel()
	local opts={}
	if baseLv>0 then opts[1]=baseLv end
	if c:IsHasEffect(EFFECT_RITUAL_LEVEL) and rid and targetLv and targetLv>0 then
		local code=c:GetOriginalCode()
		local rAttr=ritualAttr[rid] or 0
		if (code==34334692 and rAttr==ATTRIBUTE_DARK)
			or ((code==29888389 or code==47106439) and rAttr==ATTRIBUTE_WATER) then
			if baseLv~=targetLv then opts[#opts+1]=targetLv end
		end
	end
	return #opts>0 and opts or nil
end

-- 仪式等级组合公开可行性判断：
-- 给定目标等级 lv、比较方式 cmp("Equal"/"Greater")、公开素材卡片列表（区分占己方场格与否），
-- 以及最多 unkHandMats 张未知手牌素材 + setCount 张可解放己方盖怪（未知素材等级 ∈ [1,12] 或供物直接满星），
-- 判断是否存在至少一种合法组合满足条件（满场时须至少用 1 只己方场上可解放怪兽）。
local function canFormRitual(lv,cmp,pubFieldCards,pubOtherCards,unkHandMats,setCount,needField,rc,rid)
	if lv<=0 then return false end
	local cap=lv
	local dp={[0]=needField and 1 or 3} -- bit1: no-field-used, bit2: field-used
	local function addCard(c,isField)
		local opts=ritualMatOptions(c,rc,rid,lv)
		if not opts then return end
		local nxt={}
		for s,mask in pairs(dp) do
			nxt[s]=(nxt[s] or 0)|mask
			for _,w in ipairs(opts) do
				if w>0 then
					local ns=s+w
					if cmp=="Greater" and ns>cap then ns=cap end
					if ns<=cap then
						local nmask=isField and 2 or mask
						nxt[ns]=(nxt[ns] or 0)|nmask
					end
				end
			end
		end
		dp=nxt
	end
	for _,c in ipairs(pubFieldCards) do addCard(c,true) end
	for _,c in ipairs(pubOtherCards) do addCard(c,false) end
	for s,mask in pairs(dp) do
		for kSet=0,setCount do
			local hasField=((mask&2)~=0) or (kSet>0)
			if not needField or hasField then
				for kHand=0,unkHandMats do
					local k=kSet+kHand
					if k==0 then
						if s>0 and ((cmp=="Equal" and s==lv) or (cmp=="Greater" and s>=lv)) then return true end
					else
						local lo=s+k
						local hi=s+k*12
						if cmp=="Equal" then
							if lo<=lv and lv<=hi then return true end
						else
							if hi>=lv then return true end
						end
					end
				end
			end
		end
	end
	return false
end

-- 通用仪式工厂(31 张)及遗式世传的禁断秘术(28429121)结算失败确认：
-- 基于公开素材（按实体去重、公开手牌不重复计入）、GetRitualLevel 与己方里侧盖怪精确推导可行性。
function P.Ritual(e,p,filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,rids,allowSet,handIsMat)
	if not Duel.IsPlayerCanSpecialSummon(p) then return end
	if Duel.GetFieldGroupCount(p,LOCATION_HAND,0)==0 then return end
	local code=e:GetHandler():GetOriginalCode()
	rids=rids or ritualMap[code] or allRituals
	local cmp=greater_or_equal or ritualCmp[code] or "Greater"
	local needField=Duel.GetLocationCount(p,LOCATION_MZONE)<=0
	-- 分区收集公开素材卡片并按实体去重
	local pubFieldCards,pubOppFieldCards,pubHandCards,pubGraveCards={},{},{},{}
	local setCount=0
	for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_MZONE,0)) do
		if c:IsReleasable() and (not mat_filter or mat_filter(c,e,p)) then
			if c:IsFaceup() then
				table.insert(pubFieldCards,c)
			elseif allowSet~=false then
				setCount=setCount+1
			end
		end
	end
	if code==28429121 then
		for c in aux.Next(Duel.GetFieldGroup(p,0,LOCATION_MZONE)) do
			if c:IsFaceup() and c:GetLevel()>0 and not c:IsImmuneToEffect(e) and c:IsReleasable() then
				table.insert(pubOppFieldCards,c)
			end
		end
	end
	if needField and #pubFieldCards==0 and setCount==0 then return end
	local hand=Duel.GetFieldGroup(p,LOCATION_HAND,0)
	if handIsMat~=false then
		for c in aux.Next(hand) do
			if P.Known(c) and c:IsType(TYPE_MONSTER) and c:IsReleasable() and (not mat_filter or mat_filter(c,e,p)) then
				table.insert(pubHandCards,c)
			end
		end
	end
	-- 墓地素材严格按实体去重（同时满足 grave_filter 与 EFFECT_EXTRA_RITUAL_MATERIAL 只计一次）
	if Duel.IsPlayerCanRemove(p) then
		local seenGrave={}
		for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_GRAVE,0)) do
			if not seenGrave[c] and c:GetLevel()>0 and c:IsType(TYPE_MONSTER) and c:IsAbleToRemove() then
				if (grave_filter and grave_filter(c)) or c:IsHasEffect(EFFECT_EXTRA_RITUAL_MATERIAL) then
					seenGrave[c]=true
					table.insert(pubGraveCards,c)
				end
			end
		end
	end
	local function validRitual(c)
		return bit.band(c:GetType(),0x81)==0x81
			and (not filter or filter(c,e,p,false))
			and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,p,false,true)
	end
	local function buildOther(handSource,excludeCard)
		local out={}
		for _,c in ipairs(pubOppFieldCards) do table.insert(out,c) end
		for _,c in ipairs(pubGraveCards) do table.insert(out,c) end
		if handIsMat~=false and handSource then
			for _,c in ipairs(handSource) do
				if c~=excludeCard then table.insert(out,c) end
			end
		end
		return out
	end
	local unkHand=P.Unknown(p,LOCATION_HAND)
	local canFromKnown=false
	for c in aux.Next(hand) do
		if P.Known(c) and validRitual(c) then
			local lv=level_function and level_function(c) or (ritualLv[c:GetOriginalCode()] or c:GetOriginalLevel())
			local hm=handIsMat~=false and unkHand or 0
			local otherCards=buildOther(pubHandCards,c)
			if canFormRitual(lv,cmp,pubFieldCards,otherCards,hm,setCount,needField,c,c:GetOriginalCode()) then
				canFromKnown=true
				break
			end
		end
	end
	local canFromUnk=false
	if not canFromKnown and unkHand>0 then
		local counts=P.Counts(p)
		local hm=handIsMat~=false and (unkHand-1) or 0
		local otherCards=buildOther(pubHandCards,nil)
		for _,id in ipairs(rids) do
			if P.Left(counts,id)>0 and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_RITUAL) then
				local lv=ritualLv[id] or 0
				if canFormRitual(lv,cmp,pubFieldCards,otherCards,hm,setCount,needField,nil,id) then
					canFromUnk=true
					break
				end
			end
		end
	end
	if not canFromKnown and not canFromUnk then return end
	if unkHand>0 and (handIsMat~=false or not canFromKnown) then
		P.Show(p,1-p,LOCATION_HAND)
	end
	if allowSet==false or setCount==0 then return end
	-- 手牌已完全公开，仅从当前手牌重新收集手牌素材，绝不叠加旧 pubHandCards
	local fullHandMats={}
	if handIsMat~=false then
		for hc in aux.Next(hand) do
			if hc:IsType(TYPE_MONSTER) and hc:IsReleasable() and (not mat_filter or mat_filter(hc,e,p)) then
				table.insert(fullHandMats,hc)
			end
		end
	end
	local needCheckSet=false
	for c in aux.Next(hand) do
		if validRitual(c) then
			local lv=level_function and level_function(c) or (ritualLv[c:GetOriginalCode()] or c:GetOriginalLevel())
			local otherCards=buildOther(fullHandMats,c)
			if canFormRitual(lv,cmp,pubFieldCards,otherCards,0,setCount,needField,c,c:GetOriginalCode()) then
				needCheckSet=true
				break
			end
		end
	end
	if needCheckSet then
		P.Show(p,1-p,LOCATION_MZONE)
	end
end

-- 高等仪式术(46052429)结算失败确认：
-- 基于 1103 完整通常怪兽候选集合与公开剩余副本，用有界背包 DP 精确判断主卡组是否存在合法等级组合，
-- 彻底取消 unkDeck*8>=lv 近似；同时检查次元要塞兵器(1596508)卡组送墓限制。
function P.RitualHigh(e,p)
	if Duel.GetLocationCount(p,LOCATION_MZONE)<=0 or not Duel.IsPlayerCanSpecialSummon(p)
		or not Duel.IsPlayerCanSendtoGrave(p) or P.Locked(1596508) then return end
	local unkDeck=P.Unknown(p,LOCATION_DECK)
	if Duel.GetFieldGroupCount(p,LOCATION_HAND,0)==0 or unkDeck==0 then return end
	local counts=P.Counts(p)
	-- 按 1103 完整非禁通常怪兽统计各等级(1..8)的公开剩余副本数
	local avail={}
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x11)==0x11 and m.lv>=1 and m.lv<=8 then
			local left=P.Left(counts,m.id)
			if left>0 then avail[m.lv]=(avail[m.lv] or 0)+left end
		end
	end
	-- 有界背包 DP：检查能否从剩余通常怪兽中选 1..unkDeck 张恰好凑出等级和 == targetLv
	local function deckCanMatch(targetLv)
		if targetLv<1 then return false end
		local minCards={[0]=0}
		for lv=1,8 do
			local cnt=math.min(avail[lv] or 0,unkDeck)
			if cnt>0 and lv<=targetLv then
				local nxt={}
				for s,used in pairs(minCards) do nxt[s]=used end
				for s,used in pairs(minCards) do
					for k=1,cnt do
						local ns=s+lv*k
						local nu=used+k
						if ns>targetLv or nu>unkDeck then break end
						if not nxt[ns] or nu<nxt[ns] then nxt[ns]=nu end
					end
				end
				minCards=nxt
			end
		end
		return minCards[targetLv]~=nil and minCards[targetLv]>=1 and minCards[targetLv]<=unkDeck
	end
	local function validRitual(c)
		return bit.band(c:GetType(),0x81)==0x81
			and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,p,false,true)
	end
	local hand=Duel.GetFieldGroup(p,LOCATION_HAND,0)
	local knownValid=hand:IsExists(function(c) return P.Known(c) and validRitual(c) and deckCanMatch(c:GetLevel()) end,1,nil)
	if knownValid then
		P.Show(p,1-p,LOCATION_DECK)
		return
	end
	if P.Unknown(p,LOCATION_HAND)==0 then return end
	local possible=false
	for _,id in ipairs(allRituals) do
		local lv=ritualLv[id] or 0
		if deckCanMatch(lv) and P.Left(counts,id)>0 and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_RITUAL) then
			possible=true
			break
		end
	end
	if not possible then return end
	P.Show(p,1-p,LOCATION_HAND)
	if hand:IsExists(function(c) return validRitual(c) and deckCanMatch(c:GetLevel()) end,1,nil) then
		P.Show(p,1-p,LOCATION_DECK)
	end
end

-- 一次性包装 procedure.lua 的 Auxiliary.RitualUltimateOperation：
-- 由 PreloadUds 挂在首次 Effect.CreateEffect 上，在任意卡片（包括首卡为仪式魔法）调用 RitualUltimateOperation 前
-- 完成包装并还原 Effect.CreateEffect；100% 透传原全部参数，零硬编码、零重复包装，仅对 31 张已审核仪式魔法生效。
function Auxiliary.ProofRitualHook()
	if Auxiliary.__proof_ritual_hooked or not Auxiliary.RitualUltimateOperation then return end
	Auxiliary.__proof_ritual_hooked=true
	local base_op=Auxiliary.RitualUltimateOperation
	Auxiliary.RitualUltimateOperation=function(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,extra_operation)
		local orig_extra=extra_operation
		local wrapped_extra=function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2,tc,mat)
			if orig_extra then orig_extra(e2,tp2,eg2,ep2,ev2,re2,r2,rp2,tc,mat) end
			if not tc and ritualMap[e2:GetHandler():GetOriginalCode()] then
				P.Ritual(e2,tp2,filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter)
			end
		end
		return base_op(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,wrapped_extra)
	end
end
end

-- 1103 非禁主卡组全池紧凑元数据索引（懒解析并缓存），用于大集合与动态条件精确推导，
-- 彻底取消 <=32 截断与代表卡近似。格式: id,type(hex),lv,atk,def,race(hex),attr(hex),setcode(hex)
do
local P=Auxiliary.Proof
local rawCatalog={
"27551,20004,0,0,0,0,0,0;32864,11,3,1200,900,10,20,0;41777,4,0,0,0,0,0,47;50755,4,0,0,0,0,0,0;62121,200021,4,920,1930,8,20,0;102380,2000021,8,3000,2500,8,4,0;114932,21,3,1400,300,100,1,0;123709,21,6,2100,200,1,4,39;126218,4,0,0,0,0,0,0;131182,21,2,300,500,2,10,0;135598,1021,1,100,100,4000,1,0;168917,21,4,1800,800,4,10,30;191749,2,0,0,0,0,0,0;213326,2,0,0,0,0,0,0;218704,2000021,4,1400,1200,4000,2,0;242146,40002,0,0,0,0,0,0",
"255998,21,4,1200,200,1,8,66;293542,21,3,1200,0,8000,20,27;296499,20004,0,0,0,0,0,0;303660,40002,0,0,0,0,0,0;313513,2,0,0,0,0,0,0;336369,1021,2,0,1800,1000,8,10;402568,21,4,1200,100,1000,10,e;403847,20002,0,0,0,0,0,0;423585,21,4,800,1600,2,20,0;423705,21,4,1800,1600,1,1,0;425934,21,4,1000,1800,8,1,ac;473469,4,0,0,0,0,0,0;487395,1011,1,400,1200,40,2,0;525110,1021,2,700,400,400,20,5b;549481,11,4,500,2000,4000,1,0;564541,21,2,400,200,2000,1,0",
"596051,4,0,0,0,0,0,0;598988,2000021,10,4000,0,2000,20,23;612115,21,3,1200,800,40,2,1019;652362,1021,1,500,200,80000,10,c;674561,2,0,0,0,0,0,0;691925,2,0,0,0,0,0,0;712559,80002,0,0,0,0,0,4;732302,11,4,900,1300,10,20,0;756652,11,2,900,500,1,1,0;759393,200021,3,500,1500,2,4,bf;876330,21,6,2100,1500,2000,8,29;967928,4,0,0,0,0,0,0;980973,21,3,1200,900,2000,8,1110041;984114,21,4,400,1600,20,1,16;1036974,2,0,0,0,0,0,0;1050684,2,0,0,0,0,0,24",
"1073952,2,0,0,0,0,0,0;1082946,4,0,0,0,0,0,0;1102515,21,3,1000,1000,8,20,41;1149109,20002,0,0,0,0,0,0;1184620,11,4,1500,1200,1,1,0;1200843,40002,0,0,0,0,0,0;1224927,4,0,0,0,0,0,0;1248895,4,0,0,0,0,0,0;1264319,2,0,0,0,0,0,461047;1281505,1021,2,900,900,20,10,30;1287123,21,5,2200,800,200,8,0;1315120,1021,2,800,0,1,1,27;1347977,200021,3,800,1200,2,1,0;1353770,20002,0,0,0,0,0,0;1357146,21,2,100,2000,40,2,0;1371589,21,4,1800,1500,4000,1,1d6",
"1434352,21,1,0,0,8,20,cf;1435851,40002,0,0,0,0,0,0;1474910,21,1,500,400,800,8,0;1475311,2,0,0,0,0,0,0;1498130,1021,2,400,1800,1,1,103d;1525329,21,3,1000,600,1,1,0;1533292,21,3,1000,200,80,4,1002;1539051,2,0,0,0,0,0,0;1557341,1021,4,1600,600,1,4,0;1557499,40002,0,0,0,0,0,0;1571945,200021,4,1500,800,1,10,2b;1596508,21,4,1700,200,20,20,0;1644289,40002,0,0,0,0,0,30;1669772,4,0,0,0,0,0,0;1689516,10002,0,0,0,0,0,0;1710476,2000021,10,4000,2800,20,20,930023",
"1761063,11,3,1100,900,4000,1,0;1764972,2000021,8,2900,2000,10,4,104f;1781310,4,0,0,0,0,0,0;1784619,11,4,1500,800,10000,1,0;1801154,80002,0,0,0,0,0,0;1802450,20004,0,0,0,0,0,0;1804528,4,0,0,0,0,0,0;1834107,20002,0,0,0,0,0,e;1834753,21,6,2100,1200,100000,10,0;1845204,2,0,0,0,0,0,46;1896112,10002,0,0,0,0,0,0;1918087,20004,0,0,0,0,0,ac;1929294,11,1,400,300,4,10,0;1953925,21,5,1500,1500,20,1,7;1965724,20002,0,0,0,0,0,183;1995985,21,3,1000,1000,1,10,4100e7",
"2009101,1021,3,1300,400,200,20,33;2047519,4,0,0,0,0,0,0;2067935,21,4,1800,1200,200,8,1019;2084239,80002,0,0,0,0,0,0;2088870,200021,7,0,2500,80000,10,3e;2118022,11,4,1500,900,40,2,0;2122975,4,0,0,0,0,0,0;2130625,4,0,0,0,0,0,0;2134346,221,4,1700,1200,4,10,0;2137678,21,4,1600,1200,20,1,6013;2158562,21,6,2300,1600,1,10,93;2196767,21,4,500,1400,2,20,0;2204140,2,0,0,0,0,0,0;2250266,21,4,1400,1000,20,1,26;2295440,2,0,0,0,0,0,0;2311603,11,4,1600,1500,20,1,0",
"2314238,2,0,0,0,0,0,0;2316186,2000021,4,2000,0,2,20,0;2326738,21,3,500,600,10,1,0;2333365,21,4,2000,2000,1,10,42;2356994,221,5,1900,1700,8000,20,0;2362787,2,0,0,0,0,0,0;2370081,40002,0,0,0,0,0,0;2377034,1021,3,800,200,80,4,2c;2407147,1021,1,100,200,80,4,39;2420921,21,3,400,1400,4,10,38;2460565,21,3,1200,400,1,1,0;2468169,11,3,1100,900,2,20,0;2483611,11,4,1400,1200,40,2,0;2511717,21,3,200,2000,1,8,103d;2525268,21,4,1600,2000,2,10,6e;2561846,2,0,0,0,0,0,0",
"2619149,21,3,1600,1200,4000,1,1019;2671330,21,4,1500,1200,10000,1,0;2694423,21,2,500,600,100,1,3e;2732323,21,2,300,200,2000,4,0;2779999,4,0,0,0,0,0,0;2792265,21,3,700,500,40,10,0;2830619,11,2,400,450,80,1,0;2833249,4,0,0,0,0,0,0;2851070,21,4,1700,1000,20,10,0;2863439,11,4,1100,1400,200,10,0;2903036,2,0,0,0,0,0,0;2906250,11,4,1300,1200,80000,2,0;2924048,100004,0,0,0,0,0,11;2926176,100004,0,0,0,0,0,0;2957055,11,3,900,900,2000,8,0;2964201,11,7,2200,2600,2000,4,0",
"2971090,11,5,1800,1500,4,10,0;2980764,21,1,0,0,4,10,0;2986553,1021,3,1000,1000,1,20,0;3019642,21,4,800,800,20,20,4093;3027001,4,0,0,0,0,0,0;3030892,21,2,700,300,4000,1,0;3055837,100004,0,0,0,0,0,0;3056267,200021,4,1350,1700,1,1,0;3072077,21,4,1000,1600,10,20,0;3072808,1021,5,0,2300,200,20,33;3129635,20004,4,1800,1000,100,20,0;3134241,11,4,1500,800,800,8,0;3136426,20002,0,0,0,0,0,0;3146695,4,0,0,0,0,0,0;3149764,100004,0,0,0,0,0,0;3167573,21,7,2800,2600,1,1,83",
"3170832,11,4,1450,1000,200,8,0;3204467,21,4,1000,1600,80000,10,3e;3244563,4,0,0,0,0,0,0;3370104,21,4,1200,1600,20,4,93;3381441,21,3,1000,1500,2,20,2e;3431737,21,4,1900,1200,8000,1,0;3492538,40002,0,0,0,0,0,0;3493978,21,3,1100,1200,80000,2,0;3510565,21,3,700,1700,200,20,0;3549275,200021,3,200,300,100,10,0;3573512,11,3,500,1200,1,1,0;3603242,21,4,1600,1000,20,1,0;3606209,11,4,1100,1000,8000,1,0;3627449,81,7,2050,2500,1,10,2052;3643300,21,5,1850,1600,1,2,0;3648368,21,3,1400,100,20,20,1",
"3657444,21,1,0,0,20,10,93;3659803,2,0,0,0,0,0,46;3682106,2,0,0,0,0,0,0;3701074,20004,0,0,0,0,0,0;3732747,11,3,900,700,40,2,0;3773196,21,2,800,1200,20,20,0;3784434,21,3,1500,1500,8000,1,0;3797883,11,7,2000,2300,20,20,0;3810071,21,3,1300,1000,100,1,0;3819470,100004,0,0,0,0,0,0;3825890,21,8,2000,1800,2,20,2e;3846170,21,4,1400,200,20,1,11;3868277,4,0,0,0,0,0,0;3891471,20004,0,0,0,0,0,0;3918345,821,3,700,1200,40,2,0;3954901,21,8,2800,2800,2000,10,0",
"3972721,10002,0,0,0,0,0,0;3985011,11,2,600,800,2,10,0;4035199,11,5,1200,1700,20,20,0;4041838,21,4,1800,1000,1,10,2b;4042268,11,4,1100,2000,40,2,0;4064256,80002,0,0,0,0,0,0;4068622,2000021,10,-2,0,200,10,33;4081094,20002,0,0,0,0,0,0;4081825,4,0,0,0,0,0,cf;4130270,21,4,1200,2000,1,1,0;4141820,21,3,400,300,8,20,6d;4149689,20004,0,0,0,0,0,0;4162088,2000021,7,2400,1800,20,10,93;4168871,2,0,0,0,0,0,0;4178474,4,0,0,0,0,0,0;4179849,11,5,1800,1500,400,1,0",
"4206964,4,0,0,0,0,0,4c;4230620,20002,0,0,0,0,0,0;4252828,21,3,1200,200,40000,2,0;4253484,21,4,700,2100,100,1,1019;4259068,20002,0,0,0,0,0,0;4266839,21,2,300,800,8,20,0;4334811,21,3,900,1200,20,1,24;4335645,21,4,1200,800,8,20,0;4376658,21,4,1850,1500,2,4,10c0;4392470,11,5,1350,1200,2,1,0;4404099,21,4,1700,1400,40000,2,0;4440873,100004,0,0,0,0,0,0;4446672,2,0,0,0,0,0,7;4466015,4,0,0,0,0,0,50;4483989,20004,0,0,0,0,0,0;4542651,20002,0,0,0,0,0,cf",
"4545683,2000021,1,0,0,20,1,3013;4587638,20004,0,0,0,0,0,0;4611269,21,4,1900,200,80000,2,0;4614116,40002,0,0,0,0,0,0;4638410,20004,0,0,0,0,0,0;4694209,21,4,1600,500,8,20,0;4732017,21,4,1600,400,80,4,0;4779091,2000021,11,0,0,8,20,1a5;4849037,81,6,1950,1850,1,1,0;4857085,40002,0,0,0,0,0,0;4861205,20002,0,0,0,0,0,0;4869446,20004,0,0,0,0,0,0;4896788,21,1,100,100,4,10,0;4904812,21,3,1200,600,40,2,2;4906301,21,3,600,1300,1,20,0;4920010,11,2,900,200,8,20,0",
"4923662,4,0,0,0,0,0,cf;4929256,21,6,2400,1000,40,2,0;4931562,11,3,600,1000,8000,1,0;4941482,21,4,500,1800,800,1,0;5052212,10002,0,0,0,0,0,0;5053103,11,4,1700,1000,8000,1,0;5126490,2000021,10,3000,3000,2,10,9;5183693,40002,0,0,0,0,0,0;5186893,21,7,2400,2000,10,20,3b;5220687,200021,4,1100,1800,4000,1,78;5237827,21,4,1500,200,4,10,30;5257687,200021,2,200,100,8,2,0;5265750,11,4,1600,900,1,2,0;5285665,2000021,4,800,1200,1,2,3008;5318639,10002,0,0,0,0,0,0;5371656,40002,0,0,0,0,0,0",
"5373478,21,4,1500,1000,20,10,1093;5388481,11,4,1700,1150,80,4,0;5405694,81,8,3000,2500,1,1,10cf;5434080,11,4,1450,1700,8,1,0;5438492,21,4,1100,1200,1,1,0;5464695,11,4,1850,0,80,4,0;5494820,40002,0,0,0,0,0,0;5498296,21,2,500,500,8,20,6;5519829,1021,3,400,1500,4,1,0;5554990,1021,3,300,0,1000,10,e;5556499,21,7,2500,1600,20,1,36;5556668,2,0,0,0,0,0,0;5562461,100004,0,0,0,0,0,0;5577649,4,0,0,0,0,0,24;5592689,21,1,0,0,400,20,110;5606466,4,0,0,0,0,0,4c",
"5609226,4,0,0,0,0,0,0;5616412,4,0,0,0,0,0,0;5628232,11,4,1200,1000,40,2,5a;5640330,21,4,1400,1800,2,20,0;5645210,21,8,2800,2400,4,10,0;5703682,2,0,0,0,0,0,0;5728014,4,0,0,0,0,0,0;5758500,2,0,0,0,0,0,0;5763020,21,2,0,500,100,20,0;5780210,1021,3,800,600,8,8,57;5817857,21,5,2500,1700,10,1,1d;5818798,11,4,1500,1200,4000,1,1b;5851097,20004,0,0,0,0,0,0;5861892,2000021,10,4000,4000,4,10,5;5901497,21,1,350,300,1,1,0;5915629,4,0,0,0,0,0,0",
"5973663,20002,0,0,0,0,0,0;5975022,21,3,800,400,20000,2,1019;5990062,2,0,0,0,0,0,0;6007213,2000021,10,0,0,80,4,0;6061630,21,4,1700,1400,2,1,0;6103114,11,3,800,900,80000,1,0;6103294,21,3,600,400,2,10,0;6104968,200021,3,900,600,4000,1,0;6112401,4,0,0,0,0,0,0;6133894,2000021,8,2800,2300,8,20,0;6137095,100004,0,0,0,0,0,0;6142213,1021,2,0,0,20,8,0;6178850,40002,0,0,0,0,0,0;6214884,21,4,1800,400,8,20,6;6256844,21,4,1500,1300,20,8,1002;6276588,21,4,1700,1500,20,1,2b0011",
"6285791,21,3,1400,700,4000,1,3e;6297941,11,3,850,800,4000,1,0;6320631,21,4,1200,1000,100,1,1d;6337436,21,4,1600,1200,2,20,98;6343408,2,0,0,0,0,0,0;6367785,11,3,950,1000,2,10,0;6368038,11,7,2300,2100,1,1,bd;6390406,2,0,0,0,0,0,0;6400512,11,2,750,700,20,20,0;6430659,20002,0,0,0,0,0,0;6480253,21,3,800,1200,20,1,0;6540606,4,0,0,0,0,0,514c;6544078,21,6,2200,1000,4,8,0;6614221,21,7,0,0,2,2,0;6631034,11,6,2600,1700,10000,2,0;6733059,20004,0,0,0,0,0,0",
"6740720,11,7,2500,2300,2000,10,0;6795211,20002,0,0,0,0,0,0;6799227,4,0,0,0,0,0,0;6836211,21,5,1800,1500,40,2,5a;6849042,21,8,2700,1400,10000,1,0;6850209,10002,0,0,0,0,0,45;6859683,4,0,0,0,0,0,0;6903857,21,4,1900,0,1,1,0;6924874,21,4,1200,600,2000,8,64;6967870,21,3,1200,1000,1,20,1a;6979239,21,3,900,400,400,1,0;7019529,21,3,1000,800,800,8,0;7025445,21,6,2200,0,100,1,0;7030340,10002,0,0,0,0,0,0;7076131,4,0,0,0,0,0,0;7089711,200021,2,450,500,4000,1,0",
"7093411,21,4,1800,1200,4000,8,1034;7153114,20002,0,0,0,0,0,0;7165085,2,0,0,0,0,0,0;7180418,21,4,2400,1400,100,10,6e;7183277,21,3,1200,1800,8000,10,38;7200041,21,5,800,800,20,10,0;7225792,11,4,1300,1400,4000,1,0;7264861,21,3,1600,1200,4000,20,b;7359741,11,4,1850,800,20,20,0;7369217,421,7,1000,500,40,2,1ba;7392745,200021,3,300,300,10,1,0;7405310,10002,0,0,0,0,0,0;7459013,11,4,1800,1500,8,20,6;7478431,21,2,500,0,400,1,2a;7489323,21,1,300,250,4000,1,0;7512044,2,0,0,0,0,0,0",
"7526150,11,4,900,1600,20,1,0;7562372,11,5,1500,1800,20,20,0;7565547,4,0,0,0,0,0,0;7572887,21,4,1500,1600,1,10,0;7576264,21,4,1700,0,8000,1,1b;7602840,21,6,1200,1200,20,10,16;7617253,4,0,0,0,0,0,0;7623640,21,1,100,300,8,20,6;7625614,40002,0,0,0,0,0,0;7634581,2000021,10,-2,0,20,20,0;7653207,2,0,0,0,0,0,1c2;7670542,11,3,600,1300,8,20,0;7672244,2,0,0,0,0,0,0;7700132,200021,6,1500,2400,80000,10,3e;7736719,21,3,0,600,40,8,0;7802006,200021,2,500,200,2,20,0",
"7805359,11,3,900,800,200,1,0;7811875,100004,0,0,0,0,0,0;7817703,40002,0,0,0,0,0,26;7845138,21,5,-2,0,10,20,0;7892180,11,2,400,1000,40,2,0;7902349,11,1,200,300,2,20,40;7914843,200021,3,200,1400,800,10,0;7935043,4,0,0,0,0,0,0;7953868,21,4,1000,1700,10,20,0;8034697,21,5,2000,1000,2,20,0;8041569,1021,3,200,200,80,4,39;8057630,20004,0,0,0,0,0,0;8058240,11,3,1000,1100,4,10,0;8062132,2000021,10,0,0,80000,20,0;8124921,11,1,200,300,2,20,40;8175346,21,3,200,100,2000,4,0",
"8198712,82,0,0,0,0,0,0;8201910,21,2,550,500,40,2,0;8233522,1021,3,1000,1000,20,20,1;8251996,2,0,0,0,0,0,f;8275702,2,0,0,0,0,0,34;8279188,20004,0,0,0,0,0,0;8316661,1021,2,400,200,8,10,35;8323633,20004,0,0,0,0,0,0;8353769,11,6,2100,1600,8,8,0;8396952,21,4,1100,1100,4,10,5;8400623,2000021,8,-2,-2,80000,20,0;8471389,11,4,1200,1400,20,4,0;8483333,21,8,2800,2500,4000,1,0;8487449,21,1,0,0,2,20,0;8508055,11,3,1200,0,4000,1,0;8581705,21,4,900,1500,8,4,45",
"8594079,1021,3,1000,1000,10000,4,22;8628798,4,0,0,0,0,0,0;8632967,20002,0,0,0,0,0,0;8634636,200021,2,800,500,4000,1,0;8687195,21,2,300,200,400,10,0;8698851,4,0,0,0,0,0,0;8715625,11,2,500,500,20,20,0;8730435,40002,0,0,0,0,0,451019;8783685,11,2,700,600,4,10,0;8794435,21,7,-2,0,8,20,0;8806072,21,4,1600,800,1,8,0;8822710,21,8,2400,1200,20,20,1;8842266,10002,0,0,0,0,0,0;8903700,21,3,1200,2000,8,20,6d;8944575,11,3,700,800,8,20,0;8949584,2,0,0,0,0,0,0",
"8951260,20004,0,0,0,0,0,0;8964854,10002,0,0,0,0,0,0;8967776,2000021,10,4000,4000,4,10,4a;9056100,21,8,2800,1000,1,2,2f;9074847,4,0,0,0,0,0,0;9076207,200021,1,300,300,1,1,2b;9109991,21,2,500,800,200,20,33;9126351,21,2,1000,500,40,2,12;9145181,4,0,0,0,0,0,0;9156135,21,2,400,800,2,20,98;9159938,11,3,800,900,4000,1,0;9197735,11,3,1100,900,1,1,0;9201964,4,0,0,0,0,0,0;9264485,21,1,100,100,8000,4,19d;9267769,4,0,0,0,0,0,0;9284723,21,5,1600,1200,80000,1,50",
"9327502,21,4,1000,1500,1000,10,3008;9354555,2,0,0,0,0,0,55;9365703,21,2,900,400,1,8,66;9373534,40002,0,0,0,0,0,0;9391354,21,6,2400,1200,2000,20,0;9411399,21,6,800,800,1,20,c008;9418534,21,3,600,1400,20,20,bc;9430387,11,2,600,600,1000,8,0;9433350,2000021,8,3000,2500,2000,20,dd0023;9540040,11,6,1450,2200,40,2,0;9576193,2,0,0,0,0,0,0;9596126,2000021,6,2300,2000,2,20,cf;9603356,21,4,2000,1600,8,8,45;9622164,40002,0,0,0,0,0,0;9628664,21,6,2400,1200,4,10,0;9633505,21,4,1000,1800,40000,2,52",
"9637706,21,3,1600,300,4000,1,0;9666558,21,4,200,2000,2000,1,0;9720537,2,0,0,0,0,0,0;9744376,4,0,0,0,0,0,ac;9748752,21,6,2400,1000,8,20,0;9786492,82,0,0,0,0,0,0;9817927,21,3,800,1600,4000,1,0;9837195,21,4,1800,900,100000,8,10;9845733,82,0,0,0,0,0,0;9848939,2000021,3,1400,1300,8000,1,0;9897998,21,3,1000,400,200,8,10;9952083,10002,0,0,0,0,0,0;9995766,20004,0,0,0,0,0,0;9999961,2,0,0,0,0,0,0;10000000,21,10,4000,4000,200000,40,0;10000010,21,10,-2,-2,200000,40,0",
"10004783,40002,0,0,0,0,0,34;10012614,20002,0,0,0,0,0,0;10026986,21,8,2700,1100,80000,10,3e;10032958,21,5,1500,900,2000,10,0;10035717,20002,0,0,0,0,0,0;10060427,21,7,2800,2200,1,1,1d;10069180,100004,0,0,0,0,0,0;10071456,11,4,800,1500,1,1,0;10080320,80002,0,0,0,0,0,0;10097168,21,6,2400,1800,2000,1,0;10110717,21,2,800,100,20,1,0;10118318,4,0,0,0,0,0,0;10132124,21,3,1500,1400,40,8,0;10178757,1021,1,300,300,2,20,1002;10189126,21,4,900,1400,2,20,0;10202894,11,4,1550,1200,200,8,0",
"10209545,21,4,1000,1500,10,1,0;10236520,21,4,1500,1000,1,8,2b;10248192,2,0,0,0,0,0,0;10262698,11,4,1100,1400,100,1,0;10315429,11,4,1000,1300,20,20,0;10321588,21,4,1800,1000,4000,10,0;10352095,40002,0,0,0,0,0,0;10375182,21,4,1200,1900,1,4,0;10389794,200021,1,0,0,8,20,0;10449150,21,4,1000,1200,20,8,16;10456559,21,1,0,0,40,2,0;10476868,11,4,1000,1300,100,1,0;10485110,2000021,8,2900,1600,40000,2,0;10489311,4,0,0,0,0,0,0;10509340,21,6,2000,2000,20,1,7;10537981,4,0,0,0,0,0,0",
"10538007,11,5,1750,1550,4000,1,0;10591919,1021,3,800,1400,20,10,26;10598400,11,2,600,700,40,2,0;10651797,100004,0,0,0,0,0,0;10667321,2,0,0,0,0,0,0;10691144,10002,0,0,0,0,0,2f;10712320,21,4,1600,1000,4,10,30;10755153,21,4,1700,1400,80,4,52;10759529,4,0,0,0,0,0,0;10789972,a1,4,500,1000,1,10,0;10809984,21,3,1000,1000,2,1,0;10859908,11,3,1100,700,20,1,0;10875327,21,10,2500,2500,200,20,1021;10925955,2,0,0,0,0,0,18e;10963799,21,4,1000,1000,40,2,0;10979723,21,4,1100,1500,4000,1,4",
"10992251,11,4,1200,800,20,10,0;11012887,21,4,1700,400,10000,4,22;11021521,21,1,0,0,4000,1,0;11047543,2,0,0,0,0,0,0;11052544,2,0,0,0,0,0,d;11091375,11,4,1900,1600,2000,8,0;11102908,80002,0,0,0,0,0,20;11125718,21,4,1500,1800,2000,20,0;11136371,4,0,0,0,0,0,47;11159464,200021,1,800,1500,80000,10,7f003e;11224103,21,6,2300,1600,2000,4,119d0041;11224934,4,0,0,0,0,0,0;11232355,21,4,1600,400,100000,1,0;11250655,11,5,1800,1500,80000,2,be;11260714,21,8,2900,2400,4,20,ef;11264180,10002,0,0,0,0,0,0",
"11287364,1021,3,1000,800,20,1,0;11321183,11,4,1800,1500,1,20,0;11324436,21,3,800,900,1000,10,0;11366199,21,7,2700,1000,200,20,12d;11373345,4,0,0,0,0,0,0;11384280,21,4,1400,1300,20,20,0;11390349,21,3,800,1500,800,1,2a;11448373,21,4,0,2000,8,20,0;11458071,2000021,8,2400,1500,4,10,0;11460577,21,4,1200,1600,1,1,93;11471117,40002,0,0,0,0,0,0;11508758,21,6,0,2500,2,20,0;11548522,21,1,100,100,4000,10,0;11549357,11,4,1500,1800,100,1,2066;11593137,100004,0,0,0,0,0,8900cf;11596936,4,0,0,0,0,0,0",
"11613567,21,6,2200,1200,200,20,33;11662742,21,4,1700,0,4,10,0;11678191,421,1,0,0,4,10,0;11685347,21,3,1000,300,8,4,0;11714098,11,5,1250,2100,40,2,0;11722335,21,4,1800,1000,80000,10,3e;11741041,20004,0,0,0,0,0,0;11743119,21,2,1000,1000,20,8,0;11747708,1021,1,400,800,400,8,0;11760174,21,1,200,300,1,8,0;11761845,11,6,2400,2150,8,20,45;11793047,11,3,300,1300,8,20,0;11813722,2,0,0,0,0,0,0;11813953,11,4,1800,600,4000,4,0;11819616,21,8,2800,2600,400,8,0;11830996,2,0,0,0,0,0,0",
"11834972,21,4,1200,800,1,4,39;11868825,2,0,0,0,0,0,ac;11877465,a1,6,2500,2000,40,2,3a;11913700,40002,0,0,0,0,0,9;11925569,4,0,0,0,0,0,0;11954712,21,3,1600,300,20000,8,0;11961740,2,0,0,0,0,0,0;11987744,11,4,1800,1000,8000,8,0;12057781,11,1,400,400,8,20,ac;12071500,2,0,0,0,0,0,0;12076263,21,3,1200,900,4000,1,58;12079734,21,4,1200,1000,20,10,0;12117532,20004,0,0,0,0,0,0;12143771,11,2,600,600,80,4,0;12146024,11,5,1400,1500,1000,2,0;12160911,21,3,1500,0,100,1,0",
"12171659,21,4,2100,800,4,10,0;12174035,40002,0,0,0,0,0,0;12181376,2,0,0,0,0,0,0;12183332,20002,0,0,0,0,0,0;12206212,2000021,6,1950,2100,200,8,64;12216615,4,0,0,0,0,0,1d;12235475,21,4,1600,1200,8,10,35;12247206,10002,0,0,0,0,0,0;12253117,4,0,0,0,0,0,0;12296376,21,3,1000,100,1000,10,e;12298909,21,6,2400,2000,2000,10,0;12299841,21,4,1800,1200,1,1,58;12324546,40002,0,0,0,0,0,0;12398280,21,1,100,100,4,10,0;12435193,21,4,1900,1600,2000,8,1d;12436646,11,3,1050,900,40,2,0",
"12469386,21,4,1300,1300,400,20,0;12470447,2,0,0,0,0,0,0;12472242,21,1,300,350,800,1,0;12482652,11,2,0,1000,4000,10,f;12493482,11,4,1800,1050,4,10,0;12503902,20004,0,0,0,0,0,1ba;12510878,21,7,2300,2000,4,10,10a;12538374,21,1,100,100,40,2,12;12600382,2000021,4,1800,0,2,20,de;12607053,4,0,0,0,0,0,0;12624008,21,7,2000,1500,80000,10,0;12694768,21,4,1700,1100,8,4,0;12735388,40002,0,0,0,0,0,0;12755462,21,4,1500,400,1,1,ac;12800777,2000021,4,1600,1200,200,8,0;12817939,21,6,1700,600,8,1,41",
"12829151,11,4,1400,1400,1,1,0;12863633,4,0,0,0,0,0,0;12883044,11,2,550,450,80,4,0;12923641,20002,0,0,0,0,0,0;12953226,21,4,2000,800,8,20,0;12958919,21,4,1100,800,8,20,49;12965761,421,4,300,2000,400,1,0;12986778,2,0,0,0,0,0,3013;13026402,21,2,300,400,20,4,0;13039848,11,3,1300,2000,100,1,0;13069066,11,6,1750,2030,10000,1,0;13093792,21,4,1400,1600,1,20,c008;13179332,11,1,100,2100,80,4,0;13193642,11,1,300,400,400,20,0;13215230,21,3,1200,900,1,1,0;13220032,21,4,1000,1000,4,10,30",
"13250922,2000021,5,2000,500,800,1,0;13314457,21,1,600,100,20000,2,0;13316346,21,4,0,2000,20,1,0;13361027,1021,3,1000,1000,2000,8,29;13386503,21,5,1700,1600,8000,1,0;13409151,200021,3,900,300,4000,1,0;13429800,11,4,1600,800,20000,2,0;13438207,4,0,0,0,0,0,0;13455953,21,1,100,1000,1,1,a042;13474291,2000021,4,1000,0,4,2,18;13478040,21,1,100,100,4000,1,0;13504844,4,0,0,0,0,0,b0;13521194,21,4,1600,1200,8,20,0;13522325,2000021,4,1700,1000,80,4,0;13532663,200021,2,800,800,100,1,0;13582837,21,1,900,0,1,20,b",
"13599884,21,1,250,300,20,1,0;13604200,2,0,0,0,0,0,0;13626450,10002,0,0,0,0,0,0;13676474,11,4,1500,800,8,20,0;13685271,4,0,0,0,0,0,0;13708425,1021,3,300,1300,8,4,57;13723605,11,4,1600,1000,8,20,0;13761956,1021,1,800,200,80,4,2c;13821299,2001021,4,1900,1600,8,20,0;13839120,21,4,1200,1200,20,1,51;13846680,21,7,2000,1500,80000,4,0;13893596,2000021,10,-2,0,2,20,0;13944422,21,4,1900,700,80000,2,0;13945283,21,4,1000,1850,8,20,0;13955608,20004,4,0,2000,20,1,0;13997673,2,0,0,0,0,0,0",
"14015067,11,6,1800,1900,4000,1,0;14037717,11,4,1400,1200,200,8,0;14047624,21,7,2700,1800,1,4,39;14087893,10002,0,0,0,0,0,0;14089428,21,4,1700,1000,20,10,0;14141448,2000021,8,2600,2500,800,1,0;14148099,21,6,2300,1100,20,20,15;14181608,11,2,800,600,400,1,0;14198496,21,1,0,0,2,10,0;14255590,21,4,700,1000,10,20,0;14258627,21,8,2800,1000,100,1,0;14261867,21,2,300,200,800,20,0;14291024,2000021,1,-2,-2,20,10,0;14315573,100004,0,0,0,0,0,0;14318794,20004,0,0,0,0,0,0;14342283,20004,0,0,0,0,0,0",
"14344682,21,4,1600,1200,1,1,0;14391920,10002,0,0,0,0,0,0;14430063,21,4,1400,1600,8,20,45;14462257,21,8,2900,2100,2,2,0;14464864,4,0,0,0,0,0,0;14466224,2000021,8,1000,800,200,8,0;14472500,21,2,800,800,800,1,0;14506878,200021,3,500,500,20,10,0;14507213,4,0,0,0,0,0,17;14531242,11,4,1800,1700,8,20,0;14536035,21,4,1700,1600,1,20,0;14550855,4,0,0,0,0,0,b;14553285,2000021,9,900,2300,2,10,104f;14613029,4,0,0,0,0,0,26;14618326,200021,1,300,300,1,1,2b;14644902,200021,3,800,900,2,10,0",
"14677495,21,3,800,1100,4000,1,6042;14702066,21,5,1900,1200,20,1,0;14708569,11,3,800,1000,400,1,0;14729426,21,1,0,500,80000,10,0;14730606,20004,0,0,0,0,0,0;14731897,10002,0,0,0,0,0,0;14772491,20002,0,0,0,0,0,0;14778250,21,5,2000,1200,2,8,0;14785765,21,4,1600,1000,200,20,33;14851496,11,4,1200,1500,40,2,0;14898066,11,4,1900,1200,8000,20,0;14936691,21,6,2400,1200,80000,10,3e;14943837,1021,4,1000,2000,2000,8,0;14977074,11,5,1800,1500,8000,4,0;14983497,1021,2,400,600,200,8,37;14989021,21,7,2700,1000,200,8,12d",
"15013468,21,10,3000,2500,4000,10,5c;15023985,11,5,1600,1500,100,1,0;15025844,11,4,800,2000,2,10,0;15042735,11,2,900,200,2,8,0;15052462,40002,0,0,0,0,0,0;15083728,4,0,0,0,0,0,0;15090429,21,4,1500,1600,4,8,0;15103313,10002,0,0,0,0,0,0;15150365,21,3,1000,700,2,10,0;15150371,11,2,700,600,8,20,45;15169262,1021,2,300,200,80,4,39;15175429,21,3,1200,900,20,20,63;15187079,21,10,3000,3000,800,20,1021;15259703,20002,0,0,0,0,0,62;15270885,400021,4,2300,0,1,1,ac0062;15286412,4,0,0,0,0,0,5042",
"15294090,4,0,0,0,0,0,0;15303296,11,3,1000,500,8,20,0;15305240,2,0,0,0,0,0,0;15310033,1021,1,0,0,20,20,1017;15313433,4,0,0,0,0,0,b;15317640,21,7,2500,800,20,1,15;15341821,21,3,300,300,400,1,0;15367030,11,4,1200,1400,800,1,0;15383415,21,3,500,1000,800,20,0;15394083,21,3,1200,800,4000,1,6042;15401633,11,2,800,400,1,1,0;15471265,10002,0,0,0,0,0,0;15475415,21,3,1500,1000,80000,10,c;15480588,11,4,1500,1200,80000,1,0;15507080,11,2,700,500,2,20,0;15510988,11,2,700,600,1000,8,0",
"15552258,4,0,0,0,0,0,0;15576074,2,0,0,0,0,0,57;15595052,21,4,1700,800,1,10,0;15605085,21,7,2500,1500,20,10,2;15629801,2,0,0,0,0,0,0;15653824,21,3,1000,1200,8,20,0;15658249,21,3,1400,1500,80000,10,3e;15684835,4,0,0,0,0,0,0;15717011,21,3,1000,1600,100,10,46;15734813,11,4,0,2100,4000,1,0;15800838,4,0,0,0,0,0,0;15820147,11,3,800,1000,40,2,0;15839054,21,2,800,600,2,20,17;15854426,80002,0,0,0,0,0,37;15866454,2,0,0,0,0,0,0;15894048,21,8,3000,2200,10000,1,0",
"15935204,21,6,2300,2000,100000,8,0;15939448,21,4,800,2000,800,1,3e;15951532,21,6,2400,1800,1,1,4;15960641,21,4,1600,600,2000,10,0;16008155,21,1,100,100,80000,20,3c;16067089,4,0,0,0,0,0,0;16111820,21,6,2300,1500,10000,4,22;16135253,21,4,1500,1300,4,1,0;16191953,21,8,2600,1400,100000,1,0;16197610,21,4,800,0,4,2,18;16222645,21,2,500,800,1,8,0;16226786,200021,3,200,500,8,20,0;16227556,20002,0,0,0,0,0,0;16229315,21,2,650,600,800,1,0;16241441,21,2,300,300,800,4,1e;16246527,11,3,950,1100,4000,1,0",
"16255442,4,0,0,0,0,0,0;16268841,21,4,1700,1200,4,1,0;16308000,20004,0,0,0,0,0,0;16353197,11,3,900,800,80000,1,0;16392422,400021,4,900,1400,2,20,62;16430187,10002,0,0,0,0,0,0;16435215,2,0,0,0,0,0,0;16437822,10002,0,0,0,0,0,0;16469012,21,5,2000,1500,1,10,0;16475472,21,5,2100,1000,8,20,45;16509093,21,4,1600,1700,10,1,0;16516630,21,5,1300,900,200,20,33;16556849,21,4,1700,1200,1,10,0;16587243,11,4,1800,1700,800,1,0;16589042,21,7,2300,2100,1,20,bd;16616620,2,0,0,0,0,0,0",
"16638212,1021,1,0,100,4,10,0;16674846,4,0,0,0,0,0,0;16678947,4,0,0,0,0,0,0;16708652,10002,0,0,0,0,0,11;16751086,21,3,600,1400,800,4,3e;16762927,20002,0,0,0,0,0,2e;16768387,200021,4,1200,1000,8,20,0;16825874,1021,3,800,200,2,8,0;16828633,1021,3,800,1200,20,20,2;16886617,2000021,8,2600,0,80000,20,3c;16898077,2000021,8,3000,2500,20,8,0;16899564,11,4,1600,800,1,1,0;16909657,21,4,1800,1200,80000,20,3c;16923472,21,3,1600,500,8000,20,58;16940215,1021,1,200,300,400,1,2a;16946849,20004,0,0,0,0,0,0",
"16956455,21,4,1800,1000,8000,1,0;16970158,4,0,0,0,0,0,0;16972957,11,5,1600,1400,4,20,0;16984449,821,4,1500,1500,800,4,0;17021204,21,6,2300,1200,800,20,0;17045014,21,4,1600,800,10000,4,604e;17078030,20004,0,0,0,0,0,0;17092736,2,0,0,0,0,0,0;17115745,11,3,1200,900,80000,1,0;17132130,2000021,8,3400,2400,1,20,c008;17178486,4,0,0,0,0,0,0;17185260,21,6,2400,0,8,20,0;17189677,2,0,0,0,0,0,0;17192817,11,5,1000,2200,80,4,0;17214465,21,4,700,2000,40,2,0;17238333,11,2,550,400,8,20,0",
"17243896,21,4,0,1500,800,1,0;17259470,21,4,1800,0,10,20,0;17266660,1021,2,300,500,4,10,0;17285476,21,1,200,300,800,1,2a;17286057,21,8,-2,-2,80,10,0;17313545,21,6,2500,1800,8,20,0;17358176,11,3,1100,800,2,10,0;17363041,21,2,600,400,200,8,1e;17393207,21,4,1600,1500,2,1,2e;17415895,21,4,1800,1200,80,4,32;17441953,11,3,700,900,40,2,0;17444133,21,4,1700,1650,40000,10,0;17449108,2,0,0,0,0,0,0;17490535,4,0,0,0,0,0,c;17511156,11,3,800,1200,1,1,0;17521642,4,0,0,0,0,0,0",
"17535588,11,4,850,1400,40,2,0;17559367,21,3,1000,1100,40,2,0;17573739,21,6,2400,2000,200,8,0;17589298,40002,0,0,0,0,0,110;17597059,21,5,800,600,8,20,0;17649753,21,4,2100,1200,80000,10,3e;17653779,4,0,0,0,0,0,0;17655904,2,0,0,0,0,0,0;17658803,11,6,2400,1400,2000,8,0;17706537,21,4,1800,0,100,1,0;17720747,1021,4,1700,1200,2,20,0;17732278,21,3,300,900,400,10,1f;17733394,11,3,1000,900,10,20,0;17810268,21,4,500,0,4,2,18;17814387,4,0,0,0,0,0,0;17841097,21,1,100,100,20,1,0",
"17874674,20004,0,0,0,0,0,0;17896384,20002,0,0,0,0,0,0;17948378,1021,3,1700,800,10000,4,22;17955766,21,3,600,800,1,2,1f;17968114,11,4,1300,1400,20000,2,0;17985575,21,4,1200,1100,2,20,0;18036057,21,5,1900,1400,4,10,10a;18060565,21,5,2200,1600,200,8,29;18096222,4,0,0,0,0,0,0;18158397,20004,0,0,0,0,0,0;18161786,80002,0,0,0,0,0,0;18180762,11,4,1200,1300,100,1,0;18190572,4,0,0,0,0,0,0;18235577,21,2,300,700,800,1,0;18246479,11,5,1800,1300,8000,1,0;18271561,4,0,0,0,0,0,0",
"18282103,21,3,1600,1000,4000,10,35;18302224,10002,0,0,0,0,0,9;18318842,21,4,1800,1300,40,2,75;18325492,21,3,1000,1000,20,8,16;18372968,21,3,1500,300,80000,1,0;18378582,2000021,8,2800,2300,4,10,0;18407024,1021,2,100,0,1000,10,e;18426196,21,4,1900,1300,1,10,107a;18430390,21,4,1800,500,8000,8,0;18482591,21,3,400,1000,2,2,2f;18489208,21,1,200,200,400,2,0;18511384,2,0,0,0,0,0,46;18517177,20004,0,0,0,0,0,0;18590133,21,1,0,0,8,20,ac;18591904,2,0,0,0,0,0,0;18605135,20004,0,0,0,0,0,0",
"18634367,20004,0,0,0,0,0,0;18654201,21,6,1200,2400,100,1,5c;18710707,11,3,800,700,40,2,0;18712704,4,0,0,0,0,0,b;18724123,21,6,2000,1000,8,20,b;18739764,4,0,0,0,0,0,0;18752938,10002,0,0,0,0,0,0;18756904,2,0,0,0,0,0,0;18807108,20004,0,0,0,0,0,0;18816758,4,0,0,0,0,0,65;18828179,21,6,2400,1000,20000,2,0;18842395,21,5,2200,0,8,20,0;18891691,21,8,2700,1500,20,1,0;18895832,2,0,0,0,0,0,0;18914778,11,1,400,300,40,2,0;18937875,40002,0,0,0,0,0,0",
"18960169,21,4,1000,0,1,20,ac;18964575,21,1,0,0,20,1,0;19012345,21,4,1000,1200,8,20,0;19019586,21,3,400,1900,100,1,47;19024706,4,0,0,0,0,0,0;19028307,21,8,3800,1200,8000,1,13e;19041767,21,4,1500,0,2,2,0;19086954,421,1,100,100,8,20,ac;19139516,1021,4,1600,1300,4000,1,24;19153634,21,5,2000,1400,10,20,0;19159413,2,0,0,0,0,0,0;19163116,21,3,1500,1200,100,1,1047;19182751,21,4,1800,1200,20,10,2;19230407,10002,0,0,0,0,0,0;19252988,100004,0,0,0,0,0,0;19312169,20002,0,0,0,0,0,0",
"19327348,200021,3,500,1500,2,20,bf;19357125,21,4,1600,400,8,20,0;19384334,80002,0,0,0,0,0,0;19394153,2,0,0,0,0,0,0;19406822,21,3,0,1600,4,1,0;19439119,21,2,1000,800,8,10,35;19441018,2000021,8,2600,0,1000,10,28;19451302,20004,0,0,0,0,0,0;19505896,1021,2,1200,400,400,1,0;19523799,2,0,0,0,0,0,0;19578592,40002,0,0,0,0,0,0;19594506,21,4,1800,800,1,10,9;19605133,21,1,100,100,800,1,2a;19612721,21,4,1000,1000,1,1,0;19642774,1021,2,400,200,20,10,1017;19642889,21,4,2100,1600,20,1,1d",
"19665973,21,1,0,0,8,20,0;19733961,21,2,0,0,1000,10,28;19737320,11,5,1500,1800,20,20,0;19740112,21,4,1000,1000,100,1,0;19763315,4,0,0,0,0,0,0;19827717,2,0,0,0,0,0,0;19844995,20002,0,0,0,0,0,0;19847532,21,9,2700,1600,80,4,0;19877898,21,7,2600,1200,800,8,41;19932396,10002,0,0,0,0,0,65;19959742,21,4,1700,900,40,2,3a;19980975,10002,0,0,0,0,0,0;20003527,21,5,1000,1000,4,2,18;20057949,4,0,0,0,0,0,0;20060230,11,3,300,1200,1,1,0;20065322,10002,0,0,0,0,0,a4",
"20065549,20002,0,0,0,0,0,0;20101223,2,0,0,0,0,0,0;20127343,21,3,1200,1800,20,20,2;20138923,4,0,0,0,0,0,0;20140382,100004,0,0,0,0,0,0;20174189,21,5,2000,2000,400,1,2a;20188127,2,0,0,0,0,0,0;20193924,21,7,2100,800,4,10,0;20210570,21,4,1700,1000,4000,10,0;20228463,21,3,0,1850,2,10,0;20264508,2,0,0,0,0,0,0;20277860,11,3,1500,0,10,20,0;20315854,11,4,1100,1200,2000,8,0;20351153,21,4,1400,600,4000,20,0;20358953,21,5,1800,2200,20000,2,1b8;20374520,20004,0,0,0,0,0,0",
"20394040,21,5,1550,1800,1,1,17b;20436034,40002,0,0,0,0,0,0;20438745,821,5,1500,500,80,4,0;20450925,1021,1,200,300,4,10,0;20457551,40002,0,0,0,0,0,0;20470500,21,4,1800,400,40000,2,0;20474741,21,4,1800,1200,1,10,66;20522190,4,0,0,0,0,0,0;20529766,21,5,2400,1000,1000,10,0;20541432,11,4,1050,1200,8,20,0;20546916,21,4,1600,2000,400,1,0;20586572,21,3,1000,0,2000,1,0;20624263,11,5,1700,1500,200,8,0;20644748,20004,0,0,0,0,0,0;20686759,40002,0,0,0,0,0,26;20700531,21,4,1500,1000,1,2,2f",
"20721759,4,0,0,0,0,0,0;20721928,11,4,1600,1400,1,10,3008;20727787,4,0,0,0,0,0,0;20765952,20002,0,0,0,0,0,0;20781762,4,0,0,0,0,0,0;20797524,21,3,300,300,20,1,0;20831168,11,3,1100,800,2000,8,0;20838380,21,3,200,1000,20000,2,1b8;20848593,11,3,1150,900,40,2,0;20858318,4,0,0,0,0,0,1a;20871001,2,0,0,0,0,0,0;20932152,1021,5,700,1400,20,8,1017;20939559,21,4,1400,200,8,20,0;20951752,21,8,2800,1400,4,10,0;20985997,4,0,0,0,0,0,0;21007444,4,0,0,0,0,0,0",
"21015833,21,3,1000,700,1,1,0;21051146,21,4,1400,1700,2,4,c5;21051977,21,1,200,400,400,1,0;21070956,4,0,0,0,0,0,0;21074344,21,2,300,500,4,10,0;21143940,10002,0,0,0,0,0,a5;21155323,821,4,1500,500,100,1,0;21159309,1021,1,0,0,2000,10,3f;21179143,2,0,0,0,0,0,3c;21208154,21,10,-2,-2,8,20,0;21219755,4,0,0,0,0,0,0;21237481,20004,0,0,0,0,0,6e;21239280,11,1,400,300,10,20,0;21263083,11,4,1500,1200,4000,1,0;21296383,21,2,100,600,200,8,0;21297224,21,4,1800,500,4,10,0",
"21323861,2,0,0,0,0,0,0;21340051,21,4,2000,500,8000,1,0;21347810,21,2,400,500,400,1,0;21350571,4,0,0,0,0,0,1b;21362970,21,4,1850,400,4000,1,0;21417692,21,4,2000,800,2,20,0;21420702,20002,0,0,0,0,0,b9;21454943,1021,3,1400,800,100000,1,0;21466326,4,0,0,0,0,0,0;21481146,4,0,0,0,0,0,0;21488686,4,0,0,0,0,0,0;21496848,a1,6,2600,2100,40,2,3a;21502796,200021,2,200,100,4000,10,38;21558682,20004,0,0,0,0,0,0;21597117,4,0,0,0,0,0,0;21598948,20004,0,0,0,0,0,0",
"21615956,1011,1,100,2000,2000,4,2c;21636650,4,0,0,0,0,0,0;21672573,21,4,1300,2200,8,10,0;21698716,21,4,1400,800,200,8,1034;21702241,40002,0,0,0,0,0,0;21768554,20004,0,0,0,0,0,0;21770260,20002,0,0,0,0,0,0;21785144,21,6,2000,1600,2000,10,38;21817254,11,2,750,600,1000,8,0;21840375,4,0,0,0,0,0,106e;21843307,20004,0,0,0,1,10,0;21844576,11,3,1000,1000,1,8,3008;21879581,4,0,0,0,0,0,17;21887179,21,4,1700,1200,1,20,0;21888494,2,0,0,0,0,0,0;21900719,40002,0,0,0,0,0,0",
"21908319,4,0,0,0,0,0,0;22009013,21,6,2400,0,8,20,100a;22020907,4,0,0,0,0,0,0;22026707,11,2,600,500,2,20,0;22046459,40002,0,0,0,0,0,0;22056710,2000021,8,3000,2100,10,20,8e;22082163,20004,0,0,0,0,0,4;22123627,2,0,0,0,0,0,0;22147147,40002,0,0,0,0,0,0;22171591,21,1,100,100,100000,1,0;22201234,20004,0,0,0,0,0,38;22205600,4,0,0,0,0,0,0;22318971,1021,2,0,1000,4000,10,0;22339232,21,1,300,200,10,20,0;22346472,2,0,0,0,0,0,0;22359980,20004,0,0,0,0,0,0",
"22371016,21,3,1200,800,20,20,1;22377815,821,4,1500,500,40,2,0;22386234,21,4,1500,1000,4,10,0;22419772,21,3,1000,1000,4,8,52;22431243,2,0,0,0,0,0,10e;22479888,4,0,0,0,0,0,0;22493811,2,0,0,0,0,0,0;22499463,11,4,100,2000,80000,1,50;22512237,21,7,2800,1500,20,1,0;22537443,10002,0,0,0,0,0,0;22539270,20002,0,0,0,0,0,24;22567609,21,2,1000,100,4000,1,78;22587018,21,4,1600,1000,10000,2,0;22589918,10002,0,0,0,0,0,0;22609617,21,3,1300,800,1,20,0;22610082,2,0,0,0,0,0,0",
"22624373,21,4,1700,200,2,10,38;22628574,4,0,0,0,0,0,0;22666164,21,4,1000,600,20,1,0;22702055,80002,0,0,0,0,0,0;22751868,80002,0,0,0,0,0,11;22754505,21,3,1100,0,100,1,0;22790789,21,5,2100,1000,20,2,15;22796548,20002,0,0,0,0,0,45;22835145,1021,2,1300,0,200,20,33;22837504,1021,4,1700,300,200,8,37;22855882,11,4,1400,800,1,20,0;22873798,21,3,1000,300,4000,1,0;22910685,11,3,500,1600,400,1,0;22959079,2,0,0,0,0,0,89003e;22991179,20002,0,0,0,0,0,0;22996376,21,7,2700,1500,4000,1,0",
"23008320,2,0,0,0,0,0,57;23032273,11,3,900,600,8,20,0;23051413,21,6,2200,1500,800,1,2a;23087070,21,4,1600,1000,400,1,0;23093604,1021,2,100,0,1,1,100d;23115241,11,4,1800,1100,1,1,100d;23116808,21,6,2200,1900,10,4,0;23118924,21,4,1500,1200,8,20,0;23168060,21,2,1000,500,1,1,0;23171610,10002,0,0,0,0,0,0;23205979,21,3,300,200,10,20,0;23265313,2,0,0,0,0,0,0;23265594,421,3,500,500,20,20,0;23274061,21,3,700,100,1000,10,e;23282832,4,0,0,0,0,0,0;23289281,21,3,1000,1000,1,1,0",
"23297235,21,4,1900,200,4000,4,2c;23299957,2,0,0,0,0,0,1016;23303072,2000021,8,-2,0,2000,1,0;23309606,21,6,2800,1800,8,4,6d;23323812,4,0,0,0,0,0,0;23327298,4,0,0,0,0,0,0;23401839,21,4,1400,1000,4,10,0;23408872,21,1,100,2000,40,2,0;23421244,21,4,1000,1600,10,20,0;23424603,80002,0,0,0,0,0,0;23440062,20004,0,0,0,0,0,0;23471572,4,0,0,0,0,0,0;23516703,20004,0,0,0,0,0,0;23535429,21,4,0,1500,1,1,52;23558733,21,8,2200,0,400,4,0;23571046,21,2,800,800,20,1,0",
"23615409,20002,0,0,0,0,0,0;23635815,11,3,1750,0,400,1,0;23639291,4,0,0,0,0,0,0;23659124,11,6,2000,1700,40000,2,0;23701465,2,0,0,0,0,0,0;23756165,21,5,1000,1000,2,20,410003;23770284,21,6,2400,1000,2000,8,0;23771716,11,4,1800,800,20000,2,0;23782705,21,4,1800,800,20,1,36;23842445,40002,0,0,0,0,0,0;23846921,21,8,3100,3100,4,10,5;23869735,20004,0,0,0,0,0,149;23915499,21,3,1400,1600,8,20,0;23927545,21,4,1700,1200,10000,4,22;23927567,200021,2,300,500,200,8,0;23950192,1021,2,1300,0,40,2,2f",
"23965037,82,0,0,0,0,0,0;24019261,2,0,0,0,0,0,0;24025620,21,4,700,1600,1,1,0;24040093,21,4,1700,1000,8,10,35;24068492,4,0,0,0,0,0,0;24082387,4,0,0,0,0,0,0;24094653,2,0,0,0,0,0,46;24096228,2,0,0,0,0,0,0;24103628,21,3,600,700,2,20,0;24104865,21,6,2300,1500,80000,20,c;24128274,21,5,1600,1800,1,2,0;24137081,21,3,300,0,40,2,0;24140059,200021,2,500,300,4000,20,0;24194033,11,3,900,800,40,2,0;24221739,21,4,1100,1900,8,1,0;24268052,4,0,0,0,0,0,0",
"24285858,2,0,0,0,0,0,19;24291651,21,4,0,1800,1,10,0;24294108,20002,0,0,0,0,0,0;24311372,11,7,2600,1900,8,20,0;24311595,21,6,1600,1800,20,4,16;24317029,200021,4,1200,2000,2,20,2e;24348204,11,2,700,700,2,20,0;24419823,21,4,1500,1500,20,1,0;24432029,21,4,1600,1300,2,8,2;24433920,11,6,1750,2000,20,20,0;24435369,21,4,1500,700,40,2,0;24449083,20002,0,0,0,0,0,0;24508238,21,1,100,100,200,20,0;24530661,11,4,1750,1000,10,1,0;24545464,4,0,0,0,0,0,17;24566654,100004,0,0,0,0,0,0",
"24611934,11,4,1600,1200,8,20,0;24621460,1021,3,0,1900,20,1,11;24623598,4,0,0,0,0,0,0;24643836,2,0,0,0,0,0,f;24644634,21,4,1800,1400,400,1,2a;24661486,21,4,1600,1200,40,2,0;24668830,40002,0,0,0,0,0,0;24673894,4,0,0,0,0,0,0;24694698,21,3,1200,700,400,1,2a;24707869,4,0,0,0,0,0,0;24725825,21,3,1000,1000,1000,10,3e;24838456,100004,0,0,0,0,0,0;24857466,21,8,2800,2500,2000,20,0;24874630,2,0,0,0,0,0,0;24920410,4,0,0,0,0,0,0;24996659,1021,3,600,100,1000,10,e",
"25034083,21,2,300,500,20,8,16;25050038,4,0,0,0,0,0,0;25090294,2,0,0,0,0,0,0;25109950,21,3,800,1300,1,2,0;25171661,21,2,800,500,1,20,b;25173686,4,0,0,0,0,0,0;25231813,40002,0,0,0,0,0,0;25236056,2000021,4,2400,1200,2000,20,0;25247218,21,5,2100,0,100,1,0;25259669,21,4,1400,0,1,1,ac;25262697,21,4,1500,1500,2,20,2e;25290459,2,0,0,0,0,0,0;25343017,21,3,0,2100,100000,1,0;25343280,2000021,6,2500,2000,10,10,0;25345186,2,0,0,0,0,0,0;25401880,2,0,0,0,0,0,0",
"25407406,40002,0,0,0,0,0,1019;25435080,4,0,0,0,0,0,33;25518020,20002,0,0,0,0,0,0;25531465,21,2,600,500,2,10,0;25551951,21,6,2300,1200,20,20,0;25573054,10002,0,0,0,0,0,0;25578802,20002,0,0,0,0,0,0;25642998,4,0,0,0,0,0,0;25652259,11,4,1500,1600,1,10,0;25652655,1021,1,0,0,20,20,1017;25654671,21,4,2100,400,800,1,2a;25716180,21,2,800,500,4000,1,58;25769732,40002,0,0,0,0,0,0;25771826,21,4,1600,400,20,20,1;25773409,21,3,1300,1800,100,1,0;25774450,2,0,0,0,0,0,0",
"25789292,10002,0,0,0,0,0,11d;25796442,20002,0,0,0,0,0,0;25833572,2000021,11,3750,3400,1,20,1052;25847467,21,2,300,500,8,20,6;25866285,1021,3,200,500,800,1,2a;25880422,2,0,0,0,0,0,0;25882881,11,3,900,1200,10,20,0;25920413,21,4,1600,1800,80000,8,c;25924653,21,4,1700,300,8000,1,1019;25955164,21,7,2600,2200,1000,10,0;25988873,1021,2,1200,800,2000,8,29;26022485,20004,0,0,0,0,0,0;26046205,21,2,400,800,1,20,0;26082117,21,4,1500,1000,2,20,54;26082229,21,3,1300,1200,80,4,65;26084285,21,4,1000,1000,2,20,2e",
"26120084,10002,0,0,0,0,0,0;26157485,21,2,1100,0,1,1,25;26185991,21,4,1000,1200,800,1,0;26202165,21,3,1000,600,8,20,0;26205777,21,6,2400,1000,80,4,0;26254876,821,4,1800,1400,40000,2,0;26257572,20002,0,0,0,0,0,0;26293219,21,3,1000,800,10,4,0;26302522,21,4,1400,1400,20,20,0;26376390,21,1,0,0,2,10,0;26378150,11,5,1800,1600,8000,1,0;26381750,1021,1,100,0,200,4,0;26412047,2,0,0,0,0,0,0;26439287,21,3,1100,600,20,10,1093;26495087,21,4,1550,1550,10,20,8e;26509612,4,0,0,0,0,0,0",
"26533075,4,0,0,0,0,0,0;26566878,11,2,900,200,800,1,0;26640671,20002,0,0,0,0,0,0;26647858,4,0,0,0,0,0,0;26669055,21,4,1400,1000,2,10,0;26701483,21,3,400,400,2,1,0;26704411,21,4,1700,1500,4000,10,35;26722601,21,4,1500,1900,8,20,100a;26725158,2,0,0,0,0,0,0;26775203,21,3,0,1600,200,20,33;26834022,100004,0,0,0,0,0,0;26842483,21,4,1700,1000,1,1,0;26864586,2,0,0,0,0,0,0;26902560,2,0,0,0,0,0,46;26905245,20004,10,0,3000,40,2,0;26931058,4,0,0,0,0,0,0",
"26932788,81,8,2450,2550,800,1,0;26956670,20004,0,0,0,0,0,149;26976414,11,2,1400,0,40000,2,77;26993374,21,4,1600,1000,8000,1,100d;27004302,21,4,1700,500,100,1,47;27053506,4,0,0,0,0,0,0;27054370,11,6,2250,1800,4000,4,0;27094595,11,3,700,900,10,20,0;27125110,11,1,0,0,2,20,0;27126980,11,4,0,2100,40,1,1047;27132350,200021,4,1000,1500,2,4,0;27174286,4,0,0,0,0,0,0;27178262,10002,0,0,0,0,0,103d;27191436,2,0,0,0,0,0,0;27207573,4,0,0,0,0,0,65;27243130,10002,0,0,0,0,0,11d",
"27288416,11,1,300,100,4,10,183;27324313,11,3,1000,500,1000,10,e;27340877,4,0,0,0,0,0,0;27383110,82,0,0,0,0,0,0;27408609,21,6,1500,1500,1,10,0;27416701,1021,2,800,600,8000,1,0;27450400,21,1,100,300,20,1,f2;27527047,21,2,100,1600,40,2,2f;27564031,80002,0,0,0,0,0,23;27581098,20004,0,0,0,0,0,46;27618634,21,2,400,300,2,10,0;27655513,21,4,1500,400,80000,2,0;27671321,11,3,350,750,1000,2,0;27744077,4,0,0,0,0,0,0;27762803,21,4,400,1800,800,1,2a;27769400,21,8,2800,2500,4,10,0",
"27770341,10002,0,0,0,0,0,0;27782503,21,4,1700,1200,1,20,103d;27821104,10002,0,0,0,0,0,103d;27827272,2,0,0,0,0,0,0;27827903,21,4,1000,2000,20,20,2;27863269,40002,0,0,0,0,0,0;27869883,21,4,1700,1600,2,20,0;27870033,21,3,1400,600,20,1,0;27911549,200021,2,500,300,800,1,0;27944249,21,6,2000,1000,100000,8,10;27967615,40002,0,0,0,0,0,46;27970830,20002,0,0,0,0,0,0;27980138,2,0,0,0,0,0,0;28002611,21,6,1300,0,20,1,51;28003512,11,3,1400,700,1,1,0;28062325,4,0,0,0,0,0,0",
"28066831,21,4,1500,1200,1000,8,10;28106077,40002,0,0,0,0,0,0;28120197,80002,0,0,0,0,0,0;28121403,4,0,0,0,0,0,0;28124263,21,2,800,600,20,10,26;28143906,21,6,2400,1400,200,8,0;28183605,21,4,1500,1000,200,8,29;28279543,11,5,2000,1500,2000,20,0;28284902,20004,0,0,0,0,0,26;28297833,21,4,1200,1800,10,20,0;28332833,21,1,200,200,80,4,2c;28348537,21,8,2800,2100,2,2,0;28355718,21,6,1000,1000,1,20,c008;28357177,200021,5,900,1000,4000,1,0;28358902,21,4,1500,1200,1,4,0;28378427,4,0,0,0,0,0,0",
"28429121,82,0,0,0,0,0,3a;28450915,11,4,950,1400,8,20,0;28465301,200021,2,400,800,80000,10,3e;28470714,21,2,600,700,800,8,0;28506708,20002,0,0,0,0,0,3e;28529976,20002,0,0,0,0,0,0;28546905,11,5,1200,2200,2,20,0;28553439,10002,0,0,0,0,0,0;28563545,21,6,2000,2100,8,20,0;28573958,21,4,1800,1000,4,10,44;28596933,2,0,0,0,0,0,0;28601770,21,5,2400,0,8,20,45;28604635,4,0,0,0,0,0,0;28643791,10002,0,0,0,0,0,0;28649820,20004,4,1600,1800,80000,1,1c8;28654932,4,0,0,0,0,0,4c",
"28725004,21,3,1250,800,8,20,0;28741524,10002,0,0,0,0,0,0;28859794,21,2,0,900,200,8,0;28877100,4,0,0,0,0,0,0;28877602,21,2,500,1200,80000,4,304e;28890974,10002,0,0,0,0,0,0;28933734,200021,2,900,400,8,20,0;28966434,21,4,1600,1300,2,10,0;28985331,21,4,1400,1200,1,20,0;28990150,21,3,1300,600,4000,10,55;29013526,21,4,800,1500,2,8,0;29054481,11,4,1500,1900,2,8,37;29088922,21,4,-2,-2,2,2,31;29116732,21,4,1700,0,1,10,0;29139104,21,4,800,1500,2,1,0;29155212,21,6,1800,2000,10,20,0",
"29172562,11,5,1400,1800,20,1,0;29216198,200021,3,1100,700,8,20,0;29228350,10002,0,0,0,0,0,0;29228529,2,0,0,0,0,0,0;29246354,21,2,100,700,400,10,1e;29267084,20004,0,0,0,0,0,0;29307554,4,0,0,0,0,0,0;29380133,21,4,900,1700,40,2,0;29389368,4,0,0,0,0,0,0;29401950,4,0,0,0,0,0,4c;29402771,11,5,1550,1700,20000,2,0;29424328,21,7,2800,1000,2000,20,0;29436665,2000021,7,2500,2100,2,20,0;29491031,11,4,1500,1200,10,20,0;29549364,20004,0,0,0,0,0,0;29587993,21,7,2700,2000,200,8,37",
"29590752,21,7,2500,1200,200,10,1019;29590905,4,0,0,0,0,0,0;29612557,40002,0,0,0,0,0,0;29616941,11,5,1750,1500,1,1,0;29618570,21,3,1300,700,2000,8,0;29654737,21,4,1500,1300,1,1,4;29692206,11,3,850,700,40,2,0;29735721,100004,0,0,0,0,0,0;29802344,11,4,1000,1200,400,1,0;29826127,4,0,0,0,0,0,0;29843091,4,0,0,0,0,0,f;29863101,2,0,0,0,0,0,1cc;29876529,4,0,0,0,0,0,0;29888389,21,4,1200,1000,40000,2,3a;29905795,1021,1,200,100,4000,10,35;29934351,100004,0,0,0,0,0,0",
"29947751,21,3,800,800,1000,1,26;29948642,11,2,500,800,4000,1,0;29999161,4,0,0,0,0,0,0;30042158,21,2,100,600,20,20,93;30069398,200021,2,300,1200,400,1,0;30090452,11,5,1500,1700,1,1,0;30113682,11,6,2200,1500,1,1,0;30123142,4,0,0,0,0,0,17;30127518,4,0,0,0,0,0,0;30155789,4,0,0,0,0,0,0;30170981,20002,1,0,0,8,20,1c;30190809,21,4,800,2200,20,1,0;30208479,81,8,2800,2600,2,20,cf;30213599,21,4,1500,1200,2,20,2e;30230789,21,2,500,1500,20,1,11;30241314,20004,0,0,0,0,0,0",
"30243636,81,6,2000,1850,1,20,0;30276969,1021,2,800,800,40000,2,0;30299166,21,4,1700,700,80000,10,3e;30312361,21,4,0,0,8,20,cf;30314994,21,4,1500,1200,2000,10,0;30325729,11,3,1000,400,8,4,0;30353551,20004,0,0,0,0,0,0;30399511,21,1,300,200,2,10,2;30435145,2,0,0,0,0,0,7;30450531,4,0,0,0,0,0,0;30451366,21,3,1150,900,4000,1,0;30459350,20004,0,0,0,0,0,0;30461781,4,0,0,0,0,0,0;30492798,21,1,200,200,8,20,6d;30502181,40002,0,0,0,0,0,38;30525991,21,4,400,2000,2,1,0",
"30531525,2,0,0,0,0,0,0;30532390,11,4,1800,600,200,8,0;30548775,20002,0,0,0,0,0,0;30562585,2,0,0,0,0,0,0;30606547,20002,0,0,0,0,0,0;30643162,4,0,0,0,0,0,0;30646525,a1,7,2500,1400,8,20,0;30653113,20002,0,0,0,0,0,0;30655537,11,4,1400,1200,20,8,0;30683373,2,0,0,0,0,0,0;30707994,21,6,1900,1600,1,1,0;30770156,20002,0,0,0,0,0,0;30778711,21,5,1600,1300,10,20,0;30834988,20004,0,0,0,0,0,0;30860696,21,4,1500,1300,1,10,0;30888983,100004,0,0,0,0,0,0",
"30914564,21,4,1600,400,200,10,0;30915572,21,3,800,800,4000,1,0;30936186,21,4,2000,1500,8000,1,1d;31000575,4,0,0,0,0,0,0;31034919,21,1,0,0,8,20,0;31036355,2,0,0,0,0,0,0;31038159,21,6,2200,1800,2000,10,0;31053337,21,7,2600,1800,200,20,33;31066283,82,0,0,0,0,0,0;31076103,20004,0,0,0,0,0,0;31122090,11,6,1800,2000,4,10,0;31173519,21,3,1200,1400,1000,10,0;31175914,1021,1,0,0,1,1,0;31242786,11,4,1200,0,20000,1,0;31245780,4,0,0,0,0,0,0;31247589,21,4,1600,1200,4000,1,1019",
"31281980,21,4,800,1600,20,10,0;31305911,21,3,300,500,4,10,0;31328739,2,0,0,0,0,0,0;31423101,40002,0,0,0,0,0,0;31440542,200021,2,300,900,400,1,0;31447217,11,7,2750,2400,4,10,0;31467372,20002,0,0,0,0,0,0;31476755,20002,0,0,0,0,0,0;31477025,11,5,2100,1300,80,4,0;31550470,20004,0,0,0,0,0,0;31553716,21,4,1900,0,2000,8,0;31557782,21,2,100,800,20,1,7;31571902,21,6,2400,1400,10,10,0;31615285,21,4,1800,300,400,1,0;31692182,21,3,1000,1900,40,2,1d;31709826,21,4,1500,500,40,2,0",
"31764353,21,4,1850,1500,2,8,10c0;31764700,2000021,12,0,0,8,20,1a5;31768112,421,2,400,400,20,1,0;31785398,4,0,0,0,0,0,0;31786629,21,5,1600,1500,1000,10,11c;31812496,21,4,300,2000,100,1,0;31826057,1021,3,900,1300,20,8,1066;31828916,20002,0,0,0,0,0,36;31829185,2000021,8,2200,2800,8,20,0;31849106,4,0,0,0,0,0,0;31887905,21,4,1850,1500,2,1,10c0;31890399,81,6,2100,1800,8,20,0;31893528,20002,1,0,0,8,20,1c;31904181,21,4,1400,700,1,8,103d;31930787,2000021,1,2200,2200,20,8,3013;31975743,21,3,800,1200,4000,20,0",
"31986288,21,7,0,1500,400,20,0;31987274,11,4,800,500,20000,8,0;32012841,11,5,0,3000,1,1,1ae;32015116,20004,0,0,0,0,0,0;32022366,40002,0,0,0,0,0,0;32061744,4,0,0,0,0,0,e;32062913,2,0,0,0,0,0,6e;32065885,4,0,0,0,0,0,0;32180819,2,0,0,0,0,0,0;32207100,4,0,0,0,0,0,0;32233746,100004,0,0,0,0,0,0;32240937,21,10,3500,3000,8,4,0;32268901,40002,0,0,0,0,0,1ac;32269855,11,3,1300,500,4000,8,0;32271987,21,2,700,1100,2,8,0;32274490,11,1,300,200,10,20,0",
"32296881,21,4,1600,1700,4,10,0;32298781,2,0,0,0,0,0,0;32314730,21,4,1900,1300,8000,1,1d;32344688,11,5,1610,1460,8,20,0;32362575,200021,1,200,700,800,10,6e;32391566,21,2,600,200,2,10,0;32391631,80002,0,0,0,0,0,0;32393580,21,5,2100,2000,20000,2,1b80093;32437102,40002,0,0,0,0,0,0;32441317,2,0,0,0,0,0,17;32452818,11,4,1200,1500,8000,1,0;32485518,21,4,1800,200,10,1,0;32491822,2000021,10,4000,4000,1000,10,0;32539892,21,3,850,750,800,1,0;32541773,11,4,1200,1500,8,1,0;32543380,2000021,8,3000,1800,80,4,32",
"32548609,21,3,0,100,1000,10,e;32569498,11,2,550,400,800,1,0;32603633,4,0,0,0,0,0,0;32619583,21,5,2300,1400,8,20,6;32626733,11,8,2900,2900,40000,2,0;32663969,20002,0,0,0,0,0,0;32679370,21,2,300,600,1,1,0;32703716,2,0,0,0,0,0,0;32710364,21,3,300,300,4,10,1034;32723153,4,0,0,0,0,0,0;32744558,1021,2,200,100,2,20,1002;32750510,21,8,2500,2000,2,2,0;32761286,1021,2,500,100,800,1,3e0024;32807846,2,0,0,0,0,0,0;32809211,21,2,500,400,20,20,bc;32835363,20002,0,0,0,0,0,0",
"32907538,21,4,1200,2000,100000,1,0;32918479,21,4,1000,500,4,10,0;32919136,40002,0,0,0,0,0,0;32933942,21,3,1200,400,4000,1,1034;33017655,80002,0,0,0,0,0,6;33031674,82,0,0,0,0,0,0;33057951,2,0,0,0,0,0,0;33064647,11,3,700,1300,2000,8,0;33066139,200021,5,1380,1930,8,20,0;33093439,2000021,10,-2,-2,20,10,93;33112041,11,1,500,500,80,4,32;33114323,40002,0,0,0,0,0,0;33178416,11,5,1400,1600,20000,2,0;33184236,4,0,0,0,0,0,11;33225925,21,4,1800,1000,2,10,98;33244944,2,0,0,0,0,0,de",
"33248692,4,0,0,0,0,0,0;33302407,20002,0,0,0,0,0,0;33323657,4,0,0,0,0,0,0;33347467,2000021,5,1900,1000,8,10,0;33365932,21,1,100,0,80,4,32;33396948,21,3,1000,1000,2,20,de0040;33413638,21,3,800,900,800,1,0;33420078,1021,2,400,200,10,20,0;33423043,2,0,0,0,0,0,0;33455338,21,3,600,1000,2,20,0;33508719,200021,2,700,600,100,1,0;33537328,21,10,2800,2400,4000,20,1021;33550694,80002,0,0,0,0,0,46;33621868,11,5,1700,1800,20,20,0;33655493,21,8,2800,2400,8,20,0;33695750,21,3,500,500,800,20,0",
"33725271,4,0,0,0,0,0,32;33731070,21,4,1600,1300,8,20,6;33734439,11,3,1100,800,10,20,0;33737664,20004,0,0,0,0,0,0;33767325,2,0,0,0,0,0,0;33776734,21,9,-2,-2,4,10,4110a4;33782437,2,0,0,0,0,0,0;33784505,10002,0,0,0,0,0,0;33846209,10002,0,0,0,0,0,0;33866130,21,4,1500,1000,100,1,2a;33875961,21,4,1000,1500,20,1,0;33878931,11,5,1600,1800,4000,1,0;33883834,1021,1,300,700,1,1,20;33900648,80002,0,0,0,0,0,0;33904024,20002,0,0,0,0,0,0;33950246,20004,0,0,0,0,0,0",
"33951077,81,7,2300,2100,4000,1,0;33977496,21,4,1000,1800,4000,1,0;34002992,4,0,0,0,0,0,0;34004470,21,8,2800,2200,20,20,0;34016756,2,0,0,0,0,0,0;34022290,21,8,2500,2000,4,8,52;34026662,10002,0,0,0,0,0,0;34029630,20004,0,0,0,0,0,0;34088136,21,3,1400,900,800,8,41;34100324,11,2,500,500,200,8,64;34149830,20004,0,0,0,0,0,0;34160055,21,4,1800,1200,1,4,0;34187685,2,0,0,0,0,0,0;34193084,21,4,1700,1500,10,20,0;34230233,21,8,2700,1800,8,20,6;34236961,2,0,0,0,0,0,0",
"34257001,21,3,600,1200,1,8,66;34290067,11,3,1100,700,10,20,1b8;34294855,21,6,2000,800,10,20,8e;34320307,11,3,900,1100,400,1,0;34334692,21,1,300,300,8,20,0;34351849,4,0,0,0,0,0,0;34358408,21,4,1800,1400,8,20,6d;34370473,2,0,0,0,0,0,0;34442949,11,3,800,1000,20,20,0;34460239,4,0,0,0,0,0,0;34460851,11,3,900,1000,2,4,0;34471458,21,1,-2,-2,2,10,31;34487429,80002,0,0,0,0,0,0;34536276,11,2,600,800,800,1,0;34541863,20002,0,0,0,0,0,0;34545235,100004,0,0,0,0,0,0",
"34568403,21,4,1700,1700,4,10,5;34627841,21,3,200,700,1,10,0;34646691,20002,0,0,0,0,0,0;34659866,21,1,0,0,20,20,0;34664411,40002,0,0,0,0,0,0;34690519,11,5,1300,1800,2,1,0;34694160,20004,0,0,0,0,0,0;34717238,100004,0,0,0,0,0,0;34743446,11,4,850,1800,20,20,0;34796454,21,1,100,100,1,10,0;34815282,20004,0,0,0,0,0,0;34830502,21,5,2300,900,800,8,41;34961968,21,4,700,2000,8000,10,1b;35011819,20004,0,0,0,0,0,0;35027493,4,0,0,0,0,0,0;35050257,21,1,400,600,20,10,93",
"35052053,11,4,1900,1500,800,1,0;35059553,20002,0,0,0,0,0,0;35149085,4,0,0,0,0,0,0;35215622,21,4,1800,1500,1,1,ac;35224440,2,0,0,0,0,0,19;35262428,2,0,0,0,0,0,0;35268887,4,0,0,0,0,0,0;35282433,11,3,900,700,10,20,0;35322812,11,5,500,2500,20,4,0;35346968,20004,0,0,0,0,0,0;35429292,21,2,1300,200,2,10,0;35464895,4,0,0,0,0,0,0;35480699,10002,0,0,0,0,0,0;35486099,2,0,0,0,0,0,34;35514096,21,4,1200,800,20,10,0;35537860,2,0,0,0,0,0,0",
"35539880,20004,0,0,0,0,0,0;35563539,4,0,0,0,0,0,0;35565537,11,5,1800,1700,4,10,0;35577420,20004,0,0,0,0,0,0;35618486,21,4,1850,0,8,20,100a;35638627,21,6,2350,1800,80000,10,3e;35686187,4,0,0,0,0,0,0;35712107,11,6,2000,1900,200,8,0;35762283,20002,0,0,0,0,0,0;35781051,21,4,1300,1300,4,10,5;35787450,4,0,0,0,0,0,0;35798491,21,3,300,1400,8,2,45;35803249,2000021,8,2600,1600,20,20,bc;35848254,10002,0,0,0,0,0,55;35956022,80002,0,0,0,0,0,0;35975813,21,4,2000,1500,8,20,45",
"35984222,21,6,2200,800,8,20,0;36021814,21,1,-2,0,10,20,0;36039163,21,3,900,800,40,2,5a;36042004,21,2,500,500,10000,1,0;36045450,2,0,0,0,0,0,0;36099620,80002,0,0,0,0,0,0;36100154,20002,0,0,0,0,0,4;36107810,1021,2,1300,400,2,20,0;36119641,11,4,1700,1000,20000,2,0;36121917,11,3,600,900,1,1,0;36151751,11,4,1000,1200,40,2,0;36227804,21,4,1500,1300,4000,2,3a;36261276,4,0,0,0,0,0,0;36262024,21,1,800,500,2000,20,0;36278828,21,4,1000,800,80000,20,50;36280194,4,0,0,0,0,0,0",
"36304921,11,4,1400,1300,8,20,0;36331074,21,5,1900,1400,100000,8,10;36354007,21,8,2800,1400,1,10,0;36361633,4,0,0,0,0,0,0;36378213,21,3,300,1200,20,1,16;36405256,21,8,2900,0,2,20,0;36468556,4,0,0,0,0,0,0;36472900,21,1,300,300,200,1,0;36484016,2,0,0,0,0,0,460017;36521459,2000021,8,2500,2000,2000,20,2300a3;36562627,20002,0,0,0,0,0,0;36565699,1021,3,800,600,100000,1,0;36584821,21,3,-2,-2,8,4,0;36586443,4,0,0,0,0,0,0;36607978,40002,0,0,0,0,0,0;36623431,2,0,0,0,0,0,1d",
"36625827,21,3,400,700,1,20,c008;36629203,21,3,1200,200,20,20,1;36643046,21,2,0,700,20,1,1017;36687247,21,4,1600,800,4000,1,27;36690018,4,0,0,0,0,0,0;36717258,1021,3,1500,1200,10000,4,22;36733451,21,4,1300,200,4,10,0;36737092,2,0,0,0,0,0,17;36750412,1021,2,1400,600,2000,4,0;36821538,11,4,1000,1300,2,20,6e;36868108,4,0,0,0,0,0,0;36870345,1021,2,1000,800,2000,8,29;36904469,11,5,1700,1400,40,2,0;36931229,21,6,0,2400,100,1,0;36935434,4,0,0,0,0,0,110;36995273,20002,0,0,0,0,0,0",
"37011715,10002,0,0,0,0,0,0;37043180,21,4,1200,1000,1,1,0;37053871,20004,0,0,0,0,0,0;37083210,4,0,0,0,0,0,0;37101832,200021,4,1000,1900,2,20,2e;37115575,2000021,12,5000,5000,2000,20,23;37120512,40002,0,0,0,0,0,0;37132349,21,2,0,1000,4000,10,f;37160778,11,3,800,1000,2,20,0;37169670,2000021,11,3500,3000,100000,1,104f;37195861,21,4,1500,1200,1,2,3008;37231841,20002,0,0,0,0,0,0;37243151,11,2,600,400,4,10,0;37265642,11,4,1900,500,10000,1,d;37267041,2000021,7,2800,1000,1,10,4100e7;37300735,1021,3,1400,1200,200,8,27",
"37313348,11,4,1000,1500,40,2,0;37313786,4,0,0,0,0,0,0;37318031,2,0,0,0,0,0,0;37322745,80002,0,0,0,0,0,2a;37349495,21,2,1000,700,400,1,2a;37383714,4,0,0,0,0,0,0;37390589,4,0,0,0,0,0,0;37406863,2,0,0,0,0,0,0;37412656,4,0,0,0,0,0,0;37436476,20004,0,0,0,0,0,0;37457534,40002,0,0,0,0,0,7;37507488,4,0,0,0,0,0,0;37520316,2,0,0,0,0,0,0;37534148,40002,0,0,0,0,0,0;37557626,21,2,500,800,40,2,3a;37576645,4,0,0,0,0,0,0",
"37580756,4,0,0,0,0,0,0;37620434,200021,3,800,700,1,1,45;37630732,2,0,0,0,0,0,0;37675138,21,4,1600,200,10,1,0;37684215,40002,0,0,0,0,0,46;37694547,80002,0,0,0,0,0,0;37721209,21,7,2600,1500,40000,2,0;37742478,21,4,1100,1900,4,10,0;37744402,200021,3,500,1500,2,8,bf;37745919,2,0,0,0,0,0,43;37792478,21,4,1800,500,20000,2,1b8;37806313,21,1,500,200,40000,2,2f;37812118,2,0,0,0,0,0,0;37820550,40002,0,0,0,0,0,0;37829468,21,4,-2,1000,1000,10,0;37869028,21,4,1800,400,80000,2,0",
"37953640,1021,4,1700,1200,20000,2,0;37955049,21,6,2200,2000,8,20,0;37957847,21,6,1900,1200,800,8,0;37970940,200021,3,500,1500,2,1,bf;38033121,21,6,2000,1700,2,20,30a2;38035986,11,3,1000,800,2,20,0;38041940,21,3,1600,1200,400,4,0;38049541,1021,2,200,500,20,20,2;38049934,4,0,0,0,0,0,0;38107923,21,8,2400,1600,200,20,11f;38109772,21,7,2800,2300,2000,4,0;38116136,11,5,1600,1300,20,1,0;38120068,2,0,0,0,0,0,0;38142739,11,3,600,900,4,10,0;38167722,4,0,0,0,0,0,0;38199696,2,0,0,0,0,0,0",
"38247752,200021,2,0,1400,2,20,0;38275183,100004,0,0,0,0,0,0;38277918,11,7,2200,2350,2000,20,0;38280762,2000021,6,2200,1200,1,10,20;38289717,11,4,1600,1200,10000,1,0;38296564,20004,0,0,0,0,0,0;38299233,20004,0,0,0,0,0,0;38318146,20004,0,0,0,0,0,0;38369349,2400021,7,2200,2600,2000,4,62;38411870,4,0,0,0,0,0,0;38430673,10002,0,0,0,0,0,0;38445524,11,4,1800,1200,8,20,0;38468214,821,4,1600,700,80000,2,c;38479725,21,4,1600,1200,4000,1,0;38480590,21,4,1400,1300,8000,1,0;38492752,21,4,1600,900,1,4,39",
"38522377,2000021,10,0,0,20,20,5013;38528901,21,3,1500,800,2,2,2f;38538445,221,4,1200,0,200,4,0;38552107,40002,0,0,0,0,0,0;38562933,1021,1,600,500,200,20,33;38568567,2,0,0,0,0,0,0;38589847,20002,0,0,0,0,0,0;38670435,21,7,2600,1800,10000,1,0;38679204,1021,3,1400,200,4,10,30;38680149,2,0,0,0,0,0,0;38699854,2,0,0,0,0,0,0;38723936,2,0,0,0,0,0,0;38730226,21,4,0,1700,4,10,44;38742075,21,3,1600,800,2,1,0;38815069,200021,2,100,100,4000,10,38;38834303,2,0,0,0,0,0,0",
"38898779,2000021,10,3300,1500,1,20,104f;38916461,11,3,900,450,20,1,0;38942059,11,3,1200,900,1,1,0;38975369,221,4,1000,200,80,4,0;38981606,21,4,800,1000,800,1,0;38982356,11,3,800,1200,1,2,0;38992735,20002,0,0,0,0,0,0;38999506,11,8,2900,2450,2,20,0;39004808,11,3,900,800,20000,2,0;39019325,4,0,0,0,0,0,0;39037517,21,4,1900,1500,800,1,1d;39091951,21,4,1700,1400,100000,2,0;39111158,11,8,2850,2350,2000,20,0;39118197,21,4,1800,600,20,1,11;39131963,20004,0,0,0,0,0,0;39163598,4,0,0,0,0,0,0",
"39168895,21,4,2000,1000,4000,1,0;39175982,11,2,700,700,800,1,0;39180960,200021,3,1600,100,400,4,0;39188539,21,7,2300,500,200,8,0;39191307,21,3,1400,1100,2000,4,0;39239728,11,6,1900,2200,20,1,0;39256679,11,4,1700,1600,100,1,2066;39261576,2,0,0,0,0,0,46;39284521,2000021,8,0,2200,20,1,36;39303359,821,4,1800,500,20,1,7;39343610,21,7,1200,1000,2000,4,0;39399168,82,0,0,0,0,0,0;39439590,21,7,2500,1900,20,10,93;39440937,10002,0,0,0,0,0,0;39507162,21,4,1600,1000,1,10,0;39526584,4,0,0,0,0,0,0",
"39531794,20004,0,0,0,0,0,0;39537362,20004,0,0,0,0,0,0;39552864,11,2,500,500,4,10,0;39648965,21,4,1800,0,20,20,6013;39674352,11,8,2950,2800,80000,2,0;39701395,2,0,0,0,0,0,0;39703254,21,3,1400,800,400,20,5b;39711336,2000021,7,2600,2900,10,20,0;39712330,20004,0,0,0,0,0,0;39719977,2,0,0,0,0,0,0;39751093,221,3,0,100,2,10,0;39761138,21,3,1700,200,80,4,2c;39774685,40002,0,0,0,0,0,0;39829561,21,2,1000,0,1,20,c008;39892082,21,4,500,1900,80000,1,0;39897277,40002,0,0,0,0,0,0",
"39905966,21,4,1600,1200,40,2,3a;39910367,80002,0,0,0,0,0,12a;39956951,2,0,0,0,0,0,0;39967326,4,0,0,0,0,0,0;39978267,21,4,1400,1000,20,20,93;39980304,4,0,0,0,0,0,0;39984786,21,5,2200,1000,80000,2,0;40012727,4,0,0,0,0,0,0;40044918,21,4,1800,300,1,8,3008;40048324,1021,2,1000,400,2,4,0;40133511,21,4,1600,900,4000,1,0;40155554,1011,5,1800,1400,20,20,0;40172183,20004,0,0,0,0,0,0;40189917,21,6,2200,200,80,4,2c;40196604,11,3,1000,1000,8,8,0;40200834,11,4,700,1700,4000,1,0",
"40225398,21,4,1600,1000,1,20,0;40240595,21,3,0,2000,800,1,0;40253382,4,0,0,0,0,0,0;40267580,200021,2,200,900,8,20,0;40279770,4,0,0,0,0,0,0;40320754,21,4,1500,1000,400,2,0;40348946,1021,4,1600,800,20,10,1017;40350910,2,0,0,0,0,0,0;40374923,11,3,1200,800,10000,1,0;40384720,21,4,1300,600,200,8,0;40387124,11,2,750,400,400,1,0;40410110,21,4,1800,1600,400,10,0;40453765,21,5,1800,1500,1,1,17b;40465719,4,0,0,0,0,0,0;40473581,221,4,2000,1600,1000,1,0;40555959,20004,0,0,0,0,0,0",
"40575313,11,1,500,200,10,20,0;40583194,1021,2,500,500,8,2,57;40591390,21,8,-2,-2,1,20,c008;40619741,21,4,1700,1000,4,10,30;40619825,40002,0,0,0,0,0,45;40633297,20004,0,0,0,0,0,0;40640057,21,1,300,200,8,20,a4;40659562,21,5,1700,2400,100,1,52005c;40666140,21,4,1400,1200,2,10,a042;40695128,221,4,1200,1700,100,1,0;40703222,10002,0,0,0,0,0,0;40703393,2,0,0,0,0,0,0;40732515,21,7,2700,1700,2,20,12a006e;40736921,20004,0,0,0,0,0,0;40826495,11,3,900,1000,100,1,0;40830387,40002,0,0,0,0,0,7",
"40844552,1021,2,400,800,4,10,3042;40867519,21,2,200,300,800,1,0;40884383,21,3,1100,500,10,20,0;40916023,2000021,4,1600,1200,40,2,0;40921744,21,8,2800,2300,4,20,ef;40933924,21,4,1000,1000,1,20,1a;40937767,21,4,1600,1500,100,1,0;40991587,21,3,0,2200,10,20,0;41006930,21,4,1700,1200,1,20,2b;41061625,11,2,800,600,400,1,0;41077745,21,3,800,900,1,2,3008;41089128,21,4,1500,1600,80,4,0;41090784,21,6,1600,2200,2,2,2f;41098335,21,4,1900,1200,4000,20,0;41113025,21,4,1700,1500,8,8,0;41142615,2,0,0,0,0,0,0",
"41158734,21,4,1800,1200,1000,10,0;41160533,21,6,2200,1200,400,1,0;41160595,2,0,0,0,0,0,0;41172955,21,4,1400,600,20,1,51;41181774,21,10,100,100,200,20,1021;41182875,82,0,0,0,0,0,0;41197012,4,0,0,0,0,0,0;41201555,21,4,1900,1300,400,4,1d;41218256,11,3,1000,800,8,20,0;41224658,21,6,2400,100,8,20,0;41230939,21,4,800,800,20,20,4093;41234315,4,0,0,0,0,0,0;41249545,21,3,1000,1000,400,2,0;41356845,4,0,0,0,0,0,4c;41382147,21,3,800,800,200,8,0;41392891,11,4,1300,1400,8,20,0",
"41396436,11,4,1600,1200,200,8,0;41398771,4,0,0,0,0,0,0;41403766,11,3,1100,1000,800,1,0;41420027,100004,0,0,0,0,0,0;41422426,11,3,1000,1000,1,1,0;41426869,82,0,0,0,0,0,0;41431329,1021,3,800,800,20,10,30;41442341,21,6,0,0,8,20,0;41458579,100004,0,0,0,0,0,0;41470137,21,4,1500,800,200,8,1019;41475424,4,0,0,0,0,0,0;41587307,40002,0,0,0,0,0,60;41589166,21,4,1500,1000,80,4,20;41613948,21,3,600,800,1,20,c008;41705642,21,5,1900,1600,1,2,66;41741922,21,4,1600,1200,2000,4,0",
"41753322,21,8,1500,3000,10000,1,0;41762634,11,4,1500,1200,800,1,0;41788781,1021,4,1600,1000,4000,10,6042;41855169,21,3,200,1300,2,10,0;41858121,2,0,0,0,0,0,30;41859700,21,3,500,1500,80,4,0;41872150,21,3,1000,500,800,20,0;41902352,1021,4,700,1500,200,20,33;41925941,4,0,0,0,0,0,0;41949033,11,4,1200,1200,10,20,0;41978142,21,5,2100,1600,1000,8,37;42009836,21,4,1200,1300,100,1,0;42015635,80002,0,0,0,0,0,9;42024143,21,5,2100,1400,8000,1,100d;42035044,21,4,2000,1600,8000,1,66;42071342,11,4,1800,1500,40000,2,0",
"42079445,4,0,0,0,0,0,0;42110434,1021,3,500,1200,800,1,2a;42129512,11,7,2700,2000,4000,1,1d6;42167046,20004,0,0,0,0,0,0;42175079,4,0,0,0,0,0,0;42239546,21,2,700,100,100,1,1e;42256406,21,3,400,400,1,1,0;42280216,21,5,1000,2000,2,10,0;42303365,1021,2,0,0,80000,20,3c;42309337,100004,0,0,0,0,0,199;42314669,2,0,0,0,0,0,0;42328171,21,1,300,350,20,8,58;42348802,11,3,1300,800,10000,1,0;42364257,4,0,0,0,0,0,0;42364374,21,3,2000,2000,800,1,0;42386471,400021,4,1900,900,2,1,62",
"42418084,11,5,1400,1700,4,10,0;42431843,11,3,1000,700,8,20,0;42463414,21,3,1300,0,40000,2,0;42534368,2,0,0,0,0,0,0;42541548,21,4,1200,1500,8,1,ac;42578427,4,0,0,0,0,0,0;42591472,11,2,900,500,400,1,0;42592719,21,6,2400,600,4000,10,1019;42598242,2,0,0,0,0,0,0;42599677,11,5,1900,1300,80,4,0;42625254,11,3,1100,700,10000,1,0;42647539,21,2,800,500,8,20,0;42664989,2,0,0,0,0,0,0;42671151,4,0,0,0,0,0,0;42682609,21,2,400,600,20000,2,1e;42685062,1021,7,2600,1800,8,1,0",
"42703248,2,0,0,0,0,0,0;42709949,40002,0,0,0,0,0,0;42737833,21,3,1300,800,800,1,100d;42793609,4,0,0,0,0,0,5042;42868711,21,4,1200,1400,40,2,0;42883273,21,3,900,1200,1,1,0;42940404,421,4,1800,0,20,1,36;42941100,11,2,0,1000,4000,10,f;42945701,4,0,0,0,0,0,614c;42956963,4,0,0,0,0,0,45;42994702,21,4,1500,1500,10,1,0;43002864,21,4,0,2000,80000,2,3c;43014054,21,4,1000,1000,8,20,0;43040603,2,0,0,0,0,0,0;43061293,4,0,0,0,0,0,0;43140791,2,0,0,0,0,0,3e",
"43191636,821,4,1500,1000,20000,2,0;43230671,11,4,1400,1100,80000,1,0;43237273,21,3,1000,500,4000,20,1f;43250041,4,0,0,0,0,0,0;43262273,4,0,0,0,0,0,0;43318266,21,4,900,0,4,2,18;43332022,1021,2,1200,0,10000,4,22;43340443,100004,0,0,0,0,0,0;43352213,11,6,1900,2000,8000,1,0;43359262,21,4,1600,1300,20,4,0;43405287,4,0,0,0,0,0,0;43417563,82,0,0,0,0,0,0;43422537,2,0,0,0,0,0,0;43426903,21,3,1400,1400,80000,20,3c;43434803,2,0,0,0,0,0,0;43452193,4,0,0,0,0,0,0",
"43487744,4,0,0,0,0,0,89;43500484,11,3,1200,900,400,1,0;43509019,20004,0,0,0,0,0,62;43530283,21,4,1100,1200,4,10,0;43543777,221,4,1100,1800,4,2,0;43580269,21,7,2500,2000,20,10,0;43586926,21,3,1500,1200,2000,8,0;43641473,10002,0,0,0,0,0,0;43642620,21,4,1900,0,10,1,0;43644025,20002,0,0,0,0,0,0;43694075,82,0,0,0,0,0,0;43697559,21,4,1200,1800,20,8,16;43708640,21,6,1800,1000,8000,1,0;43711255,20002,0,0,0,0,0,0;43714890,21,4,1000,1000,8000,1,0;43716289,200021,4,1000,1800,10,1,0",
"43751755,21,2,800,300,4000,20,1e;43793530,11,5,2450,1500,80000,2,0;43797906,21,4,1900,1200,40,2,0;43889633,20004,0,0,0,0,0,0;43905751,11,2,600,800,8,20,0;43906884,4,0,0,0,0,0,33;43973174,2,0,0,0,0,0,0;44028461,4,0,0,0,0,0,0;44072894,200021,4,1300,800,1,1,0;44073668,11,4,1500,1200,40000,2,0;44095762,4,0,0,0,0,0,0;44125452,21,3,600,1200,400,8,0;44178886,21,4,1600,1000,1,10,38;44182827,20002,0,0,0,0,0,0;44203504,11,4,1600,1800,20,4,0;44209392,4,0,0,0,0,0,0",
"44223284,21,4,1700,600,20000,2,1b8;44236692,21,2,600,0,8,20,0;44287299,11,4,1100,1100,1,1,0;44330098,21,7,2700,2500,8,20,0;44341034,21,1,100,100,800,20,0;44364207,21,4,1000,1800,20,10,0;44424095,2,0,0,0,0,0,26;44430454,11,3,200,2000,1,1,103d;44436472,21,4,1700,1650,10,20,0;44472639,4,0,0,0,0,0,0;44519536,11,1,200,300,2,20,40;44584775,20004,0,0,0,0,0,0;44595286,4,0,0,0,0,0,0;44656491,20002,0,0,0,0,0,0;44665365,a1,6,1800,2800,4,10,0;44676200,4,0,0,0,0,0,0",
"44689688,21,7,2600,1700,10000,4,22;44702857,21,6,2400,1000,80000,2,0;44729197,21,4,1800,1800,20,1,16;44762290,40002,0,0,0,0,0,0;44789585,21,2,100,1200,400,1,2a;44800181,21,5,2200,1500,1,8,0;44811425,200021,2,300,1000,80000,10,3e;44865098,11,5,1500,1700,20,20,0;44877690,221,4,1600,1200,10,2,2f;44883830,2,0,0,0,0,0,0;44887817,20002,0,0,0,0,0,0;44901281,100004,0,0,0,0,0,d;44913552,21,6,1900,1700,20,20,0;44947065,20002,0,0,0,0,0,0;44954628,21,6,1800,2300,20,8,15;45023678,21,7,2600,1600,1000,20,0",
"45033006,21,6,1800,1800,20,20,1;45041488,21,4,1900,1200,100,1,52001d;45042329,11,4,1200,1300,1000,1,0;45045866,21,3,1500,1200,20000,2,0;45121025,11,4,1200,1400,8000,1,0;45133463,4,0,0,0,0,0,0;45141013,2,0,0,0,0,0,0;45141844,200021,2,450,600,2,20,98;45159319,21,4,1100,2000,100,1,0;45222299,a1,6,2400,1000,40,2,3a;45247637,40002,0,0,0,0,0,0;45282603,21,2,600,400,2,8,0;45305419,40002,0,0,0,0,0,0;45311864,2,0,0,0,0,0,ac;45358284,21,1,100,100,800,10,0;45425051,21,6,2200,1500,400,2,0",
"45439263,1021,2,1300,700,80,4,39;45450218,21,5,2200,800,20,20,1;45452224,221,1,400,200,4000,20,0;45462639,21,6,1700,2200,2,20,0;45547649,21,4,1600,1600,200,8,0;45586855,1021,3,1400,1200,20,20,1;45593005,21,1,100,100,1000,1,26;45620686,21,2,700,300,800,1,0;45653036,4,0,0,0,0,0,0;45662855,821,4,1300,2000,40,1,1047;45688586,21,2,400,500,20,1,11;45711266,21,3,800,1500,10000,4,22;45778932,80002,0,0,0,0,0,0;45801022,21,2,800,100,1000,10,e;45809008,2,0,0,0,0,0,0;45871897,21,4,100,-2,100,1,52",
"45894482,21,3,1400,400,10000,1,0;45895206,2,0,0,0,0,0,0;45898858,2,0,0,0,0,0,100;45906428,2,0,0,0,0,0,46;45909477,11,4,1100,1000,1,10,0;45939841,10002,0,0,0,0,0,0;45945685,11,3,800,1000,20,1,16;45985838,21,4,1500,1000,80,4,0;46009906,40002,0,0,0,0,0,0;46031686,100004,0,0,0,0,0,0;46037213,21,5,1900,1700,1000,10,52;46044841,1021,2,600,1400,200,8,10;46052429,82,0,0,0,0,0,0;46083380,20002,0,0,0,0,0,0;46089249,2,0,0,0,0,0,0;46128076,21,2,1200,0,2,20,6e",
"46130346,2,0,0,0,0,0,0;46145256,21,4,1000,1000,4,10,0;46159582,82,0,0,0,0,0,18e003a;46173679,10002,0,0,0,0,0,0;46181000,20002,0,0,0,0,0,0;46237548,21,6,2100,1800,1,4,0;46239604,21,2,100,2000,40,2,12;46247516,11,3,1200,900,2,1,0;46263076,21,10,3000,2500,8,20,1021;46272804,21,4,1800,1200,2000,8,0;46303688,21,4,1000,2000,20,10,0;46337945,4,0,0,0,0,0,18e;46363422,21,4,1700,1900,2,10,6e;46384403,21,2,800,100,20000,2,78;46384672,21,5,2400,1700,2000,8,1110041;46404281,21,4,1700,200,80,4,39",
"46427957,a1,8,2300,2000,4,10,0;46457856,11,2,500,400,10000,1,0;46461247,200021,3,500,1100,1,1,0;46474915,11,4,1300,1400,10,20,0;46480475,20004,0,0,0,0,0,0;46502013,20004,0,0,0,0,0,0;46508640,21,3,1500,700,2000,1,0;46534755,11,4,1600,1500,40,4,0;46571052,21,4,1700,1000,400,1,0;46572756,21,4,1800,1400,20,1,1002;46609443,1021,3,1500,1000,1,10,cf;46652477,4,0,0,0,0,0,0;46656406,4,0,0,0,0,0,0;46657337,21,2,600,300,100,1,0;46668237,21,7,2600,1800,4000,1,0;46700124,21,6,2200,2000,20,1,0",
"46710683,1021,2,100,1800,200,20,33;46718686,11,2,600,700,40,2,0;46820049,21,5,1800,1700,8,20,0;46821314,11,4,800,2000,40,2,0;46833854,21,1,500,200,8,10,35;46848859,21,4,1000,800,20,2,16;46864967,11,4,1300,1200,100,1,0;46874015,4,0,0,0,0,0,103d;46897277,1021,2,800,100,1000,10,e;46910446,40002,0,0,0,0,0,0;46918794,2,0,0,0,0,0,0;46961802,2,0,0,0,0,0,0;46967601,40002,0,0,0,0,0,0;46986414,11,7,2500,2100,2,20,10a2;47025270,21,4,1600,0,20,10,0;47060154,11,4,1500,1000,8,20,0",
"47060347,20004,0,0,0,0,0,0;47084486,21,6,2400,1200,8,20,0;47106439,21,2,700,500,40000,2,3a;47111934,21,4,1000,1800,80000,10,3e;47121070,4,0,0,0,0,0,34;47126872,21,5,2300,1500,100000,8,0;47150851,21,5,2500,1000,10000,1,52;47217354,1021,2,1300,1000,8,10,35;47228077,421,4,500,400,20,10,30;47233801,20002,0,0,0,0,0,0;47274077,40002,0,0,0,0,0,9;47295267,10002,0,0,0,0,0,94;47297616,21,8,2800,2400,2000,10,0;47319141,11,5,1800,1500,200,8,0;47325505,2,0,0,0,0,0,149;47346845,21,4,0,0,1000,10,28",
"47349310,21,3,600,300,40000,8,0;47355498,80002,0,0,0,0,0,91;47372349,11,3,1000,1800,20,1,0;47408488,20002,0,0,0,0,0,34;47415292,421,3,900,600,2000,20,0;47432275,21,1,300,200,4,10,0;47436247,20002,0,0,0,0,0,20;47453433,2,0,0,0,0,0,0;47459126,821,4,1800,1600,2,8,0;47480070,21,4,1700,300,1,1,4;47507260,21,2,900,0,1,1,41;47529357,40002,0,0,0,0,0,0;47596607,80002,0,0,0,0,0,f6;47606319,2000021,4,1900,1300,100,1,0;47658964,10002,0,0,0,0,0,0;47664723,21,5,2300,2000,4,20,ef",
"47693640,421,3,1400,1600,10,1,0;47695416,11,2,600,600,8,20,0;47731128,21,4,1700,600,2,10,0;47754278,21,4,2000,0,2000,20,0;47766694,4,0,0,0,0,0,0;47778083,4,0,0,0,0,0,0;47795344,21,5,1900,2000,400,1,2a;47829960,21,4,1400,1500,1,8,cf;47852924,2,0,0,0,0,0,0;47879985,11,4,1650,1600,20,10,52;47922711,11,5,1350,1600,4000,1,0;47929865,21,4,1700,1000,2,10,0;47942531,21,6,0,0,8,20,0;47961808,21,4,1000,1000,80,4,0;47985614,200021,2,200,400,20,2,51;47986555,11,6,2000,2200,100,1,1ae",
"48017809,10002,0,0,0,0,0,0;48092532,21,4,1800,200,1,20,0;48094997,11,4,1000,2100,20,4,0;48109103,11,3,1200,900,40,2,0;48115277,21,4,1000,1500,100,1,0;48130397,10002,0,0,0,0,0,46;48135190,4,0,0,0,0,0,0;48148828,21,3,1400,1400,4000,1,0;48202661,11,5,100,100,4,4,0;48206762,40002,0,0,0,0,0,0;48229808,2000021,8,3000,1800,2000,4,119d0041;48276469,20004,0,0,0,0,0,0;48305365,11,4,1700,1150,1,1,0;48343627,21,1,0,0,8,20,0;48356796,20002,0,0,0,0,0,0;48357738,20004,0,0,0,0,0,0",
"48365709,11,5,1700,1200,1,1,0;48381268,21,3,500,1800,20,1,26;48411996,21,2,500,400,10000,4,22;48445393,10002,0,0,0,0,0,24;48447192,40002,0,0,0,0,0,0;48453776,2000021,8,2400,1500,8,20,0;48505422,21,3,1500,1500,1,2,103d;48531733,11,3,1100,800,1000,2,5a;48539234,20004,0,0,0,0,0,0;48568432,421,3,500,1700,2000,4,0;48576971,40002,0,0,0,0,0,0;48579379,2000021,8,3500,3000,800,1,0;48588176,21,2,600,600,800,1,0;48642904,2,0,0,0,0,0,0;48649353,11,6,2150,1950,8,20,0;48653261,10002,0,0,0,0,0,0",
"48659020,200021,3,1000,1000,2,10,0;48675364,21,4,2100,800,8,20,45;48686504,21,3,500,1400,400,4,0;48700891,21,3,1000,600,8,20,0;48712195,20002,0,0,0,0,0,0;48716139,40002,0,0,0,0,0,0;48742406,21,3,1400,600,4,10,0;48766543,11,5,2500,1600,20,8,0;48768179,21,5,1800,1500,1,20,1a;48783998,21,4,1400,800,4,10,0;48868994,21,1,0,0,20,8,26;48934760,10002,0,0,0,0,0,0;48948935,2000021,8,3300,2500,8,20,0;48964966,21,7,2600,800,4,10,0;48976825,10002,0,0,0,0,0,0;49003308,11,4,1850,1000,80000,2,0",
"49003716,21,4,1700,800,200,20,33;49010598,100004,0,0,0,0,0,0;49064413,81,8,3200,1800,8,20,0;49080532,1021,2,1200,0,800,20,b;49127943,11,2,800,600,400,1,0;49140998,2,0,0,0,0,0,0;49144107,200021,3,1000,1900,4000,1,0;49217579,2000021,8,2800,2000,1,10,0;49218300,11,4,1450,1200,2,20,0;49251811,4,0,0,0,0,0,0;49258578,11,3,700,800,4000,20,0;49267971,10002,0,0,0,0,0,0;49328340,20002,0,0,0,0,0,0;49370026,11,3,600,900,2,10,0;49375719,21,3,1000,800,1,1,93;49398568,10002,0,0,0,0,0,0",
"49417509,11,3,1200,800,4000,1,0;49441499,21,1,0,0,800,8,41;49460512,1021,6,2300,1600,200,20,33;49469105,2,0,0,0,0,0,46;49479374,10002,0,0,0,0,0,0;49514333,20004,4,1000,1800,100,10,0;49522489,21,3,1200,800,40,2,12;49563947,11,6,1200,3000,2,2,0;49587034,4,0,0,0,0,0,0;49587396,11,5,1700,1400,20,20,0;49600724,4,0,0,0,0,0,0;49633574,1021,2,800,500,8,10,35;49645921,21,6,2400,600,800,1,d;49669730,20002,0,0,0,0,0,0;49674183,21,7,2400,1300,400,1,0;49680980,21,4,1900,1200,100,1,1d",
"49681811,21,5,2300,1700,1,1,0;49721904,21,4,1800,500,1,1,103d;49771608,21,4,1300,1000,4,10,0;49791927,11,4,1300,1100,8000,1,0;49808196,21,3,800,300,8,20,0;49814180,2000021,5,1900,1000,100,1,0;49826746,21,3,1300,1200,2,8,98;49833312,4,0,0,0,0,0,26;49879995,21,8,2300,2200,2000,10,0;49881766,11,4,1900,1500,8,20,45;49888191,11,7,2400,2000,8000,1,0;49905576,21,4,1600,1200,4,10,0;49980185,4,0,0,0,0,0,0;49998907,4,0,0,0,0,0,0;50005633,11,6,2000,1600,1,20,0;50032342,21,4,1600,1600,2,2,2f",
"50045299,20004,0,0,0,0,0,0;50074522,200021,3,300,1000,800,10,0;50078509,20004,0,0,0,0,0,0;50088247,21,2,1000,400,40,2,2f;50122883,200021,2,500,300,8,20,0;50140163,21,7,1500,1500,2,20,410003;50152549,40002,0,0,0,0,0,0;50164989,21,2,0,1000,400,1,0;50176820,11,5,1800,1500,20,2,0;50215517,2,0,0,0,0,0,0;50259460,21,3,1100,900,8,20,0;50263751,21,7,-2,-2,8,20,0;50287060,21,6,2200,2500,8,20,45;50292967,4,0,0,0,0,0,0;50304345,21,2,300,600,8,20,6008;50319138,21,3,0,1500,8,20,0",
"50323155,100004,0,0,0,0,0,0;50400231,21,5,0,0,20,10,0;50412166,21,1,100,100,100,1,0;50418970,40002,0,0,0,0,0,0;50470982,4,0,0,0,0,0,0;50532786,21,6,2600,1600,8000,2,0;50593156,21,3,300,1600,2,10,0;50604950,21,4,1800,800,1,1,100d;50615578,21,5,2200,1800,20,1,2b0011;50621530,21,4,1400,1000,2000,2,0;50684552,4,0,0,0,0,0,0;50702124,2001021,3,1000,600,20,1,17;50705071,2000021,8,3000,2300,20,20,0;50712728,21,3,800,800,2,20,2e;50725996,2000021,7,2500,2100,1,20,10a2;50732780,1021,1,100,600,8,20,0",
"50781944,21,7,2600,1800,4000,10,0;50785356,21,3,800,700,1,1,66;50823978,21,2,800,200,20000,2,0;50866755,221,6,2100,1800,200,4,0;50893987,21,4,1800,800,4000,1,1019;50913601,80002,0,0,0,0,0,0;50916353,21,4,1200,1400,1,20,0;50930991,11,4,1700,1000,2,10,0;50933533,21,8,3000,2000,20,1,7;50939127,21,5,1200,1500,2000,10,0;50951359,4,0,0,0,0,0,0;50957346,21,7,2000,1500,80000,1,0;51020079,21,4,1500,1700,2,1,0;51043243,200021,4,1200,500,80000,10,3e;51047350,2000021,2,100,900,1,10,0;51085303,2000021,6,1900,2000,400,1,3008",
"51119924,21,3,1000,1000,400,1,0;51192573,21,7,2600,2000,80000,10,0;51196174,21,2,-2,0,1000,10,0;51228280,11,5,1800,1500,800,1,3e;51232472,21,2,300,500,8,20,6;51254277,21,3,1800,300,20000,2,0;51254980,21,4,1700,1500,800,1,2a;51267887,40002,0,0,0,0,0,0;51275027,21,1,0,100,2,10,0;51324455,4,0,0,0,0,0,0;51345461,21,7,2450,1700,1,1,0;51351302,21,4,1600,1600,2,20,0;51355346,21,4,2000,0,80,4,0;51371017,200021,3,900,700,1,8,0;51394546,4,0,0,0,0,0,0;51402177,21,10,2500,3000,4000,10,5c",
"51402908,21,10,3000,3000,8,20,0;51449743,4,0,0,0,0,0,0;51452091,20004,0,0,0,0,0,0;51481927,20002,0,0,0,0,0,0;51482758,2,0,0,0,0,0,0;51534754,21,3,800,1400,40,2,0;51554871,21,3,1200,200,100,4,0;51562916,2,0,0,0,0,0,0;51566770,21,4,1200,1700,8,20,52000b;51616747,21,2,500,500,1,4,0;51630558,2,0,0,0,0,0,0;51632798,21,7,2800,2000,20,20,0;51638941,11,4,1600,1800,20,10,0;51670553,20002,0,0,0,0,0,60;51701885,21,2,500,1800,100000,1,0;51717541,4,0,0,0,0,0,b",
"51773900,2,0,0,0,0,0,0;51790181,2,0,0,0,0,0,0;51808422,2000021,6,2400,1800,1,1,100d;51827737,1021,1,200,400,20,20,2;51838385,21,4,1500,500,8,10,0;51855378,21,4,1800,1000,1,1,43;51925772,1021,2,1100,400,2000,4,0;51934376,11,4,1700,1500,10000,2,0;51945556,21,5,2400,1000,1000,10,0;51962254,21,4,1000,900,200,8,0;51987571,21,4,1800,1600,100,1,66;52035300,21,3,1200,600,1,20,0;52040216,21,7,2000,2500,2000,8,64;52077741,21,4,1400,1200,1,1,e4;52090844,21,3,1300,1000,20,20,0;52097679,2,0,0,0,0,0,0",
"52098461,2,0,0,0,0,0,9;52101615,21,3,1000,1600,100,20,46;52105192,2,0,0,0,0,0,0;52121290,11,3,400,1400,100,1,0;52128900,2,0,0,0,0,0,17;52140003,20004,0,0,0,0,0,0;52222372,21,4,1400,1300,20,1,2;52228131,100004,0,0,0,0,0,0;52248570,21,8,2600,1700,8,20,45;52263685,2,0,0,0,0,0,ac;52265835,21,5,1900,1200,20,20,1;52286175,21,4,800,1800,20,20,63;52319752,21,4,1800,300,10000,1,0;52323207,21,4,800,1800,100,1,0;52346240,21,3,1200,1000,4000,1,0;52367652,11,4,1200,1000,8,20,0",
"52417194,4,0,0,0,0,0,0;52430902,1021,2,100,1500,100000,1,0;52496105,40002,0,0,0,0,0,1019;52503575,20004,0,0,0,0,0,0;52512994,2000021,8,-2,1000,10,1,0;52518793,80002,0,0,0,0,0,1019;52550973,11,2,900,0,10,20,0;52571838,21,3,1300,1200,20000,2,0;52584282,11,5,1500,2000,800,1,0;52624755,21,3,500,1200,2,20,0;52648457,4,0,0,0,0,0,0;52675689,21,5,1500,1800,2,20,0;52684508,2,0,0,0,0,0,0;52702748,21,4,1400,1000,1,20,0;52768103,21,4,1000,1000,20,20,0;52786469,21,4,1800,500,1,4,660039",
"52800428,11,2,600,600,10,20,0;52817046,10002,0,0,0,0,0,0;52824910,21,6,2400,2200,2000,10,0;52833089,4,0,0,0,0,0,0;52840598,1021,4,1500,1100,20,1,1017;52860176,21,3,1200,800,8,20,0;52869807,21,2,900,1400,200,20,33;52875873,2,0,0,0,0,0,0;52900379,21,5,1200,1800,200,20,33;52913738,82,0,0,0,0,0,0;52971673,2,0,0,0,0,0,0;52977572,1021,3,1400,1000,2000,8,29;53039326,80002,0,0,0,0,0,0;53046408,10002,0,0,0,0,0,0;53063039,4,0,0,0,0,0,23;53100061,21,1,400,100,8000,1,100d",
"53112492,100004,0,0,0,0,0,0;53116300,21,4,1700,0,8,20,100a;53119267,20004,0,0,0,0,0,0;53129443,2,0,0,0,0,0,0;53152590,1021,3,1100,1600,20,1,25;53153481,11,3,700,1300,1,1,0;53162898,21,4,1400,700,1,1,4;53183600,2400021,8,3000,2500,2000,10,dd0062;53193261,2,0,0,0,0,0,e;53199020,21,8,2800,100,8,10,35;53239672,20004,0,0,0,0,0,0;53257892,821,6,2400,1200,400,1,0;53274132,21,4,1600,1200,1,1,25;53291093,10002,0,0,0,0,0,0;53293545,11,2,700,600,400,1,0;53334471,20004,0,0,0,0,0,0",
"53341729,20004,0,0,0,0,0,0;53347303,2000021,10,3000,2500,2000,10,dd;53375573,11,3,1200,800,8,20,0;53388413,21,6,2100,1600,8000,1,b0;53408006,21,3,1000,1000,2,1,47;53461122,21,4,100,2000,100,1,0;53493204,21,4,1200,1000,4,10,0;53519297,4,0,0,0,0,0,0;53527835,80002,0,0,0,0,0,0;53530069,21,3,0,1800,4,8,0;53540729,21,4,1200,1800,1,1,660058;53567095,4,0,0,0,0,0,0;53569894,20004,0,0,0,0,0,0;53581214,11,2,700,500,10,20,0;53582587,4,0,0,0,0,0,0;53586134,40002,0,0,0,0,0,0",
"53606874,11,4,1200,1500,800,1,0;53623827,1021,4,1100,800,20,8,0;53656677,4,0,0,0,0,0,0;53693416,21,3,1300,1200,200,8,0;53713014,11,4,1600,1200,20000,2,0;53776525,11,1,350,300,80000,2,0;53778229,10002,0,0,0,0,0,0;53819808,80002,0,0,0,0,0,0;53828396,21,3,1000,1000,20,8,0;53829412,11,4,1200,1500,4000,1,0;53830602,11,1,400,300,8,20,0;53832650,11,2,700,600,4000,1,0;53839837,21,5,2000,1500,10,20,8e;53855409,21,2,800,800,1,20,66;53890795,21,3,1000,800,100,1,0;53921056,21,7,2700,2000,1,2,2f",
"53927679,21,3,1000,1000,1,4,0;53944920,21,5,2000,1300,80,4,2;53982768,21,6,2450,1600,8,20,0;54031490,2,0,0,0,0,0,20;54040221,21,4,1700,1200,80,4,0;54059040,20004,0,0,0,0,0,0;54094821,4,0,0,0,0,0,3a;54098121,21,4,1000,1500,1,1,0;54109233,20004,0,0,0,0,0,0;54161401,21,3,1200,1200,100,1,2a;54178050,20004,0,0,0,0,0,0;54248491,21,2,300,500,800,1,110;54266211,21,4,1200,1000,10000,4,604e;54283059,2,0,0,0,0,0,46;54289683,2,0,0,0,0,0,0;54306223,80002,0,0,0,0,0,50",
"54326448,1021,3,1000,200,80,4,2c;54338958,21,1,0,0,8,20,100a;54343893,21,5,2000,2400,2000,20,0;54351224,40002,0,0,0,0,0,3a;54360049,21,4,1800,0,2,1,0;54451023,4,0,0,0,0,0,0;54455435,21,2,1000,400,100000,8,10;54455664,1021,1,600,400,2000,8,29;54493213,21,4,-2,-2,80,10,0;54497620,21,1,200,200,20,1,51;54514594,21,5,2400,1500,80,4,32;54520292,21,4,1900,1200,40,2,1d;54539105,82,0,0,0,0,0,0;54578613,21,3,1200,800,200,8,29;54579801,11,4,1650,1300,40,2,0;54591086,4,0,0,0,0,0,0",
"54615781,11,5,1700,1400,2,8,0;54620698,11,4,1600,1800,1000,1,1047;54631834,20002,0,0,0,0,0,0;54652250,200021,2,450,600,800,1,0;54704216,20004,0,0,0,0,0,0;54749427,21,4,100,2700,1,20,c008;54762426,4,0,0,0,0,0,0;54766667,21,4,1500,0,4,10,0;54844990,11,3,900,800,1,20,0;54860010,21,6,2200,400,80000,10,3e;54878498,21,4,1500,1800,4,1,0;54912977,21,3,900,1400,2,8,0;54913680,10002,0,0,0,0,0,0;54959865,21,3,800,600,200,8,1f;54974237,4,0,0,0,0,0,0;54976796,20004,0,0,0,0,0,0",
"54977057,2,0,0,0,0,0,0;55001420,21,3,900,1400,1,1,0;55008284,4,0,0,0,0,0,0;55013285,21,2,700,800,2000,8,0;55014050,11,4,1250,1000,40,2,0;55046718,40002,0,0,0,0,0,30;55063681,21,2,400,400,2,1,0;55099248,21,4,1600,1200,400,1,2a;55117418,100004,0,0,0,0,0,0;55119278,21,4,1000,900,1000,10,26;55136228,10002,0,0,0,0,0,1019;55154048,40002,0,0,0,0,0,5042;55210709,11,4,1300,1300,4000,1,0;55226821,40002,0,0,0,0,0,0;55256016,100004,0,0,0,0,0,0;55271628,20004,0,0,0,0,0,0",
"55277252,21,2,1200,800,4000,10,35;55291359,11,5,1650,1300,1,20,0;55321970,40002,0,0,0,0,0,0;55337339,11,3,800,1300,8,20,0;55343236,2000021,7,2400,2000,2000,20,3b0023;55348096,4,0,0,0,0,0,0;55375684,20002,0,0,0,0,0,0;55401221,21,1,0,1900,1000,10,28;55424270,21,4,1400,1400,2,10,10d;55428811,2,0,0,0,0,0,0;55444629,11,4,1200,1000,2000,8,0;55461064,21,3,300,600,1,20,c008;55465441,4,0,0,0,0,0,0;55488859,21,1,200,400,80000,4,304e;55501446,21,3,1200,800,80000,10,0;55550921,11,3,700,1000,1,1,0",
"55567161,11,2,400,400,100,1,0;55586621,21,5,-2,-2,2,20,31;55589254,2000021,6,2300,2000,2000,2,0;55608151,4,0,0,0,0,0,0;55624610,21,3,1600,400,20,1,24;55673611,4,0,0,0,0,0,0;55690251,21,10,3000,2800,4,20,ef;55691901,11,4,1250,1300,4000,1,0;55696885,21,3,1000,1000,10,20,0;55713623,10002,0,0,0,0,0,0;55737443,2000021,8,0,4000,100,1,0;55761792,82,0,0,0,0,0,cf;55763552,200021,3,200,1800,80,4,0;55773067,4,0,0,0,0,0,0;55784832,11,5,1550,1300,8,20,0;55794644,21,8,2700,2100,4,10,16f",
"55818463,21,6,2400,1200,10,20,0;55821894,21,4,1500,1300,1,1,4;55824220,4,0,0,0,0,0,46;55875323,21,3,850,800,1000,1,0;55948544,4,0,0,0,0,0,0;55982698,21,4,1200,1200,20,20,1;55985014,4,0,0,0,0,0,0;55991637,2,0,0,0,0,0,0;55998462,11,5,1600,1900,20,2,0;56043446,21,4,500,1200,8,20,0;56051648,4,0,0,0,0,0,0;56052205,21,2,400,400,40,2,12;56058888,100004,0,0,0,0,0,0;56074358,80002,0,0,0,0,0,26;56094445,21,4,1300,1300,20,1,7;56120475,4,0,0,0,0,0,0",
"56209279,21,3,0,2000,8,20,b;56223084,21,3,1500,100,20000,2,0;56246017,4,0,0,0,0,0,45;56252810,10002,0,0,0,0,0,0;56260110,2,0,0,0,0,0,0;56283725,11,3,700,1400,800,1,0;56286179,1021,3,800,300,20,1,1017;56339050,20004,0,0,0,0,0,1021;56342351,11,3,1000,500,1,1,0;56369281,11,4,1650,1000,8000,1,0;56387350,21,3,700,1000,10,20,8e;56399890,1021,1,800,600,4000,10,35;56410040,21,3,900,1500,1,1,43;56433456,80002,0,0,0,0,0,0;56460688,20002,0,0,0,0,0,0;56511382,21,4,1700,600,20,20,2",
"56514812,21,4,1800,1000,1,8,66;56524813,21,4,800,1500,2,2,0;56532632,100004,0,0,0,0,0,0;56535497,20004,0,0,0,0,0,0;56594520,80002,0,0,0,0,0,0;56597272,21,1,0,0,4,2,18;56605802,200021,2,300,1000,800,1,0;56606928,2,0,0,0,0,0,0;56641453,4,0,0,0,0,0,0;56647086,21,8,2900,2500,8,20,0;56704140,1021,3,800,1200,2,2,2f;56713552,11,3,750,800,4000,1,0;56746202,21,4,1700,500,4000,1,24;56747793,40002,0,0,0,0,0,0;56769674,20004,0,0,0,0,0,0;56784842,21,7,2500,1500,4,10,0",
"56789759,11,6,1700,1900,2000,4,0;56830749,2,0,0,0,0,0,0;56839613,200021,1,100,100,1000,10,28;56840658,21,2,100,100,40,2,12;56856951,4,0,0,0,0,0,0;56916805,4,0,0,0,0,0,0;56931015,21,6,2300,2000,4000,20,0;56948373,40002,0,0,0,0,0,0;56993276,100004,0,0,0,0,0,e;56995655,20004,0,0,0,0,0,0;57006589,4,0,0,0,0,0,0;57046845,2000021,7,2600,2200,1,10,0;57062206,421,4,100,200,4,1,0;57069605,4,0,0,0,0,0,0;57108202,1021,3,300,1200,20,1,26;57115864,4,0,0,0,0,0,0",
"57116033,21,1,300,200,4,10,10a4;57139487,4,0,0,0,0,0,0;57182235,2,0,0,0,0,0,0;57201737,2,0,0,0,0,0,0;57238939,1021,3,500,1800,20,20,2;57270476,4,0,0,0,0,0,0;57272170,a1,8,2800,2800,40,2,3a;57274196,4,0,0,0,0,0,0;57281778,21,6,2400,2000,10,20,0;57305373,11,3,900,700,10000,1,0;57308711,11,1,100,100,20,1,0;57346400,200021,3,1500,500,4000,1,0;57355219,100004,0,0,0,0,0,46;57384901,4,0,0,0,0,0,0;57405307,11,4,1200,1000,200,8,0;57409948,200021,2,400,900,800,8,0",
"57421866,21,1,600,0,800,20,0;57441100,20002,0,0,0,0,0,0;57482479,21,5,2100,1400,1,10,0;57543573,21,5,2000,1800,80000,10,3e;57549932,821,3,1500,500,1,10,0;57568840,1021,3,1500,900,2000,8,0;57579381,21,5,1700,1200,8,20,ef;57585212,4,0,0,0,0,0,0;57610714,21,8,3000,1000,40,8,18;57617178,21,4,1400,1000,200,8,0;57666212,21,6,2400,1000,1,10,0;57731460,21,4,1600,1200,200,8,1019;57753602,20004,0,0,0,0,0,47;57774843,2000021,8,3000,2600,2000,10,0;57793869,21,10,-2,-2,8,20,0;57827484,821,4,1500,500,8,20,0",
"57839750,21,4,1400,1000,8000,2,0;57844634,21,2,800,100,4000,1,78;57882509,4,0,0,0,0,0,0;57902462,21,6,2300,1800,1,10,0;57935140,11,3,700,1400,4,10,0;58012107,21,1,200,100,80000,20,c;58015506,4,0,0,0,0,0,0;58054262,2000021,10,4600,4100,20,1,36;58071123,21,4,1800,800,10000,8,0;58074572,2,0,0,0,0,0,0;58098303,21,7,2400,1700,8,4,0;58120309,4,0,0,0,0,0,0;58132856,21,4,1600,1500,2,10,1a8;58185394,21,4,2500,2400,8,20,0;58192742,11,1,300,200,800,1,0;58206034,21,8,2800,900,8,1,41",
"58242947,21,5,1000,2200,1,10,43;58258899,20002,0,0,0,0,0,0;58268433,21,2,400,300,4000,1,0;58314394,11,4,1500,1000,20,1,0;58324930,21,4,1800,100,2,1,0;58392024,4,0,0,0,0,0,46;58419204,4,0,0,0,0,0,0;58441120,2,0,0,0,0,0,0;58453942,21,4,1900,1200,100000,1,0;58475908,21,2,100,2000,40,2,58;58477767,4,0,0,0,0,0,0;58494728,21,7,2600,0,8,20,100a;58538870,11,1,400,2000,40,2,0;58551308,200021,2,500,500,8,20,0;58554959,21,7,2600,1800,8,1,6008;58577036,2,0,0,0,0,0,0",
"58607704,4,0,0,0,0,0,0;58621589,4,0,0,0,0,0,0;58628539,4,0,0,0,0,0,73;58641905,10002,0,0,0,0,0,0;58685438,21,4,800,1600,4000,20,0;58696829,11,3,1150,1000,4,10,0;58760121,200021,2,500,800,80000,10,3e;58775978,2,0,0,0,0,0,0;58807980,2000021,3,1000,1000,4000,10,0;58818411,11,6,2200,1400,800,8,0;58820853,21,4,1800,1200,200,20,33;58831685,11,4,1800,800,40,2,0;58843503,21,4,1600,0,100,1,0;58851034,100004,0,0,0,0,0,0;58861941,21,1,300,250,40,2,0;58873391,4,0,0,0,0,0,0",
"58921041,20004,0,0,0,0,0,0;58924378,80002,0,0,0,0,0,e;58932615,11,3,1200,800,1,4,3008;58990631,4,0,0,0,0,0,0;58996430,2000021,4,2100,300,8000,10,38;59019082,21,4,1850,1300,1,10,660038;59023523,21,6,2400,1000,2,10,94;59042331,21,3,0,2100,400,1,0;59053232,11,2,450,500,40,2,0;59070329,4,0,0,0,0,0,0;59156966,10002,0,0,0,0,0,0;59197169,80002,0,0,0,0,0,0;59235795,21,7,2000,1500,80000,8,0;59237154,20002,0,0,0,0,0,0;59258334,20004,0,0,0,0,0,0;59290628,21,2,500,400,10,20,0",
"59297550,21,4,600,1800,2,4,58;59312550,21,4,1700,1000,10000,4,22;59344077,100004,0,0,0,0,0,0;59364406,421,4,1500,1000,80,4,0;59371387,20002,0,0,0,0,0,6013;59380081,21,5,2000,1000,4000,1,0;59383041,11,4,800,1600,80000,2,62;59385322,40002,0,0,0,0,0,0;59464593,2000021,10,3000,2000,2000,8,1110041;59482302,21,2,400,300,20,20,0;59509952,21,8,2800,2300,4,10,0;59546528,21,4,1700,900,2,2,2f;59560625,4,0,0,0,0,0,0;59563768,21,2,800,100,4,10,0;59575539,1021,2,1200,400,100000,20,0;59593925,20002,0,0,0,0,0,0",
"59616123,4,0,0,0,0,0,0;59695933,100004,0,0,0,0,0,0;59699355,4,0,0,0,0,0,24;59718521,100004,0,0,0,0,0,0;59744639,4,0,0,0,0,0,0;59755122,1021,2,500,1100,2000,8,29;59784896,21,4,1800,400,4000,1,0;59793705,21,7,2600,1800,1,1,3008;59797187,21,3,1350,1600,100,1,0;59811955,2,0,0,0,0,0,7;59820352,82,0,0,0,0,0,0;59839761,4,0,0,0,0,0,0;59905358,100004,0,0,0,0,0,0;59907935,21,4,1000,2000,8,20,930045;59965151,21,4,0,1900,1,20,0;59983499,11,1,300,200,4,8,0",
"60082869,4,0,0,0,0,0,0;60102563,21,4,1000,800,4000,1,0;60161788,21,1,300,500,40,2,2f;60187739,21,1,0,0,20,1,0;60228941,21,4,1700,0,8,20,6;60229110,21,6,2400,1000,100,1,0;60234913,82,0,0,0,0,0,0;60246171,11,3,0,0,4,8,0;60258960,a1,7,2400,2000,2,4,0;60306104,4,0,0,0,0,0,0;60312997,4,0,0,0,0,0,0;60365591,82,0,0,0,0,0,0;60369732,82,0,0,0,0,0,0;60391791,20002,0,0,0,0,0,0;60398723,2,0,0,0,0,0,0;60399954,2,0,0,0,0,0,0",
"60406591,4,0,0,0,0,0,0;60410769,1021,2,700,900,1,1,0;60417395,2000021,10,4000,4000,8,20,9;60434101,21,4,1500,800,8,10,35;60482781,21,6,2300,1700,1,1,41;60519422,20002,0,0,0,0,0,0;60530944,4,0,0,0,0,0,0;60534585,4,0,0,0,0,0,0;60577362,2,0,0,0,0,0,0;60589682,11,3,900,700,40,2,0;60606759,11,4,100,2100,8,20,6;60627999,20004,0,0,0,0,0,0;60668166,1021,1,200,200,400,1,2a;60694662,200021,2,900,400,4,10,0;60715406,11,2,500,600,400,2,0;60718396,100004,0,0,0,0,0,199002c",
"60728397,2,0,0,0,0,0,50;60741115,21,2,100,800,8,20,0;60764581,2,0,0,0,0,0,0;60802233,11,4,1250,1000,800,1,0;60806437,21,4,1400,1200,20,4,0;60862676,11,6,2100,1800,80,4,0;60866277,4,0,0,0,0,0,0;60876124,2,0,0,0,0,0,0;60912752,20002,0,0,0,0,0,0;60930169,4,0,0,0,0,0,0;60946968,80002,0,0,0,0,0,0;60953118,21,6,2400,2400,4,10,5;60999392,21,4,1600,1500,20,1,36;61011311,2,0,0,0,0,0,0;61032879,20002,0,0,0,0,0,0;61044390,2,0,0,0,0,0,cf",
"61049315,1021,3,400,1700,400,1,2a;61068510,10002,0,0,0,0,0,0;61127349,40002,0,0,0,0,0,0;61166988,2,0,0,0,0,0,0;61175706,21,4,1400,1400,4,10,5;61181383,2,0,0,0,0,0,0;61201220,11,2,600,800,10,20,0;61257789,2000021,10,3000,2500,2000,8,104f00a3;61370518,21,6,2500,1200,8,20,45;61380658,21,1,0,0,1000,10,e;61405855,40002,0,0,0,0,0,0;61411502,4,0,0,0,0,0,0;61441708,21,8,2400,1600,200,4,11f;61454890,11,3,800,900,2,20,0;61505339,21,8,2300,3000,1000,10,0;61528025,21,3,100,2000,4,10,0",
"61538782,21,4,1000,2000,20,1,16;61587183,21,3,1000,1000,1,20,1a;61622107,4,0,0,0,0,0,0;61623148,20002,0,0,0,0,0,6;61632317,1021,1,400,0,8,20,0;61650133,20002,0,0,0,0,0,0;61656650,4,0,0,0,0,0,0;61705417,4,0,0,0,0,0,0;61737116,21,3,400,0,1,1,103d;61757117,a1,7,2700,1200,2,10,0;61802346,21,4,1800,1000,2000,2,0;61807040,21,2,800,1300,2,8,0;61831093,200021,3,650,900,1,20,0;61840587,20004,0,0,0,0,0,0;61844784,2,0,0,0,0,0,0;61850482,2,0,0,0,0,0,0",
"61854111,40002,0,0,0,0,0,0;61864793,21,5,1600,2100,100,1,0;61962135,20004,0,0,0,0,0,0;61968753,10002,0,0,0,0,0,0;62007535,21,9,3000,0,8,20,100a;62054060,21,4,1400,1000,2,10,0;62107981,21,3,600,1000,400,1,3008;62113340,11,4,1500,1000,2000,10,0;62154416,1021,2,800,400,2,10,0;62180201,21,10,4000,4000,8,20,0;62193699,11,3,700,1400,100,1,0;62210247,11,3,750,1100,4,10,0;62265044,80002,0,0,0,0,0,0;62271284,4,0,0,0,0,0,0;62279055,4,0,0,0,0,0,0;62315111,21,4,1600,800,80000,2,c",
"62325062,4,0,0,0,0,0,4c;62327910,11,4,500,1200,20,1,0;62337487,81,7,2350,2150,20000,2,0;62340868,21,7,2400,2200,2,8,0;62379337,21,4,1100,1200,2,20,0;62397231,11,7,2100,2800,2000,10,0;62403074,11,4,1200,1300,1,1,0;62420419,a1,8,2500,1500,8,10,0;62437709,200021,2,300,800,80000,10,c;62472614,40002,0,0,0,0,0,0;62473983,21,5,1900,1200,2,20,2e;62476815,21,4,1800,1500,100,1,59;62499965,2,0,0,0,0,0,0;62543393,21,4,1700,500,400,2,0;62633180,4,0,0,0,0,0,0;62651957,11,4,1800,1500,20,10,0",
"62671448,11,3,1000,1000,40,2,0;62701967,21,7,2500,1400,10000,4,22;62729173,21,2,1000,0,8,20,100a;62742651,21,6,2200,1800,100000,1,0;62762898,11,5,2000,1300,2000,8,0;62782218,21,4,2000,0,10,20,0;62784717,20004,0,0,0,0,0,0;62793020,11,2,500,500,8,20,0;62867251,20004,0,0,0,0,0,0;62868900,4,0,0,0,0,0,0;62878208,4,0,0,0,0,0,0;62892347,21,1,0,0,4,10,5;62896588,2,0,0,0,0,0,0;62950604,21,4,1900,0,100000,1,0;62966332,20002,0,0,0,0,0,0;62980542,4,0,0,0,0,0,0",
"62991886,40002,0,0,0,0,0,0;63012333,21,3,400,1500,10,20,0;63014935,2000021,6,2500,1200,80,4,32;63018036,2,0,0,0,0,0,0;63018132,200021,3,700,800,1,1,0;63035430,80002,0,0,0,0,0,f6;63102017,2,0,0,0,0,0,0;63120904,21,5,2100,1200,40000,2,0;63125616,11,3,800,700,8,20,0;63142001,21,3,0,0,1000,10,28;63162310,2000021,7,1600,3000,1,20,0;63176202,21,7,2500,2400,1,4,20;63211608,21,5,2200,1000,20,20,2;63223467,21,3,1400,1200,1000,10,0;63224564,40002,0,0,0,0,0,93;63253763,21,6,2200,1600,80000,20,c",
"63259351,21,4,0,2000,10000,1,0;63308047,11,4,1200,1300,8,20,0;63323539,4,0,0,0,0,0,0;63356631,4,0,0,0,0,0,0;63391643,2,0,0,0,0,0,0;63394872,20002,0,0,0,0,0,0;63432835,11,3,800,1200,100,1,0;63442604,4,0,0,0,0,0,0;63468625,2000021,12,4000,4000,20,10,5013;63477921,20004,0,0,0,0,0,93;63485233,10002,0,0,0,0,0,a5;63487632,21,8,2600,1200,2000,8,29;63515678,11,2,700,700,4,10,0;63516460,10002,0,0,0,0,0,0;63545455,11,2,500,400,10,20,0;63571750,4,0,0,0,0,0,0",
"63595262,2,0,0,0,0,0,0;63665875,21,4,1100,1050,10,20,ac;63676256,421,1,0,0,20,1,0;63689843,4,0,0,0,0,0,0;63695531,21,4,1500,1000,2,20,2e;63703130,2,0,0,0,0,0,0;63730624,40002,0,0,0,0,0,0;63741331,10002,0,0,0,0,0,0;63749102,21,4,1800,1900,8000,20,0;63789924,40002,0,0,0,0,0,0;63804806,2000021,10,2600,2000,10,8,0;63806265,4,0,0,0,0,0,0;63851864,40002,0,0,0,0,0,0;63942761,21,4,1700,1000,2,2,3a;63948258,21,2,1200,600,40,2,12;63977008,1021,3,1300,500,1,20,10170043",
"63995093,2,0,0,0,0,0,0;64034255,1021,3,1400,400,20,20,2;64047146,40002,0,0,0,0,0,0;64107820,20002,0,0,0,0,0,0;64154377,11,2,500,750,8,20,0;64160836,21,4,1600,700,80000,10,c;64163367,20002,0,0,0,0,0,0;64187086,2,0,0,0,0,0,1021;64238008,2,0,0,0,0,0,0;64262809,21,5,1800,2200,2000,2,0;64268668,21,5,1900,1200,20,1,93;64271667,11,6,1800,2000,2000,1,0;64274292,4,0,0,0,0,0,0;64306248,21,4,500,1500,800,1,0;64335804,2000021,8,2800,2400,20,20,3b;64342551,21,4,1500,1300,20,2,0",
"64379430,21,4,-2,-2,8,20,0;64382839,21,7,2400,2100,4,20,0;64389297,40002,0,0,0,0,0,0;64398890,21,3,1300,800,1,2,103d;64428736,11,4,1500,1200,4000,1,0;64437633,4,0,0,0,0,0,18e;64500000,421,4,1500,1300,20,10,0;64501875,11,4,1450,1000,1,1,0;64511793,11,2,600,500,1,1,0;64538655,21,4,1200,1200,1,8,0;64550682,2001021,4,1700,1100,4000,1,24;64627453,21,2,0,1000,4000,10,f;64631466,a1,1,0,0,2,20,110;64681263,4,0,0,0,0,0,0;64681432,21,8,0,0,2000,20,f5;64697231,4,0,0,0,0,0,0",
"64734090,200021,4,0,2000,100,1,47;64734921,21,3,1600,0,4,10,44;64751286,21,6,2100,1400,1,20,0;64752646,21,4,1300,1500,80,4,0;64788463,21,4,1600,1400,1,10,0;64801562,40002,0,0,0,0,0,0;64898834,21,2,900,1300,2000,1,27;64910482,1021,1,0,0,2,10,930027;64926005,21,4,1800,1500,1,2,2f;64952266,2,0,0,0,0,0,0;64973456,2,0,0,0,0,0,0;64990807,2,0,0,0,0,0,2f;65026212,2000021,8,3000,2500,2000,8,1d;65064143,21,3,0,1600,400,1,0;65079854,40002,0,0,0,0,0,0;65149697,21,2,800,800,20,1,1002",
"65156847,21,3,1200,1800,80,4,2c;65169794,40002,0,0,0,0,0,0;65192027,2000021,7,2800,1000,2000,20,111;65196094,2,0,0,0,0,0,0;65240384,21,4,100,2600,1,1,0;65260293,21,4,1500,1200,2,10,0;65277087,1021,3,500,500,200,8,10;65282484,21,8,2800,1400,4,20,0;65287621,21,6,2400,1500,10000,1,0;65303664,21,7,2600,1800,4000,1,0;65384019,4,0,0,0,0,0,0;65393205,81,7,2450,2000,8,20,0;65396880,4,0,0,0,0,0,0;65403020,21,6,2500,0,8,20,0;65422840,21,4,1500,800,10,1,0;65450690,2,0,0,0,0,0,0",
"65458948,2400021,4,1400,1500,40,2,62;65475294,21,4,2000,1000,1,1,0;65496056,21,4,1400,1200,40000,2,0;65503206,1021,5,2100,700,1,1,24;65549080,21,4,1400,400,200,8,0;65570596,11,4,1400,1500,40,2,0;65612454,40002,0,0,0,0,0,e;65622692,421,4,1500,1600,20,10,0;65623423,11,3,1300,700,40,2,0;65659181,10002,0,0,0,0,0,30;65685470,421,3,500,500,1,1,103d;65703851,100004,0,0,0,0,0,0;65743242,4,0,0,0,0,0,21;65810489,4,0,0,0,0,0,0;65824822,4,0,0,0,0,0,0;65830223,20004,0,0,0,0,0,0",
"65878864,200021,5,900,1200,800,1,0;65957473,11,8,2800,1500,800,1,0;65984457,21,3,1400,400,20000,2,1019;66073051,11,4,1600,1600,1,1,0;66094973,21,3,100,100,200,8,0;66100045,20004,0,0,0,0,0,0;66214679,21,8,3000,1800,2000,20,19d;66288028,21,2,600,1200,1,1,66;66331855,21,3,1200,600,80,4,26;66337215,21,4,1800,600,2,10,0;66362965,21,6,2200,1200,1,20,93006e;66378485,1021,2,500,200,80,4,2c;66395299,20004,0,0,0,0,0,0;66399675,21,4,1800,1000,40000,2,3a;66436257,21,3,300,1300,80,4,32;66457407,1021,1,0,0,400,8,0",
"66516792,11,7,2350,2400,2000,20,0;66518841,4,0,0,0,0,0,0;66526672,20004,0,0,0,0,0,0;66602787,11,3,600,1500,2,20,0;66607691,10002,0,0,0,0,0,55;66625883,1021,3,500,1600,20,1,11;66661678,21,5,2000,2000,1,2,2f;66672569,11,3,1600,0,10,20,0;66690411,21,6,1000,1600,2,20,0;66707058,21,4,1300,0,8000,20,ac;66712593,21,4,1500,1200,8,20,0;66719324,2,0,0,0,0,0,0;66742250,4,0,0,0,0,0,0;66788016,2,0,0,0,0,0,0;66835946,20002,0,0,0,0,0,0;66836598,11,3,1100,700,40,2,0",
"66865880,20002,0,0,0,0,0,0;66926224,2,0,0,0,0,0,0;66927994,11,4,1400,1700,20,1,0;66947414,20002,0,0,0,0,0,0;66957584,20002,0,0,0,0,0,b;66973070,21,8,2300,1600,800,8,0;66989694,11,5,2000,700,8,20,0;67045174,4,0,0,0,0,0,89;67048711,20002,0,0,0,0,0,0;67049542,11,3,1000,1000,200,8,0;67095270,4,0,0,0,0,0,0;67105242,11,4,500,2000,8,1,0;67111213,21,2,800,500,20000,2,75003a;67159705,421,4,0,2000,20,8,93;67169062,2,0,0,0,0,0,0;67196946,2,0,0,0,0,0,0",
"67211766,21,5,2000,800,80000,2,0;67223587,4,0,0,0,0,0,0;67227834,40002,0,0,0,0,0,0;67232306,4,0,0,0,0,0,0;67234805,20004,0,0,0,0,0,0;67270095,1021,1,100,500,20,8,1017;67284908,11,5,0,3000,100,1,193;67287533,20002,1,0,0,8,20,1c;67300516,21,4,1800,1600,2000,8,3b;67316075,21,4,1400,600,4,20,ef;67328336,80002,0,0,0,0,0,13;67371383,11,6,2400,2000,20000,2,0;67441435,1021,1,100,100,400,1,0;67445676,21,1,400,200,400,1,0;67464807,4,0,0,0,0,0,0;67468948,21,4,1400,1500,4,10,0",
"67483216,21,4,1600,400,20,1,2;67494157,11,5,1600,1400,2000,1,0;67532912,11,3,800,800,1,20,0;67629977,21,2,500,700,4,10,0;67630339,4,0,0,0,0,0,46;67646312,200021,3,1000,1000,20,10,0;67688478,21,4,1000,1000,8,20,0;67723438,10002,0,0,0,0,0,1cc;67724379,11,4,1500,1200,2000,20,0;67757079,21,7,2500,800,4000,1,0;67775894,40002,0,0,0,0,0,0;67779172,2,0,0,0,0,0,0;67829249,2,0,0,0,0,0,7;67841515,11,3,1100,600,400,1,0;67934141,21,3,500,1000,1,4,0;67951831,2,0,0,0,0,0,0",
"67957315,21,4,1000,1000,2000,8,0;67959180,21,3,950,700,4,10,0;67964209,21,5,2100,1500,40000,2,0;67987302,21,4,1200,1900,8,20,21;67987611,4,0,0,0,0,0,4;68005187,2,0,0,0,0,0,0;68007326,21,7,2800,2000,4,10,52;68049471,11,4,1300,1800,8,20,0;68054593,4,0,0,0,0,0,0;68057622,20002,0,0,0,0,0,0;68073522,20002,0,0,0,0,0,0;68087897,21,6,1800,2300,800,8,0;68120130,21,3,500,1800,1,1,43;68140974,2000021,1,2500,2500,20,20,3013;68167124,21,1,300,600,1,8,0;68170903,4,0,0,0,0,0,0",
"68171737,11,7,2000,2300,100,1,0;68191243,2,0,0,0,0,0,1a;68215963,21,3,600,2000,40,2,1034;68226653,21,2,1100,200,2000,4,2c;68280530,21,3,1300,800,4,10,0;68304813,20002,0,0,0,0,0,0;68334074,4,0,0,0,0,0,0;68339286,11,5,1150,2150,8,20,52;68366996,821,2,500,300,1,8,0;68392533,40002,0,0,0,0,0,0;68396778,2,0,0,0,0,0,0;68400115,20004,0,0,0,0,0,0;68401546,11,4,1400,1000,2,10,0;68427465,40002,0,0,0,0,0,0;68450517,21,4,1800,200,20,20,2;68456353,100004,0,0,0,0,0,0",
"68462976,80002,0,0,0,0,0,0;68473226,21,4,1500,800,2000,1,0;68505803,1011,3,1400,1200,20,20,2;68516705,11,4,1300,1550,4000,1,0;68540058,4,0,0,0,0,0,1ba;68543408,21,1,100,100,2000,10,a3;68638985,11,2,700,500,40,2,0;68658728,21,2,600,550,4000,4,0;68663748,2,0,0,0,0,0,0;68670547,21,4,1900,1200,10,10,0;68722455,21,7,2800,2100,10,1,0;68762510,821,4,1500,500,4,8,0;68774379,2000021,6,800,2800,20,10,93;68786330,20002,0,0,0,0,0,0;68809475,21,3,1200,2200,20,8,1d;68815401,10002,0,0,0,0,0,0",
"68846917,11,3,800,1200,100,1,0;68870276,11,4,1300,1400,200,8,0;68875140,20004,0,0,0,0,0,ac;68881649,21,4,1850,1500,2,2,10c0;68928540,11,4,1150,1400,800,1,0;68933343,1021,1,600,400,20,8,1066;68963107,11,2,650,500,2,20,0;69025477,21,3,1000,500,1,1,103d;69035382,82,0,0,0,0,0,0;69042950,10002,0,0,0,0,0,0;69091732,4,0,0,0,0,0,0;69112325,20002,0,0,0,0,0,3a;69122763,4,0,0,0,0,0,0;69123138,81,8,2800,2300,8,20,0;69140098,11,4,1900,900,2,1,0;69155991,21,4,2100,0,20000,1,1b80024",
"69162969,2,0,0,0,0,0,0;69176131,10002,0,0,0,0,0,0;69196160,2,0,0,0,0,0,0;69243722,21,4,1800,800,100,1,1047;69247929,11,4,2000,100,8000,1,0;69270537,10002,0,0,0,0,0,0;69279219,10002,0,0,0,0,0,0;69296555,80002,0,0,0,0,0,0;69303178,21,6,2400,1400,4,10,0;69313735,2,0,0,0,0,0,0;69320362,10002,0,0,0,0,0,58;69380702,11,1,150,2050,4000,1,0;69402394,4,0,0,0,0,0,0;69408987,80002,0,0,0,0,0,0;69448290,21,3,1100,700,1000,8,37;69455834,11,5,2000,1530,8,20,0",
"69456283,421,10,200,100,4,2,0;69488544,821,8,2800,2200,1,4,0;69529567,21,2,800,600,4000,1,0;69537999,20002,0,0,0,0,0,b9;69542930,10002,0,0,0,0,0,0;69572024,11,4,1350,800,20000,2,0;69572169,21,4,1100,1600,1,10,3008;69579761,200021,3,1100,1800,4000,20,1d6;69584564,2,0,0,0,0,0,0;69632396,100004,0,0,0,0,0,ac;69669405,11,4,1300,1000,8,20,0;69695704,21,4,1700,1000,200,20,0;69724380,4,0,0,0,0,0,0;69750536,11,4,1250,900,20000,2,0;69750546,21,2,500,0,80,4,32;69780745,11,6,2000,1700,4000,1,0",
"69831560,2000021,10,4000,4000,4,10,5;69832741,2,0,0,0,0,0,0;69884162,821,4,1900,1300,1,10,93008;69890967,2000021,10,4000,4000,8,20,0;69893315,11,5,1650,1800,20,1,0;69931927,21,10,2900,2400,20000,20,1021;69933858,21,8,2600,2000,1,1,0;69937550,21,4,1700,1600,4000,1,1034;69954399,40002,0,0,0,0,0,0;69992868,11,3,850,900,4,10,0;70046172,10002,0,0,0,0,0,0;70050374,21,4,1700,200,20,20,0;70054514,21,1,0,300,20,20,0;70074904,21,4,1700,1600,1,1,0;70083723,21,4,1200,400,800,1,2a;70084224,11,6,1750,1900,8,20,0",
"70095154,21,5,2100,1600,20,10,1093;70138455,21,3,800,900,20,4,0;70156997,4,0,0,0,0,0,314c;70231910,2,0,0,0,0,0,0;70261145,1021,2,600,1500,400,1,2a;70271583,1021,4,600,1800,20,1,11;70278545,2,0,0,0,0,0,0;70284332,20004,0,0,0,0,0,0;70307656,21,3,0,100,40,20,0;70342110,4,0,0,0,0,0,0;70344351,100004,0,0,0,0,0,0;70345785,11,5,1600,1800,2000,4,0;70368879,2,0,0,0,0,0,ac;70391588,4,0,0,0,0,0,0;70406920,20004,4,1000,1000,20,1,0;70423794,40002,0,0,0,0,0,26",
"70595331,821,6,2100,800,10,20,0;70630741,21,4,1600,1700,1,1,66;70676581,21,5,2300,1700,1,20,0;70781052,11,6,2500,1200,8,20,45;70791313,21,4,0,2000,2,10,0;70797118,21,4,1900,800,1000,10,0;70821187,21,4,1800,1500,10,20,0;70832512,21,4,1800,1200,1,1,0;70861343,20004,0,0,0,0,0,61;70865988,4,0,0,0,0,0,0;70903634,11,1,200,300,2,20,40;70924884,11,3,950,700,800,1,0;70948327,21,4,1600,1800,20,1,0;70969517,21,7,2200,2000,8000,20,1b;71044499,2,0,0,0,0,0,0;71060915,100004,0,0,0,0,0,0",
"71068263,11,3,1200,900,1,1,0;71106375,21,4,1700,700,10000,4,22;71107816,21,4,1800,1000,8,20,0;71181155,21,4,1300,1300,8000,10,1b;71200730,21,8,2800,3000,10,20,0;71218746,21,4,1600,1600,20,1,16;71233859,2,0,0,0,0,0,55;71249758,4,0,0,0,0,0,0;71272951,4,0,0,0,0,0,0;71280811,11,4,1300,1500,10,20,0;71283180,200021,4,1100,1000,200,8,0;71315423,200021,4,400,1600,80000,10,3e;71341529,21,3,1400,400,8,20,b;71353388,21,1,300,600,800,8,0;71395725,21,3,500,500,8000,1,0;71407486,11,4,1300,1000,80,4,0",
"71411377,21,4,1700,1200,1,1,0;71413901,21,4,1600,1000,2,20,6e;71417170,4,0,0,0,0,0,0;71438011,21,8,2700,2200,20,20,1;71453557,40002,0,0,0,0,0,0;71466592,21,3,900,900,40,2,0;71490127,2,0,0,0,0,0,0;71519605,21,3,1400,800,80000,2,0;71544954,2000021,7,-2,-2,100,1,0;71564150,21,7,2700,500,8,20,6d;71564252,21,4,1900,800,1000,10,0;71587526,4,0,0,0,0,0,0;71625222,21,2,500,400,2,10,98;71645242,80002,0,0,0,0,0,0;71652522,4,0,0,0,0,0,0;71717923,21,4,1000,900,100,1,0",
"71746462,11,4,1100,1300,40,2,0;71759912,21,2,1200,100,4000,2,1d6;71786742,21,3,500,1000,20,1,1072;71799173,21,8,2500,1200,1,10,52;71829750,21,4,1400,2000,80000,2,0;71870152,21,2,-2,-2,2,4,31;71930383,21,4,1200,1200,20,1,16;71934924,20004,0,0,0,0,0,0;71950093,11,3,900,1200,20,1,0;71971554,1021,4,1600,800,20,10,1017;71983925,20004,0,0,0,0,0,0;72022087,4,0,0,0,0,0,0;72053645,200021,4,950,1500,40,2,0;72056560,821,4,1600,1400,1000,1,1047;72076281,11,1,300,350,20,8,0;72144675,21,6,2400,2000,200,8,0",
"72150572,4,0,0,0,0,0,0;72192100,21,3,1100,1800,8,10,45;72204747,2,0,0,0,0,0,0;72237166,21,2,200,100,1,1,110;72258771,21,8,3000,2100,8,4,1d;72269672,11,4,1200,1000,100,1,0;72278479,4,0,0,0,0,0,0;72287557,4,0,0,0,0,0,0;72299832,11,6,1750,1900,20,1,0;72302403,2,0,0,0,0,0,0;72328962,21,6,2200,2100,8,10,35;72345736,20002,0,0,0,0,0,103d;72355441,2,0,0,0,0,0,73;72403299,21,3,1200,800,40000,2,3a;72405967,2,0,0,0,0,0,0;72426662,a1,8,2400,2000,8,20,0",
"72439556,200021,2,200,1000,100000,8,10;72443568,2000021,8,3500,1000,2,10,4100e8;72446038,82,0,0,0,0,0,0;72520073,21,3,600,1400,8,20,0;72549351,2,0,0,0,0,0,0;72575145,40002,0,0,0,0,0,0;72630549,21,6,2400,1900,2,10,cf;72631243,21,4,1700,1200,1,10,0;72634965,21,8,2500,1600,4,10,0;72657739,21,4,1600,1700,8,20,0;72677437,21,8,0,0,80000,20,0;72709014,40002,0,0,0,0,0,0;72714392,1021,1,800,0,200,20,33;72767833,2,0,0,0,0,0,0;72842870,11,4,1200,1400,200,8,0;72845813,21,4,1700,1200,20,20,1",
"72881007,2,0,0,0,0,0,34;72885174,4,0,0,0,0,0,0;72892473,2,0,0,0,0,0,0;72903645,21,6,2400,1200,2000,10,0;72929454,11,6,1900,1700,40,2,0;72992744,21,1,0,0,2,20,0;73001017,2000021,4,1700,700,4,8,0;73018302,21,4,1700,1000,8000,10,0;73026394,100004,0,0,0,0,0,46;73040500,21,4,1500,200,8,10,35;73048641,10002,0,0,0,0,0,0;73051941,11,5,1300,1600,100,1,0;73061465,21,4,1200,2000,2,2,2f;73079365,4,0,0,0,0,0,0;73081602,11,5,1200,2000,200,8,0;73125233,21,6,2400,1000,200,8,0",
"73134081,2,0,0,0,0,0,0;73146473,21,2,400,400,1,20,0;73148972,2,0,0,0,0,0,0;73178098,10002,0,0,0,0,0,0;73206827,80002,0,0,0,0,0,0;73216412,11,4,1400,1500,80000,1,3e;73219648,21,2,1200,200,8,1,45;73262676,10002,0,0,0,0,0,0;73318863,200021,3,500,1500,2,10,bf;73333463,21,8,2700,2000,20,1,16;73356503,21,4,1000,1000,200,8,0;73398797,a1,4,1900,1200,2000,10,0;73414375,200021,2,200,200,20,20,0;73431236,200021,2,500,500,8000,4,0;73481154,11,4,1500,1000,100,1,0;73507661,4,0,0,0,0,0,0",
"73544866,21,4,800,400,8,20,52;73551138,221,4,1600,800,2,2,3a;73567374,10002,0,0,0,0,0,0;73574678,21,3,800,1500,1,1,4;73578229,20004,0,0,0,0,0,0;73625877,21,2,500,100,100000,1,0;73628505,2,0,0,0,0,0,0;73648243,21,4,1000,2000,100,1,0;73665146,21,4,1000,1000,2,10,4100e8;73680966,2,0,0,0,0,0,0;73698349,21,4,2200,0,8,20,0;73729209,4,0,0,0,0,0,0;73752131,21,4,1900,1700,2,20,98;73778008,21,5,0,0,20000,2,0;73783043,21,4,1500,1900,20,8,1002;73837870,1021,1,300,400,2,10,0",
"73853830,821,4,1900,1200,2,10,12a;73872164,4,0,0,0,0,0,0;73879377,2000021,7,2800,1000,2000,8,1110041;73891874,21,6,2200,1400,2000,20,0;73899015,21,3,1200,600,80000,1,50;73911410,11,5,1450,1500,20,20,0;73915051,10002,0,0,0,0,0,0;74029853,2,0,0,0,0,0,60;74064212,1021,4,1500,1500,1000,10,30;74093656,1011,3,1600,200,1,1,66;74094021,21,3,1600,1000,1,4,103d;74095602,4,0,0,0,0,0,0;74115234,40002,0,0,0,0,0,0;74117290,2,0,0,0,0,0,6;74130411,21,4,1700,1200,20,10,0;74131780,21,4,1000,1000,1,1,0",
"74137509,10002,0,0,0,0,0,0;74153887,21,4,1000,1800,1,20,1a;74270067,4,0,0,0,0,0,0;74277583,11,4,1300,1000,20,20,0;74329404,20002,0,0,0,0,0,0;74364659,200021,3,500,1500,2,2,bf;74367458,21,3,1300,1200,4,8,52;74388798,21,5,2300,1000,1,10,4100e7;74402414,20002,0,0,0,0,0,0;74439492,10002,0,0,0,0,0,24;74440055,21,4,1900,400,400,1,0;74458486,4,0,0,0,0,0,0;74509280,1021,2,0,0,20,20,23;74519184,10002,0,0,0,0,0,0;74530899,21,10,0,0,4,4,4a;74576482,21,4,1900,1200,40000,2,1d",
"74591968,21,4,1900,1600,1,1,41;74637266,11,5,1600,1400,40,2,0;74657662,40002,0,0,0,0,0,30;74677422,11,7,2400,2000,2000,20,3b;74694807,40002,0,0,0,0,0,46;74701381,20004,0,0,0,0,0,0;74713516,200021,1,100,1000,8,20,41;74717840,2,0,0,0,0,0,0;74730899,21,6,2100,0,1000,10,28;74741494,2,0,0,0,0,0,0;74823665,2000021,4,1100,1900,80,4,0;74825788,2,0,0,0,0,0,0;74841885,21,6,2200,1600,4,1,0;74845897,2,0,0,0,0,0,0;74848038,2,0,0,0,0,0,0;74923978,20004,0,0,0,0,0,0",
"74952447,21,1,0,1800,40,2,0;74968065,21,4,1500,1100,4,10,0;74976215,21,4,1800,1200,800,8,0;74983881,21,2,0,0,400,1,0;75014062,2,0,0,0,0,0,0;75041269,80002,0,0,0,0,0,0;75043725,21,4,1600,600,8,20,0;75064463,21,4,1900,1200,200,8,64;75081613,2000021,4,1900,400,800,1,3e;75105429,4,0,0,0,0,0,17;75109441,21,3,800,1400,80000,1,0;75116619,21,4,1700,700,1,10,103d;75141056,2,0,0,0,0,0,0;75162696,21,4,1800,1500,4,10,0;75198893,21,1,-2,-2,20,10,0;75209824,21,4,800,1400,100,1,52",
"75252099,21,4,1800,1500,400,8,0;75285069,21,9,2800,2900,4,10,0;75292259,21,7,2500,2300,800,1,0;75347539,2000021,8,3500,3850,100,1,e9;75356564,11,2,600,700,2000,8,0;75372290,21,6,1550,2500,1,20,0;75375465,21,4,1300,1800,4000,20,0;75376965,11,3,1200,900,20000,2,0;75390004,11,6,1800,2000,10000,1,0;75392615,4,0,0,0,0,0,0;75417459,2,0,0,0,0,0,0;75434695,21,4,1000,2000,1,1,3008;75487237,21,4,100,1800,1,1,0;75498415,21,5,2000,900,200,20,33;75499502,11,4,1200,1000,4000,1,0;75500286,2,0,0,0,0,0,0",
"75524092,40002,0,0,0,0,0,0;75525309,4,0,0,0,0,0,0;75559356,11,4,1400,1200,20,20,0;75560629,40002,0,0,0,0,0,0;75582395,11,4,1500,1100,200,8,0;75622824,10002,0,0,0,0,0,0;75646173,11,3,800,900,4000,1,0;75646520,4,0,0,0,0,0,0;75652080,10002,0,0,0,0,0,0;75673220,21,2,300,100,400,1,0;75675029,21,5,2000,0,8,20,0;75732622,2000021,8,3000,300,8,20,0;75733063,21,4,1200,1000,20,8,6013;75745607,221,8,2800,2900,80,4,0;75775867,21,4,1200,800,20,8,26;75782277,80002,0,0,0,0,0,64",
"75830094,21,4,1600,1000,2000,4,119d0041;75850803,11,5,1200,1700,2,10,0;75886890,1021,1,400,400,20,10,30;75889523,11,2,400,600,4000,1,45;75917088,2000021,4,2000,0,2,10,0;75937826,21,6,2400,1100,20,4,15;75946257,200021,2,500,500,2,20,0;75953262,11,4,1700,1600,1,1,0;75967082,2,0,0,0,0,0,0;76039636,2000021,8,2800,2600,800,1,0;76052811,21,5,2000,1400,8,20,0;76075810,21,4,900,2000,1,1,0;76103675,2,0,0,0,0,0,0;76137276,4,0,0,0,0,0,0;76137614,21,5,2000,2300,2,10,0;76184692,11,4,1200,1000,8000,1,0",
"76203291,21,4,1700,1000,20000,10,0;76211194,11,2,800,400,8,20,0;76214441,21,2,800,400,100000,8,0;76218643,21,1,200,100,8,20,147;76232340,11,8,2750,2500,8000,1,1ae;76297408,20004,0,0,0,0,0,0;76305638,2000021,4,1700,1000,100,1,0;76321376,21,3,1000,1900,100,1,0;76348260,21,2,600,0,4,20,3042;76384284,4,0,0,0,0,0,1019;76407432,100004,0,0,0,0,0,199;76442616,2,0,0,0,0,0,8;76446915,11,4,1350,1000,20,20,0;76459806,21,4,1900,1400,80,4,32;76512652,11,4,1100,1200,80000,2,0;76515293,20004,0,0,0,0,0,0",
"76520646,821,4,1500,1200,8,20,0;76532077,20004,0,0,0,0,0,0;76539047,20002,0,0,0,0,0,0;76573247,21,2,800,500,80000,1,c;76614003,1021,2,1000,1300,8,20,0;76634149,11,5,1800,1500,40000,2,177;76641981,4,0,0,0,0,0,0;76650663,21,4,1600,1200,20,20,1;76683171,21,1,100,100,80000,10,3e;76704943,11,2,900,300,2000,8,0;76714458,10002,0,0,0,0,0,0;76721030,20004,0,0,0,0,0,0;76754619,10002,0,0,0,0,0,0;76763417,21,4,800,1800,1,1,93;76775123,21,3,1100,900,20,1,0;76792184,82,0,0,0,0,0,cf",
"76806714,82,0,0,0,0,0,0;76812113,11,4,1300,1400,200,8,64;76848240,4,0,0,0,0,0,0;76862289,221,7,2600,3100,2000,4,0;76865611,1021,1,200,200,20,10,26;76895648,20002,0,0,0,0,0,0;76908448,11,7,2450,1950,100,1,1047;76909279,21,4,1700,1000,8000,1,0;76922029,21,4,1400,1500,1,20,0;76925842,21,5,1900,1400,4,20,10a;76986005,21,3,300,800,20,10,93;77007920,40002,0,0,0,0,0,0;77027445,40002,0,0,0,0,0,0;77036039,21,4,1800,300,1,1,0;77044671,21,4,1200,1400,10,1,0;77060848,1021,5,1400,1600,2,20,a042",
"77084837,221,3,700,500,4000,1,0;77087109,1021,3,1200,600,8,1,57;77121851,21,6,2300,1000,8000,4,0;77135531,21,4,1700,1300,2000,1,0;77153811,21,4,1700,1000,8,20,6d;77207191,21,5,1400,1800,8,20,0;77229910,100004,0,0,0,0,0,26;77252217,21,4,2400,0,800,1,0;77330185,21,4,1400,400,4000,1,100d;77336644,2000021,10,3500,2500,2000,20,1045104f;77372241,21,4,1700,200,2000,4,2c;77379481,21,3,1000,1000,1,10,0;77414722,100004,0,0,0,0,0,0;77454922,82,0,0,0,0,0,0;77456781,11,4,1200,1400,40,2,0;77491079,200021,4,1400,700,80000,2,0",
"77527210,2000021,6,2000,1800,4,10,0;77538567,100004,0,0,0,0,0,0;77561728,4,0,0,0,0,0,0;77565204,20002,0,0,0,0,0,46;77568553,11,3,900,700,800,1,0;77581312,11,2,500,700,1,20,0;77584012,80002,0,0,0,0,0,0;77585513,21,6,2400,1500,20,20,bc;77600660,21,6,2400,1000,100000,10,0;77603950,11,2,700,600,2,20,0;77608643,21,3,800,800,1,20,c008;77622396,4,0,0,0,0,0,0;77625948,21,4,800,800,20,20,4093;77642288,21,4,400,300,80000,8,1019;77700347,21,2,0,800,8,20,0;77754944,4,0,0,0,0,0,0",
"77778835,20004,0,0,0,0,0,0;77827521,11,4,1300,900,8,20,0;77847678,4,0,0,0,0,0,20;77859858,20004,0,0,0,0,0,0;77864539,4,0,0,0,0,0,13;77876207,2,0,0,0,0,0,0;77910045,20004,0,0,0,0,0,0;77936940,21,4,1300,1200,10,20,0;77972406,4,0,0,0,0,0,0;77998771,11,5,1850,1600,200,8,0;78004197,21,5,2300,1400,8,20,6;78009994,21,4,1500,1800,2000,4,0;78053598,2,0,0,0,0,0,0;78060096,11,5,2400,1000,20000,2,0;78082039,80002,0,0,0,0,0,0;78121572,21,4,1200,1800,2,8,0",
"78193831,21,7,2600,2300,1,1,d7;78211862,4,0,0,0,0,0,0;78243409,21,4,1000,1200,80,4,0;78266168,21,5,1700,2000,10,1,0;78275321,1021,3,700,1300,800,1,0;78349103,421,2,500,400,20,1,36;78371393,21,10,0,0,8,20,1a5;78387742,2,0,0,0,0,0,0;78402798,11,4,1150,1300,40,2,0;78422252,1021,3,1300,1000,1,1,100d;78423643,11,4,1200,1400,8,20,0;78552773,1021,1,300,100,8,1,0;78556320,11,3,900,700,1,20,0;78564023,21,3,400,1600,200,20,33;78577570,82,0,0,0,0,0,0;78586116,4,0,0,0,0,0,0",
"78613627,21,4,1500,1700,4000,20,0;78636495,200021,4,1900,400,8,8,0;78637313,20004,0,0,0,0,0,0;78651105,21,8,3000,1200,8000,1,13e;78658564,21,4,2300,0,1,1,ac;78697395,20002,0,0,0,0,0,0;78700060,21,4,1900,1800,8,20,0;78780140,11,5,1500,1800,400,1,0;78783370,100004,0,0,0,0,0,0;78792195,21,3,1600,1000,1,4,103d;78794994,40002,0,0,0,0,0,0;78845026,2,0,0,0,0,0,0;78861134,11,4,1700,1100,80,4,0;78864369,10002,0,0,0,0,0,0;78868119,1021,2,200,400,40000,2,0;78868776,21,4,1800,400,8000,4,1019",
"78922939,21,4,1500,1000,1,1,43;78984772,11,6,2200,1700,80,4,0;78986941,10002,0,0,0,0,0,0;79068663,40002,0,0,0,0,0,43;79080761,2000021,5,1000,2300,100,1,0;79106360,200021,3,800,700,100,1,cf;79109599,21,3,500,1100,40,2,0;79126789,21,3,1400,800,8,20,6;79161790,4,0,0,0,0,0,0;79178930,4,0,0,0,0,0,11;79182538,11,4,1900,1400,4000,20,0;79205581,20004,0,0,0,0,0,0;79323590,20002,0,0,0,0,0,0;79333300,4,0,0,0,0,0,914c;79335209,11,2,0,1000,4000,10,f;79337169,21,3,400,1600,1,1,66",
"79407975,2000021,10,4000,0,2000,20,2034;79409334,21,4,1200,2000,10000,1,0;79418153,21,4,1600,1400,8,20,45;79444933,21,4,1500,1200,80,4,0;79473793,21,8,3000,2500,2000,2,0;79491903,21,1,0,0,80000,20,3c;79544790,4,0,0,0,0,0,0;79569173,20004,0,0,0,0,0,0;79575620,21,3,400,1500,2,1,0;79580323,21,5,2200,1600,10000,1,1019;79629370,11,4,1500,1300,2,10,0;79649195,100004,0,0,0,0,0,0;79703905,21,4,1300,0,4,2,18;79707116,20002,0,0,0,0,0,0;79718768,20002,0,0,0,0,0,0;79759861,2,0,0,0,0,0,0",
"79766336,4,0,0,0,0,0,0;79796561,21,1,0,0,20,1,17;79798060,21,10,2800,1800,80000,20,1021;79814787,1021,1,300,250,2000,10,0;79816536,2,0,0,0,0,0,0;79852326,20004,4,1800,500,10,20,0;79853073,21,3,1350,1800,20,1,e5;79856792,2000021,10,4000,0,2000,10,2034;79870141,21,4,1400,1200,10000,1,0;79875176,400021,4,1400,1300,20,20,62;79979666,21,4,800,1200,1,2,3008;80033124,2,0,0,0,0,0,4093;80036543,4,0,0,0,0,0,0;80045583,21,2,500,500,20,1,7;80075749,10002,0,0,0,0,0,0;80102359,21,4,1500,800,100000,1,0",
"80141480,11,5,1600,1400,800,1,0;80161395,10002,0,0,0,0,0,0;80163754,4,0,0,0,0,0,0;80168720,2,0,0,0,0,0,0;80186010,21,4,1800,1100,10000,1,0;80193355,4,0,0,0,0,0,0;80204957,2,0,0,0,0,0,11;80233946,21,3,1100,1100,40,2,0;80234301,11,3,800,1000,100,10,0;80244114,21,1,0,0,2,10,a3;80280737,4,0,0,0,0,0,0;80304126,21,4,1600,1800,2,10,0;80344569,21,3,900,300,100,1,1f;80367387,21,4,2000,200,1,1,1d;80368942,2,0,0,0,0,0,0;80402389,20002,0,0,0,0,0,0",
"80441106,21,4,1200,1600,4,1,0;80457744,21,1,300,200,1,4,66;80513550,2000021,6,1900,2600,2000,20,0;80538728,21,4,1800,1200,1,10,58;80549379,1021,2,1200,800,2000,8,29;80551130,20004,0,0,0,0,0,0;80555116,21,4,1600,400,400,1,52002a;80600490,11,2,800,600,1,20,0;80604091,20004,0,0,0,0,0,0;80637190,21,4,1500,1000,800,1,0;80651316,21,4,1900,1400,10000,4,604e;80678380,100004,0,0,0,0,0,0;80723580,4,0,0,0,0,0,4c;80727721,1021,1,200,200,10000,4,22;80741828,21,2,550,500,2,20,0;80744121,21,4,1000,1000,1,20,c008",
"80769747,21,3,800,1200,80000,1,25;80770678,11,4,800,2000,4,10,0;80811661,82,0,0,0,0,0,197;80813021,11,3,1200,600,4000,1,0;80825553,11,1,200,600,4,2,18;80863132,4,0,0,0,0,0,0;80885324,21,4,1600,1200,1,8,0;80887952,21,6,-2,-2,80,10,0;80908502,21,4,2100,800,1,10,3008;80921533,80002,0,0,0,0,0,0;80925836,21,3,1700,800,8,8,1d;80955168,4,0,0,0,0,0,0;80987696,4,0,0,0,0,0,0;81020140,21,3,1200,600,80,4,32;81057959,11,4,1300,1100,1,1,0;81059524,21,6,2200,1700,2000,1,0",
"81066751,100004,0,0,0,0,0,0;81128478,4,0,0,0,0,0,0;81167171,4,0,0,0,0,0,0;81172176,4,0,0,0,0,0,0;81179446,11,1,250,300,800,1,0;81191584,2,0,0,0,0,0,0;81210420,4,0,0,0,0,0,0;81218874,4,0,0,0,0,0,65;81254059,21,8,2700,1100,80000,10,3e;81275309,21,6,2100,2300,1,2,2f;81278754,21,2,500,200,40,2,12;81306586,21,4,900,1800,40,2,5a;81325903,2,0,0,0,0,0,4;81332143,2,0,0,0,0,0,0;81336148,1021,3,1200,0,1,1,0;81380218,80002,0,0,0,0,0,0",
"81383947,21,2,1200,0,2,10,6e;81385346,2,0,0,0,0,0,0;81386177,11,5,1650,1700,20000,2,0;81426505,2,0,0,0,0,0,203d;81434470,2000021,5,300,2100,20000,2,0;81439173,2,0,0,0,0,0,0;81443745,20004,0,0,0,0,0,0;81480460,21,7,2600,2200,20,20,0;81489939,20004,0,0,0,0,0,0;81492226,11,1,400,200,100,1,0;81510157,2,0,0,0,0,0,0;81524977,20002,0,0,0,0,0,0;81563416,11,4,1600,1100,40,2,0;81601517,100004,0,0,0,0,0,199;81618817,11,4,1300,1000,8,20,0;81661951,21,4,1700,1200,200,8,29",
"81665333,4,0,0,0,0,0,0;81674782,20002,0,0,0,0,0,0;81686058,11,5,1600,1500,2,10,0;81755371,21,4,1500,0,8,20,0;81756897,82,0,0,0,0,0,0;81759748,21,1,0,0,800,20,0;81777047,80002,0,0,0,0,0,0;81791932,4,0,0,0,0,0,0;81820689,2,0,0,0,0,0,0;81843628,200021,2,750,600,800,1,3e;81863068,200021,2,650,500,8,20,0;81866673,21,6,2100,1000,1,20,c008;81873903,200021,3,700,1900,80000,4,304e;81896370,21,6,2300,1400,200,8,0;81896771,21,4,1000,800,1000,10,e;81913510,2,0,0,0,0,0,0",
"81919143,21,7,2400,1500,800,20,0;81933259,82,0,0,0,0,0,0;81962318,21,1,500,300,200,8,29;81977953,2000021,6,2300,2000,8,8,0;81985784,200021,4,1600,1800,80000,20,0;82003859,20002,0,0,0,0,0,0;82005435,21,3,1100,200,1,8,2b;82012319,21,5,2300,1400,100,1,24;82035781,21,6,1700,1900,4000,4,0;82065276,11,3,1250,700,1,1,0;82085619,11,4,1300,1100,4,10,0;82099401,200021,1,100,100,2,2,0;82108372,21,4,1500,1800,4,1,0;82112775,21,5,1700,1500,2,10,0;82116191,21,4,1850,700,400,1,0;82199284,21,4,2000,1200,200,8,37",
"82213171,21,4,1200,800,8,20,0;82260502,21,6,2400,1200,100,1,5c;82324105,4,0,0,0,0,0,0;82324312,21,4,1700,0,1,8,ac;82340056,4,0,0,0,0,0,0;82361206,40002,0,0,0,0,0,0;82377606,21,2,600,200,20,20,1;82382815,100004,0,0,0,0,0,0;82422049,4,0,0,0,0,0,10;82432018,40002,0,0,0,0,0,0;82452993,20004,0,0,0,0,0,0;82458280,21,3,0,2000,100,20,0;82482194,21,5,2000,1800,800,1,1ae;82498947,1021,3,200,1600,40,2,2f;82529174,4,0,0,0,0,0,0;82542267,2,0,0,0,0,0,0",
"82556058,21,8,2800,2000,20,20,0;82633308,4,0,0,0,0,0,0;82639107,2,0,0,0,0,0,0;82642348,21,4,1000,1700,8,20,0;82670878,21,4,0,0,8,20,0;82693042,21,5,1600,0,20,20,cf;82693917,21,3,-2,-2,2,8,31;82705573,20004,0,0,0,0,0,0;82732705,20004,0,0,0,0,0,0;82742611,11,2,700,600,80000,1,0;82760689,2,0,0,0,0,0,0;82818645,11,5,1650,1900,2,1,0;82828051,2,0,0,0,0,0,0;82841979,2000221,6,2200,1200,1,20,0;82878489,40002,0,0,0,0,0,0;82888408,1021,2,1000,400,4000,10,35",
"82971335,21,6,-2,-2,2,1,31;82994509,21,2,400,500,400,8,0;82999629,80002,0,0,0,0,0,0;83011277,21,4,1400,1100,400,20,0;83027236,20004,0,0,0,0,0,0;83039729,21,5,2100,800,1,1,103d;83104731,21,8,3000,3000,20,1,7;83133491,4,0,0,0,0,0,0;83135907,1021,3,0,500,8000,1,ac0024;83225447,40002,0,0,0,0,0,0;83228073,21,5,2000,1800,4000,1,0;83235263,21,4,-2,0,10000,1,0;83239739,21,3,1600,200,20000,2,0;83241722,4,0,0,0,0,0,0;83258273,20004,0,0,0,0,0,0;83266092,20004,0,0,0,0,0,0",
"83269557,821,4,1800,1050,4,20,0;83370323,1021,2,600,600,1,20,0;83392426,21,2,200,200,20,1,0;83446909,21,5,1800,1200,1000,10,28;83464209,11,3,800,1000,4000,1,0;83467607,4,0,0,0,0,0,0;83500096,21,2,500,1200,20,20,2;83544697,2,0,0,0,0,0,10;83546647,4,0,0,0,0,0,0;83584898,40002,0,0,0,0,0,0;83602069,1021,3,500,1200,1,1,0;83604828,21,1,0,0,8,2,18;83675475,4,0,0,0,0,0,0;83678433,11,2,800,600,8,20,0;83682725,2,0,0,0,0,0,0;83725008,21,4,300,2100,2,10,38",
"83746708,40002,0,0,0,0,0,6e;83764718,2,0,0,0,0,0,0;83764996,11,4,1500,1600,2,20,6e;83778600,4,0,0,0,0,0,0;83812099,21,4,1500,800,20,10,0;83831356,10002,0,0,0,0,0,11;83887306,4,0,0,0,0,0,0;83903521,21,3,400,600,10,1,0;83957459,21,4,1800,600,8000,4,0;83965310,2000021,8,1900,600,1,20,c008;83968380,4,0,0,0,0,0,0;83982270,21,3,0,1000,8,2,18;83986578,21,4,1700,1000,4000,1,0;83991690,1021,1,200,300,4,10,0;83994646,200021,3,800,1200,800,8,0;84055227,21,4,1700,0,2,20,0",
"84080938,21,4,850,2000,4,10,0;84103702,11,3,650,900,40,2,0;84133008,21,1,250,350,8,20,0;84136000,4,0,0,0,0,0,0;84173492,21,4,2300,0,8000,1,0;84177693,21,4,1000,2000,4,10,0;84206435,2,0,0,0,0,0,2f;84257639,2,0,0,0,0,0,0;84285623,11,2,500,500,100,1,0;84290642,21,4,1500,600,8,20,0;84313685,421,4,800,600,20,10,30;84327329,11,4,800,2000,1,1,3008;84361420,4,0,0,0,0,0,0;84385264,a1,6,2400,1800,8000,1,0;84389640,20004,0,0,0,0,0,0;84397023,4,0,0,0,0,0,0",
"84428023,40002,0,0,0,0,0,e;84430950,21,4,500,800,1,20,0;84451804,21,5,1900,0,40,2,12;84478195,21,4,1000,1000,8,20,0;84488827,21,8,2800,0,8,20,100a;84491298,4,0,0,0,0,0,0;84550200,200021,2,350,650,20,8,0;84569017,21,4,1700,1100,40000,8,0;84592800,21,4,1000,1000,20,10,26;84613836,20004,0,0,0,0,0,0;84620194,11,4,1700,1000,800,8,0;84636823,21,5,1800,1600,20,8,0;84653834,10002,0,0,0,0,0,0;84686841,11,3,1000,900,8,20,0;84696266,11,3,1700,700,200,8,0;84740193,40002,0,0,0,0,0,0",
"84747429,21,3,1400,300,40000,8,0;84749824,100004,0,0,0,0,0,0;84794011,11,3,1050,1000,8000,1,0;84808313,2,0,0,0,0,0,10e;84814897,421,5,2000,1500,2000,20,0;84824601,21,3,1300,1100,400,2,0;84834865,21,4,1400,900,800,8,0;84847656,21,4,1700,700,100000,1,0;84905691,21,4,1800,100,800,1,2a;84914462,21,4,2000,1200,2000,20,0;84916669,11,4,1200,1400,2,1,0;84926738,200021,4,1500,1300,1000,10,0;84932271,200021,3,1200,0,80000,10,3e;84962466,20004,0,0,0,0,0,0;84968490,4,0,0,0,0,0,0;84970821,20004,0,0,0,0,0,0",
"84990171,11,4,1400,1300,400,1,0;85028288,21,9,3000,2800,10000,4,22;85060248,21,3,0,2200,100000,10,0;85066822,2000021,8,2800,2600,40000,2,0;85080048,4,0,0,0,0,0,0;85087012,21,3,400,400,20,1,0;85101228,20004,0,0,0,0,0,26;85138716,21,4,300,100,4000,1,0;85166216,21,3,1500,0,100,1,0;85215458,21,3,1400,1000,200,20,33;85255550,21,1,250,250,1,1,0;85306040,21,4,2200,1500,8,1,ac;85309439,11,3,1000,1000,4,10,0;85313220,21,4,1000,300,8,1,41;85326399,11,5,1600,1300,40000,2,0;85352446,4,0,0,0,0,0,0",
"85359414,421,4,1500,1000,40,2,0;85399281,21,4,1800,1000,4,10,0;85431040,21,1,100,300,400,20,0;85448931,11,4,1300,1000,40,2,0;85475641,1021,1,0,0,8,20,b;85489096,200021,4,1600,1600,2,8,0;85505315,21,5,2200,0,8,20,100a;85519211,4,0,0,0,0,0,0;85520851,21,8,3300,1400,10000,10,0;85541675,20002,0,0,0,0,0,11;85562745,20002,0,0,0,0,0,0;85605684,2000021,8,3500,0,10,20,0;85639257,11,4,1200,2000,2,2,0;85668449,80002,0,0,0,0,0,0;85682655,21,4,1700,1000,100000,8,58;85705804,11,3,800,800,200,8,0",
"85718645,21,6,2400,1000,2,20,0;85742772,20004,0,0,0,0,0,0;85754829,21,4,1500,300,80000,10,3e;85771019,21,8,3000,2500,4,20,ef;85775486,2,0,0,0,0,0,0;85802526,21,4,1500,800,20000,2,0;85839825,2,0,0,0,0,0,73;85852291,2,0,0,0,0,0,0;85854214,100004,0,0,0,0,0,0;85876417,21,4,1700,0,20,20,1;85936485,11,3,1000,400,1000,8,0;86016245,20002,0,0,0,0,0,0;86088138,11,5,1550,1650,4,10,0;86100785,21,1,250,200,40,2,0;86170989,21,4,1200,800,20,10,0;86174055,21,4,1200,1000,200,8,0",
"86188410,21,4,1500,1600,1,1,3008;86197239,21,1,0,0,8,20,b;86198326,40002,0,0,0,0,0,0;86209650,21,3,1300,1700,8,4,0;86223870,4,0,0,0,0,0,0;86229493,21,7,2000,1500,80000,20,0;86281779,11,6,1800,2000,20,4,51;86318356,80002,0,0,0,0,0,0;86321248,21,6,2300,1300,20,1,7;86325596,11,4,1550,800,8,20,0;86327225,a1,8,3300,3000,4,10,0;86361354,21,4,1700,1000,1000,2,0;86421986,11,3,600,1500,400,1,0;86442081,21,7,2000,1500,80000,2,75;86445415,21,4,1300,1500,20,1,51;86474024,100004,0,0,0,0,0,0",
"86489182,21,8,2900,2000,200,8,12d;86498013,11,1,100,2000,8,20,0;86569121,11,4,1500,1200,8,20,0;86652646,11,4,1350,2000,4000,1,0;86690572,100004,0,0,0,0,0,0;86742443,4,0,0,0,0,0,0;86780027,20002,0,0,0,0,0,0;86801871,200021,2,600,300,80000,1,0;86804246,2000021,4,0,3000,8,20,0;86821010,4,0,0,0,0,0,0;86840720,21,3,1400,1700,8,10,35;86871614,4,0,0,0,0,0,0;86915847,21,4,1600,1200,800,8,0;86952477,21,3,400,1900,1,10,0;86988864,21,3,500,1500,4000,1,0;86997073,80002,0,0,0,0,0,0",
"87010442,21,4,1000,1500,1,1,0;87043568,4,0,0,0,0,0,0;87046457,20004,0,0,0,0,0,0;87102774,21,1,0,0,800,10,0;87106146,4,0,0,0,0,0,0;87148330,21,5,2400,1800,4,10,0;87210505,2,0,0,0,0,0,0;87257460,21,3,500,500,2,20,410003;87292536,21,1,200,1000,8000,1,100d;87303357,11,4,1600,1800,4,10,0;87313164,100004,0,0,0,0,0,0;87319876,1021,3,0,800,4,10,52;87322377,11,7,2200,2500,20,4,0;87340664,21,1,100,200,800,10,0;87350908,21,1,100,100,8,1,0;87390067,21,1,100,800,200,20,33",
"87430998,80002,0,0,0,0,0,0;87473172,21,4,1000,800,200,4,0;87483942,21,6,2300,2200,1,1,2b;87511987,11,5,1800,1700,20,20,0;87514539,21,3,1000,1000,800,20,0;87523462,21,4,1700,1200,200,8,0;87526784,21,3,0,2000,8,20,0;87557188,200021,4,1500,1200,2,10,98;87564352,11,4,1500,800,2000,20,0;87614611,2,0,0,0,0,0,0;87621407,200021,4,1400,1000,20,20,0;87622767,21,5,2200,1700,100000,1,0;87624166,80002,0,0,0,0,0,0;87649699,21,3,1200,2000,400,1,2a;87685879,21,2,100,1600,4000,1,1d6;87756343,2000021,2,500,400,800,1,0",
"87774234,21,1,200,300,4,10,0;87796900,11,4,1400,1200,2000,8,0;87798440,421,3,800,800,1,1,0;87836938,21,4,1400,1000,4,10,30;87880531,2,0,0,0,0,0,0;87902575,80002,0,0,0,0,0,0;87978805,21,1,-2,-2,800,1,0;87997872,2000021,10,3500,3000,4000,10,5c;88032368,21,3,1000,500,20,4,0;88069166,20004,0,0,0,0,0,0;88071625,21,10,0,0,80000,2,0;88089103,2,0,0,0,0,0,0;88132637,21,4,1500,1000,8,20,0;88190453,21,4,1000,600,1,8,0;88190790,40002,0,0,0,0,0,0;88205593,21,4,1000,500,1000,10,e",
"88236094,21,3,500,500,8,20,0;88240808,21,4,1800,700,2,20,0;88264978,21,10,2800,2400,2000,20,3b;88279736,20004,0,0,0,0,0,ac;88283496,21,4,800,1900,4000,20,6042;88289295,10002,0,0,0,0,0,17;88301833,20002,0,0,0,0,0,0;88305978,21,4,600,1800,200,20,33;88307361,21,7,2800,2200,20000,2,0;88341502,4,0,0,0,0,0,0;88361177,21,5,2100,1000,200,8,29;88369727,10002,0,0,0,0,0,0;88435542,11,2,800,600,80,4,0;88438982,200021,4,1700,1400,80000,10,3e;88472456,21,4,2100,500,1,20,0;88494899,21,7,2200,1600,2,2,2f",
"88513608,4,0,0,0,0,0,0;88559132,21,5,1200,2000,1,1,66;88619463,2000021,9,3200,2800,2,20,0;88643173,11,3,900,800,800,1,0;88650530,200021,1,300,200,80000,10,3e;88671720,1021,3,100,1100,20,20,0;88696724,21,3,1000,1600,100,1,46;88733579,21,2,1100,200,800,1,0;88753985,21,2,300,200,80,4,0;88789641,4,0,0,0,0,0,0;88819587,11,3,1200,700,2000,8,0;88845345,1021,2,500,300,4000,1,0;88928798,4,0,0,0,0,0,0;88958576,21,5,2100,1000,80,4,39;88975532,21,4,1600,600,8000,20,0;88979991,11,4,1200,1000,800,8,0",
"88989706,21,6,1900,2300,2,20,0;89040386,4,0,0,0,0,0,33;89041555,4,0,0,0,0,0,0;89086566,10002,0,0,0,0,0,0;89091579,11,2,500,700,800,1,0;89111398,221,6,2200,1800,10,1,0;89127526,1021,1,300,800,8,10,57;89181369,2,0,0,0,0,0,0;89194033,21,6,2500,2000,4,1,1c7;89211486,21,3,1500,1000,2,20,2;89222931,21,3,1600,1500,20,1,0;89235196,21,1,100,600,1,10,66;89252153,21,5,1600,1800,1,20,3008;89258225,21,2,700,700,8,20,0;89258906,1021,3,1100,300,200,20,33;89272878,11,4,1000,1200,1,1,0",
"89312388,21,4,1700,1100,1,10,3008;89333528,21,3,1000,1900,100,1,2;89386122,11,6,2300,1200,20,20,1;89405199,20004,0,0,0,0,0,0;89493368,21,5,2000,1400,20,20,63;89494469,11,4,1300,1100,8,20,0;89529919,21,4,1600,1200,1,1,0;89547299,21,4,1300,1400,100000,1,0;89558090,11,3,600,1000,8,20,0;89563150,100004,0,0,0,0,0,0;89567993,21,4,1500,1300,1,1,4;89621922,21,3,500,500,800,4,1f;89628781,20004,0,0,0,0,0,61;89631139,11,8,3000,2500,2000,10,dd;89698120,21,3,1300,1200,1,1,0;89718302,21,4,1200,1200,8000,1,0",
"89731911,21,3,1200,1400,1,20,0;89770167,21,4,1800,600,8000,4,0;89792713,4,0,0,0,0,0,5042;89801755,2,0,0,0,0,0,0;89810518,21,6,2200,800,80000,20,3c;89832901,11,6,2100,1800,2000,1,0;89893715,21,3,300,400,80,4,39;89899996,2,0,0,0,0,0,0;89904598,11,3,1000,850,10000,1,0;89914395,4,0,0,0,0,0,0;89943723,11,7,2500,2000,1,10,93008;89959682,11,2,900,0,10,1,0;89987208,11,3,1100,1000,1,1,0;89997728,2,0,0,0,0,0,62;90011152,80002,0,0,0,0,0,f;90019393,21,4,1800,1200,100,1,1047",
"90020065,200021,2,200,1000,80,4,0;90075978,4,0,0,0,0,0,0;90135989,20002,0,0,0,0,0,18;90147755,200021,4,1500,1000,80,4,0;90219263,2,0,0,0,0,0,0;90239723,40002,0,0,0,0,0,26;90246973,40002,0,0,0,0,0,0;90263923,2,0,0,0,0,0,0;90311614,1021,2,1200,800,40,2,2f;90330453,2,0,0,0,0,0,0;90337190,21,3,1000,1000,20000,2,0;90357090,11,3,1200,800,4000,1,0;90374791,40002,0,0,0,0,0,0;90397998,21,3,1500,1000,1,4,103d;90407382,21,3,1300,300,10,20,0;90434926,20002,0,0,0,0,0,0",
"90440725,20004,4,-2,-2,20,1,93;90464188,21,4,800,2100,100,20,0;90470931,2,0,0,0,0,0,0;90500169,10002,0,0,0,0,0,0;90502999,20002,0,0,0,0,0,0;90508760,1021,3,1600,200,4000,1,100d;90557975,4,0,0,0,0,0,0;90576781,2,0,0,0,0,0,3c;90582719,11,4,1900,1500,8000,1,1019;90592429,40002,0,0,0,0,0,30;90616316,1021,1,100,1600,4000,10,35;90642597,821,4,1600,1200,1,10,0;90654356,21,3,1000,500,10000,8,0;90669991,4,0,0,0,0,0,0;90727556,21,1,200,0,8,20,100a;90740329,4,0,0,0,0,0,0",
"90790253,21,4,1400,1800,1,8,0;90810762,21,3,100,200,80,4,0;90844184,81,7,2550,2150,1,20,0;90846359,20004,0,0,0,0,0,0;90873992,2,0,0,0,0,0,0;90876561,11,5,1900,1000,1,10,0;90908427,11,6,1900,2200,20,1,0;90925163,21,4,1700,1000,4,8,0;90928333,2,0,0,0,0,0,0;90960358,2400021,6,2000,1700,2,20,6230a2;90963488,11,3,800,700,2,20,0;90980792,21,4,1200,1500,8,20,16;91070115,21,4,1600,1000,80000,4,c;91078716,100004,0,0,0,0,0,0;91107093,20002,0,0,0,0,0,0;91123920,21,3,0,0,4,10,44",
"91133740,21,3,0,1900,40,2,0;91148083,2,0,0,0,0,0,0;91152256,11,4,1400,1200,1,1,e4;91188343,1021,2,1000,800,4,10,44;91250514,21,6,400,300,8,20,0;91345518,21,6,2400,0,4,10,44;91351370,20002,0,0,0,0,0,0;91438994,21,4,1700,1000,20,20,2;91449144,21,4,1700,1100,100000,8,10;91468551,20002,0,0,0,0,0,0;91512835,21,7,2200,2400,800,1,0;91554542,21,4,1500,200,80,4,2c;91559748,21,4,300,2000,400,1,0;91580102,40002,0,0,0,0,0,3c;91595718,40002,0,0,0,0,0,0;91596726,21,4,1600,200,1,20,0",
"91597389,4,0,0,0,0,0,0;91607976,21,2,600,1100,20,1,26;91623717,10002,0,0,0,0,0,0;91662792,1021,1,200,400,200,8,10;91663373,21,4,1200,1800,20,4,93;91711547,21,5,2100,1200,8,4,2c;91731841,11,4,1900,0,80,1,1047;91781589,4,0,0,0,0,0,0;91782219,81,8,2550,2500,40,2,0;91798373,21,4,1600,400,1,1,0;91819979,2,0,0,0,0,0,0;91822647,4,0,0,0,0,0,10;91842653,2400021,6,2500,1200,8,20,450062;91862578,21,5,1200,600,100,1,0;91869203,21,4,1400,1000,1,1,4;91939608,11,4,1600,1000,2,10,0",
"91985515,10002,0,0,0,0,0,1d;91989718,4,0,0,0,0,0,0;91996584,11,4,1650,1600,8,20,0;92001300,20002,0,0,0,0,0,7;92035412,20002,0,0,0,0,0,30;92065772,21,4,1300,1800,800,2,2f;92084010,21,4,1500,1600,20000,2,0;92219931,4,0,0,0,0,0,0;92223641,20002,0,0,0,0,0,0;92346415,40002,0,0,0,0,0,0;92373006,21,3,600,300,4000,1,0;92377303,2000021,9,2800,3200,2,20,0;92391084,11,4,1000,1200,4000,1,0;92394653,20004,0,0,0,0,0,0;92408984,20004,0,0,0,0,0,0;92409659,11,2,500,400,20000,2,0",
"92421852,11,3,450,900,20,1,0;92450185,4,0,0,0,0,0,0;92518817,21,4,800,1500,2,4,0;92595545,21,3,900,900,1000,10,0;92595643,4,0,0,0,0,0,0;92667214,11,2,1350,0,10,20,0;92676637,21,1,100,300,20,10,0;92719314,2000021,8,2300,3000,1000,20,0;92720564,21,4,1200,400,20,1,26;92731455,11,3,500,1000,1,1,0;92736188,21,4,500,1500,100,1,0;92755808,21,4,1500,1200,10000,20,0;92773018,20004,0,0,0,0,0,94;92784374,200021,4,1000,1800,2,2,3a;92826944,21,4,1700,800,10,1,0;92854392,4,0,0,0,0,0,0",
"92890308,4,0,0,0,0,0,0;92901944,21,1,100,300,200,1,24;92924317,20004,0,0,0,0,0,0;92933195,1021,2,400,800,200,8,37;92944626,11,2,700,600,80,4,0;93013676,21,4,1550,1400,2,10,0;93016201,20004,0,0,0,0,0,0;93107608,21,3,1200,1300,800,1,0;93108297,11,3,950,800,40,2,0;93108433,10002,0,0,0,0,0,0;93130021,21,4,1200,1000,20,10,0;93151201,21,4,1800,1000,4000,10,0;93187568,21,3,600,200,1,1,0;93211836,21,6,2300,1300,20,1,2;93217231,4,0,0,0,0,0,0;93220472,21,4,2000,100,2000,8,0",
"93221206,11,4,1450,1200,2,10,0;93224848,2,0,0,0,0,0,0;93260132,10002,0,0,0,0,0,0;93343894,11,4,1400,1000,40,2,6e;93346024,11,4,1300,2000,2000,8,0;93369354,1021,1,100,200,20000,2,96;93382620,4,0,0,0,0,0,0;93431518,10002,0,0,0,0,0,6;93431862,21,4,1200,1700,1,20,c008;93469007,10002,0,0,0,0,0,0;93504463,4,0,0,0,0,0,0;93506862,21,2,1000,800,40,2,3a;93542102,21,1,100,100,20,1,26;93553943,11,2,800,600,400,1,0;93554166,2,0,0,0,0,0,6;93599951,4,0,0,0,0,0,0",
"93671934,20002,0,0,0,0,0,0;93709215,21,7,2300,1800,8,20,0;93717133,21,8,3000,2500,2000,10,107b0055;93724592,21,3,1200,1200,20,1,2b0011;93730409,200021,3,500,1500,4000,8,0;93747864,4,0,0,0,0,0,0;93788854,11,2,800,600,10,20,0;93816465,21,4,0,0,1,1,0;93830681,21,3,700,1500,20000,2,0;93882364,21,3,1200,1200,20,8,2;93889755,21,4,1350,1400,8,20,0;93895605,4,0,0,0,0,0,0;93900406,21,3,1250,800,1,1,0;93912845,4,0,0,0,0,0,0;93920745,200021,2,750,500,40,2,5a;93946239,2,0,0,0,0,0,c5",
"94004268,21,4,1500,1600,1,1,4;94022093,11,4,1350,1000,40,2,0;94042337,11,4,1550,800,40,2,0;94068856,10002,0,0,0,0,0,0;94079037,21,3,1000,1200,4000,1,0;94081496,21,1,200,500,800,1,0;94092230,21,10,3200,0,8,20,100a;94119974,11,4,1600,1200,10000,1,0;94145683,10002,0,0,0,0,0,0;94163677,20002,0,0,0,0,0,0;94192409,4,0,0,0,0,0,0;94212438,20004,0,0,0,0,0,0;94215860,221,4,1900,1500,4,2,0;94230224,200021,2,750,700,8,20,0;94253609,20004,0,0,0,0,0,0;94256039,20004,0,0,0,0,0,0",
"94303232,40002,0,0,0,0,0,0;94331452,1021,2,700,700,20,8,1066;94374859,20004,0,0,0,0,0,0;94377247,82,0,0,0,0,0,0;94381039,21,5,2300,200,4,10,38;94412545,11,2,800,600,80000,2,0;94425169,20002,0,0,0,0,0,0;94463200,20004,0,0,0,0,0,0;94484482,4,0,0,0,0,0,0;94538053,21,4,1800,800,1,8,66;94568601,21,8,2900,2500,2000,4,0;94585852,80002,0,0,0,0,0,0;94622638,21,4,1700,0,20,20,2;94626050,4,0,0,0,0,0,0;94634433,4,0,0,0,0,0,0;94656263,2000021,4,1100,1500,80000,20,0",
"94662235,100004,0,0,0,0,0,0;94664694,21,4,1800,0,8,20,45;94667532,21,4,1000,1000,20,10,0;94675535,11,3,800,1000,4000,1,0;94681654,2,0,0,0,0,0,0;94689635,21,2,300,500,4,10,0;94716515,2,0,0,0,0,0,0;94739788,20004,0,0,0,0,0,0;94770493,10002,0,0,0,0,0,0;94772232,20002,1,0,0,8,20,1c;94773007,21,4,2200,100,800,1,0;94793422,40002,0,0,0,0,0,0;94804055,20004,0,0,0,0,0,0;94820406,2,0,0,0,0,0,46;94845226,1021,4,1100,800,4000,10,35;94853057,21,3,1600,0,4,10,0",
"94878265,21,1,100,100,4000,1,0;94886282,2,0,0,0,0,0,0;94940436,2,0,0,0,0,0,0;94944637,821,6,2400,2000,2,20,0;95026693,2,0,0,0,0,0,0;95051344,2,0,0,0,0,0,0;95084054,20004,0,0,0,0,0,e;95090813,21,4,1400,1200,1,1,1d;95096437,4,0,0,0,0,0,0;95132338,20004,0,0,0,0,0,0;95166228,821,5,2350,1000,800,1,0;95174353,21,1,300,350,40,2,0;95178994,21,2,1000,100,8,20,0;95194279,2,0,0,0,0,0,0;95204084,21,4,1500,1200,200,8,1d;95214051,2,0,0,0,0,0,0",
"95220856,20002,0,0,0,0,0,0;95265975,11,4,1600,1200,10,20,0;95281259,2,0,0,0,0,0,0;95286165,10002,0,0,0,0,0,46;95288024,11,6,1900,1800,2000,8,0;95291684,2000021,4,1800,900,1,10,0;95308449,2,0,0,0,0,0,0;95326659,2,0,0,0,0,0,34;95360850,21,3,800,1600,1,1,66;95362816,21,4,1300,1000,80,4,3008;95443805,1021,3,1200,1200,200,8,37;95448692,4,0,0,0,0,0,0;95451366,4,0,0,0,0,0,0;95472621,4,0,0,0,0,0,0;95492061,21,4,1400,1000,4,10,0;95503687,21,3,1000,1000,2,10,38",
"95507060,10002,0,0,0,0,0,0;95515060,40002,0,0,0,0,0,0;95519486,21,4,1800,1300,1,10,103d;95561280,20002,0,0,0,0,0,0;95600067,21,4,1600,1000,4000,1,1034;95614612,21,2,1000,1000,40,2,0;95621257,1021,4,1400,200,2,4,2c;95637655,2000021,5,2100,0,1,1,66;95638658,40002,0,0,0,0,0,0;95701283,21,8,2900,1800,4,10,0;95714077,20002,0,0,0,0,0,58;95727991,21,5,1000,2000,40,2,0;95744531,21,1,350,300,400,1,0;95750695,40002,0,0,0,0,0,0;95784434,40002,0,0,0,0,0,0;95788410,11,8,2950,2900,2000,10,0",
"95789089,21,4,800,700,4000,1,0;95841282,21,1,200,100,8000,1,0;95888876,821,6,2400,1500,2000,4,0;95943058,21,4,1600,0,8,1,6008;95956346,21,4,1400,800,4,10,0;96005454,11,3,1700,100,2000,20,0;96008713,4,0,0,0,0,0,0;96012004,20004,0,0,0,0,0,0;96099959,1021,1,200,300,80000,1,100d;96146814,21,1,100,100,1,10,0;96148285,4,0,0,0,0,0,0;96182448,1021,2,300,100,20,4,1017;96216229,100004,0,0,0,0,0,1019;96218085,4,0,0,0,0,0,0;96235275,21,4,1800,1200,1,10,38;96287685,21,4,200,2100,80000,2,0",
"96300057,421,4,1300,1500,20,10,0;96316857,20002,0,0,0,0,0,0;96331676,4,0,0,0,0,0,34;96355986,4,0,0,0,0,0,0;96363153,2,0,0,0,0,0,0;96383838,2,0,0,0,0,0,0;96384007,200021,4,1200,1800,20,1,36;96420087,82,0,0,0,0,0,0;96428622,21,4,1400,200,8000,1,94;96458440,40002,0,0,0,0,0,0;96470883,21,7,2400,1300,400,1,0;96501677,21,2,0,500,4000,1,0;96553688,21,2,800,0,400,4,0;96561011,2000021,9,2400,2000,2000,20,3b;96565487,21,3,1400,400,1,2,66;96631852,20002,0,0,0,0,0,0",
"96643568,11,3,1000,900,40,2,0;96653775,21,4,1400,800,400,1,2a;96677818,10002,0,0,0,0,0,106e;96700602,4,0,0,0,0,0,0;96729612,2,0,0,0,0,0,0;96765646,2,0,0,0,0,0,0;96782886,1021,1,100,200,100000,10,0;96851799,11,2,600,500,80,4,0;96872283,821,4,1900,900,1,4,0;96875080,4,0,0,0,0,0,0;96890582,21,4,2000,2000,8,20,0;96907086,2,0,0,0,0,0,21;96914272,2001021,5,1200,1200,4000,1,0;96930127,21,4,1600,1100,4000,1,0;96938777,21,4,1600,1500,20,1,0;96947648,2,0,0,0,0,0,0",
"96965364,2,0,0,0,0,0,0;96967123,11,2,900,500,20,20,0;96981563,11,5,1400,1800,40,2,0;97000273,21,4,2000,1000,4000,1,24;97017120,21,4,1400,1450,4000,1,0;97021916,1021,3,1300,300,8,20,57;97023549,11,4,1400,1500,1,1,0;97077563,20004,0,0,0,0,0,0;97093037,21,4,1600,1500,1,10,0;97127906,11,4,1900,800,80000,1,c;97151365,20004,0,0,0,0,0,0;97168905,4,0,0,0,0,0,0;97169186,2,0,0,0,0,0,0;97234686,4,0,0,0,0,0,19;97240270,11,3,1700,1000,40,2,0;97268402,1021,1,0,0,2,10,0",
"97342942,20002,0,0,0,0,0,0;97360116,11,3,1000,500,1,20,0;97362768,40002,0,0,0,0,0,0;97385276,21,3,300,600,1,10,66;97439308,2,0,0,0,0,0,cf;97439806,1021,3,1100,800,8,10,35;97452817,21,7,2800,2800,4,10,5;97570038,2,0,0,0,0,0,0;97574404,21,4,1600,1600,4,10,5;97590747,11,4,1800,1000,8,20,0;97612389,11,5,1800,1600,1,1,0;97623219,21,4,1500,1200,4,10,0;97642679,a1,8,2700,1500,8,20,0;97651498,21,1,200,400,8,10,35;97687912,40002,0,0,0,0,0,0;97697678,21,5,1000,2000,20,10,0",
"97705809,4,0,0,0,0,0,0;97783659,21,4,1300,1500,10,20,0;97806240,4,0,0,0,0,0,0;97809599,2,0,0,0,0,0,0;97811903,21,8,-2,0,2000,20,0;97843505,11,3,700,900,2,8,0;97885363,21,2,900,100,1000,10,e;97896503,21,3,1600,900,1,1,8f;97904474,21,5,1800,1800,2000,8,0;97922283,20004,0,0,0,0,0,0;97923414,11,4,1600,1900,20,1,0;97970833,4,0,0,0,0,0,0;97973387,11,2,600,500,200,8,0;98024118,21,1,100,200,4,10,147;98045062,10002,0,0,0,0,0,0;98049038,21,4,1200,0,20,20,16",
"98049915,21,1,400,300,2,20,0;98069388,100004,0,0,0,0,0,0;98075147,11,3,700,1300,800,20,0;98126725,21,4,1200,400,1,1,20;98139712,20004,0,0,0,0,0,0;98143165,40002,0,0,0,0,0,17;98147766,21,4,1700,1200,100000,8,0;98162242,21,5,1700,1700,20,20,0;98239899,4,0,0,0,0,0,0;98252586,40002,0,0,0,0,0,0;98259197,2,0,0,0,0,0,f;98266377,21,4,1600,1200,80,4,3008;98273947,20004,0,0,0,0,0,0;98299011,4,0,0,0,0,0,0;98336111,21,4,1400,1200,8,20,0;98358303,21,3,1400,1200,100000,1,0",
"98374133,40002,0,0,0,0,0,0;98380593,2,0,0,0,0,0,0;98427577,4,0,0,0,0,0,0;98434877,21,7,2500,2400,40,2,0;98437424,1021,2,1000,700,400,1,2a;98444741,4,0,0,0,0,0,0;98446407,21,2,600,600,2,8,11f;98456117,11,3,850,400,40,2,0;98494543,2,0,0,0,0,0,0;98495314,40002,0,0,0,0,0,0;98535702,4,0,0,0,0,0,0;98582704,11,3,500,1300,4,10,0;98585345,2000021,10,300,200,4,10,4110a4;98645731,2,0,0,0,0,0,0;98649372,21,3,600,1600,40,20,0;98666339,4,0,0,0,0,0,0",
"98719226,21,4,1800,1000,80000,1,66000c;98745000,21,7,2700,1200,8000,10,0;98777036,21,10,-2,-2,8,20,0;98792570,2,0,0,0,0,0,0;98795934,11,5,1700,1400,8,20,0;98818516,11,4,1200,1000,4000,1,0;98847704,2,0,0,0,0,0,0;98865920,21,3,1200,600,1,4,0;98867329,40002,0,0,0,0,0,0;98884569,21,4,1600,1200,2000,20,1123;98891840,2,0,0,0,0,0,1019;98898173,11,2,500,700,40,2,0;98954375,21,6,2300,1000,8,20,b;98956134,100004,0,0,0,0,0,0;99000151,21,1,0,0,400,20,0;99002135,2,0,0,0,0,0,0",
"99013397,40002,0,0,0,0,0,1019;99030164,11,2,800,500,4,10,0;99050989,21,4,1600,1100,20,20,0;99070951,1021,2,500,300,100000,1,0;99075257,4,0,0,0,0,0,0;99150062,21,2,400,200,800,1,2a;99171160,11,1,400,400,8,20,0;99173029,20002,0,0,0,0,0,0;99177923,21,4,1800,1200,8,20,45000b;99189322,4,0,0,0,0,0,0;99214782,21,3,1100,0,8,20,100a;99261403,11,4,1100,1500,4000,20,0;99284890,21,3,1200,1300,100,1,0;99342953,20002,0,0,0,0,0,0;99351431,2,0,0,0,0,0,0;99414168,a1,3,1200,1400,2,10,0",
"99426834,21,4,1000,1100,40,2,0;99458769,21,7,2500,1800,8,20,6;99510761,11,4,1400,1200,8,20,0;99517131,4,0,0,0,0,0,0;99518961,2,0,0,0,0,0,0;99523325,2,0,0,0,0,0,2e;99532708,21,3,1000,1000,80000,4,c;99590524,4,0,0,0,0,0,4c;99594764,1021,1,800,700,2000,8,29;99597615,40002,0,0,0,0,0,0;99657399,4,0,0,0,0,0,0;99659159,20002,0,0,0,0,0,0;99675356,21,2,700,300,1,1,20;99690140,21,3,700,500,2,20,2e;99721536,81,6,1900,1850,10,20,0;99735427,20004,0,0,0,0,0,0",
"99747800,21,6,1500,1800,8,20,0;99785935,11,4,1400,1700,100,1,2066;99788587,4,0,0,0,0,0,0;99789342,2,0,0,0,0,0,0;99861526,21,4,800,1800,20,2,16;99865167,21,4,1800,200,200,8,0;99877698,21,4,1400,1200,2,20,2e;99899504,21,8,2600,2000,10,4,0;99995595,2,0,0,0,0,0,0"
}
local catalogCache=nil
function P.GetCatalog()
	if catalogCache then return catalogCache end
	local list={}
	for _,chunk in ipairs(rawCatalog) do
		for id,tp,lv,atk,df,rc,at,sc in chunk:gmatch("(%d+),(%x+),(%d+),(-?%d+),(-?%d+),(%x+),(%x+),(%x+)") do
			list[#list+1]={
				id=tonumber(id),tp=tonumber(tp,16),lv=tonumber(lv),
				atk=tonumber(atk),def=tonumber(df),race=tonumber(rc,16),
				attr=tonumber(at,16),sc=tonumber(sc,16)
			}
		end
	end
	catalogCache=list
	return list
end
function P.HasSet(sc,target)
	if sc==0 then return false end
	local tlow=target&0xfff
	local tsub=target&0xf000
	for i=0,3 do
		local v=(sc>>(16*i))&0xffff
		if v~=0 then
			if v==target then return true end
			if tsub==0 and (v&0xfff)==tlow then return true end
		end
	end
	return false
end
function P.CanSearchPred(p,pred,need)
	need=need or 1
	if Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_TO_HAND) or P.Locked(1149109) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckSearchPred(p,viewer,pred,need)
	if P.CanSearchPred(p,pred,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end
function P.CanDeckGravePred(p,pred,need)
	need=need or 1
	if not Duel.IsPlayerCanSendtoGrave(p) or P.Locked(1596508) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckGravePred(p,viewer,pred,need)
	if P.CanDeckGravePred(p,pred,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end
function P.CanDeckRemovePred(p,pred,need,actor)
	need=need or 1
	if not Duel.IsPlayerCanRemove(actor or p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckRemovePred(p,viewer,pred,need,actor)
	if P.CanDeckRemovePred(p,pred,need,actor) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end
function P.DeckSummonPred(p,pred,need,pos,ignoreCon,targetp)
	need=need or 1
	targetp=targetp or p
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	local mz=targetp==p and Duel.GetLocationCount(p,LOCATION_MZONE) or Duel.GetLocationCount(targetp,LOCATION_MZONE,p)
	if mz<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x1)~=0 and (ignoreCon or (m.tp&0x2000080)==0) and pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 and P.CanSummon(p,m.id,pos,nil,targetp) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckSummonPred(p,pred,pos,need,ignoreCon,targetp)
	if P.DeckSummonPred(p,pred,need or 1,pos,ignoreCon,targetp) then P.Show(p,1-p,LOCATION_DECK) end
end
-- 选卡不要求怪兽区空位（如人海战术，超格送墓），仍校验卡组封锁与特召许可。
function P.ConfirmDeckSummonNoZonePred(p,pred,need,pos,ignoreCon)
	need=need or 1
	if P.Locked(1149109) or not Duel.IsPlayerCanSpecialSummon(p) then return end
	if P.Unknown(p,LOCATION_DECK)<need then return end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x1)~=0 and (ignoreCon or (m.tp&0x2000080)==0) and pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 and P.CanSummon(p,m.id,pos) then
				total=total+left
				if total>=need then P.Show(p,1-p,LOCATION_DECK) return end
			end
		end
	end
end
function P.DeckSummonSameNamePred(p,pred,need,pos,ignoreCon)
	need=need or 2
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x1)~=0 and (ignoreCon or (m.tp&0x2000080)==0) and pred(m) then
			if P.Left(counts,m.id)>=need and P.CanSummon(p,m.id,pos) then return true end
		end
	end
	return false
end
function P.ConfirmDeckSummonSameNamePred(p,pred,need,pos,ignoreCon)
	if P.DeckSummonSameNamePred(p,pred,need,pos,ignoreCon) then P.Show(p,1-p,LOCATION_DECK) end
end
local function applyKnownExtra(p,counts,knownExtra)
	if not knownExtra then return 0,{} end
	local extraUnk=0
	local set={}
	local function handle(kc)
		if kc and kc:IsLocation(LOCATION_HAND) and kc:IsControler(p) and not set[kc] then
			set[kc]=true
			if not P.Known(kc) then
				extraUnk=extraUnk+1
				P.CountCopy(counts,p,kc)
			end
		end
	end
	if aux.GetValueType(knownExtra)=="Group" then
		for kc in aux.Next(knownExtra) do handle(kc) end
	else
		handle(knownExtra)
	end
	return extraUnk,set
end
function P.HandSummonPred(p,pred,need,pos,ignoreCon,targetp,knownExtra)
	need=need or 1
	targetp=targetp or p
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	local mz=targetp==p and Duel.GetLocationCount(p,LOCATION_MZONE) or Duel.GetLocationCount(targetp,LOCATION_MZONE,p)
	if mz<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	local counts=P.Counts(p)
	local extraUnk=applyKnownExtra(p,counts,knownExtra)
	if P.Unknown(p,LOCATION_HAND)-extraUnk<need then return false end
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x1)~=0 and (ignoreCon or (m.tp&0x2000080)==0) and pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 and P.CanSummon(p,m.id,pos,nil,targetp) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmHandSummonPred(p,pred,pos,need,ignoreCon,targetp,knownExtra)
	if P.HandSummonPred(p,pred,need or 1,pos,ignoreCon,targetp,knownExtra) then P.Show(p,1-p,LOCATION_HAND) end
end
function P.ConfirmHandDeckSummonPred(p,pred,pos,ignoreCon,targetp)
	if P.HandSummonPred(p,pred,1,pos,ignoreCon,targetp) then P.Show(p,1-p,LOCATION_HAND) end
	if P.DeckSummonPred(p,pred,1,pos,ignoreCon,targetp) then P.Show(p,1-p,LOCATION_DECK) end
end
function P.ConfirmHandActionPred(p,viewer,act,pred,need)
	need=need or 1
	if P.Unknown(p,LOCATION_HAND)<need then return end
	if act=="grave" and not Duel.IsPlayerCanSendtoGrave(p) then return end
	if act=="remove" and not Duel.IsPlayerCanRemove(p) then return end
	if act=="sset" and Duel.GetLocationCount(p,LOCATION_SZONE)<need then return end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then P.Show(p,viewer or (1-p),LOCATION_HAND) return end
			end
		end
	end
end
-- 魔陷区放置/装备（宝玉兽、龙骑兵团装备、第一之棺、通灵盘等）：检查魔陷空位、禁止令与公开余量。
function P.CanPlacePred(p,loc,pred,need)
	need=need or 1
	if Duel.GetLocationCount(p,LOCATION_SZONE)<need then return false end
	if P.Unknown(p,loc)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) and not P.IsKinshi(m.id) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckPlacePred(p,viewer,pred,need)
	if P.CanPlacePred(p,LOCATION_DECK,pred,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end
function P.ConfirmHandPlacePred(p,viewer,pred,need)
	if P.CanPlacePred(p,LOCATION_HAND,pred,need) then P.Show(p,viewer or (1-p),LOCATION_HAND) end
end
-- 手牌通常召唤/盖放确认（沿用血之代偿已验收口径，并按谓词过滤等级与可解放祭品数）。
local function metaMock(m)
	return {
		GetLevel=function() return m.lv end,
		IsLevelAbove=function(_,v) return m.lv>=v end,
		IsLevelBelow=function(_,v) return m.lv<=v end,
		GetAttribute=function() return m.attr end,
		IsAttribute=function(_,a) return (m.attr&a)~=0 end,
		IsNonAttribute=function(_,a) return (m.attr&a)==0 end,
		GetRace=function() return m.race end,
		IsRace=function(_,r) return (m.race&r)~=0 end,
		IsSetCard=function(_,...) for _,s in ipairs({...}) do if P.HasSet(m.sc,s) then return true end end return false end,
		GetType=function() return m.tp end,
		GetOriginalType=function() return m.tp end,
		IsType=function(_,t) return (m.tp&t)~=0 end,
		GetCode=function() return m.id end,
		GetOriginalCode=function() return m.id end,
		IsCode=function(_,...) for _,c in ipairs({...}) do if P.MatchCode(m.id,c) then return true end end return false end,
	}
end
local function normalTributeOk(c,p,mc)
	if not Duel.IsPlayerCanRelease(p,c,REASON_SUMMON) then return false end
	for _,ef in ipairs({c:IsHasEffect(EFFECT_UNRELEASABLE_SUM)}) do
		local v=ef:GetValue()
		if type(v)=="number" then
			if v~=0 then return false end
		elseif type(v)=="function" and mc then
			local ok,res=pcall(v,ef,mc)
			if ok and res then return false end
		end
	end
	return true
end
function P.ConfirmHandNormalSummonPred(p,pred,noTribute)
	if P.Unknown(p,LOCATION_HAND)<=0 then return end
	local canMSet=Duel.IsPlayerCanMSet(p)
	local canSum=Duel.IsPlayerCanSummon(p)
	if canSum then
		for _,ef in ipairs({Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_SUMMON)}) do
			local ow=ef:GetOwner()
			if (ow:IsCode(23516703) or ow:IsCode(40172183)) and ef:GetTarget()(ef,nil,p) then canSum=false break end
		end
	end
	if not canMSet and not canSum then return end
	local mz=Duel.GetLocationCount(p,LOCATION_MZONE)
	local rg=not noTribute and Duel.GetMatchingGroup(normalTributeOk,p,LOCATION_MZONE,0,nil,p,nil) or nil
	local hasFnUnrel=false
	if rg then
		for tc in aux.Next(rg) do
			for _,ef in ipairs({tc:IsHasEffect(EFFECT_UNRELEASABLE_SUM)}) do
				if type(ef:GetValue())=="function" then hasFnUnrel=true break end
			end
			if hasFnUnrel then break end
		end
	end
	local rcnt=rg and rg:GetCount() or 0
	local hasFreeOnTrib=rg and rcnt>0 and Duel.GetMZoneCount(p,rg)>0
	local counts=P.Counts(p)
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&TYPE_MONSTER)~=0 and (m.tp&0x2000080)==0 and pred(m) and not P.IsKinshi(m.id) and P.Left(counts,m.id)>0 then
			local ok=false
			if noTribute or m.lv<=4 then
				ok=mz>0
			else
				local needTrib=m.lv<=6 and 1 or 2
				if hasFnUnrel and rg then
					local mc=metaMock(m)
					local mg=rg:Filter(normalTributeOk,nil,p,mc)
					ok=mg:GetCount()>=needTrib and (mz>0 or Duel.GetMZoneCount(p,mg)>0)
				else
					ok=rcnt>=needTrib and (mz>0 or hasFreeOnTrib)
				end
			end
			if ok then P.Show(p,1-p,LOCATION_HAND) return end
		end
	end
end
-- 从卡组直接发动场地魔法（终焉之地、最后胜地）：校验 EFFECT_CANNOT_ACTIVATE 与禁止令。
function P.CanActivateField(p,id,sc)
	if P.IsKinshi(id) then return false end
	local mockCard={
		IsType=function(_,t) return (t&(TYPE_SPELL+TYPE_FIELD))~=0 end,
		GetType=function() return TYPE_SPELL+TYPE_FIELD end,
		GetOriginalType=function() return TYPE_SPELL+TYPE_FIELD end,
		IsCode=function(_,...) for _,c in ipairs({...}) do if P.MatchCode(id,c) then return true end end return false end,
		GetCode=function() return id end,
		GetOriginalCode=function() return id end,
		GetOriginalCodeRule=function() return id end,
		IsLocation=function(_,loc) return (loc&LOCATION_DECK)~=0 end,
		GetLocation=function() return LOCATION_DECK end,
		IsOnField=function() return false end,
		IsSummonLocation=function() return false end,
		GetControler=function() return p end,
		IsControler=function(_,pl) return pl==p end,
		IsFacedown=function() return false end,
		IsFaceup=function() return false end,
		IsStatus=function() return false end,
		GetFlagEffect=function() return 0 end,
		IsSetCard=function(_,...) for _,s in ipairs({...}) do if P.HasSet(sc or 0,s) then return true end end return false end,
	}
	local mockTe={
		IsHasType=function(_,t) return (t&EFFECT_TYPE_ACTIVATE)~=0 end,
		IsActiveType=function(_,t) return (t&(TYPE_SPELL+TYPE_FIELD))~=0 end,
		GetActiveType=function() return TYPE_SPELL+TYPE_FIELD end,
		GetActivateLocation=function() return LOCATION_DECK end,
		IsHasProperty=function() return false end,
		GetHandler=function() return mockCard end,
		GetHandlerPlayer=function() return p end,
		GetOwner=function() return mockCard end,
		GetOwnerPlayer=function() return p end,
	}
	for _,ef in ipairs({Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_ACTIVATE)}) do
		local v=ef:GetValue()
		if type(v)=="number" then
			if v~=0 then return false end
		elseif type(v)=="function" then
			local ok,res=pcall(v,ef,mockTe,p)
			if ok and res then return false end
		end
	end
	return true
end
function P.ConfirmDeckActivateFieldPred(p,viewer,pred)
	if P.Unknown(p,LOCATION_DECK)<=0 then return end
	local counts=P.Counts(p)
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&(TYPE_SPELL+TYPE_FIELD))==(TYPE_SPELL+TYPE_FIELD) and pred(m)
			and P.Left(counts,m.id)>0 and P.CanActivateField(p,m.id,m.sc) then
			P.Show(p,viewer or (1-p),LOCATION_DECK)
			return
		end
	end
end
-- 检测当前决斗是否处于大师规则 1/2（单场地共存禁止、规则破坏旧场地；MR3 具备独立 SZONE 6/7 灵摆区，MR4/5 具备 MZONE 5/6 额外怪兽区）。
function P.IsOldFieldRule()
	if Duel.GetMasterRule then return Duel.GetMasterRule()<=2 end
	if Duel.CheckLocation(0,LOCATION_SZONE,6) or Duel.GetFieldCard(0,LOCATION_SZONE,6)
		or Duel.CheckLocation(1,LOCATION_SZONE,6) or Duel.GetFieldCard(1,LOCATION_SZONE,6) then
		return false
	end
	if Duel.GetUsableMZoneCount(0)>Duel.GetLocationCount(0,LOCATION_MZONE)
		or Duel.GetUsableMZoneCount(1)>Duel.GetLocationCount(1,LOCATION_MZONE)
		or Duel.GetFieldCard(0,LOCATION_MZONE,5) or Duel.GetFieldCard(0,LOCATION_MZONE,6)
		or Duel.GetFieldCard(1,LOCATION_MZONE,5) or Duel.GetFieldCard(1,LOCATION_MZONE,6) then
		return false
	end
	return true
end
-- 效果直接放置/发动场地魔法时的纯场地替换处理（大师规则1/2下以 REASON_RULE 规则破坏己方既有场地与对方表侧场地，保留对方里侧场地；大师规则3+维持原样）。
-- 返回放置前对方是否已有表侧场地魔法（供最后胜地保留可选抽卡资格）。
function P.PlaceField(tc,tp)
	local oldRule=P.IsOldFieldRule()
	local opp_fc=Duel.GetFieldCard(1-tp,LOCATION_FZONE,0)
	local had_opp_faceup=(opp_fc~=nil and opp_fc:IsFaceup())
	local own_fc=Duel.GetFieldCard(tp,LOCATION_FZONE,0)
	if own_fc then
		if oldRule then
			Duel.Destroy(own_fc,REASON_RULE)
		else
			Duel.SendtoGrave(own_fc,REASON_RULE)
		end
		Duel.BreakEffect()
	end
	Duel.MoveToField(tc,tp,tp,LOCATION_FZONE,POS_FACEUP,true)
	if oldRule and opp_fc and opp_fc:IsLocation(LOCATION_FZONE) and opp_fc:IsFaceup() then
		Duel.Destroy(opp_fc,REASON_RULE)
	end
	return had_opp_faceup
end
-- 效果直接发动场地魔法的共用替换处理（在 P.PlaceField 基础上补齐发动次数计数、可选费用与 4179255 事件）。
function P.ActivateField(tc,tp,e,eg,ep,ev,re,r,rp,runCost)
	local had_opp_faceup=P.PlaceField(tc,tp)
	local te=tc:GetActivateEffect()
	te:UseCountLimit(tp,1,true)
	if runCost then
		local tep=tc:GetControler()
		local cost=te:GetCost()
		if cost then cost(te,tep,eg,ep,ev,re,r,rp,1) end
	end
	Duel.RaiseEvent(tc,4179255,te,0,tp,tp,Duel.GetCurrentChain())
	return had_opp_faceup
end

-- 手牌多张组合确认（计入已公开匹配手牌，仅在剩余未知手牌仍可凑齐 need 张时确认）。
function P.ConfirmHandNeedPred(p,viewer,act,pred,need,knownFilter,knownExtra)
	need=need or 1
	if act=="grave" and not Duel.IsPlayerCanSendtoGrave(p) then return end
	if act=="remove" and not Duel.IsPlayerCanRemove(p) then return end
	if act=="sset" and Duel.GetLocationCount(p,LOCATION_SZONE)<need then return end
	local counts=P.Counts(p)
	local extraUnk,extraSet=applyKnownExtra(p,counts,knownExtra)
	local knownMatch=0
	if knownFilter then
		for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_HAND,0)) do
			if (P.Known(c) or extraSet[c]) and knownFilter(c) then knownMatch=knownMatch+1 end
		end
	end
	local rem=need-knownMatch
	if rem<=0 then return end
	if P.Unknown(p,LOCATION_HAND)-extraUnk<rem then return end
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=rem then P.Show(p,viewer or (1-p),LOCATION_HAND) return end
			end
		end
	end
end
function P.ConfirmHandSummonNeedPred(p,pred,pos,need,knownFilter,ignoreCon,targetp,knownExtra)
	need=need or 1
	targetp=targetp or p
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return end
	local mz=targetp==p and Duel.GetLocationCount(p,LOCATION_MZONE) or Duel.GetLocationCount(targetp,LOCATION_MZONE,p)
	if mz<need or not Duel.IsPlayerCanSpecialSummon(p) then return end
	local counts=P.Counts(p)
	local extraUnk,extraSet=applyKnownExtra(p,counts,knownExtra)
	local knownMatch=0
	if knownFilter then
		for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_HAND,0)) do
			if (P.Known(c) or extraSet[c]) and knownFilter(c) then knownMatch=knownMatch+1 end
		end
	end
	local rem=need-knownMatch
	if rem<=0 then return end
	if P.Unknown(p,LOCATION_HAND)-extraUnk<rem then return end
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&0x1)~=0 and (ignoreCon or (m.tp&0x2000080)==0) and pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 and P.CanSummon(p,m.id,pos,nil,targetp) then
				total=total+left
				if total>=rem then P.Show(p,1-p,LOCATION_HAND) return end
			end
		end
	end
end
-- 被选中者(21888494)：手牌需凑齐 1 可特召怪兽 + 2 魔陷。
function P.ConfirmHandChosenOne(p,e)
	if Duel.GetLocationCount(p,LOCATION_MZONE)<=0 or not Duel.IsPlayerCanSpecialSummon(p) then return end
	local knownMon,knownST=0,0
	for c in aux.Next(Duel.GetFieldGroup(p,LOCATION_HAND,0)) do
		if P.Known(c) then
			if c:IsType(TYPE_SPELL+TYPE_TRAP) then knownST=knownST+1
			elseif c:IsCanBeSpecialSummoned(e,0,p,false,false) then knownMon=knownMon+1 end
		end
	end
	local needMon=knownMon>=1 and 0 or 1
	local needST=knownST>=2 and 0 or (2-knownST)
	if needMon+needST<=0 or P.Unknown(p,LOCATION_HAND)<needMon+needST then return end
	local counts=P.Counts(p)
	local monOk=(needMon==0)
	local stTotal=0
	for _,m in ipairs(P.GetCatalog()) do
		if not monOk and (m.tp&0x1)~=0 and (m.tp&0x2000080)==0 and P.Left(counts,m.id)>0 and P.CanSummon(p,m.id,POS_FACEUP) then
			monOk=true
		end
		if stTotal<needST and (m.tp&(TYPE_SPELL+TYPE_TRAP))~=0 then
			local left=P.Left(counts,m.id)
			if left>0 then stTotal=stTotal+left end
		end
		if monOk and stTotal>=needST then P.Show(p,1-p,LOCATION_HAND) return end
	end
end
-- 卡组置顶失败确认（不检查卡组封锁，成功置顶时不洗切）。
function P.ConfirmDeckTopPred(p,viewer,pred,need)
	need=need or 1
	if P.Unknown(p,LOCATION_DECK)<need then return end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if pred(m) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then P.Show(p,viewer or (1-p),LOCATION_DECK) return end
			end
		end
	end
end
-- 卡组直接盖放魔陷失败确认（场地魔法不受普通魔陷区满格限制；不检查卡组封锁）。
function P.ConfirmDeckSSetPred(p,viewer,pred,need)
	need=need or 1
	if P.Unknown(p,LOCATION_DECK)<need then return end
	local sz=Duel.GetLocationCount(p,LOCATION_SZONE)
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		local isField=(m.tp&(TYPE_SPELL+TYPE_FIELD))==(TYPE_SPELL+TYPE_FIELD)
		if pred(m) and not P.IsKinshi(m.id) and (sz>=need or (need==1 and isField)) then
			local left=P.Left(counts,m.id)
			if left>0 then
				total=total+left
				if total>=need then P.Show(p,viewer or (1-p),LOCATION_DECK) return end
			end
		end
	end
end
-- 魔术礼帽(81210420)：从卡组把魔陷当作通常怪兽里侧特召的失败确认。
function P.ConfirmDeckSpellTrapSummon(p,need,pos)
	need=need or 2
	if P.Locked(1149109) or not Duel.IsPlayerCanSpecialSummon(p) then return end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need then return end
	if P.Unknown(p,LOCATION_DECK)<need then return end
	local counts=P.Counts(p)
	local total=0
	for _,m in ipairs(P.GetCatalog()) do
		if (m.tp&(TYPE_SPELL+TYPE_TRAP))~=0 and not P.IsKinshi(m.id) then
			local left=P.Left(counts,m.id)
			if left>0 and Duel.IsPlayerCanSpecialSummonMonster(p,m.id,nil,TYPE_MONSTER+TYPE_NORMAL,0,0,0,0,0,pos or POS_FACEDOWN_DEFENSE) then
				total=total+left
				if total>=need then P.Show(p,1-p,LOCATION_DECK) return end
			end
		end
	end
end

-- 1103 非禁额外卡组全池紧凑元数据索引（345 张，懒解析并缓存）与非正规直招限制表（78 张）。
local rawExtraCatalog={
"698785,800021,8,3000,2000,2000,10,0;900787,2021,6,2000,1100,2000,8,29;1412158,61,6,1200,500,20,1,0;1546123,61,10,4000,2800,20,10,93;1641882,41,3,900,700,4000,1,0;1945387,61,8,2600,2100,1,4,3008;2111707,61,6,2200,1900,20,10,0;2203790,2021,6,2300,1300,1,1,100d;2322421,2021,8,3000,1500,1,10,66;2403771,2021,7,2300,2500,20,1,c2;2504891,41,7,2650,2250,2,20,0;2766877,800021,2,1500,1100,80,8,10",
"2772236,2021,6,1400,1200,1000,10,e;2956282,2021,6,2500,1800,2000,1,2a;3366982,61,5,1700,1500,2000,8,0;3429238,2021,6,2400,2000,1,1,66;3642509,61,8,2800,2200,1,8,3008;3897065,61,9,3600,3000,20,1,1016;3989465,800021,3,1800,1400,1,4,39;4290468,2021,6,2200,2000,400,8,123;4796100,61,6,2100,1800,4000,8,1b;5014629,800021,3,1900,1000,20000,2,0;5128859,61,8,2800,2300,1,2,93008;5309481,2021,6,2450,0,10,20,0",
"5368615,41,6,2200,1600,20,1,16;5600127,41,7,2200,2000,40,2,0;6021033,2021,6,2400,1500,10,4,0;6150044,61,9,3800,2500,1,10,0;6588580,2021,8,2400,1200,20,4,2;6602300,61,8,2800,2300,80,4,0;6840573,41,5,1380,1530,8,20,0;7243511,61,6,2800,200,4000,1,1d6;7841112,2021,10,3800,3000,2000,8,3f;8310162,2021,10,4000,4000,2000,20,23;8327462,41,6,1900,1700,200,8,0;8611007,2021,6,2500,1200,2000,4,39",
"9012916,2021,8,2800,1600,2000,20,0;9293977,41,6,1850,1700,20,8,0;9653271,41,5,1900,1400,1000,8,0;9888196,2021,10,3300,3300,20,20,1;9910360,61,8,2500,2000,40,2,12;10002346,800021,2,500,1800,100,1,0;10248389,61,7,2100,800,1,1,93;10365322,61,6,2300,1600,20,1,0;10526791,61,8,2600,2300,1,1,3008;10755984,2021,7,2600,1800,100000,8,10;10920352,61,6,2400,2000,1,2,a008;11411223,800021,4,2400,2400,1,10,48",
"11502550,61,7,2500,2000,1,8,93008;11901678,41,9,3200,2500,2000,20,45;12533811,800021,1,900,900,2000,1,0;12652643,61,10,4400,3400,20,1,7;12986807,2021,6,2400,800,1,4,39;13108445,61,6,1400,2600,40,1,1047;13293158,61,8,1900,2300,8,1,6008;13574687,2021,3,0,0,20,4,0;13722870,61,6,2200,800,1,20,0;13756293,61,7,2400,1100,2000,20,6d;13803864,61,6,300,100,4,10,183;13857930,61,4,500,1100,400,10,1f",
"13995824,2021,7,2500,2000,4000,10,0;14017402,61,10,3200,2000,2000,8,0;14225239,61,5,1400,1000,1,2,3008;15237615,41,6,2100,1700,1,1,0;16304628,61,6,2200,2600,1,1,3008;16507828,41,6,2200,2000,10000,2,0;16527176,2001,9,3000,1800,4000,1,2a;17032740,61,9,3000,2500,1,20,900cf3008;17548456,2021,10,2800,2000,10000,4,22;17760003,2021,6,2400,1600,20,20,2;17881964,41,4,1500,1250,2000,20,0;18013090,2021,7,2800,1800,1,4,66",
"19066538,41,6,2100,1800,40,2,0;19204398,2021,8,2400,1600,20,20,1;19974580,2021,6,2500,1300,2000,1,25;20374351,2021,7,2700,1800,80,4,39;21113684,61,10,1400,2800,2,10,6e;21175632,41,7,2800,2000,4,10,0;21249921,2021,6,1900,1200,2000,8,29;21947653,61,6,2400,1500,8,10,6008;22061412,61,8,2600,2100,1,10,3008;22160245,61,6,2100,1200,8,4,6008;22858242,2021,7,2500,1800,4000,1,0;23693634,2021,8,2800,1000,1,20,0",
"23874409,2021,7,2600,1900,20,1,11;23995346,41,12,4500,3800,2000,10,dd;24221808,2021,9,3300,3000,100000,20,45;24696097,2021,10,3300,2500,2000,8,0;24943456,2021,5,2300,1000,1,1,27;25119460,61,6,2100,2200,20,10,0;25132288,2021,8,2600,2100,2000,10,0;25165047,3021,8,2900,2400,2000,1,0;25366484,61,8,2500,2100,1,10,1843008;25655502,41,7,2300,2000,8,20,0;25682811,2021,8,2000,1200,2000,8,29;25862681,2021,7,2100,3000,2000,10,0",
"25958491,2021,7,2100,2000,4,10,0;26304459,2021,7,2500,200,80,4,2c;26593852,2021,5,2200,1200,20,20,1;27134689,41,9,4200,3700,4000,1,0;27315304,2021,9,2500,1500,1000,8,0;27346636,61,8,3000,2800,8000,4,1019;28593363,41,5,1900,1600,20000,2,0;28677304,61,7,2500,2000,1,20,93008;29071332,2021,4,1800,1200,20,10,0;29343734,61,10,2900,2600,1,10,3008;29552709,2021,6,2000,1300,100000,8,10;29765339,2021,7,1500,1500,1000,10,e",
"29929832,41,5,1700,1600,20000,2,0;29981921,2021,5,2500,1400,1,20,103d;30604579,2021,10,3500,2800,8000,1,4b;30757396,2021,8,2800,1300,8,20,0;31111109,61,12,2500,2500,1,10,93008;31339260,41,3,1200,900,10,20,0;31385077,2021,8,2500,1800,4,10,cf;31386180,800021,5,2600,1700,4,10,0;31632536,2021,5,2400,200,1,4,39;31919988,2021,4,2000,1000,8,20,0;31924889,2021,7,400,1800,2,10,0;32003338,800021,3,0,2900,20,20,48",
"32355828,41,6,1700,1900,10,20,0;32485271,41,6,2000,1800,400,20,0;32751480,41,6,2100,1700,100,1,0;32752319,61,10,-2,-2,20,10,16;33198837,2021,5,2200,1700,4000,1,2a;33236860,2021,8,2800,2000,200,20,33;33413279,2021,6,2500,1800,2,10,0;33574806,61,8,2500,2000,1,20,3008;33691040,41,5,1900,1500,10000,1,0;33972299,2021,6,1800,2800,20,1,2;34109611,2021,4,1400,1200,100000,8,10;34116027,2021,6,2400,800,2000,8,29",
"35752363,41,5,1900,1500,80,4,0;35809262,61,6,2100,1200,1,8,1843008;35952884,2021,12,4000,4000,2000,10,0;36256625,61,8,3000,2000,20,1,1016;36407615,2021,7,2600,2600,8,20,cf0045;37057012,61,7,2600,1900,20,1,93;37421579,41,3,1100,800,80,4,0;37474917,2021,5,1000,1500,1,1,66;37926346,800021,4,1900,0,8,20,100a;37993923,2021,6,1400,2600,1,1,43;38354937,2021,9,2500,2000,20,20,1002;39402797,2021,10,3000,2800,2000,4,0",
"39477584,2021,10,3000,2000,8,10,35;39823987,2021,8,3000,2800,2000,10,0;39987164,800021,4,2500,2100,4,10,30;40101111,61,10,2900,1700,100000,10,0;40173854,41,5,1850,1300,40,2,0;40391316,61,5,0,2500,4000,10,f;40418351,61,8,1000,1000,20,20,4093;40529384,2021,7,2400,1600,2000,20,0;40854197,61,8,2500,2000,1,2,3008;41436536,61,6,2100,1200,1,4,3008;41462083,41,7,2400,2000,2000,8,0;41517968,61,6,2000,1000,1,20,3008",
"41544074,41,4,1300,1100,2,20,cf;42810973,2021,7,2300,2000,1,1,43;43366227,2021,7,2300,1800,1,1,66;43378048,61,12,0,0,8,20,144;43385557,2021,5,2400,1700,100000,10,16;43925870,2021,7,2000,1600,20,8,2;43932460,2021,7,2350,1600,100,1,2a;44155002,2021,4,2300,1000,4000,10,35;44508094,2021,8,2500,2000,2000,8,a3;45037489,2021,8,2700,2300,1,8,0;45170821,61,8,2800,2100,1,20,5008;45215453,2021,7,1700,2800,4,10,30",
"45231177,41,5,1800,1600,1,4,0;45298492,2021,5,2100,1000,1,1,66;45379225,2021,7,2400,2000,100000,1,0;45500495,2021,6,2200,1800,400,10,0;46195773,2021,6,2500,1500,1,8,66;46696593,41,6,2300,1800,200,4,0;46759931,61,8,2500,2000,1,20,5008;47395382,2021,5,2300,1800,8,10,35;47421985,2021,6,2300,1800,20,2,2;47506081,800021,3,2000,1900,10000,4,0;47737087,61,6,2000,2500,1,1,3008;47805931,800021,3,1800,1800,800,10,48",
"48156348,61,6,2400,1500,200,20,1019;48370501,2021,7,1800,1000,4,10,30;48928529,800021,1,500,500,2,20,7b0048;48996569,61,7,2500,2000,1,1,93008;49352945,61,9,3000,2500,1,8,93008;49389523,2021,8,2800,2000,4000,10,0;49597193,61,6,1800,1800,1000,1,1047;49868263,61,6,2000,1200,1,1,66;50091196,3021,2,200,1500,20,10,1017;50278554,2021,9,3000,2200,2000,1,24;50282757,61,6,2000,2500,8,4,6008;50321796,2021,6,2300,1400,40000,2,2f",
"51447164,2021,10,3300,2200,20,1,27;51828629,41,5,1850,1500,1,10,0;52031567,61,6,1900,3000,1,1,3008;52352005,2021,9,3100,2600,8000,1,b0100d;52687916,2021,9,2700,2000,2000,2,2f;52709508,2021,7,2500,2100,20,20,2;53539634,41,6,2100,1800,2,20,0;53714009,2021,6,2100,400,80,4,2c;54048462,2021,8,2900,1700,8,10,35;54541900,41,4,1500,1200,1,1,0;54622031,41,6,2200,1800,10,20,0;54702678,61,12,4000,4000,20,1,16",
"54719828,800021,4,2300,1600,4,10,48;54752875,41,7,2800,2100,1000,10,11c;55171412,61,7,2500,2000,1,2,93008;55615891,61,8,1900,2300,1,1,1843008;55935416,800021,1,500,600,4000,10,48;56413937,41,6,1900,1700,1,1,0;56768355,2021,9,2200,1100,20,10,30;56907389,41,5,1750,1500,2,10,0;58147549,61,6,2200,1800,1,4,a008;58332301,61,8,-2,0,8,1,6008;58528964,41,3,1000,800,10,20,0;58601383,61,10,3500,2800,8000,1,0",
"58859575,61,6,2000,2100,20,10,0;59036972,41,4,1300,900,200,8,0;59771339,2021,7,2700,1800,1,8,43;59969392,2021,6,2500,1200,10,20,45;60181553,800021,1,1100,1000,1,10,0;60493189,61,8,2600,2300,1,1,3008;60634565,2021,6,2100,1500,80000,20,3c;60800381,2021,5,2300,1300,1,20,430066;61204971,61,6,2400,1500,1,10,3008;62560742,2021,2,300,300,800,8,27;62873545,61,12,5000,5000,2000,10,0;63101919,2021,6,2200,1400,2,20,0",
"63465535,2021,6,2400,1200,800,1,0;63612442,2021,7,2500,1600,1,1,100d;64463828,61,8,2200,2200,2000,10,0;64599569,61,9,-2,-2,20,20,0;65749035,2021,7,2500,1700,2000,2,2f;65961683,2021,5,-2,-2,10000,4,22;66165755,2021,8,2600,2000,20,20,2;66235877,61,5,2000,1200,2000,8,45;66818682,2021,6,2500,2000,2000,20,0;66889139,41,7,2600,2100,2000,8,0;66976526,2021,8,2800,1700,20,1,11;67030233,2021,10,4000,3000,2000,20,3f",
"67098114,2021,10,3300,3000,2,20,4b;67904682,2021,8,0,3000,20,20,0;67985943,61,7,2200,1950,80,1,1047;68319538,2021,5,2600,1800,80000,10,0;68597372,800021,4,1900,1500,20,1,58;68745629,61,8,2300,1600,80,4,3008;69031175,2021,7,2500,1500,200,20,33;69069911,800021,4,2100,1300,2000,1,0;69461394,2021,9,2900,2600,20,20,1;69514125,2021,8,2600,2100,4,10,10a;69610924,800021,3,2000,0,2000,2,48;70583986,2021,6,2000,1400,4000,2,2f",
"70681994,41,3,1200,900,1,8,0;70780151,2021,8,2700,2300,100000,20,45;70902743,2021,8,3000,2000,2000,20,1045;71594310,800001,4,2600,1900,100,1,1047;71616908,61,7,1950,2450,40,1,1047;71628381,61,7,2600,1300,100,1,0;72869010,41,6,2200,1800,8,20,0;72896720,2021,8,3000,2400,2000,20,b;72926163,61,7,2500,1000,1,10,93008;73483491,2021,8,2400,1000,20,8,1002;73580471,2021,7,2400,1800,2000,4,1123;74157028,61,8,2800,2100,20,10,93",
"74294676,800021,4,2400,2000,2000,4,504e;74416224,800021,3,2100,600,8000,20,0;74506079,61,10,-2,0,80000,10,3e;74703140,41,6,2100,1800,200,8,0;74711057,61,8,2500,2000,1,1,3008;74860293,2021,8,2600,2500,1,1,43;75326861,2021,7,2800,2300,8,20,0;75779210,2021,8,2800,1200,4,10,30;75923050,61,6,1200,500,20,1,0;75991898,2021,5,2000,1100,2000,4,39;76263644,61,10,3000,3000,1,20,0;76372778,800021,4,2100,1600,40,2,3a",
"76614340,61,6,2500,1300,80,1,1047;76774528,2021,8,2800,2000,2000,1,24;76891401,2021,5,2300,1800,40000,2,0;76913983,2021,6,2300,1000,200,20,33;77506119,2021,5,2200,1800,4000,10,0;78512663,61,9,3000,2500,1,4,93008;78734254,61,4,900,1100,1,2,1f;79229522,61,8,0,0,20,20,0;80032567,2021,7,2100,1800,10000,4,22;80071763,61,5,2000,1200,8,20,6d;80108118,2021,7,2200,1300,1,1,100d;80117527,800021,7,2600,2000,2,20,48",
"80159717,2021,7,2400,1700,2000,8,29;80516007,41,4,1500,1200,20000,2,0;80727036,41,5,2100,1300,20000,2,0;81003500,61,6,1900,1800,1,20,163008;81197327,61,5,1800,1000,1,2,3008;81330115,800021,3,3000,3000,100,2,48;81566151,61,7,2500,2000,1,4,93008;83121692,61,8,2800,2800,1,8,3008;83810690,2021,5,2100,400,1,1,100d;84013237,800021,4,2500,2000,1,10,107f0048;84243274,61,8,3000,2800,20,10,0;84766279,2021,5,2200,800,100000,8,10",
"85507811,61,7,2500,2000,1,10,93008;85684223,61,5,800,600,10,20,0;86099788,61,7,2350,2300,1,1,0;86137485,2021,5,2200,1800,8,20,0;86164529,41,6,2250,1900,40000,2,0;86346643,61,10,4500,3000,1,10,9;86676862,61,8,3500,2100,8,4,6008;86805855,61,6,2200,1500,1,20,0;87259077,2021,7,2400,1200,1,10,66;87751584,61,8,2600,1200,20,20,0;88643579,2021,8,2600,2100,2000,20,0;88820235,61,8,2500,2100,1,4,3008",
"89112729,41,5,1800,1400,20,1,0;89194103,2021,4,2200,1100,4000,10,35;89310929,2021,7,2600,2400,1000,8,37;90140980,61,6,0,3000,4000,10,f;90660762,41,8,3500,2000,2000,4,0;90953320,2021,5,2400,1800,2,20,27;90957527,61,7,2600,1500,10000,20,1019;91998119,61,8,2800,2600,20,10,0;92361635,2021,10,3200,2400,2000,1,24;93157004,2021,10,3200,1900,4,10,30;93353691,2021,7,2400,2100,1,1,0;93379652,61,7,2450,1400,1000,1,1047",
"93483212,2021,10,4000,3500,4,10,4b;94515289,2021,5,2500,2500,8,2,0;94566432,41,7,2300,2000,2000,10,0;94905343,41,6,2000,1700,8000,1,0;95144193,41,6,1900,1700,800,1,0;95453143,2021,8,3000,2500,2000,20,0;95526884,2021,9,3000,2500,100000,1,0;95952802,41,5,1800,1400,4000,1,0;95992081,800021,3,1800,1600,40,8,0;96029574,2021,8,3000,2600,2000,4,0;97170107,800021,2,1600,1000,2,8,0;97204936,2001,6,2600,800,1,1,0",
"97489701,2021,12,3500,3000,2000,20,0;97836203,2021,12,4000,4000,20,1,27;98502113,61,8,2900,2400,2,20,6e;98558751,3021,5,1900,0,2,10,27;98927491,61,6,2300,1800,20,4,16;99267150,61,12,5000,5000,2000,20,0;99551425,41,7,2400,2400,20,20,0;99724761,61,6,2400,2100,20,10,0;99916754,61,10,2800,2400,4000,1,2a"
}
local extraNoDirect={}
for _,id in ipairs({
	1945387,2111707,3642509,5128859,10526791,10920352,11502550,12652643,13108445,13293158,13857930,14017402,14225239,
	16304628,17032740,21113684,21947653,22061412,22160245,25119460,25366484,27346636,28677304,29343734,31111109,33574806,
	35809262,35952884,39402797,40101111,40418351,40854197,41436536,41517968,43378048,47737087,48156348,48996569,49352945,
	49597193,50282757,52031567,55171412,55615891,58147549,58332301,58859575,60493189,61204971,62873545,64599569,67985943,
	68745629,69461394,71616908,72926163,74711057,76614340,78512663,78734254,79229522,81003500,81197327,81566151,83121692,
	84243274,85507811,86346643,86676862,88820235,90957527,91998119,93379652,97836203,98502113,98927491,99267150,99724761,
}) do extraNoDirect[id]=true end
local extraCatalogCache=nil
function P.GetExtraCatalog()
	if extraCatalogCache then return extraCatalogCache end
	local list={}
	for _,chunk in ipairs(rawExtraCatalog) do
		for id,tp,lv,atk,df,rc,at,sc in chunk:gmatch("(%d+),(%x+),(%d+),(-?%d+),(-?%d+),(%x+),(%x+),(%x+)") do
			list[#list+1]={
				id=tonumber(id),tp=tonumber(tp,16),lv=tonumber(lv),
				atk=tonumber(atk),def=tonumber(df),race=tonumber(rc,16),
				attr=tonumber(at,16),sc=tonumber(sc,16)
			}
		end
	end
	extraCatalogCache=list
	return list
end
-- 额外卡组非正规特召失败确认（MR2 怪兽区空位、召唤条件限制与公开副本余量；常规失败不洗切额外）。
function P.ExtraSummonPred(p,pred,pos,st,ignoreCon,zoneCard)
	st=st or 0
	if not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if Duel.GetLocationCountFromEx(p,p,zoneCard)<=0 then return false end
	if P.Unknown(p,LOCATION_EXTRA)<=0 then return false end
	local counts=P.Counts(p)
	for _,m in ipairs(P.GetExtraCatalog()) do
		if (ignoreCon or st~=0 or not extraNoDirect[m.id]) and pred(m) then
			if P.Left(counts,m.id)>0 and P.CanSummon(p,m.id,pos or POS_FACEUP,st) then return true end
		end
	end
	return false
end
function P.ConfirmExtraSummonPred(p,pred,pos,st,ignoreCon,zoneCard)
	if P.ExtraSummonPred(p,pred,pos,st,ignoreCon,zoneCard) then P.Show(p,1-p,LOCATION_EXTRA) end
end
-- 额外卡组非特召动作失败确认（除外/送墓，如极光之奥罗拉、融合防御、额外之门；常规失败不洗切额外）。
function P.ConfirmExtraActionPred(p,viewer,act,pred)
	if P.Unknown(p,LOCATION_EXTRA)<=0 then return end
	if act=="remove" and not Duel.IsPlayerCanRemove(p) then return end
	if act=="grave" and not Duel.IsPlayerCanSendtoGrave(p) then return end
	local counts=P.Counts(p)
	for _,m in ipairs(P.GetExtraCatalog()) do
		if pred(m) and P.Left(counts,m.id)>0 then
			P.Show(p,viewer or (1-p),LOCATION_EXTRA)
			return
		end
	end
end
end

-- 1103 End Phase helpers. No global listeners or per-duel persistent state.
-- Only use these helpers for freshly created effects whose label is free.
Auxiliary.EP=Auxiliary.EP or {}
do
local EP=Auxiliary.EP

-- Card.RegisterEffect: nil/0/-1 are rejection paths on the pinned core.
-- The registration ID is copied into a label; the live FieldID may change.
function EP.RegisterCard(tc,te,forced,token,labelBefore)
	if token~=nil and (type(token)~="number" or token<=0) then return nil end
	local prelabel=token~=nil and labelBefore
	-- Do not relabel an already registered member on a rejected registration.
	if prelabel and te:GetHandler() then return nil end
	if prelabel then te:SetLabel(token) end
	local id=tc:RegisterEffect(te,forced)
	if type(id)~="number" or id<=0 then return nil end
	if token==nil then token=id end
	if not prelabel then te:SetLabel(token) end
	return token
end

local function match(hook,te)
	local lbl=hook:GetLabel()
	return lbl>0 and te:GetOwner()==hook:GetOwner() and te:GetLabel()==lbl
end

local function appendCard(out,seen,hook,tc,codes)
	for _,code in ipairs(codes) do
		for _,te in ipairs({tc:IsHasEffect(code)}) do
			if not seen[te] and te:GetHandler()==tc and match(hook,te) then
				seen[te]=true
				out[#out+1]=te
			end
		end
	end
end

function EP.CardEffects(hook,tc,codes,valid)
	local out={}
	if tc and (not valid or valid(tc)) then appendCard(out,{},hook,tc,codes) end
	return out
end

function EP.GroupEffects(hook,cards,codes)
	local out,seen={},{}
	for tc in aux.Next(cards) do appendCard(out,seen,hook,tc,codes) end
	return out
end

-- Only for player-target auras, not EVENT_TO_HAND or other listeners.
function EP.PlayerEffects(hook,players,codes)
	local out,seen={},{}
	for _,p in ipairs(players) do
		for _,code in ipairs(codes) do
			for _,te in ipairs({Duel.IsPlayerAffectedByEffect(p,code)}) do
				if not seen[te] and match(hook,te) then
					seen[te]=true
					out[#out+1]=te
				end
			end
		end
	end
	return out
end

-- For independent, freshly enumerated effects only. Do not retain this array
-- across events, or pass effects which can destroy another member on Reset.
function EP.ResetEffects(effects)
	for _,te in ipairs(effects) do te:Reset() end
	return #effects
end

function EP.Hint(hook,tp,description)
	Duel.HintSelection(Group.FromCards(hook:GetHandler()))
	Duel.Hint(HINT_OPSELECTED,1-tp,description or 1162)
end

function EP.NewPhase(source,spec)
	local hook=Effect.CreateEffect(source)
	hook:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	hook:SetCode(EVENT_PHASE+PHASE_END)
	hook:SetProperty(spec.property or EFFECT_FLAG_CANNOT_DISABLE)
	hook:SetReset(spec.reset,spec.count or 1)
	hook:SetCountLimit(spec.countLimit or 1)
	hook:SetDescription(spec.description or 1162)
	if spec.range then hook:SetRange(spec.range) end
	if spec.labels then hook:SetLabel(table.unpack(spec.labels)) end
	if spec.card then hook:SetLabelObject(spec.card) end
	if spec.condition then hook:SetCondition(spec.condition) end
	hook:SetOperation(spec.operation)
	return hook
end

-- Field-only registration has no success return. Caller supplies valid source
-- and player; card-bound hooks keep their explicit range and reset masks.
function EP.RegisterPhase(hook,tp,hostCard,forced)
	if hostCard then
		local id=hostCard:RegisterEffect(hook,forced)
		return type(id)=="number" and id>0
	end
	if tp~=0 and tp~=1 then return false end
	Duel.RegisterEffect(hook,tp)
	return hook:GetFieldID()>0
end

local function phaseSpec(opts,collect)
	return {
		reset=opts.reset, count=opts.count, description=opts.description,
		property=opts.property, countLimit=opts.countLimit, range=opts.range,
		condition=function(hook,tp,eg,ep,ev,re,r,rp)
			if opts.due and not opts.due(hook,tp,eg,ep,ev,re,r,rp) then return false end
			return #collect(hook,tp)>0
		end,
		operation=function(hook,tp)
			if EP.ResetEffects(collect(hook,tp))>0 then
				EP.Hint(hook,tp,opts.hintDescription)
			end
		end
	}
end

function EP.ScheduleSingle(source,tp,tc,token,codes,opts)
	if type(token)~="number" or token<=0 then return false end
	local spec=phaseSpec(opts,function(hook)
		return EP.CardEffects(hook,hook:GetLabelObject(),codes,opts.valid)
	end)
	spec.labels=opts.labels or {token}
	spec.card=tc
	local hook=EP.NewPhase(source,spec)
	return EP.RegisterPhase(hook,tp,opts.hostCard,opts.forced)
end

-- For older templates whose members were registered before the phase hook.
-- The supplied token is the first positive member-registration ID.
function EP.ScheduleGroup(source,tp,token,codes,opts)
	if type(token)~="number" or token<=0 then return false end
	local spec=phaseSpec(opts,function(hook,p)
		return EP.GroupEffects(hook,opts.cards(p),codes)
	end)
	spec.labels=opts.labels or {token}
	return EP.RegisterPhase(EP.NewPhase(source,spec),tp)
end

-- Preserve existing group template's hook-before-members registration order.
-- Return the hook only for the immediate operation; never retain it.
function EP.BeginGroup(source,tp,codes,opts)
	local spec=phaseSpec(opts,function(hook,p)
		return EP.GroupEffects(hook,opts.cards(p),codes)
	end)
	local hook=EP.NewPhase(source,spec)
	if not EP.RegisterPhase(hook,tp) then return nil,nil end
	local token=hook:GetFieldID()
	if token<=0 then return nil,nil end
	hook:SetLabel(token)
	return hook,token
end

function EP.FinishGroup(hook,successCount)
	if hook and successCount==0 then hook:Reset() end
end
end
