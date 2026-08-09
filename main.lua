-- Pokerus: a Gen 2 mechanic. A wild battle has a small chance to infect
-- your lead Pokemon; an infected (or since-cured) Pokemon earns double
-- stat experience from every source that pays it -- fighting, EXP Share,
-- bench passes, whatever split the vanilla game or another mod hands out
-- -- and it spreads to its immediate party neighbors after each battle.
-- After a few battles the infection runs its course: spreading and the
-- countdown stop, but the doubled stat exp is permanent, and a cured
-- Pokemon can never catch it again.
--
-- mon.extra.pokerus = { state = "infected" | "cured", daysLeft = N } lives
-- in the mon's own extra bag, so it travels with trades, box storage and
-- link play like any other per-mon field (src/link/Protocol.lua plainCopy
-- carries mon.extra whole; a peer without this mod keeps it untouched).
--
-- Doubling is snapshot-based, not hook-based: mon.statExp is captured for
-- every already-boosted party member at battle.started and compared again
-- at battle.ended, so it doubles whatever total a battle actually paid
-- regardless of which mod's split logic produced it (see the doubleParty
-- comment below for the one case this can still miss).

local api = {}

api.INFECT_DENOM = 300
api.MIN_DAYS, api.MAX_DAYS = 1, 4
api.INFECT_MESSAGE = "A rare virus has\ninfected your lead\nPOKéMON! POKERUS!"

-- OPTIONS row ladder for INFECT RATE: a stored value is a multiplier
-- applied to 1/INFECT_DENOM (values[1] is the default vanilla-accurate
-- rate, and where an unrecognised stored value falls back to)
api.RATE_MULTIPLIERS = { 1, 2, 5, 10 }
api.RATE_LABELS = { "NORMAL", "2X", "5X", "10X" }

local function rnd(rng, ...)
  return (rng or math.random)(...)
end

function api.hasPokerus(mon)
  return (mon and mon.extra and mon.extra.pokerus) ~= nil
end

function api.isContagious(mon)
  local p = mon and mon.extra and mon.extra.pokerus
  return p ~= nil and p.state == "infected"
end

-- both "infected" and "cured" keep the doubled stat exp -- only spreading
-- and the countdown stop once it cures
function api.isBoosted(mon)
  return api.hasPokerus(mon)
end

function api.infect(mon, rng)
  mon.extra = mon.extra or {}
  mon.extra.pokerus = { state = "infected", daysLeft = rnd(rng, api.MIN_DAYS, api.MAX_DAYS) }
end

-- called at the start of a wild battle; a mon that has ever had it
-- (infected or cured) is immune to catching it again. `opts.always` (the
-- ALWAYS INFECT OPTIONS row) bypasses the roll outright for testing;
-- `opts.rate` (the INFECT RATE row) is a multiplier on 1/INFECT_DENOM
function api.rollInfection(mon, rng, opts)
  if not mon or api.hasPokerus(mon) then return false end
  opts = opts or {}
  if not opts.always then
    local denom = math.max(1, math.floor(api.INFECT_DENOM / (opts.rate or 1)))
    if rnd(rng, denom) ~= 1 then return false end
  end
  api.infect(mon, rng)
  return true
end

-- contagious party members infect their immediate neighbors (one slot up,
-- one slot down) that have never had it; call before tick() so an
-- infection still spreads on the battle it is about to cure on
function api.spread(party, rng)
  party = party or {}
  local sources = {}
  for i, mon in ipairs(party) do
    if api.isContagious(mon) then sources[#sources + 1] = i end
  end
  for _, i in ipairs(sources) do
    for _, j in ipairs({ i - 1, i + 1 }) do
      local neighbor = party[j]
      if neighbor and not api.hasPokerus(neighbor) then
        api.infect(neighbor, rng)
      end
    end
  end
end

-- ages every infected party member by one battle (the closest thing Gen 1
-- has to a day, with no in-game clock to hook); a mon that reaches zero
-- cures -- it keeps the boost forever but stops spreading and ticking
function api.tick(party)
  for _, mon in ipairs(party or {}) do
    local p = mon.extra and mon.extra.pokerus
    if p and p.state == "infected" then
      p.daysLeft = p.daysLeft - 1
      if p.daysLeft <= 0 then
        p.state, p.daysLeft = "cured", 0
      end
    end
  end
end

-- snapshot every boosted party member's statExp; diffed back in
-- doubleParty once the battle is over
function api.snapshotParty(party)
  local snap = {}
  for _, mon in ipairs(party or {}) do
    if api.isBoosted(mon) and mon.statExp then
      local copy = {}
      for key, value in pairs(mon.statExp) do copy[key] = value end
      snap[mon] = copy
    end
  end
  return snap
end

-- doubles whatever each snapshotted mon actually gained this battle: the
-- delta between the battle.started snapshot and the current statExp.
-- Robust to any split a mod chooses (EXP Share's GEN 5+/BALANCED/AVERAGE
-- modes all still route real gains through the vanilla stat-exp loop) --
-- the one gap is a hook that adds stat exp outside a battle entirely
-- (there is no such seam in the engine today).
function api.doubleParty(snap)
  for mon, before in pairs(snap or {}) do
    if mon.statExp then
      for key, value in pairs(mon.statExp) do
        local delta = value - (before[key] or 0)
        if delta > 0 then
          mon.statExp[key] = math.min(65535, value + delta)
        end
      end
    end
  end
end

return function(mod)
  local SummaryMenu = require("src.ui.SummaryMenu")
  local snapshots = {}

  local function getRateMultiplier()
    local rate = mod.save:get("rate", api.RATE_MULTIPLIERS[1])
    for _, r in ipairs(api.RATE_MULTIPLIERS) do
      if r == rate then return rate end
    end
    return api.RATE_MULTIPLIERS[1]
  end

  mod.events:on("battle.started", function(ev)
    local battle = ev and ev.battle
    if not battle then return end
    if ev.kind == "wild" and battle.player and battle.player.mon then
      local opts = { always = mod.save:get("always", false), rate = getRateMultiplier() }
      if api.rollInfection(battle.player.mon, nil, opts) then
        battle:say(api.INFECT_MESSAGE)
      end
    end
    local party = battle.game and battle.game.save and battle.game.save.party
    snapshots[battle] = party and api.snapshotParty(party) or nil
  end)

  mod.events:on("battle.ended", function(ev)
    local battle = ev and ev.battle
    if not battle then return end
    local snap = snapshots[battle]
    snapshots[battle] = nil
    if snap then api.doubleParty(snap) end
    local party = battle.game and battle.game.save and battle.game.save.party
    if not party then return end
    api.spread(party)
    api.tick(party)
  end)

  -- ------- summary page 1: a small virus badge in the cell directly under
  -- the name's first letter -- (72,16), an 8x8 spot nothing else draws into
  -- (printLevel starts three columns right at tx=14, and the stats box
  -- below doesn't start until y=64). Yellow, pulsing while contagious;
  -- yellow, static once cured, same read as the mod's own state split.
  local origSummaryDraw = SummaryMenu.draw
  function SummaryMenu:draw(...)
    origSummaryDraw(self, ...)
    if self.page ~= 1 or not api.hasPokerus(self.mon) then return end
    local contagious = api.isContagious(self.mon)
    local prev = { love.graphics.getColor() }
    if contagious then
      local pulse = 0.55 + 0.45 * math.sin(love.timer.getTime() * 6)
      love.graphics.setColor(1, 0.85, 0.1, pulse)
    else
      love.graphics.setColor(1, 0.85, 0.1, 0.85)
    end
    local x, y = 72, 16
    love.graphics.rectangle("fill", x + 3, y + 1, 2, 6)
    love.graphics.rectangle("fill", x + 1, y + 3, 6, 2)
    love.graphics.rectangle("fill", x + 2, y + 2, 4, 4)
    love.graphics.setColor(prev[1] or 1, prev[2] or 1, prev[3] or 1, prev[4] or 1)
  end

  -- ------- OPTIONS rows: ALWAYS INFECT (testing) and INFECT RATE. Backed
  -- by mod.save, same as running_shoes' OPTIONS rows -- session-scoped
  -- rather than written to the save file, which suits ALWAYS INFECT fine
  -- (a testing toggle nobody wants surviving a restart by accident).
  mod.hooks:wrap("ui.options.rows", function(next, game, rows)
    local out = next(game, rows)
    if type(out) ~= "table" then return out end
    out[#out + 1] = {
      id = "pokerus_always_infect",
      label = "ALWAYS INFECT",
      value = function()
        return mod.save:get("always", false) and "ON" or "OFF"
      end,
      step = function()
        mod.save:set("always", not mod.save:get("always", false))
        return true
      end,
    }
    out[#out + 1] = {
      id = "pokerus_infect_rate",
      label = "INFECT RATE",
      value = function()
        local current = getRateMultiplier()
        for i, r in ipairs(api.RATE_MULTIPLIERS) do
          if r == current then return api.RATE_LABELS[i] end
        end
        return api.RATE_LABELS[1]
      end,
      step = function()
        local current = getRateMultiplier()
        local idx = 1
        for i, r in ipairs(api.RATE_MULTIPLIERS) do
          if r == current then idx = i break end
        end
        mod.save:set("rate", api.RATE_MULTIPLIERS[(idx % #api.RATE_MULTIPLIERS) + 1])
        return true
      end,
    }
    return out
  end)

  mod.exports.hasPokerus = api.hasPokerus
  mod.exports.isContagious = api.isContagious
  mod.exports.isBoosted = api.isBoosted
  mod.exports.infect = api.infect
  mod.exports.rollInfection = api.rollInfection
  mod.exports.spread = api.spread
  mod.exports.tick = api.tick
  mod.exports.snapshotParty = api.snapshotParty
  mod.exports.doubleParty = api.doubleParty
end