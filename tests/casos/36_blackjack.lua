-- Retrasa la entrega del estado anterior hasta después de solicitar la mano.
local h = dofile("harness.lua")
local a,b = h.Client("Dealer",1), h.Client("Player",3)
h.Login(a); h.Login(b); h.Settle(45,.25)
local n = b.ns
for i=1,20 do h.Fire(b,"QUEST_TURNED_IN",1,100,0) end
n.Flush(); h.Settle(10)
local run, finish = n.RunSliced
n.RunSliced = function(fn, done, ...)
  n.RunSliced = run
  return run(fn, function(ok,base,state)
    finish = function() done(ok,base,state) end
  end,...)
end
n.Recompute()
for _=1,50 do if finish then break end h.Advance(.05) end
assert(finish)
assert(n.BJStart(10))
n.Recompute()
finish()
check(n.BJPending() and not n.MyBJ() and not n.LastBJ(), 'un cálculo anterior no confirma el nuevo reparto')
n.Recompute()
h.Settle(3)
check(not n.BJPending() and (n.MyBJ() or n.LastBJ()), 'el cálculo siguiente confirma la mano')
