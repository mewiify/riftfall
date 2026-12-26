// The Riftfall fight rules (src/shared/Combat/BattleEngine.luau) in C, Auto play only, for balance tests.
// The player's heroes (both sides in PvP) play Smart Auto (src/shared/Combat/SmartAuto.luau); enemies keep the old rule.
// Quick Smart Auto (default): the same choice rule and weights, worked out from the rules instead of playing each option
// on a copy of the battle. It picks the same move about 98-99% of the time and is about 2x faster. EXACT=1 plays the real Smart Auto.
// Hero data comes from data.txt, which the game's own code writes (lune run tests/lune/export). check.py proves both give the same results.
// Use: fast.exe data.txt teams.txt THREADS, then commands on stdin. See README.md.
// Reads lines on stdin:  "ref M S M S M S"          -> average and spread used to add up campaign, PvP and bosses
//                        "eval KEY VALUE ..."       -> one line of results, see report()
//                        "dump FILE KEY VALUE ..."  -> one line per team, like tests/lune/teams
#include <windows.h>
#include <math.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define MAXD 256
enum { FRONT = 1, BACK = 3 };
#define PASSIVES X(None) X(RegenOnAttack) X(DamageReduction) X(BurnAndDouble) X(PoisonAndMark) X(FrontShieldAtStart) X(LongBurnOnAttack) X(RallyOnAttack) X(ChillOnAttack) X(RallyFrontAtStart) X(MarkAndHunt) X(StrongWhileShielded) X(StrongWhileHurt) X(JumpToBack) X(PoisonHeals) X(MarkAfterChill) X(RegenTeamAtStart) X(CleanseOnTurn) X(Pierce) X(ChainLightning) X(StrikeBack) X(CopyEffects) X(HuntWeakest) X(OverhealToShield) X(PoisonOnAttack) X(FrostStance) X(RallyTeamAtStart) X(RiftPower) X(UndoDefeat) X(WinterHush) X(ShieldEvery3) X(WindUp)
#define ABILITIES X(Volley) X(Protect) X(Taunt) X(Bulwark) X(Flare) X(Detonate) X(RibbonDance) X(VoidStep) X(Swarm) X(ToxicCloud) X(IceHook) X(GlacierCut) X(FreshBread) X(GreatBell) X(Charge) X(StaticField) X(Thunderclap) X(EnGarde) X(Flurry) X(PullStrings) X(Tangle) X(LineUp) X(LongShot) X(TimeBreak) X(WarmLight) X(Mend) X(Fireflies) X(Catalyst) X(IceArmor) X(Crescendo) X(Encore) X(Unravel) X(RiftTear) X(SlowTime) X(FastForward) X(Rewind) X(Snowglobe) X(FlurryShake) X(SnowDome) X(Smash)
#define X(n) P_##n,
enum { PASSIVES };
#undef X
#define X(n) A_##n,
enum { ABILITIES };
#undef X
#define X(n) #n,
static const char *PN[] = { PASSIVES 0 }, *AN[] = { ABILITIES 0 };
#undef X
static int find(const char **l, const char *s) {
	for (int i = 0; l[i]; i++) if (!strcmp(l[i], s)) return i;
	fprintf(stderr, "unknown %s\n", s); exit(1);
}
typedef struct { int id, cooldown; double value, bonus; } Ability;
typedef struct {
	char name[32]; int hero, rarity, dps, cap; double hp, atk, spd, frontHp, backAtk;
	int passive, turns, ambush, n; double value, team, ambushValue, startValue, power; /* power: how much stronger the effect this passive gives is, grows with stars */ int startTurns; /* the passive's first trigger */ Ability ab[3];
} Def;
enum { NOAMB, DAMAGE, MARK };
static Def defs[64]; static int ndefs;
typedef struct { char name[64]; double v; } Const;
static Const consts[64]; static int nconsts;
static double *K(const char *n) {
	for (int i = 0; i < nconsts; i++) if (!strcmp(consts[i].name, n)) return &consts[i].v;
	fprintf(stderr, "no const %s\n", n); exit(1);
}
static double W_DAMAGE, W_KILL, W_HEAL, W_SHIELD, W_LOSS, W_DOTS, W_DEBUFF, W_BUFF, W_CONTROL, W_TEMPO, W_CDS, W_COMBO, W_COST;
static double CHILL_SLOW, CHILL_T, FLARE_T, RALLY_T, POISON_RATIO, BURN_RATIO, BURN_T, REGEN_RATIO, REGEN_T, PYRE_T, POISON_T, MARK_BONUS, SHIELD_RED, RALLY_BONUS, WEAKEN, PROTECT_R, BULWARK_R, CLASH, GLOBE_T, TAUNT_T, BOSS_SH;
static double AU_BONUS, AU_TAUNT, AU_ENGARDE, AU_KEEP; // AutoUse.luau: Smart Auto's bonus and the numbers in its ability conditions
static void loadConsts(void) {
	CHILL_SLOW = *K("Effects.CHILL_SLOW"); CHILL_T = *K("Effects.CHILL_TICKS"); FLARE_T = *K("Effects.FLARE_BURN_TICKS"); RALLY_T = *K("Effects.RALLY_TICKS");
	POISON_RATIO = *K("Effects.POISON_RATIO"); BURN_RATIO = *K("Effects.BURN_RATIO"); BURN_T = *K("Effects.BURN_TICKS"); REGEN_RATIO = *K("Effects.REGEN_RATIO");
	REGEN_T = *K("Effects.REGEN_TICKS"); PYRE_T = *K("Effects.PYRE_ATTACK_BURN_TICKS"); POISON_T = *K("Effects.POISON_TICKS"); MARK_BONUS = *K("Effects.MARK_BONUS");
	SHIELD_RED = *K("Effects.SHIELD_REDUCTION"); RALLY_BONUS = *K("Effects.RALLY_BONUS"); WEAKEN = *K("Effects.POISON_WEAKEN"); PROTECT_R = *K("Tuning.PROTECT_SHIELD_RATIO");
	BULWARK_R = *K("Tuning.BULWARK_SHIELD_RATIO"); CLASH = *K("Tuning.MYTHIC_CLASH"); GLOBE_T = *K("Tuning.GLOBE_TURNS");
	W_DAMAGE = *K("SmartAuto.damage"); W_KILL = *K("SmartAuto.kill"); W_HEAL = *K("SmartAuto.heal"); W_SHIELD = *K("SmartAuto.shield"); W_LOSS = *K("SmartAuto.allyLoss");
	W_DOTS = *K("SmartAuto.dots"); W_DEBUFF = *K("SmartAuto.debuff"); W_BUFF = *K("SmartAuto.buff"); W_CONTROL = *K("SmartAuto.control"); W_TEMPO = *K("SmartAuto.tempo");
	W_CDS = *K("SmartAuto.cooldowns"); W_COMBO = *K("SmartAuto.combo"); W_COST = *K("SmartAuto.cost");
	TAUNT_T = *K("Tuning.TAUNT_TURNS"); BOSS_SH = *K("Tuning.BOSS_SHIELD");
	AU_BONUS = *K("AutoUse.BONUS"); AU_TAUNT = *K("AutoUse.Taunt.below"); AU_ENGARDE = *K("AutoUse.EnGarde.below"); AU_KEEP = *K("AutoUse.Snowglobe.below");
}
typedef struct { double dmg; int ticks, src, boosted; } Dot; // boosted: Puppeteer already strengthened this copy
typedef struct {
	const Def *d; int side, row, slot; double maxHp, hp, atk, spd, shield;
	int regen, chill, frozen, skipped, rally, extraRound, undo, marked, trapped, trapSrc, taunt, cd[3], alive, turns, acted, gen, nb, np, haste, shieldSrc, counterTurn; double hasteShare, rallyUp, regenUp, markUp; // the giver's power
	Dot *b, *p; // point into the battle's own dot store; kept last so copying a unit's header (up to b) never copies them
} Unit;
// Header first, so a Smart Auto copy can take it in one go (see cloneBattle).
typedef struct Battle { int n, nq, round, cur, started, tie, pvp, limit, all[2], combos, turn, nbroke, globed, broke[32][2]; unsigned live[2], trapM[2]; unsigned short pm[64]; double hpSum[2], atkSum[2]; /* live/trapM: bit i = unit i alive / trapped, per side; pm[p]: units with passive p; hpSum/atkSum: max HP and attack of living units, per side */ const Ability *last[2]; struct Battle *scratch, *scratch2; int q[256]; Unit u[12]; Dot dots[12][2][MAXD]; } Battle; // dots kept apart so the 12 units sit close together in memory
typedef unsigned List; // bit i = unit i
static volatile LONG overflow;
#define EACH(L) for (unsigned _m = (L), k; _m && (k = __builtin_ctz(_m), 1); _m &= _m - 1) // k = unit index, ascending

// ---- helpers, same names and order of steps as the game ----
static inline double speedOf(const Unit *u) { double s = u->haste > 0 ? u->spd * (1 + u->hasteShare) : u->spd; return u->chill > 0 ? s * (1 - CHILL_SLOW) : s; }
static int before(const Unit *a, const Unit *b, int tie) {
	double x = speedOf(a), y = speedOf(b);
	if (x != y) return x > y;
	if (a->side != b->side) return a->side == tie;
	if (a->row != b->row) return a->row < b->row;
	return a->slot < b->slot;
}
static inline List aliveOn(const Battle *B, int side) { return B->live[side]; }
static inline List hittable(const Battle *B, int side) { return B->live[side] & ~B->trapM[side]; }
static double teamBonus(const Battle *B, int side, int passive) {
	double best = 0;
	for (unsigned m = B->live[side] & B->pm[passive]; m; m &= m - 1) { double t = B->u[__builtin_ctz(m)].d->team; if (t > best) best = t; }
	return best;
}
static double poisonedBonus(const Battle *B, int side) { // Alchemist and Herbalist: the bigger one counts
	double best = 0;
	for (unsigned m = B->live[side] & (B->pm[P_PoisonOnAttack] | B->pm[P_RegenOnAttack]); m; m &= m - 1) { double v = B->u[__builtin_ctz(m)].d->value; if (v > best) best = v; }
	return best;
}
static inline int firstWith(const Battle *B, int side, int passive) { unsigned m = B->live[side] & B->pm[passive]; return m ? __builtin_ctz(m) : -1; }
static int fromOther(const Dot *l, int n, int id) { for (int i = 0; i < n; i++) if (l[i].src != id) return 1; return 0; }
static inline int bad(const Unit *u) { return (u->nb > 0) + (u->np > 0) + (u->marked != 0) + (u->chill > 0) + (u->frozen != 0); }
static double totalBurn(const Unit *u) { double t = 0; for (int i = 0; i < u->nb; i++) t += u->b[i].dmg * u->b[i].ticks; return t; }
static int leastHealth(const Battle *B, List l) { int r = -1; EACH(l) if (r < 0 || B->u[k].hp < B->u[r].hp) r = k; return r; }
static int highestAttack(const Battle *B, List l, int except) { int r = -1; EACH(l) if (k != except && (r < 0 || B->u[k].atk > B->u[r].atk)) r = k; return r; }
static int bestAttacker(const Battle *B, List l, int except) {
	List d = 0;
	EACH(l) if (k != (unsigned)except && B->u[k].d->dps) d |= 1u << k;
	return highestAttack(B, d ? d : l, except);
}
static int mostEffects(const Battle *B, List l) { int r = -1; EACH(l) { int c = bad(&B->u[k]); if (c > 0 && (r < 0 || c > bad(&B->u[r]))) r = k; } return r; }
static int weakest(const Battle *B, List l) { int r = -1; double rf = 0; EACH(l) { double f = B->u[k].hp / B->u[k].maxHp; if (r < 0 || f < rf) { r = k; rf = f; } } return r; }
static void push(Dot *l, int *n, Dot d) { if (*n < MAXD) l[(*n)++] = d; else InterlockedIncrement(&overflow); }
static void qFront(Battle *B, int id) {
	if (B->nq >= 255) { InterlockedIncrement(&overflow); return; }
	memmove(B->q + 1, B->q, sizeof(int) * B->nq); B->q[0] = id; B->nq++;
}
static void addShield(Battle *B, int t, double a, int s) { Unit *u = &B->u[t]; if (u->alive && a >= u->shield) { u->shield = a; u->shieldSrc = s; } }
static void heal(Battle *B, int t, double amount) {
	Unit *u = &B->u[t];
	if (!u->alive) return;
	amount = floor(amount);
	double was = u->hp; u->hp = fmin(u->maxHp, u->hp + amount);
	double extra = was + amount - u->maxHp;
	if (extra > 0) for (unsigned m = B->live[u->side] & B->pm[P_OverhealToShield]; m; m &= m - 1) {
		int s = __builtin_ctz(m);
		{
			double cap = floor(u->maxHp * B->u[s].d->value);
			if (u->shield < cap) addShield(B, t, fmin(cap, u->shield + extra), s);
			break;
		}
	}
}
static void cleanse(Unit *u) { u->nb = u->np = 0; u->gen++; u->marked = 0; u->chill = 0; u->frozen = 0; }
static void applyDamage(Battle *B, int t, double amount, int s) { // s: who hit, -1 for Burn and Poison
	Unit *u = &B->u[t];
	if (B->pvp && B->round >= 15) amount = floor(amount * (1 + (B->round - 15 + 1) * 0.25));
	if (u->d->passive == P_DamageReduction) amount = floor(amount * (1 - u->d->value));
	if (u->shield > 0) { double a = fmin(u->shield, floor(amount * SHIELD_RED)); u->shield -= a; amount -= a;
		if (u->shield <= 0 && s >= 0 && B->u[s].side != u->side && B->nbroke < 32) { B->broke[B->nbroke][0] = t; B->broke[B->nbroke++][1] = s; } }
	u->hp = fmax(0, u->hp - amount);
	if (u->hp > 0) return;
	for (unsigned m = B->live[u->side] & B->pm[P_UndoDefeat] & ~(1u << t); m; m &= m - 1) {
		int i = __builtin_ctz(m); Unit *a = &B->u[i];
		if (!a->undo) {
			a->undo = 1; u->hp = fmax(1, floor(u->maxHp * a->d->value)); cleanse(u); return;
		}
	}
	u->alive = 0; B->live[u->side] &= ~(1u << t); B->hpSum[u->side] -= u->maxHp; B->atkSum[u->side] -= u->atk;
	u->chill = u->frozen = u->rally = u->haste = u->nb = u->np = u->regen = u->marked = u->taunt = 0; u->shield = 0;
}
static int blocked(const Battle *B, int t, int s) { return !B->u[t].alive || (B->u[t].trapped > 0 && B->u[t].side != B->u[s].side); }
static void addBurn(Battle *B, int t, int s, double ticks) {
	if (blocked(B, t, s)) return;
	Unit *u = &B->u[t];
	push(u->b, &u->nb, (Dot){ fmax(1, floor(B->u[s].atk * BURN_RATIO * (1 + teamBonus(B, B->u[s].side, P_LongBurnOnAttack)))), (int)ticks, s });
}
static inline double poisonPower(const Battle *B, int s) { return B->u[s].d->passive == P_PoisonAndMark ? B->u[s].d->power : 0; }
static void addPoison(Battle *B, int t, int s) {
	if (blocked(B, t, s)) return;
	Unit *u = &B->u[t];
	push(u->p, &u->np, (Dot){ fmax(1, floor(B->u[s].atk * POISON_RATIO * (1 + teamBonus(B, B->u[s].side, P_PoisonOnAttack)) * (1 + poisonPower(B, s)))), (int)POISON_T, s });
}
static void addRegen(Battle *B, int t, int ticks, double up) { Unit *u = &B->u[t]; if (!u->alive) return; if (!u->regen || up > u->regenUp) u->regenUp = up; if (ticks > u->regen) u->regen = ticks; }
static void addMark(Battle *B, int t, int s) {
	if (blocked(B, t, s)) return;
	Unit *u = &B->u[t]; double up = B->u[s].d->passive == P_MarkAfterChill ? B->u[s].d->power : 0;
	if (!u->marked || up > u->markUp) u->markUp = up;
	u->marked = 1;
}
static void addChill(Battle *B, int t, int s) {
	if (blocked(B, t, s)) return;
	Unit *u = &B->u[t];
	u->chill = (int)CHILL_T;
	for (int at = 0; at < B->nq; at++) if (B->q[at] == t) {
		memmove(B->q + at, B->q + at + 1, sizeof(int) * (B->nq - at - 1)); B->nq--;
		int spot = B->nq;
		for (int i = 0; i < B->nq; i++) if (before(u, &B->u[B->q[i]], B->tie)) { spot = i; break; }
		memmove(B->q + spot + 1, B->q + spot, sizeof(int) * (B->nq - spot)); B->q[spot] = t; B->nq++;
		break;
	}
}
static void addHaste(Battle *B, int t, double share, int ticks) { Unit *u = &B->u[t]; if (!u->alive || (u->haste > 0 && u->hasteShare > share)) return; u->haste = ticks; u->hasteShare = share; }
static void addRally(Battle *B, int t, int ticks, int s) {
	Unit *u = &B->u[t]; if (!u->alive) return;
	int p = B->u[s].d->passive; double up = p == P_RallyOnAttack || p == P_RallyFrontAtStart || p == P_CleanseOnTurn ? B->u[s].d->power : 0;
	if (u->rally <= 0 || up > u->rallyUp) u->rallyUp = up;
	if (ticks > u->rally) u->rally = ticks;
}
static Dot copyDot(Dot d, double up, int newest) { if (newest && !d.boosted) { d.dmg = floor(d.dmg * (1 + up)); d.boosted = 1; } return d; }
static void copyEffects(Battle *B, int from, int to, int s) {
	Unit *f = &B->u[from], *t = &B->u[to];
	if (!blocked(B, to, s)) { // no copies into a snow globe
		int newest = B->u[s].d->passive == P_CopyEffects; // Puppeteer: only the newest Burn and Poison
		for (int i = newest && f->nb ? f->nb - 1 : 0, n = f->nb; i < n; i++) push(t->b, &t->nb, copyDot(f->b[i], B->u[s].d->power, newest));
		for (int i = newest && f->np ? f->np - 1 : 0, n = f->np; i < n; i++) push(t->p, &t->np, copyDot(f->p[i], B->u[s].d->power, newest));
	}
	if (f->marked) addMark(B, to, s);
	if (f->chill > 0) addChill(B, to, s);
}
static void copyOne(Battle *B, int from, int to, int s) { // Rift Tear: the first of Burn, Poison, Chill and Mark; the newest Burn or Poison
	Unit *f = &B->u[from], *t = &B->u[to];
	if (blocked(B, to, s)) return;
	if (f->nb) push(t->b, &t->nb, f->b[f->nb - 1]);
	else if (f->np) push(t->p, &t->np, f->p[f->np - 1]);
	else if (f->chill > 0) addChill(B, to, s);
	else if (f->marked) addMark(B, to, s);
}
static int taunter(const Battle *B, List l) { EACH(l) if (B->u[k].taunt > 0) return k; return -1; } // draws every single-target hit
static int pickTarget(Battle *B, int side, int who) {
	List l = hittable(B, side);
	if (taunter(B, l) >= 0) return taunter(B, l);
	int p = B->u[who].d->passive;
	if (p == P_HuntWeakest) return leastHealth(B, l);
	if (p == P_JumpToBack) EACH(l) if (B->u[k].row == BACK) return k;
	int best = -1;
	EACH(l) { const Unit *u = &B->u[k]; if (best < 0 || u->row < B->u[best].row || (u->row == B->u[best].row && u->slot < B->u[best].slot)) best = k; }
	return best;
}
static void hit(Battle *B, int ai, int ti, double base, int isAbility, int counter) {
	Unit *a = &B->u[ai], *t = &B->u[ti];
	if (!t->alive || !a->alive || t->trapped > 0) return;
	double dmg = base; const Def *own = a->d; int foe = t->side != a->side;
	if (a->np > 0) dmg *= 1 - WEAKEN;
	if (foe && a->chill > 0) { int h = firstWith(B, t->side, P_WinterHush); if (h >= 0) dmg *= 1 - B->u[h].d->value; }
	if (own->passive == P_BurnAndDouble && fromOther(t->b, t->nb, ai)) { dmg *= 1 + own->value; B->combos++; }
	if (a->rally > 0) dmg *= 1 + RALLY_BONUS + teamBonus(B, a->side, P_RallyTeamAtStart) + a->rallyUp;
	if (foe && t->chill > 0) dmg *= 1 + teamBonus(B, a->side, P_FrostStance);
	if (foe && t->np > 0) dmg *= 1 + poisonedBonus(B, a->side);
	int first = foe && t->acted != B->round, countsMarked = t->marked || (own->ambush == MARK && first);
	if (own->ambush == DAMAGE && first) { dmg *= 1 + own->ambushValue; B->combos++; }
	if (own->passive == P_MarkAndHunt && countsMarked) dmg *= 1 + own->value;
	else if (own->passive == P_StrongWhileShielded && a->shield > 0) { dmg *= 1 + own->value; B->combos++; }
	else if (own->passive == P_StrongWhileHurt) dmg *= 1 + own->value * (1 - a->hp / a->maxHp);
	else if (own->passive == P_FrostStance && a->row == FRONT && t->chill > 0) { dmg *= 1 + own->value; B->combos++; }
	else if (own->passive == P_RiftPower) {
		int c = 0;
		for (unsigned m = B->live[t->side]; m; m &= m - 1) c += bad(&B->u[__builtin_ctz(m)]);
		dmg *= 1 + own->value * (own->cap && c > own->cap ? own->cap : c);
	} else if (own->passive == P_Pierce && foe && bad(t) > 0) dmg *= 1 + own->team;
	int wasMarked = t->marked;
	if (countsMarked) { dmg *= 1 + MARK_BONUS + (t->marked ? t->markUp : 0) + (own->passive == P_HuntWeakest ? own->value : 0); B->combos++; }
	applyDamage(B, ti, floor(dmg), ai);
	if (isAbility && wasMarked && t->alive && own->passive != P_HuntWeakest) t->marked = 0;
	if (!counter && foe && t->row == FRONT) {
		List l = hittable(B, t->side) & B->pm[P_StrikeBack];
		EACH(l) if (B->u[k].counterTurn != B->turn) { B->u[k].counterTurn = B->turn; hit(B, k, ai, B->u[k].atk * B->u[k].d->value, 0, 1); }
	}
	if (!t->alive) {
		if (own->passive == P_HuntWeakest && wasMarked && a->alive && a->extraRound != B->round) { a->extraRound = B->round; qFront(B, ai); }
		return;
	}
	switch (own->passive) {
	case P_BurnAndDouble: addBurn(B, ti, ai, BURN_T); break;
	case P_PoisonAndMark: addPoison(B, ti, ai); if (!isAbility) addMark(B, ti, ai); break;
	case P_MarkAndHunt: addMark(B, ti, ai); break;
	case P_PoisonOnAttack: if (!isAbility) addPoison(B, ti, ai); break;
	case P_ChillOnAttack: {
		addChill(B, ti, ai); int x = -1; List l = aliveOn(B, a->side);
		EACH(l) if (k != (unsigned)ai && (x < 0 || speedOf(&B->u[k]) < speedOf(&B->u[x]))) x = k;
		if (x >= 0) addHaste(B, x, own->value, 2);
		break;
	}
	case P_MarkAfterChill: addChill(B, ti, ai); break;
	case P_LongBurnOnAttack: if (!isAbility) addBurn(B, ti, ai, PYRE_T); break;
	}
}
static void afterAttack(Battle *B, int ui, int ti) {
	Unit *u = &B->u[ui], *t = &B->u[ti]; List foes = hittable(B, !u->side); int x;
	switch (u->d->passive) {
	case P_RegenOnAttack: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) addRegen(B, x, (int)REGEN_T, 0); break;
	case P_RallyOnAttack: if ((x = bestAttacker(B, aliveOn(B, u->side), ui)) >= 0) addRally(B, x, (int)RALLY_T, ui); break;
	case P_Pierce: EACH(foes) if (k != ti && B->u[k].row == BACK) { hit(B, ui, k, u->atk * u->d->value, 0, 0); break; } break;
	case P_StrongWhileShielded: if (u->shield > 0 && (x = weakest(B, aliveOn(B, u->side))) >= 0) { double a = floor(B->u[x].maxHp * u->d->team); if (a > B->u[x].shield) addShield(B, x, a, ui); } break;
	case P_ChainLightning: EACH(foes) if (k != ti && bad(&B->u[k]) > 0) hit(B, ui, k, u->atk * (u->d->value + u->d->team * bad(&B->u[k])), 0, 0); break;
	case P_CopyEffects:
		if (t->alive && bad(t) > 0) {
			int to = -1;
			EACH(foes) if (k != ti && (to < 0 || bad(&B->u[k]) < bad(&B->u[to]))) to = k;
			if (to >= 0) copyEffects(B, ti, to, ui);
		}
		break;
	case P_FrostStance: if (u->row == BACK) EACH(foes) addChill(B, k, ui); break;
	}
}
static int idle(Battle *B, int ui, int id) { // would do nothing right now (BattleEngine wouldDoNothing)
	Unit *u = &B->u[ui];
	{
		int no = 0; List l;
		switch (id) {
		case A_Bulwark: case A_IceArmor: no = u->shield > 0; break;
		case A_Encore: { const Ability *x = B->last[u->side]; no = !x || (x->id != A_TimeBreak && idle(B, ui, x->id)); break; }
		case A_Catalyst: no = 1; l = hittable(B, !u->side); EACH(l) if (B->u[k].np) no = 0; break;
		case A_Tangle: l = aliveOn(B, !u->side); no = __builtin_popcount(l) < 2 || mostEffects(B, l) < 0; break;
		case A_Rewind: no = 1; l = aliveOn(B, u->side); EACH(l) if (k != ui) for (int c = 0; c < 3; c++) if (B->u[k].cd[c] > 0) no = 0; break;
		case A_TimeBreak: no = !(u->shield > 0 && u->turns > 1 && u->turns % 3 == 1); break;
		case A_Mend: no = 1; l = aliveOn(B, u->side); EACH(l) if (B->u[k].hp < B->u[k].maxHp) no = 0; break;
		case A_FastForward: no = __builtin_popcount(hittable(B, u->side)) < 2; break;
		case A_PullStrings: no = __builtin_popcount(hittable(B, !u->side)) < 2; break;
		case A_Snowglobe: no = 1; l = hittable(B, u->side); EACH(l) if (B->u[k].hp < B->u[k].maxHp) no = 0; break;
		}
		return no;
	}
}
static int ready(Battle *B, int ui, int i) { return B->u[ui].cd[i] <= 0 && !idle(B, ui, B->u[ui].d->ab[i].id); }
static int firstReady(Battle *B, int ui) { for (int i = 0; i < B->u[ui].d->n; i++) if (ready(B, ui, i)) return i; return -1; }
static void trap(Battle *B, int t, int s, int turns) { Unit *u = &B->u[t]; if (!u->alive) return; if (turns > u->trapped) u->trapped = turns; if (u->trapped > 0) B->trapM[u->side] |= 1u << t; u->trapSrc = s; }
static void runAbility(Battle *B, int ui, const Ability *ab) {
	Unit *u = &B->u[ui]; int fs = !u->side, x; double power = u->atk * ab->value; List l = hittable(B, fs), a;
	switch (ab->id) {
	case A_Volley: case A_RiftTear: case A_TimeBreak: if (ab->id == A_TimeBreak) u->shield = 0; EACH(l) hit(B, ui, k, power, 1, 0);
		if (ab->id == A_RiftTear && (x = mostEffects(B, aliveOn(B, fs))) >= 0) { a = hittable(B, fs); EACH(a) if (!bad(&B->u[k])) copyOne(B, x, k, ui); }
		break;
	case A_VoidStep: { // the enemy with the most debuffs: up to 3 add damage, then they are spent
		if ((x = taunter(B, l)) < 0 && (x = mostEffects(B, l)) < 0) x = pickTarget(B, fs, ui);
		if (x < 0) break;
		Unit *t = &B->u[x]; int sp[5] = { t->nb > 0, t->np > 0, t->marked != 0, t->chill > 0, t->frozen != 0 }, n = 0;
		for (int j = 0; j < 5; j++) if (sp[j] && n < 3) n++; else sp[j] = 0;
		hit(B, ui, x, u->atk * (ab->value + ab->bonus * n), 1, 0);
		if (sp[0]) t->nb = 0;
		if (sp[1]) t->np = 0;
		if (sp[2]) t->marked = 0;
		if (sp[3]) t->chill = 0;
		if (sp[4]) t->frozen = 0;
		break;
	}
	case A_Protect: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) addShield(B, x, floor(B->u[x].maxHp * PROTECT_R), ui); break;
	case A_Taunt: case A_EnGarde: u->taunt = (int)TAUNT_T; break;
	case A_Bulwark: addShield(B, ui, floor(u->maxHp * BULWARK_R), ui); break;
	case A_Flare: EACH(l) addBurn(B, k, ui, FLARE_T); break;
	case A_Detonate:
		if ((x = taunter(B, l)) < 0) EACH(l) if (x < 0 || totalBurn(&B->u[k]) > totalBurn(&B->u[x])) x = k;
		if (x >= 0) { double total = totalBurn(&B->u[x]); B->u[x].nb = 0; hit(B, ui, x, fmax(total, power), 1, 0); }
		break;
	case A_RibbonDance: case A_LongShot: case A_LineUp:
		if ((x = taunter(B, l)) >= 0 || (x = leastHealth(B, l)) >= 0) { hit(B, ui, x, power, 1, 0); if (ab->id == A_LineUp) addMark(B, x, ui); }
		break;
	case A_Swarm: case A_ToxicCloud: EACH(l) { hit(B, ui, k, power, 1, 0); addPoison(B, k, ui); } break;
	case A_IceHook: case A_GlacierCut: if ((x = pickTarget(B, fs, ui)) >= 0) { hit(B, ui, x, power, 1, 0); addChill(B, x, ui); } break;
	case A_FreshBread: a = aliveOn(B, u->side); EACH(a) { heal(B, k, floor(B->u[k].maxHp * ab->value)); addRegen(B, k, (int)REGEN_T, 0); } break;
	case A_GreatBell: a = aliveOn(B, u->side); EACH(a) if (bad(&B->u[k]) > 0) cleanse(&B->u[k]); EACH(l) hit(B, ui, k, power, 1, 0); break;
	case A_Charge: case A_Smash:
		a = 0; EACH(l) if (B->u[k].row == FRONT) a |= 1u << k;
		if (!a) a = ab->id == A_Charge ? ((x = pickTarget(B, fs, ui)) >= 0 ? 1u << x : 0) : l; // Charge with no front row: one enemy
		EACH(a) hit(B, ui, k, power, 1, 0);
		break;
	case A_StaticField: EACH(l) { hit(B, ui, k, power, 1, 0); addMark(B, k, ui); } break;
	case A_Thunderclap: EACH(l) hit(B, ui, k, bad(&B->u[k]) > 0 ? power * 2 : power, 1, 0); break;
	case A_Flurry: x = pickTarget(B, fs, ui); for (int k = 0; k < 3; k++) if (x >= 0) hit(B, ui, x, power, 1, 0); break;
	case A_PullStrings:
		if ((x = highestAttack(B, l, -1)) >= 0) { int v = -1; EACH(l) if (k != x) { v = k; break; } if (v >= 0) hit(B, x, v, B->u[x].atk * ab->value, 1, 0); }
		break;
	case A_Tangle: if ((x = mostEffects(B, l)) >= 0) EACH(l) if (k != x) copyEffects(B, x, k, ui); break;
	case A_WarmLight: case A_Mend: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) heal(B, x, floor(B->u[x].maxHp * ab->value)); break;
	case A_Fireflies: a = aliveOn(B, u->side); EACH(a) heal(B, k, floor(B->u[k].maxHp * ab->value)); break;
	case A_Catalyst: {
		double dealt = 0;
		EACH(l) {
			Unit *f = &B->u[k]; double total = 0;
			for (int j = 0; j < f->np; j++) total += f->p[j].dmg * f->p[j].ticks;
			if (total > 0) { f->np = 0; double was = f->hp; applyDamage(B, k, total, ui); dealt += fmax(0, was - f->hp); }
		}
		a = aliveOn(B, u->side); EACH(a) heal(B, k, floor(dealt * ab->value / __builtin_popcount(a)));
		break;
	}
	case A_IceArmor: addShield(B, ui, floor(u->maxHp * ab->value), ui); break;
	case A_Crescendo: a = aliveOn(B, u->side); EACH(a) addRally(B, k, (int)RALLY_T, ui); break;
	case A_Unravel: if ((x = pickTarget(B, fs, ui)) >= 0) { hit(B, ui, x, power, 1, 0); addBurn(B, x, ui, BURN_T); addPoison(B, x, ui); addChill(B, x, ui); } break;
	case A_SlowTime: case A_FlurryShake: EACH(l) { hit(B, ui, k, power, 1, 0); addChill(B, k, ui); } break;
	case A_FastForward: if ((x = bestAttacker(B, hittable(B, u->side), ui)) >= 0) qFront(B, x); break;
	case A_Rewind: a = aliveOn(B, u->side); EACH(a) if (k != ui) for (int c = 0; c < 3; c++) B->u[k].cd[c] = 0; break;
	case A_Snowglobe: if ((x = weakest(B, hittable(B, u->side))) >= 0) { heal(B, x, floor(B->u[x].maxHp * ab->value)); trap(B, x, ui, (int)GLOBE_T); } break;
	case A_SnowDome: a = aliveOn(B, u->side); EACH(a) addShield(B, k, floor(B->u[k].maxHp * ab->value), ui); break;
	}
}

// One move: ability index i, or -1 for a basic attack (BattleEngine.resolveAction).
static void act(Battle *B, int ui, int i) {
	Unit *u = &B->u[ui];
	if (i >= 0) {
		const Ability *ab = &u->d->ab[i]; u->cd[i] = ab->cooldown;
		if (ab->id == A_Encore) runAbility(B, ui, B->last[u->side]);
		else { runAbility(B, ui, ab); if (u->d->passive != P_RallyTeamAtStart) B->last[u->side] = ab; }
	} else {
		int t = pickTarget(B, !u->side, ui);
		if (t >= 0) { hit(B, ui, t, u->atk, 0, 0); if (u->alive) afterAttack(B, ui, t); }
	}
	for (int k = 0; k < B->nbroke; k++) { // Lamplighter: whoever broke a Shield of hers is Burned
		int s = B->u[B->broke[k][0]].shieldSrc;
		if (s >= 0 && B->u[s].d->passive == P_OverhealToShield && B->u[s].alive && !B->u[s].trapped) addBurn(B, B->broke[k][1], s, B->u[s].d->startTurns);
	}
	B->nbroke = 0;
}

static Battle *newBattle(void) {
	Battle *B = malloc(sizeof(Battle));
	for (int i = 0; i < 12; i++) { B->u[i].b = B->dots[i][0]; B->u[i].p = B->dots[i][1]; }
	return B;
}
// ---- Smart Auto (SmartAuto.luau): try each choice on a copy, score what it did, keep the best ----
static void cloneBattle(Battle *S, const Battle *B) { // copies only the effects in use, not all MAXD slots
	Battle *keep = S->scratch, *keep2 = S->scratch2;
	memcpy(S, B, offsetof(Battle, q)); S->scratch = keep; S->scratch2 = keep2;
	memcpy(S->q, B->q, sizeof(int) * B->nq);
	for (int i = 0; i < B->n; i++) {
		const Unit *a = &B->u[i]; Unit *b = &S->u[i];
		memcpy(b, a, offsetof(Unit, b));
		memcpy(b->b, a->b, sizeof(Dot) * a->nb); memcpy(b->p, a->p, sizeof(Dot) * a->np);
	}
}
static inline int sbad(const Unit *u) { return (u->nb > 0) + (u->np > 0) + (u->marked != 0) + (u->chill > 0); } // SmartAuto's bad(): no Frozen
static double dotTotal(const Unit *u) { double t = 0; for (int i = 0; i < u->nb; i++) t += u->b[i].dmg * u->b[i].ticks; for (int i = 0; i < u->np; i++) t += u->p[i].dmg * u->p[i].ticks; return t; }
static int ours(const Battle *B, int side) { int n = 0; for (int i = 0; i < B->nq; i++) n += B->u[B->q[i]].side == side; return n; }
// What the score needs from the battle before the move: the same for every option, so measured once per decision.
typedef struct { double foeMax, foeAtk, allyMax, dot[12]; int bad[12], held[12], ours; } Before;
static void measureBefore(const Battle *B, int side, Before *P) {
	double foeMax = 0, foeAtk = 0, allyMax = 0;
	for (int i = 0; i < B->n; i++) { const Unit *u = &B->u[i]; if (!u->alive) continue; if (u->side == side) allyMax += u->maxHp; else { foeMax += u->maxHp; foeAtk += u->atk; } }
	P->foeMax = fmax(foeMax, 1); P->foeAtk = fmax(foeAtk, 1); P->allyMax = fmax(allyMax, 1);
	for (int i = 0; i < B->n; i++) { const Unit *u = &B->u[i]; P->dot[i] = dotTotal(u); P->bad[i] = sbad(u); P->held[i] = u->frozen || u->trapped > 0; }
	P->ours = ours(B, side);
}
static double smartScore(const Battle *B, const Before *P, const Battle *S, int side, int cooldown) { // B before the move, S after
	double foeMax = P->foeMax, foeAtk = P->foeAtk, allyMax = P->allyMax;
	double damage = 0, kill = 0, heal = 0, shield = 0, loss = 0, dots = 0, debuff = 0, buff = 0, control = 0, cds = 0;
	for (int i = 0; i < B->n; i++) {
		const Unit *u = &B->u[i], *v = &S->u[i];
		if (!u->alive) continue;
		if (u->side == side) {
			double gained = v->hp - u->hp;
			if (gained > 0) heal += gained / allyMax; else loss += -gained / allyMax;
			shield += fmax(0, v->shield - u->shield) * (1.25 - u->hp / u->maxHp) / allyMax;
			buff += (v->rally > u->rally) + (v->regen > 0 && u->regen <= 0);
			for (int k = 0; k < u->d->n; k++) cds += fmax(0, u->cd[k] - v->cd[k]);
		} else {
			damage += (u->hp - v->hp) / foeMax;
			if (!v->alive) kill += u->atk / foeAtk;
			dots += fmax(0, dotTotal(v) - P->dot[i]) / foeMax;
			debuff += fmax(0, sbad(v) - P->bad[i]);
			int was = P->held[i], now = v->frozen || v->trapped > 0;
			if (v->alive && now && !was) control += u->atk / foeAtk;
		}
	}
	double tempo = fmax(0, ours(S, side) - P->ours);
	return W_DAMAGE * damage + W_KILL * kill + W_HEAL * heal + W_SHIELD * shield - W_LOSS * loss + W_DOTS * dots + W_DEBUFF * debuff
		+ W_BUFF * buff + W_CONTROL * control + W_TEMPO * tempo + W_CDS * cds + W_COMBO * S->combos - W_COST * cooldown;
}
// AutoUse conditions (src/shared/Combat/AutoUse.luau, checked as SmartAuto.conditionMet does, on the battle before the move).
// When an ability's condition holds, Smart Auto adds AU_BONUS to its score. Only hero abilities with a condition are here; the rest are "scored".
static int allyLow(const Battle *B, int ui, int row, double below) { // another living ally (in row, if row) under below of max health
	List l = aliveOn(B, B->u[ui].side);
	EACH(l) if (k != (unsigned)ui && (!row || B->u[k].row == row) && B->u[k].hp / B->u[k].maxHp < below) return 1;
	return 0;
}
static double autoUse(const Battle *B, int ui, int id) {
	int on = id == A_Taunt ? allyLow(B, ui, BACK, AU_TAUNT) : id == A_EnGarde ? allyLow(B, ui, BACK, AU_ENGARDE)
		: id == A_Snowglobe ? allyLow(B, ui, 0, AU_KEEP) : 0;
	return on ? AU_BONUS : 0;
}
// Plays the best move: the winning trial already is the battle after that move, so it becomes the battle
// (the three buffers swap roles; each one's scratch pointers always name the other two).
// Returns the battle to go on with, or 0 if no option scored (then the caller plays a basic attack, as before).
static Battle *smartPlay(Battle *B, int ui) { // only called when at least one ability is ready
	const Unit *u = &B->u[ui]; Battle *S = B->scratch, *Best = B->scratch2; int found = 0; double bestScore = -INFINITY; Before P;
	measureBefore(B, u->side, &P);
	for (int i = -1; i < u->d->n; i++) {
		if (i >= 0 && !ready(B, ui, i)) continue;
		cloneBattle(S, B); S->combos = 0; act(S, ui, i);
		double s = smartScore(B, &P, S, u->side, i >= 0 ? u->d->ab[i].cooldown : 0);
		if (i >= 0) s += autoUse(B, ui, u->d->ab[i].id);
		if (s > bestScore + 1e-9) { bestScore = s; found = 1; Battle *t = S; S = Best; Best = t; } // ties keep the earlier choice
	}
	if (!found) return 0;
	Best->scratch = B; Best->scratch2 = S;
	return Best;
}

// ---- turn flow ----
static void buildRound(Battle *B) {
	B->round++;
	if (B->round > 1) B->tie = !B->tie;
	B->nq = 0; double sp[12];
	for (int i = 0; i < B->n; i++) sp[i] = speedOf(&B->u[i]);
	for (int i = 0; i < B->n; i++) if (B->u[i].alive) { // insertion sort, same order as before()
		int at = B->nq++; const Unit *a = &B->u[i];
		while (at > 0) {
			int j = B->q[at - 1]; const Unit *b = &B->u[j];
			int first = sp[i] != sp[j] ? sp[i] > sp[j] : a->side != b->side ? a->side == B->tie : a->row != b->row ? a->row < b->row : a->slot < b->slot;
			if (!first) break;
			B->q[at] = j; at--;
		}
		B->q[at] = i;
	}
	int n = B->nq;
	for (int k = 0; k < n; k++) {
		const Unit *u = &B->u[B->q[k]];
		if (u->d->passive == P_UndoDefeat && B->all[u->side] && u->d->turns && B->round % u->d->turns == 0)
			for (int j = 0; j < n; j++) if (B->u[B->q[j]].side == u->side) B->q[B->nq++] = B->q[j];
	}
}
static int startTurn(Battle *B) {
	int id;
	do { if (!B->nq) buildRound(B); id = B->q[0]; B->nq--; memmove(B->q, B->q + 1, sizeof(int) * B->nq); } while (!B->u[id].alive);
	Unit *u = &B->u[id]; B->cur = id; B->turn++; u->turns++; u->acted = B->round;
	if (!B->started) {
		B->started = 1;
		for (int o = 0; o < B->n; o++) {
			const Def *d = B->u[o].d; List l = aliveOn(B, B->u[o].side);
			EACH(l) {
				int x = k, front = B->u[x].row == FRONT;
				if (d->passive == P_RegenTeamAtStart) addRegen(B, x, d->turns, d->power);
				else if (d->passive == P_RallyTeamAtStart || (d->passive == P_RallyFrontAtStart && front)) addRally(B, x, d->turns, o);
				else if (d->passive == P_FrontShieldAtStart && front) addShield(B, x, floor(B->u[x].maxHp * d->value), o);
				else if (d->passive == P_JumpToBack && d->startTurns) addHaste(B, x, d->startValue, d->startTurns);
				else if (d->passive == P_UndoDefeat) addShield(B, x, floor(B->u[x].maxHp * d->startValue), o);
			}
		}
	}
	if (u->trapped > 0) {
		u->skipped = 1; // a globe turn is a skipped turn: no freeze straight after it
		B->globed = 1; // and its Rally and Haste don't tick down
		if (--u->trapped == 0) { B->trapM[u->side] &= ~(1u << id); u->trapSrc = -1; }
		return 0;
	}
	if (u->taunt > 0) u->taunt--;
	for (int i = 0; i < 3; i++) if (u->cd[i] > 0) u->cd[i]--;
	if (u->regen) { heal(B, id, floor(u->maxHp * (REGEN_RATIO + u->regenUp))); int b; if (!--u->regen && (b = firstWith(B, u->side, P_RegenTeamAtStart)) >= 0) addRally(B, id, 1, b); }
	for (int kind = 0; kind < 2; kind++) {
		Dot *l = kind ? u->p : u->b; int *n = kind ? &u->np : &u->nb, gen = u->gen, out = 0;
		for (int i = 0; i < *n && u->gen == gen; i++) {
			double was = u->hp; applyDamage(B, id, l[i].dmg, -1);
			int bee = kind && u->hp < was ? firstWith(B, !u->side, P_PoisonHeals) : -1;
			if (bee >= 0) heal(B, leastHealth(B, aliveOn(B, !u->side)), (was - u->hp) * B->u[bee].d->value);
			if (!u->alive) return 0;
			l[i].ticks--;
		}
		if (u->gen == gen) { for (int i = 0; i < *n; i++) if (l[i].ticks > 0) l[out++] = l[i]; *n = out; }
	}
	if (u->chill > 0 && !--u->chill) { int f = firstWith(B, !u->side, P_MarkAfterChill); if (f >= 0) addMark(B, id, f); }
	if (u->frozen) { u->frozen = 0; u->skipped = 1; return 0; }
	u->skipped = 0;
	if (u->d->passive == P_CleanseOnTurn) { int x = mostEffects(B, aliveOn(B, u->side)); if (x >= 0) { cleanse(&B->u[x]); addRally(B, x, 1, id); } }
	if (u->d->passive == P_ShieldEvery3 && u->turns % 3 == 0) addShield(B, id, BOSS_SH, id);
	else if (u->d->passive == P_WindUp && u->turns % 3 == 0) addShield(B, id, floor(u->maxHp * u->d->value), id);
	return 1;
}
static double share(const Battle *B, int side) {
	double h = 0, m = 0;
	for (int i = 0; i < B->n; i++) if (B->u[i].side == side) { m += B->u[i].maxHp; if (B->u[i].alive) h += B->u[i].hp; }
	return m > 0 ? h / m : 0;
}
typedef struct { const Def *d[5]; int row[5], n; } Team;
static int QUICK; static int quickChoose(Battle *B, int ui, int first); // below main loop helpers
static int fight(Battle *B, const Team *P, const Team *E, double scaleP, double scaleE, int pvp, int tie) { // 1 = side P wins
	B->n = B->nq = B->round = B->started = B->turn = B->nbroke = B->globed = 0; B->live[0] = B->live[1] = B->trapM[0] = B->trapM[1] = 0; memset(B->pm, 0, sizeof B->pm); B->tie = tie; B->pvp = pvp; B->limit = pvp ? 30 : 60; B->last[0] = B->last[1] = 0;
	for (int s = 0; s < 2; s++) {
		const Team *T = s ? E : P; double m = s ? scaleE : scaleP; int slot[4] = { 0 }, seen = 0, count = 0;
		for (int i = 0; i < T->n; i++) {
			Unit *u = &B->u[B->n++]; const Def *d = T->d[i];
			memset(u, 0, offsetof(Unit, b));
			u->d = d; u->side = s; u->row = T->row[i]; u->slot = ++slot[u->row]; u->maxHp = d->hp; u->atk = d->atk; u->spd = d->spd; u->alive = 1; u->trapSrc = u->shieldSrc = -1; B->live[s] |= 1u << (B->n - 1); B->pm[d->passive] |= 1u << (B->n - 1);
			if (u->row == FRONT && d->frontHp) u->maxHp = floor(u->maxHp * (1 + d->frontHp));
			if (u->row == BACK && d->backAtk) u->atk = floor(u->atk * (1 + d->backAtk));
			if (m != 1) { u->maxHp = floor(u->maxHp * m); u->atk = floor(u->atk * m); }
			u->hp = u->maxHp;
			if (!(seen >> d->rarity & 1)) { seen |= 1 << d->rarity; count++; }
		}
		B->all[s] = count == 5;
	}
	for (int i = 0; i < B->n; i++) {
		Unit *u = &B->u[i]; int others = 0;
		if (u->d->rarity != 4) continue;
		for (int j = 0; j < B->n; j++) others += j != i && B->u[j].side == u->side && B->u[j].d->rarity == 4;
		if (others) { u->atk = floor(u->atk * (1 - CLASH * others)); u->maxHp = floor(u->maxHp * (1 - CLASH * others)); u->hp = u->maxHp; }
	}
	B->hpSum[0] = B->hpSum[1] = B->atkSum[0] = B->atkSum[1] = 0;
	for (int i = 0; i < B->n; i++) { B->hpSum[B->u[i].side] += B->u[i].maxHp; B->atkSum[B->u[i].side] += B->u[i].atk; }
	for (;;) {
		if (startTurn(B)) {
			int ui = B->cur, i = firstReady(B, ui);
			int smart = i >= 0 && (B->u[ui].side == 0 || pvp);
			if (smart && QUICK) act(B, ui, quickChoose(B, ui, i));
			else { Battle *next = smart ? smartPlay(B, ui) : 0; if (next) B = next; else act(B, ui, smart ? -1 : i); }
		}
		Unit *u = &B->u[B->cur];
		if (!B->globed) { if (u->rally > 0) u->rally--; if (u->haste > 0) u->haste--; }
		B->globed = 0;
		int p = __builtin_popcount(B->live[0]), e = __builtin_popcount(B->live[1]);
		if (!e) return p > 0 || !pvp;
		if (!p) return 0;
		if (B->round > B->limit) return pvp && share(B, 0) > share(B, 1);
	}
}

// ---- every team against every opponent ----
static Team *teams; static int nteams; static double *str[3], *tot;
typedef struct { int g, tie; double lo, hi; Team t; } Foe;
static Foe foes[32]; static int nfoes, THREADS = 14; static volatile LONG nextTeam;
// Result cache: a team's result against a foe depends only on the heroes' and foe's data and the constants,
// so each (team, foe) keeps its last two results with a hash of everything they depended on. The balancer
// changes one or two heroes per try, so most results repeat exactly and are not fought again.
typedef struct { uint64_t k[2]; double r[2]; } Cached;
static Cached *cache; static uint64_t *teamKey, foeKey[32]; static volatile LONG64 fought;
static uint64_t fnv(const void *p, size_t n, uint64_t h) { const unsigned char *c = p; while (n--) { h ^= *c++; h *= 1099511628211ULL; } return h; }
// Saved results (TABLE=file): every result also goes into a file that all running simulators share, so nothing is fought twice, not even
// after a restart. Each entry is 57 bits of the fight's key and 7 bits for which of the 128 possible results it was; 0 = empty. The key covers
// the heroes, rows, foe, constants, EXACT or Quick, and a hash of this program, so a rebuild with other fight code starts fresh by itself.
// shortcut: a full table overwrites old results (TABLE_MB, default 1024 = 134 million results); make it larger if long runs repeat a lot.
static volatile LONG64 *table; static uint64_t buckets, salt;
static uint64_t mix(uint64_t x) { x ^= x >> 30; x *= 0xbf58476d1ce4e5b9ULL; x ^= x >> 27; x *= 0x94d049bb133111ebULL; return x ^ x >> 31; }
static DWORD WINAPI flusher(LPVOID arg) { (void)arg; for (;;) { Sleep(180000); FlushViewOfFile((void *)table, 0); } } // Windows also writes it when the program ends or is killed
static void openTable(const char *path) {
	char exe[MAX_PATH]; static unsigned char buf[65536]; size_t n; salt = 14695981039346656037ULL;
	GetModuleFileNameA(0, exe, MAX_PATH); FILE *f = fopen(exe, "rb");
	if (!f) { fprintf(stderr, "cannot read %s, so no saved results\n", exe); return; }
	while ((n = fread(buf, 1, sizeof buf, f))) salt = fnv(buf, n, salt);
	fclose(f); salt = fnv(&QUICK, sizeof QUICK, salt);
	const char *mb = getenv("TABLE_MB"); LARGE_INTEGER size; size.QuadPart = (LONGLONG)(mb && atoi(mb) > 0 ? atoi(mb) : 1024) << 20;
	HANDLE h = CreateFileA(path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, 0, OPEN_ALWAYS, 0, 0); LARGE_INTEGER have = { 0 };
	if (h != INVALID_HANDLE_VALUE) GetFileSizeEx(h, &have);
	if (have.QuadPart >= 64) size = have; // an existing table keeps its size
	HANDLE m = h == INVALID_HANDLE_VALUE ? 0 : CreateFileMappingA(h, 0, PAGE_READWRITE, size.HighPart, size.LowPart, 0);
	table = m ? MapViewOfFile(m, FILE_MAP_ALL_ACCESS, 0, 0, 0) : 0; buckets = size.QuadPart / 64;
	if (!table) { fprintf(stderr, "cannot open %s, so no saved results\n", path); return; }
	CloseHandle(CreateThread(0, 0, flusher, 0, 0, 0));
}
// Buckets of 8 entries (one cache line). Where the bucket is and what is stored come from two separate hashes.
static int lookup(uint64_t a, uint64_t b) {
	volatile LONG64 *e = table + (mix(b) % buckets) * 8; uint64_t tag = mix(a) | 128;
	for (int i = 0; i < 8; i++) { uint64_t v = (uint64_t)e[i]; if (!((v ^ tag) >> 7)) return (int)(v & 127); }
	return -1;
}
static void store(uint64_t a, uint64_t b, int cell) {
	volatile LONG64 *e = table + (mix(b) % buckets) * 8; uint64_t tag = mix(a) | 128; int at = (int)(tag >> 61);
	for (int i = 0; i < 8; i++) if (!e[i] || !(((uint64_t)e[i] ^ tag) >> 7)) { at = i; break; }
	e[at] = (LONG64)((tag & ~127ULL) | (uint64_t)cell);
}
static int defOf(const char *n, int h) {
	for (int i = 0; i < ndefs; i++) if (defs[i].hero == h && !strcmp(defs[i].name, n)) return i;
	fprintf(stderr, "no unit %s\n", n); exit(1);
}
static DWORD WINAPI worker(LPVOID arg) {
	Battle *B = newBattle(); B->scratch = newBattle(); B->scratch2 = newBattle(); (void)arg;
	for (;;) {
		int from = InterlockedExchangeAdd(&nextTeam, 64);
		if (from >= nteams) break;
		for (int t = from; t < from + 64 && t < nteams; t++) {
			double sum[3] = { 0 }; int cnt[3] = { 0 }, n = 0;
			for (int f = 0; f < nfoes; f++) {
				const Foe *F = &foes[f]; Cached *c = &cache[(size_t)t * nfoes + f]; double r;
				uint64_t key = fnv(&foeKey[f], 8, teamKey[t]) | 1;
				if (c->k[0] == key) r = c->r[0];
				else if (c->k[1] == key) { r = c->r[1]; c->k[1] = c->k[0]; c->r[1] = c->r[0]; c->k[0] = key; c->r[0] = r; }
				else {
					double lo = log(F->lo), hi = log(F->hi); uint64_t a = fnv(&foeKey[f], 8, teamKey[t] ^ salt), b = teamKey[t] * 0x9e3779b97f4a7c15ULL + foeKey[f] + salt;
					int cell = 0, saved = table ? lookup(a, b) : -1;
					for (int s = 6; s >= 0; s--) {
						double mid = (lo + hi) / 2, e = exp(mid); int win;
						if (saved >= 0) win = saved >> s & 1;
						else { win = fight(B, &teams[t], &F->t, 3, F->g == 1 ? 3 * e : e, F->g == 1, F->tie); n++; }
						if (win) { lo = mid; cell |= 1 << s; } else hi = mid;
					}
					if (table && saved < 0) store(a, b, cell);
					r = (lo + hi) / 2;
					c->k[1] = c->k[0]; c->r[1] = c->r[0]; c->k[0] = key; c->r[0] = r;
				}
				sum[F->g] += r; cnt[F->g]++;
			}
			InterlockedExchangeAdd64(&fought, n);
			for (int g = 0; g < 3; g++) str[g][t] = sum[g] / cnt[g];
		}
	}
	free(B->scratch); free(B->scratch2); free(B); return 0;
}
static void runAll(void) {
	HANDLE h[64]; nextTeam = 0; uint64_t dh[64], ch = fnv(consts, sizeof consts, 14695981039346656037ULL);
	for (int i = 0; i < ndefs; i++) dh[i] = fnv(&defs[i], sizeof(Def), ch);
	for (int t = 0; t < nteams; t++) { uint64_t k = ch; for (int i = 0; i < teams[t].n; i++) k = fnv(&teams[t].row[i], 4, fnv(&dh[teams[t].d[i] - defs], 8, k)); teamKey[t] = k; }
	for (int f = 0; f < nfoes; f++) { const Foe *F = &foes[f]; uint64_t k = fnv(F, offsetof(Foe, t), ch); for (int i = 0; i < F->t.n; i++) k = fnv(&F->t.row[i], 4, fnv(&dh[F->t.d[i] - defs], 8, k)); foeKey[f] = k; }
	for (int i = 0; i < THREADS; i++) h[i] = CreateThread(0, 0, worker, 0, 0, 0);
	WaitForMultipleObjects(THREADS, h, TRUE, INFINITE);
	for (int i = 0; i < THREADS; i++) CloseHandle(h[i]);
}
static int cmpf(const void *a, const void *b) { float x = *(const float *)a, y = *(const float *)b; return (x > y) - (x < y); }
static int cmp(const void *a, const void *b) { double x = tot[*(const int *)a], y = tot[*(const int *)b]; return x < y ? 1 : x > y ? -1 : 0; }
// Prints: campaign average, share of Legendaries in the best 2% of teams without Mythics, average, overflow (engine limits hit, in fights actually fought: cached ones are skipped),
// then per hero: NAME, value with random teammates, value in its best 3% of teams, share of the best 2% without Timekeeper,
// then "pair X" for each two Mythics (how much more they give together than apart),
// then "carry NAME X" for each hero: how far its teams stand above an average team when its teammates are the weakest quarter
// (a Mythic is judged without other Mythics beside it, or Rift Clash would hide how well it carries)
static void report(const double *ref) {
	static int *ord; if (!ord) ord = malloc(sizeof(int) * nteams);
	const double W[3] = { .49, .3, .21 }; // campaign and bosses 70%, PvP 30%
	double mu = 0, camp = 0;
	for (int t = 0; t < nteams; t++) { tot[t] = 0; for (int g = 0; g < 3; g++) tot[t] += W[g] * (str[g][t] - ref[2 * g]) / ref[2 * g + 1]; mu += tot[t]; camp += str[0][t]; ord[t] = t; }
	mu /= nteams; camp /= nteams; qsort(ord, nteams, sizeof(int), cmp);
	static double sum[64], top[64], pair[64][64]; static int n[64], k1[64], in1[64], pn[64][64];
	memset(sum, 0, sizeof sum); memset(top, 0, sizeof top); memset(pair, 0, sizeof pair); memset(n, 0, sizeof n); memset(k1, 0, sizeof k1); memset(in1, 0, sizeof in1); memset(pn, 0, sizeof pn);
	for (int t = 0; t < nteams; t++) for (int i = 0; i < 5; i++) {
		int a = (int)(teams[t].d[i] - defs); n[a]++; sum[a] += tot[t];
		for (int j = 0; j < 5; j++) { int b = (int)(teams[t].d[j] - defs); pair[a][b] += tot[t]; pn[a][b]++; }
	}
	int tk = defOf("Timekeeper", 1), seen1 = 0, seen2 = 0, cores = 0, lim = nteams / 50;
	for (int o = 0; o < nteams; o++) {
		const Team *T = &teams[ord[o]]; int hasTk = 0, myth = 0, leg = 0;
		for (int i = 0; i < 5; i++) { int a = (int)(T->d[i] - defs); if (k1[a] < n[a] / 33) { k1[a]++; top[a] += tot[ord[o]]; } hasTk |= a == tk; myth |= T->d[i]->rarity == 4; leg |= T->d[i]->rarity == 3; }
		if (!hasTk && seen1 < lim) { seen1++; for (int i = 0; i < 5; i++) in1[T->d[i] - defs]++; }
		if (!myth && seen2 < lim) { seen2++; cores += leg; }
	}
	printf("%.6f %.6f %.6f %ld", camp, (double)cores / lim, mu, overflow); overflow = 0;
	for (int i = 0; i < ndefs; i++) if (defs[i].hero) printf(" %s %.5f %.5f %.5f", defs[i].name, sum[i] / n[i] - mu, top[i] / k1[i], (double)in1[i] / lim);
	for (int i = 0; i < ndefs; i++) for (int j = 0; j < i; j++) if (defs[i].rarity == 4 && defs[j].rarity == 4) printf(" pair %.5f", pair[i][j] / pn[i][j] - sum[i] / n[i] - sum[j] / n[j] + mu);
	static float *mates; if (!mates) mates = malloc(sizeof(float) * nteams * 2);
	for (int h = 0; h < ndefs; h++) if (defs[h].hero) {
		float *v = mates, *sorted = mates + nteams; int m = 0; double low = 0; int got = 0;
		for (int t = 0; t < nteams; t++) { double x = 0; int in = 0; for (int i = 0; i < 5; i++) { int a = (int)(teams[t].d[i] - defs); if (a == h) in |= 1; else { x += sum[a] / n[a]; if (defs[h].rarity == 4 && defs[a].rarity == 4) in |= 2; } } in = in == 1; v[t] = in ? (float)x : 1e9f; if (in) sorted[m++] = (float)x; }
		qsort(sorted, m, sizeof(float), cmpf); float cut = sorted[m / 4];
		for (int t = 0; t < nteams; t++) if (v[t] <= cut) { low += tot[t]; got++; }
		printf(" carry %s %.5f", defs[h].name, low / got - mu);
	}
	printf("\n"); fflush(stdout);
}
static void set(char *key, double v) {
	char *a = strtok(key, "."), *b = strtok(0, "."), *c = strtok(0, "."), *d = strtok(0, "."), *e = strtok(0, "."), *g = strtok(0, ".");
	if (strcmp(a, "HeroData")) { char full[64]; if (c) sprintf(full, "%s.%s.%s", a, b, c); else sprintf(full, "%s.%s", a, b); *K(full) = v; return; }
	Def *x = &defs[defOf(b, 1)];
	if (!strcmp(c, "hp")) x->hp = v;
	else if (!strcmp(c, "atk")) x->atk = v;
	else if (!strcmp(c, "spd")) x->spd = v;
	else if (!strcmp(c, "abilities")) { Ability *b = &x->ab[atoi(d) - 1]; if (!strcmp(e, "cooldown")) b->cooldown = (int)v; else if (!strcmp(e, "bonus")) b->bonus = v; else b->value = v; }
	else if (!strcmp(d, "triggers")) { if (!strcmp(g, "turns")) x->startTurns = (int)v; else x->startValue = v; }
	else if (!strcmp(d, "ambush")) x->ambushValue = v;
	else if (!strcmp(d, "value")) x->value = v;
	else if (!strcmp(d, "team")) x->team = v;
	else if (!strcmp(d, "power")) x->power = v;
	else if (!strcmp(d, "turns")) x->turns = (int)v;
	else if (!strcmp(d, "cap")) x->cap = (int)v;
	else { fprintf(stderr, "bad key\n"); exit(1); }
}
// ---- Quick Smart Auto: the same choice rule and weights as Smart Auto, but each option's effect is worked out
// from the rules on a small summary of the 12 units instead of playing it on a copy of the battle.
// Close to Smart Auto, not exact: it skips Strike Back, Undo Defeat timing details and effects that change later hits in the same move.
typedef struct { double hp, shield, dot; unsigned char alive, burn, poison, marked, chill, rally, regen; } Sh; // 32 bytes
typedef struct { Sh s[12]; double combos, tb[2][4]; int tempo, touched, tbHave, rift[2]; } Est; // touched: units this option changed; tb: team bonuses, worked out when first needed
static const int TB[4] = { P_LongBurnOnAttack, P_PoisonOnAttack, P_RallyTeamAtStart, P_FrostStance };
static inline double qtb(const Battle *B, Est *E, int side, int k) {
	if (!(E->tbHave >> (side * 4 + k) & 1)) { E->tb[side][k] = teamBonus(B, side, TB[k]); E->tbHave |= 1 << (side * 4 + k); }
	return E->tb[side][k];
}
static inline Sh *qs(const Battle *B, Est *E, int i) { // a unit's summary, made from the battle the first time this option touches it
	Sh *s = &E->s[i];
	if (!(E->touched >> i & 1)) {
		const Unit *v = &B->u[i]; E->touched |= 1 << i;
		s->hp = v->hp; s->shield = v->shield; s->dot = 0; s->alive = v->alive != 0; s->burn = v->nb > 0; s->poison = v->np > 0; s->marked = v->marked != 0; s->chill = v->chill > 0; s->rally = s->regen = 0;
	}
	return s;
}
static void qBurn(const Battle *B, Est *E, int t, int s, double ticks) {
	Sh *T = qs(B, E, t); if (!T->alive || (B->u[t].trapped > 0 && B->u[t].side != B->u[s].side)) return;
	T->burn = 1; T->dot += fmax(1, floor(B->u[s].atk * BURN_RATIO * (1 + qtb(B, E, B->u[s].side, 0)))) * ticks;
}
static void qPoison(const Battle *B, Est *E, int t, int s) {
	Sh *T = qs(B, E, t); if (!T->alive || (B->u[t].trapped > 0 && B->u[t].side != B->u[s].side)) return;
	T->poison = 1; T->dot += fmax(1, floor(B->u[s].atk * POISON_RATIO * (1 + qtb(B, E, B->u[s].side, 1)) * (1 + poisonPower(B, s)))) * POISON_T;
}
static void qFlag(const Battle *B, Est *E, int t, int s, int chill) {
	Sh *T = qs(B, E, t); if (!T->alive || (B->u[t].trapped > 0 && B->u[t].side != B->u[s].side)) return;
	if (chill) T->chill = 1; else T->marked = 1;
}
static void qDamage(const Battle *B, Est *E, int t, double amount) {
	const Unit *u = &B->u[t]; Sh *T = qs(B, E, t);
	if (B->pvp && B->round >= 15) amount = floor(amount * (1 + (B->round - 15 + 1) * 0.25));
	if (u->d->passive == P_DamageReduction) amount = floor(amount * (1 - u->d->value));
	if (T->shield > 0) { double a = fmin(T->shield, floor(amount * SHIELD_RED)); T->shield -= a; amount -= a; }
	T->hp = fmax(0, T->hp - amount);
	if (T->hp > 0) return;
	for (unsigned m = B->live[u->side] & B->pm[P_UndoDefeat] & ~(1u << t); m; m &= m - 1) {
		const Unit *a = &B->u[__builtin_ctz(m)];
		if (!a->undo) { T->hp = fmax(1, floor(u->maxHp * a->d->value)); T->burn = T->poison = T->marked = T->chill = 0; T->dot = 0; return; }
	}
	T->alive = 0; T->burn = T->poison = T->marked = T->chill = T->rally = T->regen = 0; T->shield = 0;
}
static void qHit(const Battle *B, Est *E, int ai, int ti, double base, int isAbility) {
	const Unit *a = &B->u[ai], *t = &B->u[ti]; Sh *T = qs(B, E, ti);
	if (!T->alive || !a->alive || t->trapped > 0) return;
	double dmg = base; const Def *own = a->d; int foe = t->side != a->side;
	if (a->np > 0) dmg *= 1 - WEAKEN;
	if (foe && a->chill > 0) { int h = firstWith(B, t->side, P_WinterHush); if (h >= 0) dmg *= 1 - B->u[h].d->value; }
	if (own->passive == P_BurnAndDouble && fromOther(t->b, t->nb, ai)) { dmg *= 1 + own->value; E->combos++; }
	if (a->rally > 0) dmg *= 1 + RALLY_BONUS + qtb(B, E, a->side, 2) + a->rallyUp;
	if (foe && T->chill) dmg *= 1 + qtb(B, E, a->side, 3);
	if (foe && T->poison) dmg *= 1 + poisonedBonus(B, a->side);
	int first = foe && t->acted != B->round, countsMarked = T->marked || (own->ambush == MARK && first);
	if (own->ambush == DAMAGE && first) { dmg *= 1 + own->ambushValue; E->combos++; }
	if (own->passive == P_MarkAndHunt && countsMarked) dmg *= 1 + own->value;
	else if (own->passive == P_StrongWhileShielded && a->shield > 0) { dmg *= 1 + own->value; E->combos++; }
	else if (own->passive == P_StrongWhileHurt) dmg *= 1 + own->value * (1 - a->hp / a->maxHp);
	else if (own->passive == P_FrostStance && a->row == FRONT && T->chill) { dmg *= 1 + own->value; E->combos++; }
	else if (own->passive == P_RiftPower) { int *c = &E->rift[t->side]; if (*c < 0) { *c = 0; for (unsigned m = B->live[t->side]; m; m &= m - 1) *c += bad(&B->u[__builtin_ctz(m)]); } dmg *= 1 + own->value * (own->cap && *c > own->cap ? own->cap : *c); } // debuffs before this move
	else if (own->passive == P_Pierce && foe && (T->burn || T->poison || T->marked || T->chill || t->frozen)) dmg *= 1 + own->team;
	int wasMarked = T->marked;
	if (countsMarked) { dmg *= 1 + MARK_BONUS + (t->marked ? t->markUp : 0) + (own->passive == P_HuntWeakest ? own->value : 0); E->combos++; }
	qDamage(B, E, ti, floor(dmg));
	if (isAbility && wasMarked && T->alive && own->passive != P_HuntWeakest) T->marked = 0;
	if (!T->alive) { if (own->passive == P_HuntWeakest && wasMarked && a->extraRound != B->round) E->tempo++; return; }
	switch (own->passive) {
	case P_BurnAndDouble: qBurn(B, E, ti, ai, BURN_T); break;
	case P_PoisonAndMark: qPoison(B, E, ti, ai); if (!isAbility) qFlag(B, E, ti, ai, 0); break;
	case P_MarkAndHunt: qFlag(B, E, ti, ai, 0); break;
	case P_PoisonOnAttack: if (!isAbility) qPoison(B, E, ti, ai); break;
	case P_ChillOnAttack: case P_MarkAfterChill: qFlag(B, E, ti, ai, 1); break;
	case P_LongBurnOnAttack: if (!isAbility) qBurn(B, E, ti, ai, PYRE_T); break;
	}
}
static void qHeal(const Battle *B, Est *E, int t, double amount) {
	const Unit *u = &B->u[t]; Sh *T = qs(B, E, t); if (!T->alive) return;
	amount = floor(amount); double was = T->hp; T->hp = fmin(u->maxHp, T->hp + amount); double extra = was + amount - u->maxHp;
	if (extra > 0) for (unsigned m = B->live[u->side] & B->pm[P_OverhealToShield]; m; m &= m - 1) {
		const Unit *a = &B->u[__builtin_ctz(m)];
		{ double cap = floor(u->maxHp * a->d->value); if (T->shield < cap) T->shield = fmax(T->shield, fmin(cap, T->shield + extra)); break; }
	}
}
static void qShield(const Battle *B, Est *E, int t, double a) { Sh *T = qs(B, E, t); if (T->alive && a > T->shield) T->shield = a; }
static int qBad(const Battle *B, Est *E, int i) { const Sh *s = qs(B, E, i); return s->burn + s->poison + s->marked + s->chill + (B->u[i].frozen != 0); }
static void qAbility(const Battle *B, Est *E, int ui, const Ability *ab) {
	const Unit *u = &B->u[ui]; int fs = !u->side, x; double power = u->atk * ab->value; List l = hittable(B, fs), a;
	switch (ab->id) {
	case A_Volley: case A_RiftTear: case A_TimeBreak: if (ab->id == A_TimeBreak) qs(B, E, ui)->shield = 0; EACH(l) qHit(B, E, ui, k, power, 1);
		if (ab->id == A_RiftTear && (x = mostEffects(B, aliveOn(B, fs))) >= 0) {
			const Unit *f = &B->u[x];
			EACH(l) if (!qBad(B, E, k)) { Sh *T = qs(B, E, k); if (!T->alive) continue;
				if (f->nb) { T->burn = 1; T->dot += f->b[f->nb - 1].dmg * f->b[f->nb - 1].ticks; } else if (f->np) { T->poison = 1; T->dot += f->p[f->np - 1].dmg * f->p[f->np - 1].ticks; }
				else if (f->chill > 0) T->chill = 1; else if (f->marked) T->marked = 1; }
		}
		break;
	case A_VoidStep: {
		if ((x = taunter(B, l)) < 0 && (x = mostEffects(B, l)) < 0) x = pickTarget((Battle *)B, fs, ui);
		if (x < 0) break;
		Sh *T = qs(B, E, x); int n = T->burn + T->poison + T->marked + T->chill + (B->u[x].frozen != 0); if (n > 3) n = 3;
		qHit(B, E, ui, x, u->atk * (ab->value + ab->bonus * n), 1);
		for (int j = 0; j < n; j++) { if (T->burn) T->burn = 0; else if (T->poison) T->poison = 0; else if (T->marked) T->marked = 0; else T->chill = 0; }
		break;
	}
	case A_Protect: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) qShield(B, E, x, floor(B->u[x].maxHp * PROTECT_R)); break;
	case A_Bulwark: qShield(B, E, ui, floor(u->maxHp * BULWARK_R)); break;
	case A_IceArmor: qShield(B, E, ui, floor(u->maxHp * ab->value)); break;
	case A_Flare: EACH(l) qBurn(B, E, k, ui, FLARE_T); break;
	case A_Detonate:
		if ((x = taunter(B, l)) < 0) EACH(l) if (x < 0 || totalBurn(&B->u[k]) > totalBurn(&B->u[x])) x = k;
		if (x >= 0) { double total = totalBurn(&B->u[x]); { Sh *X = qs(B, E, x); X->burn = 0; X->dot -= total; } qHit(B, E, ui, x, fmax(total, power), 1); }
		break;
	case A_RibbonDance: case A_LongShot: case A_LineUp:
		if ((x = taunter(B, l)) >= 0 || (x = leastHealth(B, l)) >= 0) { qHit(B, E, ui, x, power, 1); if (ab->id == A_LineUp) qFlag(B, E, x, ui, 0); }
		break;
	case A_Swarm: case A_ToxicCloud: EACH(l) { qHit(B, E, ui, k, power, 1); qPoison(B, E, k, ui); } break;
	case A_IceHook: case A_GlacierCut: if ((x = pickTarget((Battle *)B, fs, ui)) >= 0) { qHit(B, E, ui, x, power, 1); qFlag(B, E, x, ui, 1); } break;
	case A_FreshBread: a = aliveOn(B, u->side); EACH(a) { qHeal(B, E, k, floor(B->u[k].maxHp * ab->value)); { Sh *X = qs(B, E, k); if (X->alive) X->regen = 1; } } break;
	case A_GreatBell: EACH(l) qHit(B, E, ui, k, power, 1); break;
	case A_Charge: case A_Smash: a = 0; EACH(l) if (B->u[k].row == FRONT) a |= 1u << k; if (!a) a = ab->id == A_Charge ? ((x = pickTarget((Battle *)B, fs, ui)) >= 0 ? 1u << x : 0) : l; EACH(a) qHit(B, E, ui, k, power, 1); break;
	case A_StaticField: EACH(l) { qHit(B, E, ui, k, power, 1); qFlag(B, E, k, ui, 0); } break;
	case A_Thunderclap: EACH(l) qHit(B, E, ui, k, bad(&B->u[k]) > 0 ? power * 2 : power, 1); break;
	case A_Flurry: x = pickTarget((Battle *)B, fs, ui); for (int k = 0; k < 3; k++) if (x >= 0) qHit(B, E, ui, x, power, 1); break;
	case A_PullStrings: if ((x = highestAttack(B, l, -1)) >= 0) { int v = -1; EACH(l) if (k != x) { v = k; break; } if (v >= 0) qHit(B, E, x, v, B->u[x].atk * ab->value, 1); } break;
	case A_Tangle: if ((x = mostEffects(B, l)) >= 0) { const Unit *f = &B->u[x]; EACH(l) if (k != x) { Sh *T = qs(B, E, k); T->burn |= f->nb > 0; T->poison |= f->np > 0; T->dot += dotTotal(f); if (f->marked) qFlag(B, E, k, ui, 0); if (f->chill > 0) qFlag(B, E, k, ui, 1); } } break;
	case A_WarmLight: case A_Mend: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) qHeal(B, E, x, floor(B->u[x].maxHp * ab->value)); break;
	case A_Fireflies: a = aliveOn(B, u->side); EACH(a) qHeal(B, E, k, floor(B->u[k].maxHp * ab->value)); break;
	case A_Catalyst: {
		double dealt = 0;
		EACH(l) { const Unit *f = &B->u[k]; double total = 0; for (int j = 0; j < f->np; j++) total += f->p[j].dmg * f->p[j].ticks;
			if (total > 0) { Sh *T = qs(B, E, k); T->poison = 0; T->dot -= total; double was = T->hp; qDamage(B, E, k, total); dealt += fmax(0, was - T->hp); } }
		a = aliveOn(B, u->side); EACH(a) qHeal(B, E, k, floor(dealt * ab->value / __builtin_popcount(a)));
		break;
	}
	case A_Crescendo: a = aliveOn(B, u->side); EACH(a) { Sh *X = qs(B, E, k); if (X->alive) X->rally = 1; } break;
	case A_Unravel: if ((x = pickTarget((Battle *)B, fs, ui)) >= 0) { qHit(B, E, ui, x, power, 1); qBurn(B, E, x, ui, BURN_T); qPoison(B, E, x, ui); qFlag(B, E, x, ui, 1); } break;
	case A_SlowTime: case A_FlurryShake: EACH(l) { qHit(B, E, ui, k, power, 1); qFlag(B, E, k, ui, 1); } break;
	case A_FastForward: if (bestAttacker(B, hittable(B, u->side), ui) >= 0) E->tempo++; break;
	case A_Snowglobe: if ((x = weakest(B, hittable(B, u->side))) >= 0) qHeal(B, E, x, floor(B->u[x].maxHp * ab->value)); break;
	case A_SnowDome: a = aliveOn(B, u->side); EACH(a) qShield(B, E, k, floor(B->u[k].maxHp * ab->value)); break;
	}
}
static void qBasic(const Battle *B, Est *E, int ui) {
	const Unit *u = &B->u[ui]; int t = pickTarget((Battle *)B, !u->side, ui), x;
	if (t < 0) return;
	qHit(B, E, ui, t, u->atk, 0); List foes = hittable(B, !u->side);
	switch (u->d->passive) {
	case P_RegenOnAttack: if ((x = weakest(B, aliveOn(B, u->side))) >= 0) qs(B, E, x)->regen = 1; break;
	case P_RallyOnAttack: if ((x = bestAttacker(B, aliveOn(B, u->side), ui)) >= 0) qs(B, E, x)->rally = 1; break;
	case P_Pierce: EACH(foes) if (k != t && B->u[k].row == BACK) { qHit(B, E, ui, k, u->atk * u->d->value, 0); break; } break;
	case P_ChainLightning: EACH(foes) if (k != t && qBad(B, E, k) > 0) qHit(B, E, ui, k, u->atk * (u->d->value + u->d->team * qBad(B, E, k)), 0); break;
	case P_StrongWhileShielded: if (u->shield > 0 && (x = weakest(B, aliveOn(B, u->side))) >= 0) qShield(B, E, x, floor(B->u[x].maxHp * u->d->team)); break;
	case P_FrostStance: if (u->row == BACK) EACH(foes) qFlag(B, E, k, ui, 1); break;
	}
}
static int quickChoose(Battle *B, int ui, int first) { // first: the first ready ability (abilities before it are not ready)
	const Unit *u = &B->u[ui]; int side = u->side, best = -1; double bestScore = -INFINITY;
	double perFoeHp = 1 / fmax(B->hpSum[!side], 1), perFoeAtk = 1 / fmax(B->atkSum[!side], 1), perAllyHp = 1 / fmax(B->hpSum[side], 1);
	Est E; E.tbHave = 0; E.rift[0] = E.rift[1] = -1;
	for (int o = -1; o < u->d->n; o++) {
		if (o >= 0 && (o < first || (o > first && !ready(B, ui, o)))) continue;
		E.touched = 0; E.combos = 0; E.tempo = 0;
		double cds = 0, buff = 0;
		if (o < 0) qBasic(B, &E, ui);
		else {
			const Ability *ab = &u->d->ab[o];
			if (ab->id == A_Rewind) { List a = aliveOn(B, side); EACH(a) if (k != ui) for (int c = 0; c < B->u[k].d->n; c++) cds += B->u[k].cd[c]; }
			if (ab->id == A_Encore) { if (B->last[side]) qAbility(B, &E, ui, B->last[side]); } else qAbility(B, &E, ui, ab);
		}
		double damage = 0, kill = 0, heal = 0, shield = 0, dots = 0, debuff = 0; // raw sums, divided once below
		for (int m = E.touched; m; m &= m - 1) {
			int i = __builtin_ctz(m); const Unit *v = &B->u[i]; const Sh *s = &E.s[i];
			if (!v->alive) continue;
			if (v->side == side) {
				if (s->hp > v->hp) heal += s->hp - v->hp;
				if (s->shield > v->shield) shield += (s->shield - v->shield) * (1.25 - v->hp / v->maxHp);
				buff += (s->rally && v->rally < (int)RALLY_T) + (s->regen && v->regen <= 0);
			} else {
				damage += v->hp - s->hp;
				if (!s->alive) kill += v->atk;
				else { if (s->dot > 0) dots += s->dot; int b1 = s->burn + s->poison + s->marked + s->chill, b0 = (v->nb > 0) + (v->np > 0) + (v->marked != 0) + (v->chill > 0); if (b1 > b0) debuff += b1 - b0; }
			}
		}
		damage *= perFoeHp; kill *= perFoeAtk; heal *= perAllyHp; shield *= perAllyHp; dots *= perFoeHp;
		double score = W_DAMAGE * damage + W_KILL * kill + W_HEAL * heal + W_SHIELD * shield + W_DOTS * dots + W_DEBUFF * debuff
			+ W_BUFF * buff + W_TEMPO * E.tempo + W_CDS * cds + W_COMBO * E.combos - W_COST * (o >= 0 ? u->d->ab[o].cooldown : 0);
		if (o >= 0) score += autoUse(B, ui, u->d->ab[o].id);
		if (score > bestScore + 1e-9) { best = o; bestScore = score; }
	}
	return best;
}
int main(int argc, char **argv) { // fast.exe data.txt teams.txt THREADS
	QUICK = !getenv("EXACT"); // EXACT=1: the real Smart Auto (plays each option on a copy), as check.py needs
	if (getenv("TABLE") && !getenv("OLD")) openTable(getenv("TABLE")); // OLD=1: the old way, nothing saved
	if (argc < 4) return 1;
	char w[64], kind[8], rar[16], cls[16], pas[32], amb[16], line[256]; THREADS = atoi(argv[3]);
	FILE *f = fopen(argv[1], "r");
	while (fscanf(f, "%63s", w) == 1) {
		if (!strcmp(w, "unit")) {
			Def *d = &defs[ndefs++];
			fscanf(f, "%7s %31s %15s %15s %lf %lf %lf %lf %lf %31s %lf %lf %d %15s %lf %d %lf %d %d %lf", kind, d->name, rar, cls, &d->hp, &d->atk, &d->spd, &d->frontHp, &d->backAtk, pas, &d->value, &d->team, &d->turns, amb, &d->ambushValue, &d->n, &d->startValue, &d->startTurns, &d->cap, &d->power);
			static const char *RN[] = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Enemy", "Boss", "Mini-boss", 0 }, *MN[] = { "-", "damage", "mark", 0 };
			d->hero = kind[0] == 'H'; d->rarity = find(RN, rar); d->dps = !strcmp(cls, "DPS"); d->passive = find(PN, pas); d->ambush = find(MN, amb);
		} else if (!strcmp(w, "ability")) {
			Def *d = &defs[ndefs - 1]; int i = 0; char id[32];
			while (d->ab[i].cooldown) i++;
			fscanf(f, "%31s %d %lf %lf", id, &d->ab[i].cooldown, &d->ab[i].value, &d->ab[i].bonus); d->ab[i].id = find(AN, id);
		} else if (!strcmp(w, "const")) { fscanf(f, "%63s %lf", consts[nconsts].name, &consts[nconsts].v); nconsts++; }
		else if (!strcmp(w, "foe")) {
			Foe *F = &foes[nfoes]; char g[8]; int a, b, nth = 1;
			fscanf(f, "%7s %lf %lf %d %d", g, &F->lo, &F->hi, &a, &b); F->g = g[0] == 'c' ? 0 : g[0] == 'p' ? 1 : 2;
			for (int p = 0; p < nfoes; p++) nth += foes[p].g == F->g;
			F->tie = nth % 2 == 0 ? 0 : 1; F->t.n = a + b;
			for (int i = 0; i < a + b; i++) { fscanf(f, "%63s", w); F->t.d[i] = &defs[defOf(w, F->g == 1)]; F->t.row[i] = i < a ? FRONT : BACK; }
			nfoes++;
		}
	}
	fclose(f); f = fopen(argv[2], "r"); teams = malloc(sizeof(Team) * 200000);
	while (fgets(line, sizeof line, f)) {
		Team *T = &teams[nteams]; T->n = 0; char *bar = strchr(line, '|');
		if (!bar || nteams >= 200000) continue;
		for (char *s = strtok(line, ",|\r\n"); s; s = strtok(0, ",|\r\n")) { T->d[T->n] = &defs[defOf(s, 1)]; T->row[T->n++] = s < bar ? FRONT : BACK; }
		nteams++;
	}
	fclose(f);
	for (int g = 0; g < 3; g++) str[g] = malloc(sizeof(double) * nteams);
	tot = malloc(sizeof(double) * nteams); teamKey = malloc(sizeof(uint64_t) * nteams); cache = calloc((size_t)nteams * nfoes, sizeof(Cached));
	static char in[65536]; static Def keep[64]; static Const keepC[64]; double ref[6] = { 0, 1, 0, 1, 0, 1 };
	memcpy(keep, defs, sizeof defs); memcpy(keepC, consts, sizeof consts);
	while (fgets(in, sizeof in, stdin)) {
		char cmd[16], out[256] = "", key[64]; int at = 0, used; double v;
		memcpy(defs, keep, sizeof defs); memcpy(consts, keepC, sizeof consts);
		if (sscanf(in, "%15s%n", cmd, &at) != 1) continue;
		if (!strcmp(cmd, "ref")) { sscanf(in + at, "%lf %lf %lf %lf %lf %lf", ref, ref + 1, ref + 2, ref + 3, ref + 4, ref + 5); continue; }
		if (!strcmp(cmd, "dump")) { sscanf(in + at, "%255s%n", out, &used); at += used; }
		while (sscanf(in + at, "%63s %lf%n", key, &v, &used) == 2) { set(key, v); at += used; }
		loadConsts(); fought = 0; runAll();
		if (getenv("FOUGHT")) fprintf(stderr, "fought %lld of %lld\n", (long long)fought, (long long)nteams * nfoes * 7);
		if (!*out) { report(ref); continue; }
		f = fopen(out, "w");
		for (int t = 0; t < nteams; t++) {
			for (int i = 0, n = teams[t].n; i < n; i++) fprintf(f, "%s%s", teams[t].d[i]->name, teams[t].row[i] == FRONT && (i + 1 == n || teams[t].row[i + 1] != FRONT) ? (i + 1 == n ? "| " : "|") : i + 1 == n ? " " : ",");
			fprintf(f, "%.4f %.4f %.4f\n", str[0][t], str[1][t], str[2][t]);
		}
		fclose(f); printf("ok %ld\n", overflow); fflush(stdout);
	}
	return 0;
}
