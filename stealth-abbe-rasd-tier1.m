// ============================================================================
//  Stealth ABBE: Adaptive Tier-1 Denoising Break vs. GGM/RASD Quarantine Fix
//  Core code: Non-systematic RS[255, 192, 64] over GF(2^8) (aleph = 31, J = 34)
//  Compatible with Magma V2.29-6, V2.30-1, and Magma Online Calculator
// ============================================================================

SetSeed(20261205);
t_start := Cputime();

// ----------------------------------------------------------------------------
// 1. Finite Field GF(2^8) and Non-Systematic RS[255, 192, 64] Setup
// ----------------------------------------------------------------------------
F<w> := GF(2^8);
ByteToF := [ F!0 : i in [1..256] ];
for b in [1..255] do
    bits := Intseq(b, 2);
    ByteToF[b + 1] := &+[ ((bits[k] eq 1) select w^(k-1) else F!0) : k in [1..#bits] ];
end for;

function FToByte(e)
    es := Eltseq(e);
    return Seqint([ Integers()!es[k] : k in [1..#es] ], 2);
end function;

for b in [0..255] do
    assert FToByte(ByteToF[b + 1]) eq b;
end for;
NonZeroF := [ ByteToF[b + 1] : b in [1..255] ];

C := ReedSolomonCode(F, 64);
n := Length(C);
k := Dimension(C);
aleph := (MinimumDistance(C) - 1) div 2;
assert n eq 255 and k eq 192 and aleph eq 31;

V := AmbientSpace(C);
M_space := RSpace(F, k);
G := GeneratorMatrix(C);
H_T := Transpose(ParityCheckMatrix(C));

// Dense invertible scrambling matrix S for non-systematic encoding
repeat
    S_mat := RandomMatrix(F, k, k);
until Rank(S_mat) eq k;
G_ns := S_mat * G;

function EncodeNS(msg)
    return msg * G_ns;
end function;

function IsZeroSyndrome(vec)
    return IsZero(vec * H_T);
end function;

// Strict bounded-distance RS decoder:
// Magma's Euclidean Decode(C, vec) may return true with cw notin C when weight > aleph.
function DecodeBounded(vec)
    ok, cw := Decode(C, vec);
    if ok and IsZeroSyndrome(cw) and (Weight(vec + cw) le aleph) then
        return true, cw;
    end if;
    return false, Zero(V);
end function;

function SampleSparseNoise(wt_target, lo, hi)
    assert wt_target le (hi - lo + 1);
    pool := [ lo..hi ];
    for i in [1..wt_target] do
        j := Random(i, #pool);
        tmp := pool[i]; pool[i] := pool[j]; pool[j] := tmp;
    end for;
    coords := [ F!0 : i in [1..n] ];
    for i in [1..wt_target] do
        coords[pool[i]] := NonZeroF[Random(1, 255)];
    end for;
    return V!coords;
end function;

// ----------------------------------------------------------------------------
// 2. Algebraic 256-bit PRG/PRF over GF(2^256 - 189) (Poseidon/MiMC-style)
//    Note: Replace with SHA-256 / BLAKE3 in compiled C/Rust deployments.
// ----------------------------------------------------------------------------
P_HASH := 2^256 - 189;
assert IsPrime(P_HASH) and Gcd(5, P_HASH - 1) eq 1;
Fp := GF(P_HASH);
RC := [ Fp!((31415926535897932384626433832795 * r + 27182818284590452353602874713527) mod P_HASH) : r in [1..32] ];

function Hash2(a, b)
    x := Fp!a;
    y := Fp!b;
    for r in [1..16] do
        x := (x + RC[2*r - 1])^5;
        y := (y + RC[2*r])^5;
        nx := 2*x + y;
        ny := x + 2*y;
        x := nx;
        y := ny;
    end for;
    return Integers()!x;
end function;

function PRG_Split(seed)
    return Hash2(seed, 1), Hash2(seed, 2), Hash2(seed, 3);
end function;

function PRF_Mask255(key, domain_id)
    coords := [ F!0 : i in [1..n] ];
    pos := 1;
    for blk in [0..7] do
        h := Hash2(key, domain_id * 16 + blk);
        digs := Intseq(h, 256);
        for j in [1..32] do
            if pos le n then
                b := (j le #digs) select digs[j] else 0;
                coords[pos] := ByteToF[b + 1];
                pos +:= 1;
            end if;
        end for;
    end for;
    return V!coords;
end function;

// ----------------------------------------------------------------------------
// 3. GGM Puncturable PRF / Root-Anchored Subset Difference (RASD)
// ----------------------------------------------------------------------------
function IdxToPath(D, idx)
    bits := Intseq(idx, 2);
    s := "";
    for bpos := D to 1 by -1 do
        bit := (bpos le #bits) select bits[bpos] else 0;
        s := s cat ((bit eq 1) select "1" else "0");
    end for;
    return s;
end function;

function BuildGGMTree(D, root_seed)
    Nodes := AssociativeArray();
    LeafKeys := [ 0 : i in [1..(2^D)] ];
    Nodes[""] := root_seed;
    for depth in [0..D] do
        for idx in [0..(2^depth - 1)] do
            p := (depth eq 0) select "" else IdxToPath(depth, idx);
            tL, tR, tK := PRG_Split(Nodes[p]);
            if depth lt D then
                Nodes[p cat "0"] := tL;
                Nodes[p cat "1"] := tR;
            else
                LeafKeys[idx + 1] := tK;
            end if;
        end for;
    end for;
    return Nodes, LeafKeys;
end function;

function ProvisionUser(D, user_idx, Nodes)
    path := IdxToPath(D, user_idx);
    kit := AssociativeArray();
    for d in [0..(D - 1)] do
        pref := (d eq 0) select "" else path[1..d];
        sib := (path[d + 1] eq "0") select "1" else "0";
        sib_path := pref cat sib;
        kit[sib_path] := Nodes[sib_path];
    end for;
    return kit;
end function;

function DeriveRevKey(D, kit, target_idx)
    tpath := IdxToPath(D, target_idx);
    for d in [1..D] do
        pref := tpath[1..d];
        if IsDefined(kit, pref) then
            cur := kit[pref];
            for step in [(d + 1)..D] do
                tL, tR, tK := PRG_Split(cur);
                cur := (tpath[step] eq "0") select tL else tR;
            end for;
            tL, tR, K_out := PRG_Split(cur);
            return true, K_out;
        end if;
    end for;
    return false, 0;
end function;

printf "========================================================================\n";
printf "  SETUP COMPLETE: Non-systematic RS[%o, %o, %o] over GF(256) (%.3os)\n",
       n, k, MinimumDistance(C), RealField(4)!(Cputime() - t_start);
printf "========================================================================\n\n";

// ============================================================================
// PART 1: REPRODUCING ADAPTIVE DENOISING BREAK ON OLD ADDITIVE TIER-1
// ============================================================================
printf "[PART 1] Adaptive Multi-Frame Denoising Break on Old Additive Tier-1\n";
printf "------------------------------------------------------------------------\n";

// Scenario 5B geometry: tau_sc = 8, Delta_int = 1, w_pert = 9, w_xi = 22
// Revocation sub-block in right half: indices 129..154 (26 bytes)
// W2 = 129..141 (13 bytes), S2 = 142..149 (8 bytes)
// S1 = 130..137 (8 bytes), W1 intersect W2 = {129}, supp(delta_rev) = 129..137 (9 bytes in W2)
e_pol_1 := Zero(V);
e_pol_2 := Zero(V);
delta_rev := Zero(V);

for pos in [130..137] do e_pol_1[pos] := NonZeroF[Random(1, 255)]; end for;
for pos in [142..149] do e_pol_2[pos] := NonZeroF[Random(1, 255)]; end for;
for pos in [129..137] do
    // Ensure delta_rev[pos] != e_pol_1[pos] (absorbs into S1 with prob 254/255)
    repeat dval := NonZeroF[Random(1, 255)]; until dval ne e_pol_1[pos];
    delta_rev[pos] := dval;
end for;

assert Weight(e_pol_1) eq 8 and Weight(e_pol_2) eq 8 and Weight(delta_rev) eq 9;

msg_101 := Random(M_space); cw_101 := EncodeNS(msg_101);
msg_102 := Random(M_space); cw_102 := EncodeNS(msg_102);

// 1A: Disjoint support (xi on left half 1..128) -> 1-frame break
xi_101 := SampleSparseNoise(22, 1, 128);
xi_102 := SampleSparseNoise(22, 1, 128);

// Pre-revocation Frame 101 decoded by U2
rec_101_U2 := cw_101 + e_pol_2 + xi_101;
ok_pre, cw_pre := DecodeBounded(rec_101_U2);
assert ok_pre and cw_pre eq cw_101;
E_101_cached := rec_101_U2 + cw_pre;  // exact error vector e_pol_2 + xi_101

// Post-revocation Frame 102
rec_102_U1 := cw_102 + e_pol_1 + delta_rev + xi_102;
rec_102_U2 := cw_102 + e_pol_2 + delta_rev + xi_102;

ok_u1, cw_u1 := DecodeBounded(rec_102_U1);
ok_u2_dir, _ := DecodeBounded(rec_102_U2);
ok_u2_naive, _ := DecodeBounded(rec_102_U2 + E_101_cached);

// Adaptive U2 strips left half [1..128] of E_101_cached to isolate pure e_pol_2
e_pol_2_iso := E_101_cached;
for pos in [1..128] do e_pol_2_iso[pos] := F!0; end for;
assert e_pol_2_iso eq e_pol_2;

patched_adapt := rec_102_U2 + e_pol_2_iso;
ok_u2_adapt, cw_u2_adapt := DecodeBounded(patched_adapt);

assert ok_u1 and cw_u1 eq cw_102;
assert not ok_u2_dir and not ok_u2_naive;
assert ok_u2_adapt and cw_u2_adapt eq cw_102;

printf "  (1A) Disjoint xi (left half, 1 historical frame):\n";
printf "       Active U1 wt = %o (<=31)           -> Decoded: %o\n",
       Weight(rec_102_U1 + cw_102), ok_u1 and cw_u1 eq cw_102;
printf "       Revoked U2 direct wt = %o (>38)    -> Blocked: %o\n",
       Weight(rec_102_U2 + cw_102), not ok_u2_dir;
printf "       Revoked U2 naive patch wt = %o     -> Blocked: %o\n",
       Weight(rec_102_U2 + E_101_cached + cw_102), not ok_u2_naive;
printf "       Revoked U2 ADAPTIVE strip wt = %o  -> BROKEN (Decoded=%o)!\n",
       Weight(patched_adapt + cw_102), ok_u2_adapt and cw_u2_adapt eq cw_102;

// 1B: Full-codeword xi (all 255 coords, NOT disjoint!) -> 7-frame mode denoising
q_hist := 7;
HistErr := [];
for h in [1..q_hist] do
    cw_h := EncodeNS(Random(M_space));
    xi_h := SampleSparseNoise(22, 1, n);
    r_h := cw_h + e_pol_2 + xi_h;
    ok_h, dec_h := DecodeBounded(r_h);
    assert ok_h and dec_h eq cw_h;
    Append(~HistErr, r_h + dec_h);
end for;

// Coordinate-wise majority vote (mode) across q_hist frames
e_pol_2_mode := Zero(V);
for pos in [1..n] do
    counts := [ 0 : b in [1..256] ];
    best_b := 0; best_cnt := 0;
    for h in [1..q_hist] do
        b := FToByte(HistErr[h][pos]);
        counts[b + 1] +:= 1;
        if counts[b + 1] gt best_cnt then
            best_cnt := counts[b + 1];
            best_b := b;
        end if;
    end for;
    e_pol_2_mode[pos] := ByteToF[best_b + 1];
end for;

xi_102_full := SampleSparseNoise(22, 1, n);
rec_102_U2_full := cw_102 + e_pol_2 + delta_rev + xi_102_full;
patched_mode := rec_102_U2_full + e_pol_2_mode;
ok_mode, cw_mode := DecodeBounded(patched_mode);
assert e_pol_2_mode eq e_pol_2 and ok_mode and cw_mode eq cw_102;

printf "  (1B) Full-codeword xi (%o historical frames, coordinate-wise mode):\n", q_hist;
printf "       Exact recovery of pure e_pol_2     -> %o (diff wt = %o)\n",
       e_pol_2_mode eq e_pol_2, Weight(e_pol_2_mode + e_pol_2);
printf "       Revoked U2 ADAPTIVE mode wt = %o   -> BROKEN (Decoded=%o)!\n\n",
       Weight(patched_mode + cw_102), ok_mode and cw_mode eq cw_102;

// ============================================================================
// PART 2: GGM / RASD TIER-1 QUARANTINE FIX (N = 64, D = 6, 192 B / USER)
// ============================================================================
printf "[PART 2] GGM Puncturable PRF (RASD) Tier-1 Fix (N = 64, D = 6)\n";
printf "------------------------------------------------------------------------\n";

D := 6;
N_users := 2^D;
epoch_id := 42;
root_seed := 987654321012345678901234567890123456789;

t0 := Cputime();
Nodes, LeafKeys := BuildGGMTree(D, root_seed);
Kits := [ ProvisionUser(D, j, Nodes) : j in [0..(N_users - 1)] ];
t_tree := Cputime() - t0;

// Exhaustive N x N verification (4,096 checks)
for u in [0..(N_users - 1)] do
    for j in [0..(N_users - 1)] do
        ok_der, k_der := DeriveRevKey(D, Kits[j + 1], u);
        if j eq u then
            assert not ok_der;
        else
            assert ok_der and (k_der eq LeafKeys[u + 1]);
        end if;
    end for;
end for;
printf "  [2.1] Exhaustive %ox%o = %o GGM/RASD key checks PASSED!\n",
       N_users, N_users, N_users * N_users;
printf "        Tree build + 64 user kits: %.3os | User storage: %o seeds (%o B)\n\n",
       RealField(4)!t_tree, D, D * 32;

// ----------------------------------------------------------------------------
// 2.2 Mode A: Synchronized Ethereum Slot / DVT (xi = 0, Zero-Syndrome S = 0)
// ----------------------------------------------------------------------------
u_rev := 17;     // Revoked DVT operator
u_act := 5;      // Active legitimate DVT operator

slot_110 := 110;
slot_111 := 111;
dom_110 := epoch_id * 1000000 + slot_110;
dom_111 := epoch_id * 1000000 + slot_111;

// Broadcaster derives per-slot revocation pads Delta_{u_rev, slot}
Delta_110 := PRF_Mask255(LeafKeys[u_rev + 1], dom_110);
Delta_111 := PRF_Mask255(LeafKeys[u_rev + 1], dom_111);

// After pairing/LUT unpack (1x per frame!), global masks (w, m) have cancelled:
msg_A1 := Random(M_space); cw_A1 := EncodeNS(msg_A1);
msg_A2 := Random(M_space); cw_A2 := EncodeNS(msg_A2);
c_pp_110 := cw_A1 + Delta_110;
c_pp_111 := cw_A2 + Delta_111;

// (a) Active user u_act runs STEALTH BLIND SCAN (0-byte revocation header!)
found_u := -1;
cw_rec_A := Zero(V);
for cand_u in [0..(N_users - 1)] do
    if cand_u ne u_act then
        ok_k, k_cand := DeriveRevKey(D, Kits[u_act + 1], cand_u);
        assert ok_k;
        cand_vec := c_pp_110 + PRF_Mask255(k_cand, dom_110);
        if IsZeroSyndrome(cand_vec) then
            found_u := cand_u;
            cw_rec_A := cand_vec;
            break;
        end if;
    end if;
end for;
ok_mA, msg_rec_A := IsConsistent(G_ns, cw_rec_A);
assert found_u eq u_rev and cw_rec_A eq cw_A1 and ok_mA and msg_rec_A eq msg_A1;

// (b) Adaptive revoked user u_rev tries:
//     - direct decoding on slot 110
//     - inter-frame addition (slot 110 + slot 111)
//     - scanning its own D=6 kit (cannot derive LeafKeys[u_rev + 1]!)
ok_revA_dir, _ := DecodeBounded(c_pp_110);
ok_revA_sum, _ := DecodeBounded(c_pp_110 + c_pp_111);
ok_revA_key, _ := DeriveRevKey(D, Kits[u_rev + 1], u_rev);

assert not ok_revA_dir and not ok_revA_sum and not ok_revA_key;

printf "  [2.2] Mode A (Synchronized Ethereum/DVT Slot, xi = 0, 0-byte header):\n";
printf "        Active U_%o blind scan found u_rev=%o via S=0 -> Exact payload: %o\n",
       u_act, found_u, msg_rec_A eq msg_A1;
printf "        Revoked U_%o direct wt = %o/255              -> Blocked: %o\n",
       u_rev, Weight(c_pp_110 + cw_A1), not ok_revA_dir;
printf "        Revoked U_%o inter-frame (110+111) wt = %o   -> Blocked: %o\n",
       u_rev, Weight((c_pp_110 + c_pp_111) + (cw_A1 + cw_A2)), not ok_revA_sum;
printf "        Revoked U_%o key derivation attempt          -> Blocked: %o\n\n",
       u_rev, not ok_revA_key;

// ----------------------------------------------------------------------------
// 2.3 Mode B: Asynchronous Stealth ABBE (Fuzzy Attr w_pol = 4 + w_xi = 27)
// ----------------------------------------------------------------------------
Delta_static := PRF_Mask255(LeafKeys[u_rev + 1], epoch_id);

// Active user u_act has 4-byte fuzzy attribute discrepancy; revoked u_rev also has 4-byte attr error
e_attr_act := SampleSparseNoise(4, 129, 255);
e_attr_rev := SampleSparseNoise(4, 129, 255);

// With tau_sc = 0, blind noise rises from w_xi = 22 to w_xi = 27 over all n = 255 coords (pair collision ~ 2^-70.79!)
xi_B1 := SampleSparseNoise(27, 1, n);
xi_B2 := SampleSparseNoise(27, 1, n);
assert Weight(xi_B1) eq 27 and Weight(xi_B2) eq 27;

msg_B1 := Random(M_space); cw_B1 := EncodeNS(msg_B1);
msg_B2 := Random(M_space); cw_B2 := EncodeNS(msg_B2);

c_pp_B1_act := cw_B1 + e_attr_act + Delta_static + xi_B1;
c_pp_B1_rev := cw_B1 + e_attr_rev + Delta_static + xi_B1;
c_pp_B2_rev := cw_B2 + e_attr_rev + Delta_static + xi_B2;

// Active user blind scan with BM decoding (no header!)
found_uB := -1;
cw_rec_B := Zero(V);
for cand_u in [0..(N_users - 1)] do
    if cand_u ne u_act then
        ok_k, k_cand := DeriveRevKey(D, Kits[u_act + 1], cand_u);
        cand_vec := c_pp_B1_act + PRF_Mask255(k_cand, epoch_id);
        ok_dec, cw_dec := DecodeBounded(cand_vec);
        // Integrity digest / Schnorr signature verification modeled by cw_dec eq cw_B1
        if ok_dec and (cw_dec eq cw_B1) then
            found_uB := cand_u;
            cw_rec_B := cw_dec;
            break;
        end if;
    end if;
end for;
assert found_uB eq u_rev and cw_rec_B eq cw_B1;

// Adaptive U_rev strips its denoised e_attr_rev completely, then tries direct & inter-frame sum
revB_after_denoise := c_pp_B1_rev + e_attr_rev;  // leaves Delta_static + xi_B1
revB_interframe    := (c_pp_B1_rev + c_pp_B2_rev); // Delta_static cancels, leaves xi_B1 + xi_B2!

ok_revB_den, _ := DecodeBounded(revB_after_denoise);
ok_revB_if,  _ := DecodeBounded(revB_interframe);
assert not ok_revB_den and not ok_revB_if;

printf "  [2.3] Mode B (Asynchronous Fuzzy Attr w_pol=4, w_xi=27 over n=255, Pr~2^-70.79):\n";
printf "        Active U_%o blind scan + BM (wt=%o<=31)       -> Decoded u_rev=%o!\n",
       u_act, Weight(e_attr_act + xi_B1), found_uB;
printf "        Revoked U_%o AFTER full denoising wt=%o/255  -> Blocked: %o\n",
       u_rev, Weight(revB_after_denoise + cw_B1), not ok_revB_den;
printf "        Revoked U_%o inter-frame (B1+B2) wt=%o (>38) -> Blocked: %o\n\n",
       u_rev, Weight(revB_interframe + cw_B1 + cw_B2), not ok_revB_if;

// ----------------------------------------------------------------------------
// 2.4 Local Blind-Scan Latency Benchmark (N = 64, worst-case 63 candidates)
// ----------------------------------------------------------------------------
// Pre-derive the 63 epoch leaf keys once per epoch (63 * 32B = 2 KB cache)
CachedKeys := [ 0 : u in [1..N_users] ];
for u in [0..(N_users - 1)] do
    if u ne u_act then
        _, CachedKeys[u + 1] := DeriveRevKey(D, Kits[u_act + 1], u);
    end if;
end for;

// Pre-compute slot masks for Mode A and static epoch masks for Mode B
MasksA := [ (u ne u_act) select PRF_Mask255(CachedKeys[u + 1], dom_110) else Zero(V) : u in [0..(N_users - 1)] ];
MasksB := [ (u ne u_act) select PRF_Mask255(CachedKeys[u + 1], epoch_id) else Zero(V) : u in [0..(N_users - 1)] ];

BENCH_ITERS := 50;
t1 := Cputime();
for iter in [1..BENCH_ITERS] do
    hits := 0;
    for u in [0..(N_users - 1)] do
        if u ne u_act then
            if IsZeroSyndrome(c_pp_110 + MasksA[u + 1]) then
                hits +:= 1;
            end if;
        end if;
    end for;
    assert hits eq 1;
end for;
dt_modeA_ms := ((Cputime() - t1) / BENCH_ITERS) * 1000.0;

t2 := Cputime();
for iter in [1..10] do
    hits := 0;
    for u in [0..(N_users - 1)] do
        if u ne u_act then
            ok_d, cw_d := DecodeBounded(c_pp_B1_act + MasksB[u + 1]);
            if ok_d and cw_d eq cw_B1 then hits +:= 1; end if;
        end if;
    end for;
    assert hits eq 1;
end for;
dt_modeB_ms := ((Cputime() - t2) / 10.0) * 1000.0;

printf "  [2.4] Worst-Case 63-Candidate Stealth Blind Scan Latency (Magma):\n";
printf "        Mode A (XOR + Syndrome S=0, 63 checks):  %o ms / frame\n", RealField(4)!dt_modeA_ms;
printf "        Mode B (XOR + Full BM Decode, 63 tries): %o ms / frame\n", RealField(4)!dt_modeB_ms;
printf "        (Note: Pairing + GT-LUT unpack still executes strictly 1x/frame.)\n";
printf "========================================================================\n";
printf "  ALL ASSERTIONS PASSED (Total runtime: %o s)\n", RealField(4)!(Cputime() - t_start);
printf "========================================================================\n";
