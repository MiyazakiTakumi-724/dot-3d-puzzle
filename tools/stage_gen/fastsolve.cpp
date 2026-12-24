// ステージを速く解く道具（2026-12-22）。PuzzleState のルールを C++ に写したもので、候補をたくさん試すときに使う。
// 正しいのは GDScript の方。ルールを変えたらここも直し、fast.py --verify で全部の面の best が合うか確かめる。
// 入力は fast.py が作る。1問ずつ標準入力から読み、1行ずつ結果を出す（使い方は fast.py）。
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <map>
#include <sstream>
#include <string>
#include <unordered_map>
#include <vector>
using namespace std;
typedef uint64_t u64;
const int W = 20, NC = W * W;
const int DIR[4] = {-W, 1, W, -1};
enum { SLIME, ARCHER, BOAR, WOLF, TURTLE, SHADOW };
enum { PLAY, CLEAR, DEAD };
struct Bits { u64 b[7]; bool get(int i) const { return b[i >> 6] >> (i & 63) & 1; } void set(int i) { b[i >> 6] |= 1ull << (i & 63); } };
struct En { uint8_t kind, alive, layer, facing, idx, hp, stun, mirror, sel, period, rotate, boss; int8_t step; uint8_t maxhp; int16_t cell; };
struct Ball { int16_t c; int8_t l; };
struct St {
	int16_t hero, turn; int8_t hl, balls, lad, rope; bool shard; int8_t nb, nl, ncr, ne, res;
	Ball ball[4]; int16_t la[4], lb[4]; int16_t crc[6]; int8_t crn[6]; uint32_t items; uint32_t toggles;
	Bits crumbled, filled, cooled; En e[6];
	uint8_t nd, cause, multi, vio, tk;  // 挑戦の条件を調べるときだけ使う（落とした回数・倒し方・1手で2体・条件をやぶった・この手で倒した数）
};
struct Stage {
	bool inb[NC]; int8_t h[NC]; char obj[NC]; int8_t plate[NC], crystal[NC], gate[NC], ginv[NC], liftc[NC], liftlo[NC], lifthi[NC];
	int16_t tele[NC]; bool spring[NC], crumble[NC], ice[NC]; int8_t plat[NC], mirror[NC], slope[NC], magnet[NC];
	int8_t item[NC]; vector<int> itemc, itemk, plates, magnets;
	bool goal, defeat; int phase[6];
	vector<vector<int>> path[6]; bool loop[6]; vector<int> dens[6], towers[6];
	bool ladder, rope, platform; St s0;
} G;
#define F(c, a) (G.a[c])
// 挑戦（challenge）の条件：drops 落とせる回数（-1 は見ない）、forbid 使わないもの、cause 1回はその倒し方で、multi 1手で2体、kills 敵をすべて倒す、shard 記憶のかけらを取る
enum { NO_PUSH = 1, NO_TOOL = 2, NO_SPRING = 4, NO_TELE = 8, NO_KILL = 16 };
enum { BY_BALL = 1, BY_CRATE = 2, BY_GATE = 4, BY_SHOT = 8, BY_FALL = 16 };
struct Cond { int drops = -1, forbid = 0, cause = 0, multi = 0, kills = 0, shard = 0; bool any() const { return drops >= 0 || forbid || cause || multi || kills; } } C;
int nchan;
struct P {
	St s; int heroStep = -1;
	int enemyAt(int c, int l) const { for (int i = 0; i < s.ne; i++) if (s.e[i].alive && s.e[i].cell == c && s.e[i].layer == l) return i; return -1; }
	void kill(int i, int by) { s.e[i].alive = 0; if (C.forbid & NO_KILL) s.vio = 1; s.cause |= by & C.cause; if (++s.tk >= 2 && C.multi) s.multi = 1; }
	bool met() const {
		if ((C.cause && !s.cause) || (C.multi && !s.multi)) return false;
		if (C.kills) for (int i = 0; i < s.ne; i++) if (s.e[i].alive) return false;
		return true;
	}
	int crates(int c) const { for (int i = 0; i < s.ncr; i++) if (s.crc[i] == c) return s.crn[i]; return 0; }
	void addCrate(int c, int d) {
		for (int i = 0; i < s.ncr; i++) if (s.crc[i] == c) { s.crn[i] += d; if (s.crn[i] <= 0) { s.ncr--; s.crc[i] = s.crc[s.ncr]; s.crn[i] = s.crn[s.ncr]; } return; }
		s.crc[s.ncr] = c; s.crn[s.ncr++] = d;
	}
	int ballIdx(int c, int l) const { for (int i = 0; i < s.nb; i++) if (s.ball[i].c == c && s.ball[i].l == l) return i; return -1; }
	bool ballAt(int c, int l) const { return ballIdx(c, l) >= 0; }
	void eraseBall(int c, int l) { int i = ballIdx(c, l); if (i >= 0) { s.nb--; s.ball[i] = s.ball[s.nb]; } }
	bool pressed(int c) const { return (c == s.hero && s.hl == 0) || ballAt(c, 0) || crates(c) || enemyAt(c, 0) >= 0; }
	bool on(int ch) const { bool p = false; for (int c : G.plates) if (F(c, plate) == ch && pressed(c)) { p = true; break; } return p != (bool)(s.toggles >> ch & 1); }
	bool gateOpen(int c) const { return on(F(c, gate)) != (bool)F(c, ginv); }
	bool water(int c) const { return F(c, obj) == '~' && !s.filled.get(c); }
	int height(int c) const {
		if (!F(c, inb) || s.crumbled.get(c)) return -1;
		int h = F(c, liftc) >= 0 ? (on(F(c, liftc)) ? F(c, lifthi) : F(c, liftlo)) : F(c, h);
		if (h < 0) return -1;
		if (s.cooled.get(c)) h++;
		return h + crates(c);
	}
	int fh(int c, int l) const { return l == 0 ? height(c) : F(c, plat); }
	int hz() const { return fh(s.hero, s.hl); }
	bool blockedObj(int c) const {
		char o = F(c, obj);
		if (o == 'T' || o == 'R') return true;
		if (o == '~' && !s.filled.get(c)) return true;
		if (F(c, crystal) >= 0 || F(c, mirror) || F(c, magnet) >= 0) return true;
		return F(c, gate) >= 0 && !gateOpen(c);
	}
	bool groundOk(int c) const { return height(c) >= 0 && !blockedObj(c); }
	bool floorOk(int c, int l) const { return l == 1 ? F(c, plat) >= 0 : groundOk(c); }
	int floorTo(int c, int z, int up, int down, bool stand = false) const {
		int best = -1, bh = -999;
		for (int l = 0; l < 2; l++) {
			if (stand && l == 0 && F(c, slope) >= 0) continue;
			if (!floorOk(c, l)) continue;
			int f = fh(c, l);
			if (f - z <= up && z - f <= down && f > bh) { best = l; bh = f; }
		}
		return best;
	}
	bool hasLadder(int a, int b) const { if (a > b) swap(a, b); for (int i = 0; i < s.nl; i++) if (s.la[i] == a && s.lb[i] == b) return true; return false; }
	int moveLayer(int d) const {
		int to = s.hero + DIR[d];
		if (s.hl == 0 && hasLadder(s.hero, to) && groundOk(to) && F(to, slope) < 0) return 0;
		return floorTo(to, hz(), 1, 3, true);
	}
	// 0 押せない 1 地面 2 水 3 なくなる
	int push(int d, int &crush) const {
		int at = s.hero + DIR[d]; crush = -1;
		if (!crates(at) || s.hl) return 0;
		int base = height(at) - 1;
		if (base != hz() || ballAt(at, 0)) return 0;
		int to = at + DIR[d];
		if (!F(to, inb) || s.crumbled.get(to) || F(to, h) < 0) return 3;
		if (water(to) && height(to) <= base) return 2;
		if (blockedObj(to) || F(to, slope) >= 0 || height(to) > base || ballAt(to, 0)) return 0;
		int p = F(to, plat);
		if (p >= 0 && p > height(to) && p <= base + 1) return 0;
		int e = enemyAt(to, 0);
		if (e >= 0 && height(to) == base) return 0;
		crush = e; return 1;
	}
	bool move(int d) {
		int cr, p = push(d, cr); heroStep = d;
		if (p) {
			int at = s.hero + DIR[d], to = at + DIR[d];
			if (C.forbid & NO_PUSH) s.vio = 1;
			addCrate(at, -1);
			if (p == 2) s.filled.set(to);
			else if (p == 1) { addCrate(to, 1); if (cr >= 0) kill(cr, BY_CRATE); }
			int from = s.hero; s.hero = at; s.hl = 0;
			leave(from); arrive(d, true); endTurn(); return true;
		}
		int l = moveLayer(d);
		if (l < 0) return false;
		int from = s.hero, fl = s.hl; s.hero += DIR[d]; s.hl = l;
		if (!fl) leave(from); arrive(d, true); endTurn(); return true;
	}
	void leave(int c) { if (F(c, crumble) && !s.crumbled.get(c) && c != s.hero) { s.crumbled.set(c); while (crates(c)) addCrate(c, -1); } }
	void arrive(int d, bool chain) {
		int h = s.hero;
		if (enemyAt(h, s.hl) >= 0) return;
		if (ballAt(h, s.hl)) { eraseBall(h, s.hl); s.balls++; }
		if (s.hl == 0 && F(h, item) >= 0 && (s.items >> F(h, item) & 1)) {
			int k = G.itemk[F(h, item)]; s.items &= ~(1u << F(h, item));
			if (k == 0) s.lad++; else if (k == 1) s.rope++; else if (k == 2) s.balls++; else s.shard = true;
		}
		if (!chain || s.hl) return;
		if (F(h, ice)) slide(d);
		else if (F(h, tele) >= 0) {
			int o = F(h, tele);
			if (groundOk(o) && F(o, slope) < 0 && enemyAt(o, 0) < 0 && !ballAt(o, 0) && !crates(o)) { if (C.forbid & NO_TELE) s.vio = 1; s.hero = o; arrive(d, false); }
		} else if (F(h, spring)) {
			int land = h + DIR[d] * 2;
			int l = F(land, inb) ? floorTo(land, hz(), 3, 3, true) : -1;
			if (l >= 0) { if (C.forbid & NO_SPRING) s.vio = 1; s.hero = land; s.hl = l; leave(h); arrive(d, false); }
		}
	}
	void slide(int d) {
		for (int k = 0; k < 32; k++) {
			if (!F(s.hero, ice) || s.hl) return;
			int to = s.hero + DIR[d];
			if (crates(to) && height(to) - 1 == hz()) return;
			int l = floorTo(to, hz(), 0, 3, true);
			if (l < 0) return;
			int from = s.hero; s.hero = to; s.hl = l; leave(from);
			if (enemyAt(s.hero, s.hl) >= 0) return;
			bool grab = ballAt(s.hero, s.hl);
			arrive(d, false);
			if (grab) return;
			if (F(s.hero, tele) >= 0 || F(s.hero, spring)) { arrive(d, true); return; }
		}
	}
	bool drop(int d) {
		if (s.balls <= 0) return false;
		int z = hz(), to, l, kill;
		if (d < 0) { if (s.hl != 1 || !groundOk(s.hero) || ballAt(s.hero, 0) || height(s.hero) > z) return false; to = s.hero; l = 0; kill = enemyAt(to, 0); if (kill >= 0 && height(to) >= z) return false; }
		else {
			to = s.hero + DIR[d]; l = floorTo(to, z, 0, 99);
			if (l < 0 || ballAt(to, l)) return false;
			kill = enemyAt(to, l);
			if (kill >= 0 && fh(to, l) >= z) return false;
		}
		if (C.drops >= 0 && ++s.nd > C.drops) return false;
		s.balls--; s.ball[s.nb++] = {(int16_t)to, (int8_t)l};
		if (kill >= 0) hit(kill, to, l); else roll(to, l);
		endTurn(); return true;
	}
	void cool(int c) { if (s.cooled.get(c) || F(c, liftc) >= 0 || F(c, slope) >= 0 || crates(c) || height(c) < 0) return; s.cooled.set(c); }
	// ぬしが移る先：k 番から見て、だれもいない所（PuzzleState._free_spot）
	template <class T> int freeSpot(int n, T cell, int k, int from) const {
		for (int m = 0; m < n; m++) { int j = (k + m) % n, c = cell(j); if (c != from && !(c == s.hero && !s.hl) && !ballAt(c, 0) && enemyAt(c, 0) < 0) return j; }
		return k;
	}
	void hit(int i, int c, int l) {
		En &e = s.e[i];
		if (e.boss && e.hp > 1) {
			e.hp--; e.stun = 0;
			if (!G.dens[i].empty()) { int dn = freeSpot(G.dens[i].size(), [&](int j) { return G.dens[i][j]; }, e.sel, e.cell); e.cell = G.dens[i][dn]; e.sel = (dn + 1) % G.dens[i].size(); e.layer = 0; }
			if (e.kind == WOLF) e.stun = 1; else if (e.kind == SHADOW) e.mirror = !e.mirror;
			if (G.path[i].size() > 1) { int f = e.cell, fl = e.layer; e.sel = freeSpot(G.path[i].size(), [&](int j) { return G.path[i][j][0]; }, (e.sel + 1) % G.path[i].size(), e.cell); e.idx = 0; e.step = 1; e.cell = G.path[i][e.sel][0]; e.layer = 0; if (!fl) cool(f); e.stun = 1; }
			if (e.kind == ARCHER) {
				e.period = max(1, e.period - 1);
				if (!G.towers[i].empty()) { e.sel = freeSpot(G.towers[i].size(), [&](int j) { return G.towers[i][j]; }, (e.sel + 1) % G.towers[i].size(), e.cell); e.cell = G.towers[i][e.sel]; }
				else e.rotate = e.rotate == 0 ? 1 : (4 - e.rotate) % 4;
			} else if (e.kind == BOAR) e.facing = (e.facing + 2) % 4;
			eraseBall(c, l); s.balls++; return;
		}
		kill(i, BY_BALL);
	}
	// 動いたら true（c を動いた先に変える）。ぬしに当たって手元に戻ったら false
	bool moveBall(int &c, int &l, int to) {
		int hb = fh(c, l);
		if (!F(to, inb) || !groundOk(to) || crates(to) || ballAt(to, 0) || (to == s.hero && !s.hl)) return false;
		int hn = height(to);
		if (hn > hb) return false;
		int e = enemyAt(to, 0);
		if (e >= 0 && hn >= hb) return false;
		int k = ballIdx(c, l); s.ball[k] = {(int16_t)to, 0}; c = to; l = 0;
		if (e >= 0) { hit(e, to, 0); return ballAt(to, 0); }
		return true;
	}
	void roll(int c, int l) { for (int k = 0; k < 32; k++) { if (l || F(c, slope) < 0) return; if (!moveBall(c, l, c + DIR[(int)F(c, slope)])) return; } }
	void magnetsPull() {
		for (int m : G.magnets) {
			int ch = F(m, magnet);
			if (ch != 99 && !on(ch)) continue;
			for (int d = 0; d < 4; d++) {
				int c = m + DIR[d]; bool found = false;
				while (F(c, inb)) { if (ballAt(c, 0)) { found = true; break; } if (blockedObj(c) || crates(c) || (c == s.hero && !s.hl)) break; c += DIR[d]; }
				if (!found) continue;
				int l = 0;
				while (c - DIR[d] != m) if (!moveBall(c, l, c - DIR[d])) break;
				if (ballAt(c, l)) roll(c, l);
			}
		}
	}
	bool rope(int d) {
		if (s.rope <= 0 || s.hl) return false;
		int mid = s.hero + DIR[d], to = mid + DIR[d];
		if (!groundOk(to) || F(to, slope) >= 0 || height(to) != hz() || crates(to) || enemyAt(to, 0) >= 0) return false;
		if (F(mid, inb) && height(mid) > hz()) return false;
		if (C.forbid & NO_TOOL) return false;
		int from = s.hero; s.rope--; s.hero = to; leave(from); arrive(d, true); endTurn(); return true;
	}
	bool descend() {
		if (s.hl != 1 || !groundOk(s.hero) || F(s.hero, slope) >= 0 || hz() < height(s.hero) || hz() - height(s.hero) > 3) return false;
		s.hl = 0; arrive(2, true); endTurn(); return true;
	}
	bool ladder(int d) {
		if (s.lad <= 0 || s.hl) return false;
		int a = s.hero, b = a + DIR[d];
		if (!groundOk(b) || F(b, slope) >= 0 || hasLadder(a, b)) return false;
		int dh = height(b) - height(a);
		if (dh < 2 || dh > 4) return false;
		if (C.forbid & NO_TOOL) return false;
		s.lad--; if (a > b) swap(a, b); s.la[s.nl] = a; s.lb[s.nl++] = b; endTurn(); return true;
	}
	bool cleared() const {
		if (G.goal && (F(s.hero, obj) != 'G' || s.hl)) return false;
		if (G.defeat) for (int i = 0; i < s.ne; i++) if (s.e[i].alive) return false;
		return true;
	}
	int slimeLayer(int i, int to) const {
		const En &e = s.e[i]; int l = floorTo(to, fh(e.cell, e.layer), 1, 1);
		if (l < 0 || ballAt(to, l)) return -1;
		int o = enemyAt(to, l); return o >= 0 && o != i ? -1 : l;
	}
	void die() { if (s.res == PLAY) s.res = DEAD; }
	void touch(const En &e) { if (e.cell == s.hero && e.layer == s.hl) die(); }
	int nextIdx(int i, int st) const { const En &e = s.e[i]; const vector<int> &p = G.path[i][e.kind == TURTLE ? e.sel : 0]; int n = p.size(); if (n <= 1) return -1; int j = e.idx + st; if (G.loop[i]) return (j + n) % n; return j < 0 || j >= n ? -1 : j; }
	void walkPath(int i) {
		En &e = s.e[i]; const vector<int> &p = G.path[i][e.kind == TURTLE ? e.sel : 0];
		int from = e.cell, fl = e.layer, st = e.step, j = nextIdx(i, st), l = j < 0 ? -1 : slimeLayer(i, p[j]);
		if (l < 0) { st = -st; j = nextIdx(i, st); l = j < 0 ? -1 : slimeLayer(i, p[j]); }
		e.step = st; if (l < 0) return;
		e.idx = j; e.cell = p[j]; e.layer = l;
		if (e.kind == TURTLE && !fl) cool(from);
		touch(e);
	}
	void boar(int i) {
		En &e = s.e[i];
		if (e.boss) {
			if (e.stun) { if (--e.stun == 0) e.facing = (e.facing + 2) % 4; return; }
			int sp = 1 + e.maxhp - e.hp;
			for (int k = 0; k < sp; k++) {
				int to = e.cell + DIR[e.facing], l = F(to, inb) ? floorTo(to, fh(e.cell, e.layer), 1, 1) : -1;
				bool b = l < 0 || ballAt(to, l) || crates(to);
				if (!b) { int o = enemyAt(to, l); b = o >= 0 && o != i; }
				if (b) { e.stun = 2; return; }
				e.cell = to; e.layer = l; touch(e); if (s.res) return;
			}
			return;
		}
		int z0 = fh(e.cell, e.layer), to = e.cell + DIR[e.facing];
		if (!F(to, inb) || (height(to) < 0 && F(to, plat) < 0)) { e.cell = to; kill(i, BY_FALL); return; }
		if (water(to) && height(to) <= z0 && !(F(to, plat) >= 0 && F(to, plat) <= z0 + 1)) { kill(i, BY_FALL); return; }
		int l = floorTo(to, z0, 1, 99);
		if (l < 0 || ballAt(to, l) || enemyAt(to, l) >= 0) { e.facing = (e.facing + 2) % 4; return; }
		int z1 = fh(to, l); e.cell = to; e.layer = l;
		if (z0 - z1 > 3) { kill(i, BY_FALL); return; }
		touch(e);
	}
	void wolf(int i) {
		En &e = s.e[i]; if (e.stun) { e.stun--; return; }
		int dx = s.hero % W - e.cell % W, dy = s.hero / W - e.cell / W;
		int a = dx > 0 ? 1 : (dx < 0 ? 3 : -1), b = dy > 0 ? 2 : (dy < 0 ? 0 : -1);
		if (abs(dx) < abs(dy)) swap(a, b);
		for (int d : {a, b}) { if (d < 0) continue; int to = e.cell + DIR[d], l = slimeLayer(i, to); if (l < 0) continue; e.cell = to; e.layer = l; touch(e); return; }
	}
	void shadow(int i) {
		if (heroStep < 0) return;
		En &e = s.e[i]; int d = e.mirror ? (heroStep + 2) % 4 : heroStep, to = e.cell + DIR[d];
		if (!F(to, inb)) return;
		int l = floorTo(to, fh(e.cell, e.layer), 1, 3, true);
		if (l < 0 || ballAt(to, l)) return;
		int o = enemyAt(to, l); if (o >= 0 && o != i) return;
		e.cell = to; e.layer = l; touch(e);
	}
	void shoot(int i) {
		En &e = s.e[i]; int h = fh(e.cell, e.layer), d = e.facing, c = e.cell + DIR[d];
		for (int k = 0; k < 64 && F(c, inb); k++) {
			int ch = height(c); char o = F(c, obj);
			if (ch > h || ((o == 'T' || o == 'R') && ch >= h - 1)) return;
			if (F(c, gate) >= 0 && !gateOpen(c) && ch >= h - 1) return;
			if (ch == h) {
				if (F(c, crystal) >= 0) { s.toggles ^= 1u << F(c, crystal); return; }
				if (F(c, magnet) >= 0) return;
				if (F(c, mirror)) { static const int A[4] = {1, 0, 3, 2}, B[4] = {3, 2, 1, 0}; d = F(c, mirror) == 1 ? A[d] : B[d]; c += DIR[d]; continue; }
			}
			if (c == s.hero && hz() == h) { die(); return; }
			for (int j = 0; j < s.ne; j++) if (s.e[j].alive && s.e[j].cell == c && fh(c, s.e[j].layer) == h) { kill(j, BY_SHOT); return; }
			for (int l = 0; l < 2; l++) if (ballAt(c, l) && fh(c, l) == h) return;
			c += DIR[d];
		}
	}
	void endTurn() {
		s.turn++;
		if (enemyAt(s.hero, s.hl) >= 0) { die(); return; }
		if (!G.magnets.empty()) magnetsPull();
		if (cleared()) { s.res = CLEAR; return; }
		for (int i = 0; i < s.ne; i++) {
			En &e = s.e[i]; if (!e.alive) continue;
			if (e.kind == TURTLE && e.stun) e.stun--;
			else if (e.kind == SLIME || e.kind == TURTLE) walkPath(i);
			else if (e.kind == BOAR) boar(i);
			else if (e.kind == WOLF) wolf(i);
			else if (e.kind == SHADOW) shadow(i);
			if (s.res) return;
		}
		for (int i = 0; i < s.ne; i++) {
			En &e = s.e[i]; if (!e.alive || e.kind != ARCHER) continue;
			if ((s.turn + G.phase[i]) % e.period == 0) shoot(i);
			if (e.rotate) e.facing = (e.facing + e.rotate) % 4;
			if (s.res) return;
		}
		for (int i = 0; i < s.ne; i++) { En &e = s.e[i]; if (e.alive && !e.layer && F(e.cell, gate) >= 0 && !gateOpen(e.cell)) kill(i, BY_GATE); }
		if (!s.hl && F(s.hero, gate) >= 0 && !gateOpen(s.hero)) die();
		if (s.res) return;
		if (cleared()) s.res = CLEAR;
	}
	bool act(int a) { s.tk = 0; return act1(a) && !s.vio; }
	bool act1(int a) {
		heroStep = -1;
		if (a < 4) return move(a);
		if (a < 8) return drop(a - 4);
		if (a == 8) return drop(-1);
		if (a == 9) return descend();
		if (a < 14) return ladder(a - 10);
		return rope(a - 14);
	}
	pair<u64, u64> key(bool shard) const {
		int v[90], n = 0;
		v[n++] = s.hero * 2 + s.hl; v[n++] = s.balls * 64 + s.lad * 8 + s.rope;
		int t[8], m = 0;
		for (int i = 0; i < s.nb; i++) t[m++] = s.ball[i].c * 2 + s.ball[i].l; sort(t, t + m); for (int i = 0; i < m; i++) v[n++] = t[i]; v[n++] = -1;
		m = 0; for (int i = 0; i < s.nl; i++) t[m++] = s.la[i] * 1024 + s.lb[i]; sort(t, t + m); for (int i = 0; i < m; i++) v[n++] = t[i]; v[n++] = -2;
		m = 0; for (int i = 0; i < s.ncr; i++) t[m++] = s.crc[i] * 16 + s.crn[i]; sort(t, t + m); for (int i = 0; i < m; i++) v[n++] = t[i]; v[n++] = -3;
		uint32_t it = s.items; if (!shard) for (size_t i = 0; i < G.itemk.size(); i++) if (G.itemk[i] == 3) it &= ~(1u << i);
		v[n++] = it; v[n++] = s.toggles;
		if (C.any()) v[n++] = s.nd * 256 + s.cause * 2 + s.multi;
		for (const Bits *b : {&s.crumbled, &s.filled, &s.cooled}) for (int i = 0; i < 7; i++) { v[n++] = (int)b->b[i]; v[n++] = (int)(b->b[i] >> 32); }
		for (int i = 0; i < s.ne; i++) {
			const En &e = s.e[i]; if (!e.alive) { v[n++] = -9; continue; }
			v[n++] = e.cell * 2 + e.layer;
			v[n++] = e.facing + e.idx * 4 + (e.step + 1) * 1024 + e.hp * 4096 + e.stun * 65536 + e.mirror * (1 << 19) + e.sel * (1 << 20) + e.rotate * (1 << 24);
			if (e.kind == ARCHER) v[n++] = (s.turn + G.phase[i]) % e.period;
		}
		u64 a = 1469598103934665603ull, b = 0x9E3779B97F4A7C15ull;
		for (int i = 0; i < n; i++) { a = (a ^ (uint32_t)v[i]) * 0x100000001b3ull; a ^= a >> 29; b = (b + (uint32_t)v[i]) * 0xff51afd7ed558ccdull; b ^= b >> 32; }
		return {a, b};
	}
};
struct KH { size_t operator()(const pair<u64, u64> &p) const { return p.first ^ p.second; } };
const char *D4[4] = {"N", "E", "S", "W"};
string enc(int a) { if (a < 4) return D4[a]; if (a < 8) return string("drop:") + D4[a - 4]; if (a == 8) return "drop:down"; if (a == 9) return "descend"; if (a < 14) return string("ladder:") + D4[a - 10]; return string("rope:") + D4[a - 14]; }
struct Res { int turns; size_t states; double ways; vector<int> mv; };
// ways は最短の手順の本数（同じ手数の別の解き方。多いほど、ただ歩いているだけ）
Res solve(const St &s0, bool needShard, size_t maxs) {
	unordered_map<pair<u64, u64>, int, KH> seen; vector<pair<int, int8_t>> nodes; vector<double> ways;
	vector<pair<P, int>> fr, nx; P p0; p0.s = s0; seen[p0.key(needShard)] = 0; nodes.push_back({-1, 0}); ways.push_back(1); fr.push_back({p0, 0});
	vector<int> acts; for (int a = 0; a < 18; a++) { if ((a == 8 || a == 9) && !G.platform) continue; if (a >= 10 && a < 14 && !G.ladder) continue; if (a >= 14 && !G.rope) continue; acts.push_back(a); }
	size_t cnt = 0; int depth = 0;
	while (!fr.empty() && cnt < maxs) {
		nx.clear(); int base = nodes.size(); double w = 0; int fn = -1, fa = 0; depth++;
		for (auto &it : fr) for (int a : acts) {
			P t = it.first; if (!t.act(a)) continue; cnt++;
			if (t.s.res == CLEAR && (t.s.shard || !needShard) && t.met()) { w += ways[it.second]; if (fn < 0) { fn = it.second; fa = a; } continue; }
			if (t.s.res != PLAY) continue;
			if (!needShard) t.s.shard = false;
			auto r = seen.try_emplace(t.key(needShard), (int)nodes.size());
			if (!r.second) { if (r.first->second >= base) ways[r.first->second] += ways[it.second]; continue; }
			nodes.push_back({it.second, (int8_t)a}); ways.push_back(ways[it.second]); nx.push_back({t, (int)nodes.size() - 1});
		}
		if (fn >= 0) { vector<int> mv{fa}; for (int n = fn; n > 0; n = nodes[n].first) mv.push_back(nodes[n].second); reverse(mv.begin(), mv.end()); return {depth, cnt, w, mv}; }
		swap(fr, nx);
	}
	return {fr.empty() ? -1 : -2, cnt, 0, {}};
}
int CC(int x, int y) { return (y + 2) * W + x + 2; }
int main(int argc, char **argv) {
	size_t maxs = argc > 1 ? atoll(argv[1]) : 2000000;
	string line, tok; 
	while (getline(cin, line)) {  // 1問 = 1行（空白区切り）
		stringstream in(line); int n; string mode; in >> mode;
		C = Cond(); if (mode == "cond") in >> C.drops >> C.forbid >> C.cause >> C.multi >> C.kills >> C.shard;
		in >> n;
		Stage &g = G; g = Stage(); for (int i = 0; i < NC; i++) { g.inb[i] = false; g.h[i] = -1; g.obj[i] = '.'; g.plate[i] = g.crystal[i] = g.gate[i] = g.liftc[i] = -1; g.tele[i] = -1; g.plat[i] = -1; g.slope[i] = -1; g.magnet[i] = -1; g.item[i] = -1; g.spring[i] = g.crumble[i] = g.ice[i] = false; g.mirror[i] = 0; }
		St &s = g.s0; memset(&s, 0, sizeof s);
		for (int y = 0; y < n; y++) { in >> tok; for (int x = 0; x < n; x++) { g.inb[CC(x, y)] = true; g.h[CC(x, y)] = tok[x] == '.' ? -1 : tok[x] - '0'; } }
		for (int y = 0; y < n; y++) { in >> tok; for (int x = 0; x < n; x++) { if (tok[x] == '@') s.hero = CC(x, y); else g.obj[CC(x, y)] = tok[x]; } }
		int goal, defeat, a, b, l, r; in >> goal >> defeat >> a >> l >> r >> b; g.goal = goal; g.defeat = defeat; s.balls = a; s.lad = l; s.rope = r; s.hl = b; g.ladder = l > 0; g.rope = r > 0; g.platform = false;
		while (in >> tok) {
			auto rc = [&]() { int x, y; in >> x >> y; return CC(x, y); };
			if (tok == "plate") { int c = rc(), ch; in >> ch; g.plate[c] = ch; g.plates.push_back(c); }
			else if (tok == "crystal") { int c = rc(), ch; in >> ch; g.crystal[c] = ch; }
			else if (tok == "gate") { int c = rc(), ch, inv; in >> ch >> inv; g.gate[c] = ch; g.ginv[c] = inv; }
			else if (tok == "lift") { int c = rc(), ch, lo, hi; in >> ch >> lo >> hi; g.liftc[c] = ch; g.liftlo[c] = lo; g.lifthi[c] = hi; }
			else if (tok == "teleport") { int c = rc(), d = rc(); g.tele[c] = d; g.tele[d] = c; }
			else if (tok == "spring") g.spring[rc()] = true;
			else if (tok == "crumble") g.crumble[rc()] = true;
			else if (tok == "platform") { int c = rc(), h; in >> h; g.plat[c] = h; g.platform = true; }
			else if (tok == "ice") g.ice[rc()] = true;
			else if (tok == "mirror") { int c = rc(), k; in >> k; g.mirror[c] = k; }
			else if (tok == "slope") { int c = rc(), d; in >> d; g.slope[c] = d; }
			else if (tok == "magnet") { int c = rc(), ch; in >> ch; g.magnet[c] = ch; g.magnets.push_back(c); }
			else if (tok == "crate") { P p; p.s = s; p.addCrate(rc(), 1); s = p.s; }
			else if (tok == "item") { int c = rc(), k; in >> k; g.item[c] = g.itemk.size(); s.items |= 1u << g.itemk.size(); g.itemk.push_back(k); if (k == 0) g.ladder = true; if (k == 1) g.rope = true; }
			else if (tok == "ball") { int c = rc(); s.ball[s.nb++] = {(int16_t)c, 0}; }
			else if (tok == "enemy") {
				int i = s.ne++; En &e = s.e[i]; int kind, idx, loop, facing, period, phase, rot, mir, boss, hp, np, nd, nt; in >> kind; int c = rc();
				in >> idx >> loop >> facing >> period >> phase >> rot >> mir >> boss >> hp;
				e.kind = kind; e.alive = 1; e.cell = c; e.idx = idx; e.step = 1; e.facing = facing; e.period = period; e.rotate = (rot + 4) % 4; e.mirror = mir; e.boss = boss; e.hp = e.maxhp = boss ? hp : 0;
				g.loop[i] = loop; g.phase[i] = phase;
				in >> np; for (int k = 0; k < np; k++) { int m; in >> m; vector<int> p; for (int j = 0; j < m; j++) p.push_back(rc()); g.path[i].push_back(p); }
				in >> nd; for (int k = 0; k < nd; k++) g.dens[i].push_back(rc());
				in >> nt; for (int k = 0; k < nt; k++) g.towers[i].push_back(rc());
			}
		}
		Res x = solve(s, C.shard, maxs);
		printf("%d %zu %.0f", x.turns, x.states, x.ways);
		bool sh = false; for (int k : g.itemk) sh |= k == 3;
		vector<int> sm;
		if (sh && x.turns > 0 && mode == "full") { Res y = solve(s, true, maxs); printf(" %d", y.turns); sm = y.mv; } else printf(" 0");
		printf(" |"); for (int m : x.mv) printf(" %s", enc(m).c_str());
		printf(" |"); for (int m : sm) printf(" %s", enc(m).c_str());
		printf(" |");  // 主人公と敵が通ったマス（0 主人公 1 敵）と、最短の最後まで生きていた敵の数
		{ P t; t.s = s; auto o = [&](int c, int k) { printf(" %d,%d,%d", c % W - 2, c / W - 2, k); }; o(s.hero, 0); for (int m : x.mv) { t.act(m); o(t.s.hero, 0); for (int i = 0; i < t.s.ne; i++) if (t.s.e[i].alive) o(t.s.e[i].cell, 1); } }
		printf("\n"); fflush(stdout);
	}
}
