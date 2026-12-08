-- ライトロード・モンク エイリン
function c44178886.initial_effect(c)
    -- to deck
    local e1 = Effect.CreateEffect(c)
    e1:SetDescription(aux.Stringid(44178886, 0))
    e1:SetCategory(CATEGORY_TODECK)
    e1:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_TRIGGER_F)
    e1:SetCode(EVENT_BATTLE_CONFIRM)
    e1:SetTarget(c44178886.targ)
    e1:SetOperation(c44178886.op)
    c:RegisterEffect(e1)
    local e2 = Effect.CreateEffect(c)
    e2:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    e2:SetCategory(CATEGORY_DECKDES)
    e2:SetDescription(aux.Stringid(44178886, 1))
    e2:SetCode(EVENT_PHASE + PHASE_END)
    e2:SetRange(LOCATION_MZONE)
    e2:SetCountLimit(1000)
    e2:SetCondition(c44178886.discon)
    e2:SetTarget(c44178886.distg)
    e2:SetOperation(c44178886.disop)
    c:RegisterEffect(e2)
    -- 监听堆墓效果被发动无效时去掉已发动标记
    local e3 = Effect.CreateEffect(c)
    e3:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS) -- 设置为连续效果
    e3:SetCode(EVENT_CHAIN_NEGATED) -- 特殊监听链被无效事件
    e3:SetRange(LOCATION_MZONE) -- 此效果以字段上存在为范围
    e3:SetOperation(c44178886.disflagcheck) -- 触发时，调用 negated_check 函数
    e3:SetLabelObject(e2)
    c:RegisterEffect(e3)
end
function c44178886.targ(e, tp, eg, ep, ev, re, r, rp, chk)
    local t = Duel.GetAttackTarget()
    if chk == 0 then
        return Duel.GetAttacker() == e:GetHandler() and t ~= nil and not t:IsAttackPos() and t:IsAbleToDeck()
    end
    Duel.SetOperationInfo(0, CATEGORY_TODECK, t, 1, 0, 0)
end

-- Suppress only the original delayed FLIP of the monster actually returned.
function c44178886.aclimit(e,re,tp)
    return re:IsActiveType(TYPE_MONSTER) and re:GetCode()==EVENT_FLIP
        and re:GetHandler()==e:GetLabelObject()
end
function c44178886.op(e,tp,eg,ep,ev,re,r,rp)
    local c=e:GetHandler()
    local t=Duel.GetAttackTarget()
    if not (Duel.GetAttacker()==c and t and t:IsRelateToBattle()
        and not t:IsAttackPos() and t:IsAbleToDeck()) then return end

    local oldtp=t:GetControler()
    local te=c44178886.attach_temp_todeck_flip(e,t,oldtp)
    local different_owner=oldtp~=t:GetOwner()
    if te and not different_owner then
        t:RegisterEffect(te)
    end
    local moved=Duel.SendtoDeck(t,nil,SEQ_DECKSHUFFLE,REASON_EFFECT)
    if not te then return end
    if moved==0 or not t:IsLocation(LOCATION_DECK) then
        if not different_owner then te:Reset() end
        t:ResetFlagEffect(44178886)
        return
    end

    -- A pending native FLIP may still exist, but only this card was replaced.
    local e1=Effect.CreateEffect(c)
    e1:SetType(EFFECT_TYPE_FIELD)
    e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
    e1:SetCode(EFFECT_CANNOT_ACTIVATE)
    e1:SetTargetRange(1,1)
    e1:SetLabelObject(t)
    e1:SetValue(c44178886.aclimit)
    e1:SetReset(RESET_PHASE+PHASE_DAMAGE)
    Duel.RegisterEffect(e1,tp)

    -- Native TO_DECK assigns the deck owner's player. Only in the
    -- cross-controller case enqueue the clone with the original controller.
    if different_owner then
        local prop,prop2=te:GetProperty()
        te:SetProperty(prop|EFFECT_FLAG_EVENT_PLAYER,prop2)
        t:RegisterEffect(te)
        Duel.RaiseSingleEvent(t,EVENT_TO_DECK,e,REASON_EFFECT,tp,oldtp,0)
    end
end
function c44178886.attach_temp_todeck_flip(e,t,oldtp)
    if not (t and t.GetFlipEffect) then return nil end
    local fe=t:GetFlipEffect()
    if not fe or bit.band(t:GetBattlePosition(),POS_FACEUP)~=0 then return nil end
    if t:GetFlagEffect(44178886)~=0 then return nil end

    local te=fe:Clone()
    te:SetCode(EVENT_TO_DECK)
    -- Also expire if the activation is declined/negated or the operation never runs.
    te:SetReset(RESET_PHASE+PHASE_DAMAGE)
    t:RegisterFlagEffect(44178886,RESET_PHASE+PHASE_DAMAGE,0,1)
    if t:IsHasEffect(EFFECT_DISABLE_EFFECT)~=nil then
        t:RegisterFlagEffect(44178886,RESET_PHASE+PHASE_DAMAGE,0,1)
    end

    local oldcon=te:GetCondition()
    te:SetCondition(function(e2,tp2,eg,ep,ev,re,r,rp)
        if re~=e or bit.band(r,REASON_EFFECT)==0 then return false end
        return not oldcon or oldcon(e2,oldtp,eg,ep,ev,re,r,rp)
    end)

    local oldtg=te:GetTarget()
    te:SetTarget(function(e2,tp2,eg,ep,ev,re,r,rp,chk,chkc)
        -- The original on-field monster has already left the field.
        -- Keep the pending candidate relation for the Core's activation check,
        -- then remove the artificial handler relation at actual activation.
        if chk~=0 and not chkc then
            t:ReleaseEffectRelation(e2)
        end
        if oldtg then return oldtg(e2,tp2,eg,ep,ev,re,r,rp,chk,chkc) end
        return chk==0 and not chkc
    end)

    local oldop=te:GetOperation()
    te:SetOperation(function(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
        if t:GetFlagEffect(44178886)>1 then
            Duel.NegateEffect(0)
        elseif oldop then
            oldop(e2,tp2,eg2,ep2,ev2,re2,r2,rp2)
        end
        te:Reset()
        t:ResetFlagEffect(44178886)
    end)
    return te
end

function c44178886.discon(e, tp, eg, ep, ev, re, r, rp)
    local c = e:GetHandler()
    local fid = c:GetFieldID()
    return tp == Duel.GetTurnPlayer() and c:GetFlagEffect(fid) == 0
end
function c44178886.distg(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return true
    end
    Duel.SetOperationInfo(0, CATEGORY_DECKDES, nil, 0, tp, 3)
    local c = e:GetHandler()
    local fid = c:GetFieldID()
    c:RegisterFlagEffect(fid, RESET_EVENT + RESETS_STANDARD + RESET_PHASE + PHASE_END, 0, 1)
end
function c44178886.disop(e, tp, eg, ep, ev, re, r, rp)
    Duel.DiscardDeck(tp, 3, REASON_EFFECT)
end
function c44178886.disflagcheck(e, tp, eg, ep, ev, re, r, rp)
    local c = e:GetHandler()
    local fid = c:GetFieldID()
    if e:GetLabelObject():GetFieldID() == re:GetFieldID() then
        c:ResetFlagEffect(fid)
    end
end
