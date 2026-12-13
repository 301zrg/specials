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
		--仪式通用工厂的非公开信息确认包装（procedure.lua 在 utility.lua 之后加载，故在首次注册时懒初始化）
		if Auxiliary.ProofRitualInit then Auxiliary.ProofRitualInit(c, e) end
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
function P.CanSummon(p,id,pos,st)
	-- 奇迹反转士已有表侧同名时不能再出。
	if id==131182 and Duel.IsExistingMatchingCard(function(c)
		return c:IsFaceup() and c:IsCode(id)
	end,p,LOCATION_ONFIELD,0,1,nil) then return false end
	for _,en in ipairs(aux.__kinshi_list or {}) do
		if en.code==id and aux.KinshiAlive(en) then return false end
	end
	return Duel.IsPlayerCanSpecialSummonMonster(p,id,nil,nil,nil,nil,nil,nil,nil,pos or POS_FACEUP,p,st or 0)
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

-- 1103 常规可被剑斗兽换出的 15 只主卡组剑斗兽（亚历山大仅双斗、斯巴达克斯仅重斗可出）。
P.GBBase={
	612115,2067935,2619149,4253484,5975022,25924653,29590752,31247589,
	41470137,50893987,57731460,65984457,77642288,78868776,90582719,
}

-- 1103 全池 33 张仪式怪兽与 31 张通用仪式魔法映射。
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
	if Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_TO_HAND) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	return hasRemaining(p,ids,exclude,need)
end
function P.ConfirmDeckSearch(p,viewer,ids,exclude,need)
	if P.CanSearch(p,ids,exclude,need) then P.Show(p,viewer or (1-p),LOCATION_DECK) end
end

function P.CanDeckGrave(p,ids,exclude,need)
	need=need or 1
	if not Duel.IsPlayerCanSendtoGrave(p) then return false end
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

-- 主卡组特召（精确小集合）：支持指定数量 need 与异名排除 exclude。
function P.DeckSummonCount(p,ids,need,pos,exclude)
	need=need or 1
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,id in ipairs(ids) do
		if id~=exclude then
			local left=P.Left(counts,id)
			if left>0 and P.CanSummon(p,id,pos) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmDeckSummon(p,ids,pos,exclude,need)
	if P.DeckSummonCount(p,ids,need or 1,pos,exclude) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 主卡组特召（大集合代表卡）：按代表卡试算种族/属性/特召封锁，不依赖完整全表。
function P.DeckSummonSamples(p,samples,need,pos)
	need=need or 1
	if P.Locked(1149109) then return false end
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_DECK)<need then return false end
	if not samples then return true end
	for _,id in ipairs(samples) do
		if P.CanSummon(p,id,pos) then return true end
	end
	return false
end
function P.ConfirmDeckSummonSamples(p,samples,pos,need)
	if P.DeckSummonSamples(p,samples,need or 1,pos) then P.Show(p,1-p,LOCATION_DECK) end
end

-- 手牌特召（精确小集合 / 大集合代表卡）。
function P.HandSummon(p,ids,pos,exclude,need)
	need=need or 1
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_HAND)<need then return false end
	local counts=P.Counts(p)
	local total=0
	for _,id in ipairs(ids) do
		if id~=exclude then
			local left=P.Left(counts,id)
			if left>0 and P.CanSummon(p,id,pos) then
				total=total+left
				if total>=need then return true end
			end
		end
	end
	return false
end
function P.ConfirmHandSummon(p,ids,pos,exclude,need)
	if P.HandSummon(p,ids,pos,exclude,need) then P.Show(p,1-p,LOCATION_HAND) end
end
function P.HandSummonSamples(p,samples,pos,need)
	need=need or 1
	if need>1 and Duel.IsPlayerAffectedByEffect(p,59822133) then return false end
	if Duel.GetLocationCount(p,LOCATION_MZONE)<need or not Duel.IsPlayerCanSpecialSummon(p) then return false end
	if P.Unknown(p,LOCATION_HAND)<need then return false end
	if not samples then return true end
	for _,id in ipairs(samples) do
		if P.CanSummon(p,id,pos) then return true end
	end
	return false
end
function P.ConfirmHandSummonSamples(p,samples,pos,need)
	if P.HandSummonSamples(p,samples,pos,need) then P.Show(p,1-p,LOCATION_HAND) end
end

-- 手牌+主卡组跨区特召：分别判断两区（如卡组封锁只封主组不封手牌），分开确认不混发。
function P.ConfirmHandDeckSummon(p,ids,pos,exclude)
	if P.HandSummon(p,ids,pos,exclude,1) then P.Show(p,1-p,LOCATION_HAND) end
	if P.DeckSummonCount(p,ids,1,pos,exclude) then P.Show(p,1-p,LOCATION_DECK) end
end
function P.ConfirmHandDeckSummonSamples(p,samples,pos)
	if P.HandSummonSamples(p,samples,pos,1) then P.Show(p,1-p,LOCATION_HAND) end
	if P.DeckSummonSamples(p,samples,1,pos) then P.Show(p,1-p,LOCATION_DECK) end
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

-- 群雄割据(90846359) × 剑斗兽 / 御前试合(53334471) × 孤火花：
-- 支付离场费用前记录受限种族/属性；结算换出异族/异属性时向对方确认卡组。
function P.TagLockCost(p,c,trapCode)
	if not c or not P.Locked(trapCode) then return 0 end
	local other=Duel.IsExistingMatchingCard(function(tc)
		return tc:IsFaceup() and tc:IsStatus(STATUS_EFFECT_ENABLED)
	end,p,LOCATION_MZONE,0,1,c)
	if other then return 0 end
	if trapCode==53334471 then return c:GetAttribute() end
	return c:GetRace()
end
function P.TagLockConfirm(p,oldVal,g,isAttr)
	if not oldVal or oldVal==0 or not g then return end
	local diff=false
	if aux.GetValueType(g)=="Card" then
		diff=(isAttr and g:GetAttribute() or g:GetRace())~=oldVal
	else
		for tc in aux.Next(g) do
			if (isAttr and tc:GetAttribute() or tc:GetRace())~=oldVal then diff=true break end
		end
	end
	if diff then P.Show(p,1-p,LOCATION_DECK) end
end

-- 通用仪式工厂(31 张)结算失败确认：先判公开封锁与手牌仪式怪兽可能性，
-- 确认手牌后仅在手牌确有合法仪式怪兽且存在可解放里侧盖怪时再确认己方盖怪。
function P.Ritual(e,p,filter,mat_filter,rids,allowSet)
	if not Duel.IsPlayerCanSpecialSummon(p) then return end
	if Duel.GetFieldGroupCount(p,LOCATION_HAND,0)==0 then return end
	local hasFree=Duel.GetLocationCount(p,LOCATION_MZONE)>0
	local canRel=Duel.IsExistingMatchingCard(Card.IsReleasable,p,LOCATION_MZONE,0,1,nil)
	if not hasFree and not canRel then return end
	local code=e:GetHandler():GetOriginalCode()
	rids=rids or ritualMap[code] or allRituals
	local function validRitual(c)
		return bit.band(c:GetType(),0x81)==0x81
			and (not filter or filter(c,e,p,false))
			and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,p,false,true)
	end
	local hand=Duel.GetFieldGroup(p,LOCATION_HAND,0)
	local knownValid=hand:IsExists(function(c) return P.Known(c) and validRitual(c) end,1,nil)
	local unkHand=P.Unknown(p,LOCATION_HAND)>0
	local possibleUnk=false
	if unkHand then
		local counts=P.Counts(p)
		for _,id in ipairs(rids) do
			if P.Left(counts,id)>0 and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_RITUAL) then
				possibleUnk=true
				break
			end
		end
	end
	if not knownValid and not possibleUnk then return end
	if unkHand then
		P.Show(p,1-p,LOCATION_HAND)
	end
	if allowSet==false then return end
	if not hand:IsExists(validRitual,1,nil) then return end
	local sets=Duel.GetMatchingGroup(function(c)
		return c:IsFacedown() and c:IsReleasable() and (not mat_filter or mat_filter(c,e,p))
	end,p,LOCATION_MZONE,0,nil)
	if sets:GetCount()>0 then
		P.Show(p,1-p,LOCATION_MZONE)
	end
end

-- 高等仪式术(46052429)结算失败确认：先判公开信息；若已有公开仪式怪兽直接查主组，
-- 否则先查手牌，手牌确有合法仪式怪兽才查非空主组；绝不查额外与场怪。
function P.RitualHigh(e,p)
	if Duel.GetLocationCount(p,LOCATION_MZONE)<=0 or not Duel.IsPlayerCanSpecialSummon(p)
		or not Duel.IsPlayerCanSendtoGrave(p) then return end
	if Duel.GetFieldGroupCount(p,LOCATION_HAND,0)==0 or P.Unknown(p,LOCATION_DECK)==0 then return end
	local function validRitual(c)
		return bit.band(c:GetType(),0x81)==0x81
			and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,p,false,true)
	end
	local hand=Duel.GetFieldGroup(p,LOCATION_HAND,0)
	local knownValid=hand:IsExists(function(c) return P.Known(c) and validRitual(c) end,1,nil)
	if knownValid then
		P.Show(p,1-p,LOCATION_DECK)
		return
	end
	if P.Unknown(p,LOCATION_HAND)==0 then return end
	local counts=P.Counts(p)
	local possible=false
	for _,id in ipairs(allRituals) do
		if P.Left(counts,id)>0 and P.CanSummon(p,id,POS_FACEUP,SUMMON_TYPE_RITUAL) then
			possible=true
			break
		end
	end
	if not possible then return end
	P.Show(p,1-p,LOCATION_HAND)
	if hand:IsExists(validRitual,1,nil) then
		P.Show(p,1-p,LOCATION_DECK)
	end
end

-- 懒包装 procedure.lua 的 AddRitualProcUltimate，零单卡侵入覆盖 31 张通用仪式魔法。
function Auxiliary.ProofRitualInit(c,e)
	if not Auxiliary.__proof_ritual_hooked and Auxiliary.AddRitualProcUltimate then
		Auxiliary.__proof_ritual_hooked=true
		local base_add=Auxiliary.AddRitualProcUltimate
		Auxiliary.AddRitualProcUltimate=function(rc,filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
			local orig_extra=extra_operation
			local wrapped_extra=function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2,tc,mat)
				if orig_extra then orig_extra(e2,tp2,eg2,ep2,ev2,re2,r2,rp2,tc,mat) end
				if not tc then P.Ritual(e2,tp2,filter,mat_filter) end
			end
			local eff=base_add(rc,filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,pause,wrapped_extra,extra_target)
			if eff then
				Auxiliary.__proof_ritual_effs=Auxiliary.__proof_ritual_effs or setmetatable({},{__mode="k"})
				Auxiliary.__proof_ritual_effs[eff]=true
			end
			return eff
		end
	end
	-- 首卡兜底：若对局第一张加载的卡恰为通用仪式魔法且其激活效果在包装前创建，则补包其 operation。
	if c and e and ritualMap[c:GetOriginalCode()] and e:IsHasType(EFFECT_TYPE_ACTIVATE) then
		local wrapped=Auxiliary.__proof_ritual_effs and Auxiliary.__proof_ritual_effs[e]
		if not wrapped then
			Auxiliary.__proof_ritual_effs=Auxiliary.__proof_ritual_effs or setmetatable({},{__mode="k"})
			Auxiliary.__proof_ritual_effs[e]=true
			local orig_op=e:GetOperation()
			if orig_op then
				e:SetOperation(function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
					local before=Auxiliary.GetActivityCountRaw and Auxiliary.GetActivityCountRaw(tp2,ACTIVITY_SPSUMMON) or Duel.GetActivityCount(tp2,ACTIVITY_SPSUMMON)
					orig_op(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
					local after=Auxiliary.GetActivityCountRaw and Auxiliary.GetActivityCountRaw(tp2,ACTIVITY_SPSUMMON) or Duel.GetActivityCount(tp2,ACTIVITY_SPSUMMON)
					if after<=before then
						P.Ritual(e2,tp2,nil,nil)
					end
				end)
			end
		end
	end
end
end
