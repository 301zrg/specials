--究極恐獣
function c15894048.initial_effect(c)
	--2011勘误前(wiki age=48)：自己战斗阶段开始时表侧在场，对方有未战斗过的怪兽时必须最先攻击并对对方全部怪兽各攻击1次
	--统一以 EVENT_BATTLED 记录已交战对象：同时正确覆盖 08/10/01(空场直攻吃格斯后继续打完格斯与衍生物) 与 10/08/15(被魔法筒无效攻击后仍可再次攻击原怪兽或其他怪兽)
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e0:SetCode(EVENT_PHASE_START+PHASE_BATTLE_START)
	e0:SetRange(LOCATION_MZONE)
	e0:SetCondition(c15894048.bpcon)
	e0:SetOperation(c15894048.bpop)
	c:RegisterEffect(e0)
	--attack
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_FIRST_ATTACK)
	e1:SetCondition(c15894048.facon)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_MUST_ATTACK)
	e2:SetCondition(c15894048.facon)
	c:RegisterEffect(e2)
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_SINGLE)
	e3:SetCode(EFFECT_EXTRA_ATTACK)
	e3:SetCondition(c15894048.facon)
	e3:SetValue(c15894048.atval)
	c:RegisterEffect(e3)
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE)
	e4:SetCode(EFFECT_CANNOT_DIRECT_ATTACK)
	e4:SetCondition(c15894048.facon)
	c:RegisterEffect(e4)
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_SINGLE)
	e5:SetCode(EFFECT_CANNOT_SELECT_BATTLE_TARGET)
	e5:SetCondition(c15894048.facon)
	e5:SetValue(c15894048.attg)
	c:RegisterEffect(e5)
	if not c15894048.global_check then
		c15894048.global_check=true
		c15894048[0]=0
		c15894048[1]=0
		local ge1=Effect.CreateEffect(c)
		ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge1:SetCode(EVENT_ATTACK_ANNOUNCE)
		ge1:SetOperation(c15894048.checkop)
		Duel.RegisterEffect(ge1,0)
		local ge2=Effect.CreateEffect(c)
		ge2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge2:SetCode(EVENT_PHASE_START+PHASE_BATTLE_START)
		ge2:SetOperation(c15894048.clear)
		Duel.RegisterEffect(ge2,0)
		local ge3=Effect.CreateEffect(c)
		ge3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge3:SetCode(EVENT_BATTLED)
		ge3:SetOperation(c15894048.markop)
		Duel.RegisterEffect(ge3,0)
	end
end
function c15894048.bpcon(e,tp,eg,ep,ev,re,r,rp)
	return Duel.GetTurnPlayer()==tp and e:GetHandler():IsFaceup()
end
function c15894048.bpop(e,tp,eg,ep,ev,re,r,rp)
	e:GetHandler():RegisterFlagEffect(15894049,RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_BATTLE,0,1)
end
function c15894048.checkop(e,tp,eg,ep,ev,re,r,rp)
	local tc=eg:GetFirst()
	if c15894048[tc:GetControler()]==0 then
		c15894048[tc:GetControler()]=1
		tc:RegisterFlagEffect(15894048,RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_BATTLE,0,1)
	elseif tc:GetFlagEffect(15894048)==0 then
		c15894048[tc:GetControler()]=2
	end
end
function c15894048.markop(e,tp,eg,ep,ev,re,r,rp)
	local a=Duel.GetAttacker()
	local d=Duel.GetAttackTarget()
	if a and d and a:GetFlagEffect(15894048)>0 and a:GetFlagEffect(15894049)>0 then
		--减去 RESET_TURN_SET：与 core 的 fieldid_r 保持一致，同战阶被月之书盖放不重置“已战斗过”记录
		d:RegisterFlagEffect(15894051,RESET_EVENT+RESETS_STANDARD-RESET_TURN_SET+RESET_PHASE+PHASE_BATTLE,0,1,a:GetFieldID())
	end
end
function c15894048.clear(e,tp,eg,ep,ev,re,r,rp)
	c15894048[0]=0
	c15894048[1]=0
end
function c15894048.unattacked(c,fid)
	return c:GetFlagEffectLabel(15894051)~=fid
end
function c15894048.facon(e)
	local c=e:GetHandler()
	local tp=e:GetHandlerPlayer()
	return c:GetFlagEffect(15894049)>0
		and c15894048[tp]==c:GetFlagEffect(15894048)
		and Duel.IsExistingMatchingCard(c15894048.unattacked,tp,0,LOCATION_MZONE,1,nil,c:GetFieldID())
end
function c15894048.atval(e)
	return e:GetHandler():GetAttackAnnouncedCount()
end
function c15894048.attg(e,c)
	return c:GetFlagEffectLabel(15894051)==e:GetHandler():GetFieldID()
end
