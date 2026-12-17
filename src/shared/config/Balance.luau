--!strict
--[[
	Every balancing number of the game, and nothing else: no logic lives here.
	Modules read their values from this table instead of repeating them.

	PROVISIONAL. These values are a first hypothesis to be revised with
	empirical play data. In particular, the exponential level curve is not a
	permanent rule of the game: later Rebirths do not have to take
	exponentially longer (see the specification, section 21).

	The Level is only a reading of the Power: reaching a Level never spends
	or changes Power.

	progression
	  curve       kind of curve, implemented in Shared.rules.Curves
	  startLevel  the Level of a player with 0 Power (also after a Rebirth)
	  base        Power to go from startLevel to the next Level
	  growth      each Level costs this many times the previous one
	  Reference pace: 6 clicks per second at +1 Power per click reaches the
	  first Rebirth (Level 5, 439 Power) in about 1 min 13 s of active clicking.

	rebirth
	  levelsPerRebirth  the n-th Rebirth needs Level levelsPerRebirth * n
	                    (5, 10, 15...); one Rebirth at a time, extra Levels
	                    are lost
	  multiplier.k      Power multiplier after n Rebirths: M(n) = (n + 1)^k.
	                    k = 1 gives x1, x2, x3...; a k slightly above 1 makes
	                    each Rebirth a little better than the last. A Super
	                    Rebirth (later) will turn it into (n + m)^k, every
	                    Super Rebirth raising m (today m = 1)

	trainingPads  one row per Training Pad, in order (row 1 is TrainingPad_01,
	              Index 1 in the map): the Rebirths that unlock it and the
	              multiplier of a click made while standing on it. Both must
	              grow from row to row. A 13th pad is a new row plus a pad in
	              the map.

	padPassive
	  perSecond     clicks per second a Training Pad makes by itself while the
	                player stands on it (worth a click on that pad; adds to
	                hand clicks and auto-clickers)

	bubbles       Power bubbles on Training Pads (Shared.rules.Bubbles)
	  rollInterval    seconds between rolls
	  maxOnScreen     bubbles at once
	  lifetime        seconds a bubble stays
	  guaranteeAfter  at least one bubble every this many seconds on pads
	  types           multiplier (in clicks), chance of appearing at each
	                  roll, and weight in the guaranteed bubble's draw

	autoClick
	  free.perSecond  clicks per second of the free auto-clicker
	  op.perSecond    clicks per second of the OP auto-clicker (paid later)
	  Both add to the player's own clicks; only one runs at a time; each is
	  OFF whenever the player joins.

	click
	  power       Power gained per click, before any multiplier
	  rate        limit on Click messages per player, as a token bucket: up to
	              `burst` clicks at once, refilled at `perSecond`. A click over
	              the limit is dropped silently: no queue, no later credit.

	combat        strikes inside a Stage (Shared.rules.Combat). A click always
	              gives Power; these numbers only decide when a strike happens.
	  lightCooldown     seconds between two light strikes (left button).
	                    Upgrades will lower it
	  heavy.cooldownFactor  the heavy strike (right button) waits this many
	                    times the light cooldown, so upgrades speed up both
	  heavy.damageFactor    and deals this many times the light damage
	  minGap            seconds between a light and a heavy strike, in either
	                    order, so both never land together. PROPOSAL, to be
	                    tested in step 2
	  radius            studs around the player that a strike reaches, in
	                    every direction. PROPOSAL, to be tested in step 2
	  damageMultiplier  light damage = Power x this (no minimum damage)

	health        the player's health inside a Stage (Shared.rules.Health)
	  perPower        max health = Power x this ...
	  minimum         ... but never below this
	  regenPerSecond  fraction of the max health recovered per second ...
	  regenDelay      ... starting this many seconds after the last strike
	                  made (any strike, even one that hits nothing)

	stages        Stages, hordes and rewards (Shared.rules.Stages)
	  recommendedPower  Power expected in Stage 1, times `growth` per Stage
	  trophies          Trophies of Stage 1, times `growth` per Stage (whole
	                    numbers). The Return Pad of a Stage pays that Stage's
	                    Trophies times the pad's multiplier
	  enemies.min/max   size of a horde
	  enemies.hitsToDefeat        with the recommended Power, light strikes
	                              that defeat a common enemy
	  enemies.hitsToDefeatPlayer  and enemy hits that defeat that player
	  bosses            the boss Stages; horde = the boss comes with a horde
	                    (then it appears once the horde is down)
	  bossReward        defeating a boss pays at once this share of its
	                    Stage's base Return Pad reward (decided 2026-12-10)
	  enemies.shooterShare  chance that an enemy of a horde is a shooter

	enemies       how enemies behave (server/features/EnemyBrain). Speeds in
	              studs per second, distances in studs, times in seconds.
	  tickRate      behaviour updates per second
	  separation    distance enemies keep from each other
	  wallMargin    distance they keep from the room's walls
	  firstAttack   min..max wait before an enemy's first attack, so a horde
	                does not strike all at once
	  melee         close combat: walks up to `reach`, winds up for `windup`
	                (shown, so it can be dodged), then hits if the player is
	                still within `hitReach`; waits `cooldown` between attacks
	  shooter       keeps about `range` away and fires every `fireEvery`; the
	                shot flies at `projectileSpeed` for `projectileLifetime`
	                and hits within `projectileRadius` of the player (small,
	                in the player's favour: the server sees them a bit late)
	  damageFactor  times Stages.enemyDamage, per kind
	  boss          (decided 2026-12-10, provisional) healthFactor x a common
	                enemy's health (4 = about 20 light strikes with the
	                recommended Power), damageFactor x a common enemy's
	                damage, a slow walk, and below fastBelow of its health it
	                moves fastSpeedFactor faster and attacks with its cooldowns
	                x fastCooldownFactor.
	                slam: winds up `windup` s (a circle of `radius` is shown),
	                then hits inside it; waits `cooldown`; damage x its own
	                damageFactor.
	                volley: a fan of `shots` (`shotsFast` when fast) spread
	                over `spread` degrees, every `every` s.

	pets          (Phase 7, decided 2026-12-11)
	  combine     how the equipped pets' multipliers add up: "sum" (decided:
	              x2 and x3 equipped give x5) or "product" (x6); the total
	              multiplies the rest of the click
	  inventory   the most pets one player can keep
	  fuse        how many equal pets make the next tier (at the Pet Fuser)
	  tiers       normal, then Requiem, then Galaxy: `factor` multiplies the
	              pet's multiplier (spec: Requiem 3x, Galaxy 12x)
	  species     one row per pet: id (saved: never change it), rarity and
	              multiplier; its shown name is in Labels
	  eggs        in the order of the egg stands (row N = EggStand Index N):
	              id, price (what Stage `price`'s Return Pad pays) and the
	              pets it gives with their base chance in % (adding up to 100)
	  Paid eggs (Robux, Phase 9, decided 2026-12-16) are rows of `eggs` too,
	  with `products` instead of `price`: how many one purchase opens and
	  its product key in config/Products ({ count, key }). Their chances are
	  fixed (no Pet Luck, so the card shows the exact odds, Roblox's rule) and
	  need no Common. They may list pets of the Trophy eggs again ("returning",
	  better chances there) and their own pets (exclusive: only from them).
	  Pets from a paid egg are marked and sell for 0 Trophies (Robux never
	  becomes Trophies: that would make the Trophy eggs and the titles paid
	  random items too).
	  opens       how many eggs one press opens (Open 1, 3, 10); each costs
	              the egg's price (a discount for 3 and 10 may come later)
	  autoHatchEvery  seconds between eggs with Auto Hatch (paid)
	  A sold pet gives back its egg's price x its rarity's sellFactor, x5
	  for a Requiem and x25 for a Galaxy (what it was made of).
	PROVISIONAL numbers.

	titles        (Phase 7, decided 2026-12-11) rolled with Trophies; each
	              title can be owned once (rolling one already owned only
	              spends the roll) and one is equipped at a time; it
	              multiplies the click and shows above the head.
	  price       what one roll costs: what Stage `price`'s Return Pad pays
	              (fixed and cheap: the cost is rolling many times)
	  autoRollEvery  seconds between rolls with Auto Roll (free, run by the
	              server, off on every join)
	  chances     base chance in % of each rarity (adding up to 100), shared
	              equally by that rarity's titles; Title Luck multiplies all
	              but Common and Secret (shared/rules/Draw)
	  list        one row per title: id (saved: never change it), rarity and
	              multiplier; its shown name is in Labels
	  The list is in shown order (rarity by rarity); ids are permanent, so
	  titles added later get the next number wherever they sit.
	PROVISIONAL numbers; names from the user (2026-12-14), 37 titles.

	passes        (Phase 9, decided 2026-12-16) what each Game Pass with an
	              effect on the numbers does, by its key in config/Products
	              (the server copies the passes owned into the data):
	                power     multiplies the click (like a Power Potion
	                          that never ends; with one active, both count)
	                trophies  multiplies the Trophies rewards pay (with
	                          Trophy Bonus and the Trophy Potion)
	                petSlots  pet slots added to the Upgrade's
	  autoRebirthEvery  seconds between the server's Auto Rebirth checks
	PROVISIONAL numbers.

	potions       (Phase 8, decided 2026-12-14) short boosts the game gives
	              (rewards, daily login, quests): used at once, never kept;
	              the same potion again adds its time, never its effect.
	              Their time runs only while the player plays.
	  kinds       one row per potion: id (saved: never change it) and
	              factor, what it multiplies while active:
	                power   the click
	                trophy  the Trophies rewards pay (with Trophy Bonus)
	                luck    Pet Luck and Title Luck (Secret never changes)
	  tickEvery   seconds between the server's countdowns of the time left
	              (the saved time is at most this late)
	PROVISIONAL numbers.

	feedback      (Phase 10, decided 2026-12-17) the FEEDBACK totem:
	  minLength / maxLength  the text's size in characters (after trimming)
	  minWords    at least this many words (not just a few letters)
	  reward      given once per UTC day for a message sent, as in `rewards`
	              (a potion); a better reward for useful feedback comes in
	              a later phase
	PROVISIONAL numbers.

	friends       (Phase 10, spec section 19) playing with friends:
	  perFriend   Power added per friend of the player in the same server:
	              the click is multiplied by 1 + perFriend x friends (no
	              limit; added, not compounded)

	rankings      (Phase 10, decided 2026-12-17) the rankings kept in
	              OrderedDataStores, one per board:
	  boards      in order: id (in the store's name: never change it) and
	              score, what is ranked: bestPower (the highest Power ever
	              reached), rebirths or robuxSpent
	  period      "all" (all time) or "week" (from Monday, UTC): part of the
	              store's name, so a weekly board starts fresh each week
	  writeEvery  seconds between the server's writes of a player's scores
	              (only those that changed; also when the player leaves)
	  readEvery   seconds between reads of each board's top
	  top         how many places each board shows (at most 100)
	PROVISIONAL numbers.

	shop          (Phase 9, decided 2026-12-16) the SHOP's Trophy part:
	  potions     one row per potion sold, in order: kind (a potion of
	              `potions`), seconds (added, like a potion earned) and
	              price: how many times what the Return Pad of the
	              player's best Stage cleared pays (Stage 1 if none), so it
	              follows the progress. More kinds of items come later.
	PROVISIONAL numbers.

	quests        (Phase 8, decided 2026-12-14/15) the QUESTS panel:
	  daily / weekly  pools: every UTC day (week, from Monday) the same
	              `dailyCount` (`weeklyCount`) are drawn for everyone. A row:
	              id (saved: never change it), counter (what is counted:
	              enemies, stages, bosses, padRewards, eggs, titleRolls,
	              clicks, fusions, playtime), goal and reward. Goals are
	              numbers of actions, never amounts that grow with progress.
	  history     one-time milestones, in order: id, stat (read from the
	              data: rebirths, highestStage, brainrots, pets, titles,
	              trails, upgradeLevels), goal and reward; the panel shows
	              the next `historyShown` not claimed
	  flushEvery  seconds between the server's saves of the counts
	  A reward is as in `rewards` (Trophies from the best Stage, potions).
	PROVISIONAL numbers.

	rewards       (Phase 8, decided 2026-12-14) the daily login and the
	              playtime rewards. A reward is { trophies?, potions? }:
	                trophies  how many times what the Return Pad of the
	                          player's best Stage cleared pays (Stage 1 if
	                          none), so it never gets small; no Trophy
	                          Bonus and no potion on top
	                potions   { { kind, seconds } }, given at once
	  login       the 7 days of the cycle, in order; a missed day starts
	              over at day 1; the day turns at midnight UTC
	  timers      the playtime timers, independent and recurring: id
	              (saved: never change it), every (seconds) and reward. A
	              ready one waits for CLAIM before it starts again; the time
	              is saved; offline time does not count
	  afk         after `after` seconds with no action of the player's own
	              (the auto-clicker does not count), the timers run at
	              `speed`
	  tickEvery   seconds between the server's timer counts
	PROVISIONAL numbers.

	trails        (Phase 7, decided 2026-12-12) bought with Trophies, once
	              each, kept after a Rebirth; one is equipped at a time and a
	              trail just bought is equipped. NO rarity: a ladder of 5
	              trails per world, each a step above the one before; the
	              price sets the pace (no Stage lock, any order). Rows, in
	              ladder order:
	  id          the name the code and the saved data use: NEVER change it
	              (the shown name is in Labels)
	  world       the world whose ladder it belongs to
	  price       what Stage `price`'s Return Pad pays (World 1: Stages 7,
	              14, 21, 28, 35, one trail about every 7 Stages)
	  multiplier  multiplies the click (moderate: less than pets and titles)
	  titleLuck   multiplies the Title Luck (with the Title Luck Upgrade)
	  special     true: not sold and hidden until owned (comes from a
	              roulette or Robux in a later phase); no world or price
	  pass        (special only) the Game Pass (Shared.config.Products)
	              that gives it, sold in the SHOP (Phase 9, decided
	              2026-12-16). Its titleLuck must be 1: Luck bought with
	              Robux would make the titles paid random items.
	PROVISIONAL numbers.

	rarities      (Phase 7, decided 2026-12-11) the rarities of pets, titles
	              and trails, from the most common to the rarest. Rows:
	  id          the name the code and the saved data use
	  sellFactor  a sold pet gives back its egg's price x this (0 to 1)
	  lucky       whether Luck (Pet Luck, Title Luck) multiplies its chance;
	              Secret is never lucky
	The rarest rarities come first when chances are shared out, and the
	first rarity (Common) takes what is left (shared/rules/Draw).

	brainrots     (Phase 6, decided 2026-12-11) the characters bought with
	              Trophies; the one equipped is the click's base (no
	              Brainrot: click.power). One row per Brainrot, in the order
	              of the podiums (row N is the podium with Index N). Rows:
	  id         the name the code and the saved data use: NEVER change it
	             once players own it (the shown name is in Labels)
	  base       Power per click before the multipliers
	  price      Trophies: what Stage `price`'s Return Pad pays (see
	             stages.trophies), so prices follow the Stage rewards. Each
	             costs about three times the one before, so skipping one
	             saves little.
	PROVISIONAL numbers, decided in the final numbers phase.

	upgrades      (Phase 5, decided 2026-12-10) bought with Trophies, one level
	              at a time, kept after a Rebirth. One row per Upgrade, in the
	              order the panel lists them; removing or adding one is a row
	              (plus, for a new one, the place its value is used). A row is
	              a RANGE (decided 2026-12-11): change `levels` alone and the
	              rest stays coherent. Rows:
	  id         the name the code and the saved data use
	  levels     how many levels can be bought
	  effect     { kind, from, to }: the value at level 0 and at the top
	               add       even steps (from 1 to 11 in 100 levels: +0.1)
	               multiply  the same factor each level (x2, x4, x8...)
	  price      points { at = value, stage = N }: the level that brings the
	             value to `at` costs what Stage N's Return Pad pays (see
	             stages.trophies; N may be fractional). First point at
	             `from`, last at `to`; a point in between bends the curve.
	PROVISIONAL numbers: the real ones come in a final numbers phase, once
	every mechanism of the game exists (decided 2026-12-11).
]]

return table.freeze({
	progression = table.freeze({
		curve = "exponential",
		startLevel = 0,
		base = 65,
		growth = 1.15,
	}),
	rebirth = table.freeze({
		levelsPerRebirth = 5,
		multiplier = table.freeze({ k = 1 }),
	}),
	trainingPads = table.freeze({
		table.freeze({ rebirths = 2, multiplier = 3 }), -- 01
		table.freeze({ rebirths = 5, multiplier = 6 }), -- 02
		table.freeze({ rebirths = 10, multiplier = 15 }), -- 03
		table.freeze({ rebirths = 20, multiplier = 40 }), -- 04
		table.freeze({ rebirths = 35, multiplier = 120 }), -- 05
		table.freeze({ rebirths = 50, multiplier = 400 }), -- 06
		table.freeze({ rebirths = 75, multiplier = 1500 }), -- 07
		table.freeze({ rebirths = 100, multiplier = 6000 }), -- 08
		table.freeze({ rebirths = 150, multiplier = 25000 }), -- 09
		table.freeze({ rebirths = 250, multiplier = 100000 }), -- 10
		table.freeze({ rebirths = 350, multiplier = 350000 }), -- 11
		table.freeze({ rebirths = 500, multiplier = 1000000 }), -- 12
	}),
	padPassive = table.freeze({ perSecond = 3 }),
	bubbles = table.freeze({
		rollInterval = 1,
		maxOnScreen = 3,
		lifetime = 5.5,
		guaranteeAfter = 10,
		types = table.freeze({
			table.freeze({ multiplier = 2, chance = 0.10, weight = 10 }),
			table.freeze({ multiplier = 3, chance = 0.05, weight = 5 }),
			table.freeze({ multiplier = 5, chance = 0.025, weight = 2.5 }),
			table.freeze({ multiplier = 10, chance = 0.01, weight = 1 }),
		}),
	}),
	autoClick = table.freeze({
		free = table.freeze({ perSecond = 4 }),
		op = table.freeze({ perSecond = 20 }),
	}),
	click = table.freeze({
		power = 1,
		rate = table.freeze({ perSecond = 20, burst = 25 }),
	}),
	combat = table.freeze({
		lightCooldown = 0.7,
		heavy = table.freeze({ cooldownFactor = 3, damageFactor = 3.2 }),
		minGap = 0.25,
		radius = 10,
		damageMultiplier = 1,
	}),
	health = table.freeze({
		perPower = 0.7,
		minimum = 50,
		regenPerSecond = 0.15,
		regenDelay = 1.5,
	}),
	stages = table.freeze({
		recommendedPower = table.freeze({ first = 100, growth = 2.5 }),
		trophies = table.freeze({ first = 10, growth = 1.6 }),
		enemies = table.freeze({ min = 5, max = 8, hitsToDefeat = 5, hitsToDefeatPlayer = 10, shooterShare = 0.3 }),
		bossReward = 0.5,
		bosses = table.freeze({
			table.freeze({ stage = 10, horde = true }),
			table.freeze({ stage = 20, horde = true }),
			table.freeze({ stage = 30, horde = true }),
			table.freeze({ stage = 35, horde = false }),
		}),
	}),
	pets = table.freeze({
		combine = "sum",
		inventory = 100,
		opens = table.freeze({ 1, 3, 10 }),
		autoHatchEvery = 1.5,
		fuse = 5,
		tiers = table.freeze({
			table.freeze({ id = "normal", factor = 1 }),
			table.freeze({ id = "requiem", factor = 3 }),
			table.freeze({ id = "galaxy", factor = 12 }),
		}),
		species = table.freeze({
			table.freeze({ id = "pet01", rarity = "common", multiplier = 1.2 }),
			table.freeze({ id = "pet02", rarity = "rare", multiplier = 1.5 }),
			table.freeze({ id = "pet03", rarity = "epic", multiplier = 2 }),
			table.freeze({ id = "pet04", rarity = "legendary", multiplier = 3 }),
			table.freeze({ id = "pet05", rarity = "mythic", multiplier = 5 }),
			table.freeze({ id = "pet06", rarity = "secret", multiplier = 8 }),
			table.freeze({ id = "pet07", rarity = "common", multiplier = 4.8 }),
			table.freeze({ id = "pet08", rarity = "rare", multiplier = 6.0 }),
			table.freeze({ id = "pet09", rarity = "epic", multiplier = 8 }),
			table.freeze({ id = "pet10", rarity = "legendary", multiplier = 12 }),
			table.freeze({ id = "pet11", rarity = "mythic", multiplier = 20 }),
			table.freeze({ id = "pet12", rarity = "secret", multiplier = 32 }),
			table.freeze({ id = "pet13", rarity = "common", multiplier = 19.2 }),
			table.freeze({ id = "pet14", rarity = "rare", multiplier = 24.0 }),
			table.freeze({ id = "pet15", rarity = "epic", multiplier = 32 }),
			table.freeze({ id = "pet16", rarity = "legendary", multiplier = 48 }),
			table.freeze({ id = "pet17", rarity = "mythic", multiplier = 80 }),
			table.freeze({ id = "pet18", rarity = "secret", multiplier = 128 }),
			-- The second Common of each egg (decided 2026-12-14: two Commons
			-- per egg, sharing the Common chance).
			table.freeze({ id = "pet19", rarity = "common", multiplier = 1.1 }),
			table.freeze({ id = "pet20", rarity = "common", multiplier = 4.4 }),
			-- Exclusive to the paid eggs (Phase 9, names from 2026-12-16).
			table.freeze({ id = "pet22", rarity = "epic", multiplier = 14 }),
			table.freeze({ id = "pet23", rarity = "legendary", multiplier = 20 }),
			table.freeze({ id = "pet24", rarity = "mythic", multiplier = 36 }),
			table.freeze({ id = "pet25", rarity = "legendary", multiplier = 64 }),
			table.freeze({ id = "pet26", rarity = "mythic", multiplier = 120 }),
			table.freeze({ id = "pet27", rarity = "secret", multiplier = 200 }),
			table.freeze({ id = "pet21", rarity = "common", multiplier = 17.6 }),
		}),
		eggs = table.freeze({
			table.freeze({
				id = "egg1",
				price = 3,
				chances = table.freeze({
					table.freeze({ pet = "pet01", chance = 30 }),
					table.freeze({ pet = "pet19", chance = 30 }),
					table.freeze({ pet = "pet02", chance = 25 }),
					table.freeze({ pet = "pet03", chance = 10 }),
					table.freeze({ pet = "pet04", chance = 4 }),
					table.freeze({ pet = "pet05", chance = 0.99 }),
					table.freeze({ pet = "pet06", chance = 0.01 }),
				}),
			}),
			table.freeze({
				id = "egg2",
				price = 14,
				chances = table.freeze({
					table.freeze({ pet = "pet07", chance = 30 }),
					table.freeze({ pet = "pet20", chance = 30 }),
					table.freeze({ pet = "pet08", chance = 25 }),
					table.freeze({ pet = "pet09", chance = 10 }),
					table.freeze({ pet = "pet10", chance = 4 }),
					table.freeze({ pet = "pet11", chance = 0.99 }),
					table.freeze({ pet = "pet12", chance = 0.01 }),
				}),
			}),
			table.freeze({
				id = "egg3",
				price = 26,
				chances = table.freeze({
					table.freeze({ pet = "pet13", chance = 30 }),
					table.freeze({ pet = "pet21", chance = 30 }),
					table.freeze({ pet = "pet14", chance = 25 }),
					table.freeze({ pet = "pet15", chance = 10 }),
					table.freeze({ pet = "pet16", chance = 4 }),
					table.freeze({ pet = "pet17", chance = 0.99 }),
					table.freeze({ pet = "pet18", chance = 0.01 }),
				}),
			}),
			-- Paid eggs (Robux): pets of the Egg 2 level and its own three.
			table.freeze({
				id = "royalEgg",
				products = table.freeze({
					table.freeze({ count = 1, key = "royalEgg" }),
					table.freeze({ count = 3, key = "royalEgg3" }),
				}),
				chances = table.freeze({
					table.freeze({ pet = "pet08", chance = 40 }),
					table.freeze({ pet = "pet09", chance = 25 }),
					table.freeze({ pet = "pet22", chance = 15 }),
					table.freeze({ pet = "pet10", chance = 10 }),
					table.freeze({ pet = "pet23", chance = 6 }),
					table.freeze({ pet = "pet11", chance = 3 }),
					table.freeze({ pet = "pet24", chance = 1 }),
				}),
			}),
			-- Pets of the Egg 3 level and above.
			table.freeze({
				id = "celestialEgg",
				products = table.freeze({
					table.freeze({ count = 1, key = "celestialEgg" }),
					table.freeze({ count = 3, key = "celestialEgg3" }),
				}),
				chances = table.freeze({
					table.freeze({ pet = "pet14", chance = 40 }),
					table.freeze({ pet = "pet15", chance = 30 }),
					table.freeze({ pet = "pet16", chance = 15 }),
					table.freeze({ pet = "pet25", chance = 9 }),
					table.freeze({ pet = "pet17", chance = 4 }),
					table.freeze({ pet = "pet26", chance = 1.9 }),
					table.freeze({ pet = "pet27", chance = 0.1 }),
				}),
			}),
		}),
	}),
	titles = table.freeze({
		price = 2,
		autoRollEvery = 0.8,
		chances = table.freeze({
			common = 70,
			rare = 20,
			epic = 7,
			legendary = 2.5,
			mythic = 0.49,
			secret = 0.01,
		}),
		list = table.freeze({
			table.freeze({ id = "title01", rarity = "common", multiplier = 1.05 }),
			table.freeze({ id = "title02", rarity = "common", multiplier = 1.1 }),
			table.freeze({ id = "title03", rarity = "common", multiplier = 1.15 }),
			table.freeze({ id = "title04", rarity = "common", multiplier = 1.2 }),
			table.freeze({ id = "title05", rarity = "common", multiplier = 1.25 }),
			table.freeze({ id = "title06", rarity = "common", multiplier = 1.3 }),
			table.freeze({ id = "title07", rarity = "common", multiplier = 1.35 }),
			table.freeze({ id = "title08", rarity = "common", multiplier = 1.4 }),
			table.freeze({ id = "title09", rarity = "common", multiplier = 1.45 }),
			table.freeze({ id = "title10", rarity = "common", multiplier = 1.5 }),
			table.freeze({ id = "title11", rarity = "rare", multiplier = 1.6 }),
			table.freeze({ id = "title12", rarity = "rare", multiplier = 1.7 }),
			table.freeze({ id = "title13", rarity = "rare", multiplier = 1.8 }),
			table.freeze({ id = "title14", rarity = "rare", multiplier = 1.9 }),
			table.freeze({ id = "title15", rarity = "rare", multiplier = 2 }),
			table.freeze({ id = "title16", rarity = "rare", multiplier = 2.1 }),
			table.freeze({ id = "title17", rarity = "rare", multiplier = 2.2 }),
			table.freeze({ id = "title18", rarity = "rare", multiplier = 2.3 }),
			table.freeze({ id = "title31", rarity = "rare", multiplier = 2.4 }),
			table.freeze({ id = "title32", rarity = "rare", multiplier = 2.45 }),
			table.freeze({ id = "title19", rarity = "epic", multiplier = 2.5 }),
			table.freeze({ id = "title33", rarity = "epic", multiplier = 2.75 }),
			table.freeze({ id = "title20", rarity = "epic", multiplier = 3 }),
			table.freeze({ id = "title34", rarity = "epic", multiplier = 3.25 }),
			table.freeze({ id = "title21", rarity = "epic", multiplier = 3.5 }),
			table.freeze({ id = "title35", rarity = "epic", multiplier = 3.75 }),
			table.freeze({ id = "title22", rarity = "epic", multiplier = 4 }),
			table.freeze({ id = "title23", rarity = "epic", multiplier = 4.5 }),
			table.freeze({ id = "title24", rarity = "epic", multiplier = 5 }),
			table.freeze({ id = "title25", rarity = "legendary", multiplier = 6 }),
			table.freeze({ id = "title36", rarity = "legendary", multiplier = 7 }),
			table.freeze({ id = "title26", rarity = "legendary", multiplier = 8 }),
			table.freeze({ id = "title37", rarity = "legendary", multiplier = 9 }),
			table.freeze({ id = "title27", rarity = "legendary", multiplier = 10 }),
			table.freeze({ id = "title28", rarity = "mythic", multiplier = 15 }),
			table.freeze({ id = "title29", rarity = "mythic", multiplier = 20 }),
			table.freeze({ id = "title30", rarity = "secret", multiplier = 50 }),
		}),
	}),
	quests = table.freeze({
		dailyCount = 4,
		weeklyCount = 10,
		historyShown = 3,
		flushEvery = 2,
		daily = table.freeze({
			table.freeze({ id = "d_enemies1", counter = "enemies", goal = 50, reward = table.freeze({ trophies = 1 }) }),
			table.freeze({ id = "d_enemies2", counter = "enemies", goal = 100, reward = table.freeze({ trophies = 2 }) }),
			table.freeze({ id = "d_stages1", counter = "stages", goal = 3, reward = table.freeze({ trophies = 2 }) }),
			table.freeze({ id = "d_stages2", counter = "stages", goal = 5, reward = table.freeze({ trophies = 3 }) }),
			table.freeze({ id = "d_bosses", counter = "bosses", goal = 1, reward = table.freeze({ trophies = 3 }) }),
			table.freeze({ id = "d_pads", counter = "padRewards", goal = 3, reward = table.freeze({ trophies = 1, potions = table.freeze({ table.freeze({ kind = "trophy", seconds = 300 }) }) }) }),
			table.freeze({ id = "d_eggs1", counter = "eggs", goal = 10, reward = table.freeze({ trophies = 1 }) }),
			table.freeze({ id = "d_eggs2", counter = "eggs", goal = 25, reward = table.freeze({ trophies = 2 }) }),
			table.freeze({ id = "d_titles1", counter = "titleRolls", goal = 25, reward = table.freeze({ trophies = 1, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 300 }) }) }) }),
			table.freeze({ id = "d_titles2", counter = "titleRolls", goal = 50, reward = table.freeze({ trophies = 2 }) }),
			table.freeze({ id = "d_clicks", counter = "clicks", goal = 500, reward = table.freeze({ trophies = 1, potions = table.freeze({ table.freeze({ kind = "power", seconds = 300 }) }) }) }),
			table.freeze({ id = "d_playtime", counter = "playtime", goal = 2, reward = table.freeze({ trophies = 2 }) }),
		}),
		weekly = table.freeze({
			table.freeze({ id = "w_enemies1", counter = "enemies", goal = 500, reward = table.freeze({ trophies = 5 }) }),
			table.freeze({ id = "w_enemies2", counter = "enemies", goal = 1000, reward = table.freeze({ trophies = 8 }) }),
			table.freeze({ id = "w_enemies3", counter = "enemies", goal = 2000, reward = table.freeze({ trophies = 12 }) }),
			table.freeze({ id = "w_stages1", counter = "stages", goal = 20, reward = table.freeze({ trophies = 6 }) }),
			table.freeze({ id = "w_stages2", counter = "stages", goal = 40, reward = table.freeze({ trophies = 10 }) }),
			table.freeze({ id = "w_stages3", counter = "stages", goal = 60, reward = table.freeze({ trophies = 14 }) }),
			table.freeze({ id = "w_bosses1", counter = "bosses", goal = 5, reward = table.freeze({ trophies = 8 }) }),
			table.freeze({ id = "w_bosses2", counter = "bosses", goal = 10, reward = table.freeze({ trophies = 12 }) }),
			table.freeze({ id = "w_pads1", counter = "padRewards", goal = 20, reward = table.freeze({ trophies = 5, potions = table.freeze({ table.freeze({ kind = "trophy", seconds = 900 }) }) }) }),
			table.freeze({ id = "w_pads2", counter = "padRewards", goal = 40, reward = table.freeze({ trophies = 8 }) }),
			table.freeze({ id = "w_eggs1", counter = "eggs", goal = 100, reward = table.freeze({ trophies = 5 }) }),
			table.freeze({ id = "w_eggs2", counter = "eggs", goal = 250, reward = table.freeze({ trophies = 8, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 900 }) }) }) }),
			table.freeze({ id = "w_titles1", counter = "titleRolls", goal = 250, reward = table.freeze({ trophies = 5 }) }),
			table.freeze({ id = "w_titles2", counter = "titleRolls", goal = 500, reward = table.freeze({ trophies = 8, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 900 }) }) }) }),
			table.freeze({ id = "w_clicks1", counter = "clicks", goal = 5000, reward = table.freeze({ trophies = 5, potions = table.freeze({ table.freeze({ kind = "power", seconds = 900 }) }) }) }),
			table.freeze({ id = "w_clicks2", counter = "clicks", goal = 10000, reward = table.freeze({ trophies = 8 }) }),
			table.freeze({ id = "w_fusions1", counter = "fusions", goal = 5, reward = table.freeze({ trophies = 6 }) }),
			table.freeze({ id = "w_fusions2", counter = "fusions", goal = 10, reward = table.freeze({ trophies = 10 }) }),
			table.freeze({ id = "w_playtime1", counter = "playtime", goal = 15, reward = table.freeze({ trophies = 6 }) }),
			table.freeze({ id = "w_playtime2", counter = "playtime", goal = 30, reward = table.freeze({ trophies = 10 }) }),
		}),
		history = table.freeze({
			table.freeze({ id = "h_rebirth1", stat = "rebirths", goal = 1, reward = table.freeze({ trophies = 3 }) }),
			table.freeze({ id = "h_stage5", stat = "highestStage", goal = 5, reward = table.freeze({ trophies = 3 }) }),
			table.freeze({ id = "h_brainrot1", stat = "brainrots", goal = 1, reward = table.freeze({ trophies = 3 }) }),
			table.freeze({ id = "h_pets3", stat = "pets", goal = 3, reward = table.freeze({ trophies = 3, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 600 }) }) }) }),
			table.freeze({ id = "h_titles5", stat = "titles", goal = 5, reward = table.freeze({ trophies = 4 }) }),
			table.freeze({ id = "h_trail1", stat = "trails", goal = 1, reward = table.freeze({ trophies = 5 }) }),
			table.freeze({ id = "h_stage10", stat = "highestStage", goal = 10, reward = table.freeze({ trophies = 6 }) }),
			table.freeze({ id = "h_rebirth5", stat = "rebirths", goal = 5, reward = table.freeze({ trophies = 6 }) }),
			table.freeze({ id = "h_brainrot5", stat = "brainrots", goal = 5, reward = table.freeze({ trophies = 8 }) }),
			table.freeze({ id = "h_stage20", stat = "highestStage", goal = 20, reward = table.freeze({ trophies = 10 }) }),
			table.freeze({ id = "h_upgrades25", stat = "upgradeLevels", goal = 25, reward = table.freeze({ trophies = 10, potions = table.freeze({ table.freeze({ kind = "power", seconds = 900 }) }) }) }),
			table.freeze({ id = "h_titles15", stat = "titles", goal = 15, reward = table.freeze({ trophies = 12 }) }),
			table.freeze({ id = "h_rebirth20", stat = "rebirths", goal = 20, reward = table.freeze({ trophies = 15 }) }),
			table.freeze({ id = "h_trail3", stat = "trails", goal = 3, reward = table.freeze({ trophies = 15 }) }),
			table.freeze({ id = "h_stage35", stat = "highestStage", goal = 35, reward = table.freeze({ trophies = 20 }) }),
		}),
	}),
	rewards = table.freeze({
		tickEvery = 5,
		afk = table.freeze({ after = 600, speed = 0.25 }),
		timers = table.freeze({
			table.freeze({ id = "every5", every = 300, reward = table.freeze({ trophies = 1 }) }),
			table.freeze({
				id = "every15",
				every = 900,
				reward = table.freeze({ trophies = 2, potions = table.freeze({ table.freeze({ kind = "luck", seconds = 300 }) }) }),
			}),
			table.freeze({
				id = "every60",
				every = 3600,
				reward = table.freeze({ trophies = 6, potions = table.freeze({ table.freeze({ kind = "power", seconds = 900 }) }) }),
			}),
		}),
		login = table.freeze({
			table.freeze({ trophies = 1 }),
			table.freeze({ potions = table.freeze({ table.freeze({ kind = "power", seconds = 300 }) }) }),
			table.freeze({ trophies = 2 }),
			table.freeze({ potions = table.freeze({ table.freeze({ kind = "luck", seconds = 600 }) }) }),
			table.freeze({ trophies = 3 }),
			table.freeze({ potions = table.freeze({ table.freeze({ kind = "trophy", seconds = 900 }) }) }),
			table.freeze({
				trophies = 10,
				potions = table.freeze({
					table.freeze({ kind = "power", seconds = 600 }),
					table.freeze({ kind = "trophy", seconds = 600 }),
					table.freeze({ kind = "luck", seconds = 600 }),
				}),
			}),
		}),
	}),
	passes = table.freeze({
		effects = table.freeze({
			powerX2 = table.freeze({ power = 2 }),
			trophiesX2 = table.freeze({ trophies = 2 }),
			petSlot6 = table.freeze({ petSlots = 1 }),
			petSlot7 = table.freeze({ petSlots = 1 }),
		}),
		autoRebirthEvery = 1,
	}),
	potions = table.freeze({
		tickEvery = 5,
		kinds = table.freeze({
			table.freeze({ id = "power", factor = 2 }),
			table.freeze({ id = "trophy", factor = 2 }),
			table.freeze({ id = "luck", factor = 2 }),
		}),
	}),
	feedback = table.freeze({
		minLength = 20,
		maxLength = 500,
		minWords = 4,
		reward = table.freeze({ potions = table.freeze({ table.freeze({ kind = "luck", seconds = 600 }) }) }),
	}),
	friends = table.freeze({
		perFriend = 0.2,
	}),
	rankings = table.freeze({
		boards = table.freeze({
			table.freeze({ id = "power", score = "bestPower" }),
			table.freeze({ id = "rebirths", score = "rebirths" }),
			table.freeze({ id = "robux", score = "robuxSpent" }),
		}),
		period = "all",
		writeEvery = 60,
		readEvery = 120,
		top = 50,
	}),
	shop = table.freeze({
		potions = table.freeze({
			table.freeze({ kind = "power", seconds = 600, price = 3 }),
			table.freeze({ kind = "trophy", seconds = 600, price = 3 }),
			table.freeze({ kind = "luck", seconds = 600, price = 3 }),
		}),
	}),
	trails = table.freeze({
		list = table.freeze({
			table.freeze({ id = "trail01", world = 1, price = 7, multiplier = 1.2, titleLuck = 1.05 }),
			table.freeze({ id = "trail02", world = 1, price = 14, multiplier = 1.5, titleLuck = 1.12 }),
			table.freeze({ id = "trail03", world = 1, price = 21, multiplier = 2, titleLuck = 1.25 }),
			table.freeze({ id = "trail04", world = 1, price = 28, multiplier = 3, titleLuck = 1.4 }),
			table.freeze({ id = "trail05", world = 1, price = 35, multiplier = 4.5, titleLuck = 1.6 }),
			table.freeze({ id = "special01", special = true, multiplier = 5, titleLuck = 2 }),
			table.freeze({ id = "royalVelvet", special = true, pass = "trailRoyalVelvet", multiplier = 5, titleLuck = 1 }),
			table.freeze({ id = "goldenComet", special = true, pass = "trailGoldenComet", multiplier = 7, titleLuck = 1 }),
			table.freeze({ id = "auroraCrown", special = true, pass = "trailAuroraCrown", multiplier = 10, titleLuck = 1 }),
		}),
	}),
	rarities = table.freeze({
		table.freeze({ id = "common", sellFactor = 0.1, lucky = false }),
		table.freeze({ id = "rare", sellFactor = 0.2, lucky = true }),
		table.freeze({ id = "epic", sellFactor = 0.35, lucky = true }),
		table.freeze({ id = "legendary", sellFactor = 0.5, lucky = true }),
		table.freeze({ id = "mythic", sellFactor = 0.75, lucky = true }),
		table.freeze({ id = "secret", sellFactor = 1, lucky = false }),
	}),
	brainrots = table.freeze({
		table.freeze({ id = "brainrot01", base = 2, price = 2 }),
		table.freeze({ id = "brainrot02", base = 5, price = 4 }),
		table.freeze({ id = "brainrot03", base = 12, price = 6 }),
		table.freeze({ id = "brainrot04", base = 30, price = 9 }),
		table.freeze({ id = "brainrot05", base = 75, price = 11 }),
		table.freeze({ id = "brainrot06", base = 180, price = 13 }),
		table.freeze({ id = "brainrot07", base = 450, price = 16 }),
		table.freeze({ id = "brainrot08", base = 1100, price = 18 }),
		table.freeze({ id = "brainrot09", base = 2700, price = 20 }),
		table.freeze({ id = "brainrot10", base = 6500, price = 23 }),
		table.freeze({ id = "brainrot11", base = 16000, price = 25 }),
		table.freeze({ id = "brainrot12", base = 40000, price = 27 }),
		table.freeze({ id = "brainrot13", base = 100000, price = 30 }),
		table.freeze({ id = "brainrot14", base = 250000, price = 32 }),
		table.freeze({ id = "brainrot15", base = 600000, price = 35 }),
	}),
	upgrades = table.freeze({
		table.freeze({
			id = "damage",
			levels = 100,
			effect = table.freeze({ kind = "add", from = 1, to = 11 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 2 }), table.freeze({ at = 11, stage = 35 }) }),
		}),
		table.freeze({
			id = "attackSpeed",
			-- The light strike's wait, in seconds (the heavy one is 3x it).
			-- Level 0 is the game's wait: keep `from` equal to
			-- combat.lightCooldown (a test checks it).
			levels = 45,
			effect = table.freeze({ kind = "add", from = 0.7, to = 0.25 }),
			price = table.freeze({ table.freeze({ at = 0.7, stage = 3 }), table.freeze({ at = 0.25, stage = 20 }) }),
		}),
		table.freeze({
			id = "maxHealth",
			levels = 100,
			effect = table.freeze({ kind = "add", from = 1, to = 11 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 1 }), table.freeze({ at = 11, stage = 33 }) }),
		}),
		table.freeze({
			id = "moveSpeed",
			-- Walking speed in studs per second (Roblox's default is 16).
			-- Decided 2026-12-11: really fast at the top (60), with prices
			-- steeper from 50 to 60 (the middle point).
			levels = 44,
			effect = table.freeze({ kind = "add", from = 16, to = 60 }),
			price = table.freeze({
				table.freeze({ at = 16, stage = 2 }),
				table.freeze({ at = 50, stage = 15 }),
				table.freeze({ at = 60, stage = 25 }),
			}),
		}),
		table.freeze({
			id = "trophyBonus",
			levels = 100,
			effect = table.freeze({ kind = "add", from = 1, to = 11 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 4 }), table.freeze({ at = 11, stage = 37 }) }),
		}),
		table.freeze({
			id = "petSlots",
			-- Phase 7 (decided 2026-12-11): how many pets can be equipped,
			-- 1 to 5; slots 6 and 7 come with Robux (Phase 9). Shown as
			-- "Equipped Pet Slots" (user, 2026-12-13).
			levels = 4,
			effect = table.freeze({ kind = "add", from = 1, to = 5 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 4 }), table.freeze({ at = 5, stage = 30 }) }),
		}),
		table.freeze({
			id = "petLuck",
			-- Phase 7: multiplies the chances of the rarer pets (never Secret).
			levels = 40,
			effect = table.freeze({ kind = "add", from = 1, to = 3 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 3 }), table.freeze({ at = 3, stage = 30 }) }),
		}),
		table.freeze({
			id = "titleLuck",
			-- Phase 7: multiplies the chances of the rarer titles (never
			-- Secret); the worn trail multiplies it again.
			levels = 40,
			effect = table.freeze({ kind = "add", from = 1, to = 3 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 2 }), table.freeze({ at = 3, stage = 28 }) }),
		}),
		table.freeze({
			id = "globalMultiplier",
			-- Doubles every level; very expensive: a goal for later worlds.
			levels = 40,
			effect = table.freeze({ kind = "multiply", from = 1, to = 2 ^ 40 }),
			price = table.freeze({ table.freeze({ at = 1, stage = 12 }), table.freeze({ at = 2 ^ 40, stage = 60 }) }),
		}),
	}),
	enemies = table.freeze({
		tickRate = 20,
		separation = 4.5,
		wallMargin = 3,
		firstAttack = table.freeze({ min = 0.8, max = 2.5 }),
		melee = table.freeze({
			speed = 9,
			reach = 5,
			windup = 0.6,
			hitReach = 6.5,
			cooldown = 2,
			damageFactor = 1,
		}),
		shooter = table.freeze({
			speed = 7,
			range = 22,
			fireEvery = 3,
			projectileSpeed = 30,
			projectileRadius = 1.6,
			projectileLifetime = 2.5,
			damageFactor = 1,
		}),
		boss = table.freeze({
			healthFactor = 4,
			damageFactor = 2,
			speed = 5,
			fastBelow = 0.5,
			fastSpeedFactor = 1.6,
			fastCooldownFactor = 0.7,
			slam = table.freeze({ radius = 12, windup = 1.2, cooldown = 4, damageFactor = 1 }),
			volley = table.freeze({
				every = 5,
				shots = 3,
				shotsFast = 5,
				spread = 50,
				projectileSpeed = 26,
				projectileRadius = 1.8,
				projectileLifetime = 3,
				damageFactor = 1,
			}),
		}),
	}),
})
