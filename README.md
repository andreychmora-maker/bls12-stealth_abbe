# Stealth ABBE: Attribute-Based Broadcast Encryption (Magma Verification Prototype)

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.23824328.svg)](https://doi.org/10.5281/zenodo.23824328)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[![Magma Compatible](https://img.shields.io/badge/Language-Magma%20V2.29--10%20%7C%20V2.30--1-blue.svg)](http://magma.maths.usyd.edu.au/calc/)
[![Code Rate](https://img.shields.io/badge/Code%20Rate-R%3D0.75-green.svg)]()

**Stealth ABBE** is a provably secure Attribute-Based Broadcast Encryption framework combining additively homomorphic (exponential) ElGamal encryption with non-systematic Reed–Solomon error-correcting codes, monolithic KEM encapsulation, policy-scoped ephemeral half-radius blind noise, a zero-header **GGM Puncturable PRF (Root-Anchored Subset Difference, RASD)** adaptive Tier-1 quarantine mechanism, and Tier-2 hard epoch rotation.

This repository contains the full algebraic verification prototype and benchmarking suite implemented for the **Magma Computational Algebra System**. The core verification script (`stealth-abbe-GT.m`) executes over the cyclotomic target subgroup 𝔾<sub><i>T</i></sub> ⊂ 𝔽*<sub><i>p</i><sup>12</sup></sub> of the **BLS12-381** pairing-friendly elliptic curve, featuring cost-free Frobenius conjugation, carry-free Base-3 homomorphic packing, non-systematic MDS coding, and stateless / stream-seeded Tier-1 quarantine (**Scenarios 1–9**). The companion script `stealth_abbe_rasd_tier1.m` (**Scenario 10**) empirically confirms the adaptive multi-frame denoising barrier on purely additive Tier-1 shifting (Proposition 3.1) and verifies the **GGM/RASD Tier-1 quarantine fix** across both synchronized (Mode A) and asynchronous fuzzy-attribute (Mode B) regimes. Additionally, `benchmark-GT-LUT-vs-Kangaroo.m` provides an empirical comparison of memory-computation trade-offs for short-interval discrete logarithm extraction.

### Benchmark: Short-Interval DLP Extraction in 𝔾<sub><i>T</i></sub> ⊂ 𝔽*<sub><i>p</i><sup>12</sup></sub>

Evaluated on BLS12-381 for <i>η</i> = 8 (<i>Z</i> ∈ [0, 13120], <i>N</i><sub>blk</sub> = 256 blocks per <i>C</i><sub>RS</sub>[256, 192, 65]<sub>256</sub> broadcast frame, averaged over 10,000 trials):

| Metric | Variant 1: Direct Full LUT | Variant 2: 64-Bit Prefix LUT (L1/L2 Cache) | Variant 3: Kangaroo (Distinguished Points) |
| :--- | :---: | :---: | :---: |
| **Stored Table Entries** | `13,121` | `13,121` (Collision-free) | `242` (<i>D</i><sub>mod</sub> = 57) |
| **Entry Size** | `578 B` (`576B` 𝔽<sub><i>p</i><sup>12</sup></sub> + `2B` Index) | **`10 B`** (`8B` Key + `2B` Index) | `578 B` (`576B` 𝔽<sub><i>p</i><sup>12</sup></sub> + `2B` Index) |
| **Memory Footprint (SI / IEC)** | `7.58 MB` (`7.23 MiB`) | **`131.2 KB` (`128.1 KiB`)** | `139.9 KB` (`136.6 KiB`) |
| **Memory Reduction Factor** | `1.0x` (Baseline) | **`57.8x smaller`** | `54.2x smaller` |
| **Offline Precomputation Time** | `0.540 sec` | `0.580 sec` | `0.580 sec` |
| **Avg. 𝔽<sub><i>p</i><sup>12</sup></sub> Muls / Block** | `0` (<i>O</i>(1) Hash Lookup) | **`0` (<i>O</i>(1) Prefix Hash)** | `112.5 muls` |
| **Online Time per Block** | `0.0010 ms` | **`0.0044 ms`** | `5.039 ms` |
| **Online Time per 256B Frame** | `0.0003 sec` | **`0.0011 sec`** | `1.290 sec` |
| **Exact Frame Recovery** | `true` (`256/256`) | `true` (`256/256`) | `true` (`256/256`) |

---

## 🚀 Key Architectural Features

1. **Non-Systematic Reed–Solomon Puncturing Defense (Rate <i>R</i> = 0.75) &amp; Monolithic KEM:**
   - Employs a non-systematic [255, 192, 64]<sub>256</sub> cyclic Reed–Solomon core embedded in a 256-byte container (<i>C</i><sub>RS</sub>[256, 192, 65]<sub>256</sub>) over GF(256) with a Berlekamp–Massey unique decoding radius of ℵ = 31 symbol errors.
   - Utilizes a dense invertible scrambling matrix <i>S</i> ∈ GL(192, GF(256)) to enforce a 64-byte MDS puncturing margin (<i>δ</i> = 64 bytes), neutralizing direct linear matrix inversion attacks.
   - Encapsulates the 256-bit session key (`κ̂_i`, 32B), SHA-256 integrity digest (`κ̃_i`, 32B), Broadcast Roster (`B`, 64B), session salt (`σ_i`, 16B), and compact Schnorr signature (`Σ_i`, 48B) into a single 192-byte monolithic payload (`κ_i`) with zero external header overhead.

2. **Policy-Scoped Ephemeral Half-Radius Blind Noise (<i>ξ</i><sub><i>i</i></sub>) &amp; Support Overlap Bounds:**
   - **Support Intersection &amp; Byte Cancellations:** To neutralize naive full-vector state-caching patches and inter-frame linear ciphertext addition (`c'_i + c'_j`), the broadcaster injects stream-seeded ephemeral blind noise of weight <i>w</i><sub><i>ξ</i></sub>. Under inter-frame addition, the combined error weight is `wt(ξ_i + ξ_j) = 2·w_ξ - s - c`, where `s` is the support intersection size (`s ~ Hypergeometric(n_core = 255, K = w_ξ, n_draw = w_ξ)`) and `c` is the byte cancellation count over `GF(256)*` (`c ~ Binomial(s, 1/255)`).
   - **Exact Single-Pair Tail Probabilities** (`wt(ξ_i + ξ_j) ≤ 31` over the 255-symbol cyclic RS core):
     - Profile `wt(ξ_i) = 20, w_pol ≤ 11` (`E[s] ≈ 1.569`): `Pr[wt ≤ 31] = 2.38 × 10^-6 (≈ 2^-18.7)` (`≈ 2.31 × 10^-6` for `n = 256`).
     - Profile `wt(ξ_i) = 22, w_pol ≤ 9` (`E[s] ≈ 1.898`): `Pr[wt ≤ 31] = 2.30 × 10^-10 (≈ 2^-32.0)` (`≈ 2.19 × 10^-10 ≈ 2^-32.1` for `n = 256`).
     - **RASD Mode B Profile `wt(ξ_i) = 27, w_pol ≤ 4`** (`τ_sc = 0`, `E[s] ≈ 2.859`): `Pr[wt ≤ 31] = 4.89 × 10^-22 (≈ 2^-70.8)` (`≈ 4.53 × 10^-22 ≈ 2^-70.9` for `n = 256`).
     - Exact-match limit `wt(ξ_i) = 31, w_pol = 0`: `Pr[wt ≤ 31] = 3.15 × 10^-32 (≈ 2^-104.6)` (`≈ 2.85 × 10^-32 ≈ 2^-104.8` for `n = 256`).
   - **Fast-Path Bypass:** For clean policies or synchronized RASD Mode A (`ξ_i = 0`), a fast zero-syndrome check (`S = 0`) bypasses Berlekamp–Massey evaluation completely.

3. **Two-Tier Cryptographic Revocation &amp; Adaptive GGM/RASD Quarantine:**
   - **Stateless Cover-Free Tier-1 Baseline:** Uses a cover-free family of clean windows <i>W</i><sub><i>j</i></sub> (<i>M</i> = 48B, <i>w</i><sub>clean</sub> = 16B, Δ<sub>int</sub> ≤ 4B, <i>τ</i><sub>coh</sub> = 27B); perturbing <i>w</i><sub>pert</sub> = 12B pushes a stateless revoked user to `wt = 39 > J(128, 64) = 38 > ℵ = 31` while keeping active cohort members at `wt ≤ 31`.
   - **Adaptive Multi-Frame Denoising Barrier (Proposition 3.1):** Purely additive Tier-1 policy shifting (`p_i = p_0 + δ_rev`) paired with sparse noise `ξ_i` blocks naive full-vector patching (`wt = 47 > 38`), but an adaptive revoked node retaining pre-revocation transcripts isolates its static offset `e_pol,2` in **1 frame** (disjoint `ξ_i`) or **7 frames** via coordinate-wise mode denoising (uniform `ξ_i`), dropping its residual error weight to `wt = 31` / `wt = 29 ≤ ℵ` (decoded). A universal Jensen bound confirms this barrier across all code rates for <i>N</i> ≥ 4.
   - **Adaptive Tier-1 Fix — Zero-Header GGM Puncturable PRF (RASD):** Each user stores only <i>D</i> = ⌈log<sub>2</sub> <i>N</i>⌉ sibling seeds from a per-epoch binary GGM tree (**192 B** for <i>N</i> = 64; **320 B** for <i>N</i> = 1,024). Any active node U<sub><i>j</i></sub> (<i>j</i> ≠ <i>u</i>) derives the fresh quarantine key <i>K</i><sub><i>u</i></sub> in ≤ <i>D</i> PRG steps, whereas revoked U<sub><i>u</i></sub> has no path to <i>K</i><sub><i>u</i></sub>. Preserves the **0-byte revocation header**, <i>O</i>(1) frame size (24.1–48.0 KiB), and **1× pairing + 𝔾<sub><i>T</i></sub> LUT unpack per frame**:
     - **Mode A (Synchronized Slot / DVT, `ξ_i = 0`):** Per-slot pad `Δ_i = PRF(K_u, epoch || slot_i)` achieves **≤ 2<sup>−128</sup>** adaptive Post-Revocation Non-Resurrection, resolved blindly via `S = 0` in **1.80 ms/frame** (63 checks in Magma; tens of microseconds in C/Rust).
     - **Mode B (Asynchronous Fuzzy Attributes, `w_pol ≤ 4`, `w_ξ = 27`):** Static epoch pad `Δ_u = PRF(K_u, epoch)` eliminates the static revocation error tax (`τ_sc = 0`), raising blind noise to `w_ξ = 27` (**≈ 2<sup>−70.8</sup>/pair** against inter-frame addition), resolved blindly in **8.00 ms/frame** in Magma while blocking adaptive U<sub><i>u</i></sub> at `255/255` errors even after full denoising.
   - **Tier-2 (Inter-Epoch Hard Reset &amp; Multi-Compromise Escalation Trigger):** Scheduled epoch rotation—or immediate escalation upon a second simultaneous compromise (<i>r</i> ≥ 2)—rotates the cohort blocker (**w** → **w**′), blinding mask (**m** → **m**′), and GGM epoch root (<i>L</i><sub><i>ε</i></sub> → <i>L</i>′<sub><i>ε</i></sub>), permanently sealing the epoch boundary and resetting `ξ_i = 0`.

4. **Cyclotomic ElGamal Engine (BLS12-381):**
   - Block-wise additive ElGamal aggregation over BLS12-381 using carry-free Base-3 scalar embedding with ternary weights 3<sup>0</sup>, 3<sup>1</sup>, ..., 3<sup>7</sup> (<i>η</i> = 8, max scalar <i>Z</i> = 13120).
   - Implements split-key pairing projection cancelled via cost-free cyclotomic inversion using Frobenius conjugation (<i>A</i><sup>−1</sup> = <i>A</i><sup><i>p</i><sup>6</sup></sup>), followed by <i>O</i>(1) lookup-table (LUT) or Kangaroo short-interval discrete logarithm recovery.

5. **Two-Layer Collusion Resistance:**
   - **Base-3 Carry Avalanche &amp; Mask Preservation:** Homomorphic aggregation of odd (<i>T</i> = 3) or even (<i>T</i> = 2) coalitions in 𝔾<sub><i>T</i></sub> either triggers inter-digit ternary carries (3 = 10<sub>3</sub>, 4 = 11<sub>3</sub>) or leaves the global masks (**w**, **m**) uncancelled, causing a catastrophic `254–255 / 255`-symbol decoding failure.
   - **Combinatorial Error Amplification:** Same-attribute odd coalitions (<i>T</i> = 3) attempting direct algebraic combination in GF(256) encounter an enforced error weight of `43 > J(128, 64) = 38 > ℵ = 31`, strictly exceeding both the unique decoding radius and the punctured Guruswami–Sudan / Johnson list-decoding bound.

---

## 🛠️ Repository Structure

- `stealth-abbe-GT.m` — Standalone end-to-end Magma verification script (**Scenarios 1–9**) containing:
  - BLS12-381 𝔾<sub><i>T</i></sub> ⊂ 𝔽*<sub><i>p</i><sup>12</sup></sub> domain setup, Frobenius conjugation, simulated DKG/MPC split-key provisioning, and <i>O</i>(1) Short-Interval DLP lookup table (LUT) generator (13,121 entries).
  - Non-systematic RS [255, 192, 64]<sub>256</sub> (in 256B container) encoder, zero-syndrome fast check (`S = 0`), and guarded Berlekamp–Massey decoder.
  - Monolithic KEM encapsulation and verification functions (`κ̂ || κ̃ || B || σ || Σ`).
  - Stream-seeded PRG generator for policy-scoped ephemeral half-radius blind noise (`ξ_i`), validated across `50,000` random frame pairs (`Theoretical E[s] = 1.898`, `Empirical Mean Overlap = 1.904`, `Empirical Minimum wt = 35 > 31`, `Collisions = 0`).
  - Cover-free clean window geometry verifier and 9 operational &amp; adversarial scenarios:
    - **Scenarios 1–2:** Baseline authorized broadcast &amp; stateless Tier-1 intra-epoch revocation (`wt = 39 > 31` vs. `wt = 31 ≤ 31`).
    - **Scenarios 3A, 3B &amp; 4:** Algebraic odd coalition (`T = 3` in GF(256), `wt = 43 > 38`), homomorphic odd coalition (`T = 3` in 𝔾<sub><i>T</i></sub>, Base-3 carry avalanche `255 / 255`), and even coalition (`T = 2`, unmasked **w**, **m** `254 / 255`).
    - **Scenarios 5A–5B:** State-caching vulnerability reproduction on static Tier-1 (`ξ_i = 0`, `wt = 12 ≤ 31`) and naive full-vector patch mitigation via stream-seeded blind noise (`wt(ξ_i) = 22`, legitimate `U_1` decoded at `wt = 31 ≤ 31`, revoked `U_2` blocked at `wt = 39 > 38` direct and `wt = 47 > 38` naive patch).
    - **Scenarios 6–9:** Inter-frame linear addition defense (`c'_102 + c'_103`), full `κ_102` compromise resilience on target Frame 103, exact hypergeometric &amp; 50,000-pair Monte Carlo overlap verification, and `S = 0` zero-syndrome fast-path bypass.
- `stealth_abbe_rasd_tier1.m` — Companion Magma V2.30-1 verification &amp; latency benchmarking script (**Scenario 10**) containing:
  - **Part 1 (Proposition 3.1 Break):** Reproduces the adaptive multi-frame denoising break on purely additive Tier-1 under both disjoint `ξ_i` (1 frame → `wt = 31`, decoded) and full-codeword uniform `ξ_i` (7-frame coordinate-wise mode → exact 255/255B recovery, `wt = 29`, decoded).
  - **Part 2 (GGM/RASD Tier-1 Fix):** Builds a depth-6 binary GGM tree (`N = 64`, 192 B/user), runs `64 × 64 = 4,096` exhaustive key derivation/non-derivability assertions, validates **Mode A** (`ξ_i = 0`, `S = 0` blind scan) and **Mode B** (`w_pol = 4`, `w_ξ = 27`, `≈ 2^-70.8`/pair), and benchmarks worst-case 63-candidate zero-header blind scanning.
- `benchmark-GT-LUT-vs-Kangaroo.m` — Standalone 10,000-trial memory-computation benchmark comparing Direct Full LUT, Compressed 64-Bit Prefix LUT, and Distinguished Points (Kangaroo) DLP extraction in 𝔽*<sub><i>p</i><sup>12</sup></sub>.

---

## ⚙️ Getting Started &amp; Verification

To run the reference prototypes and verify all 10 security scenarios, open your Magma environment (or the [Magma Online Calculator](http://magma.maths.usyd.edu.au/calc/)) and execute:

```magma
load "stealth-abbe-GT.m";
load "stealth_abbe_rasd_tier1.m";
load "benchmark-GT-LUT-vs-Kangaroo.m";
```

## Empirical Verification &amp; Cryptanalytic Benchmark (`stealth-abbe-GT.m`)

The complete Stealth ABBE verification suite—including cyclotomic 𝔾<sub><i>T</i></sub> ⊂ 𝔽*<sub><i>p</i><sup>12</sup></sub> short-interval DLP extraction on BLS12-381, cover-free Tier-1 revocation windows, and 50,000-pair Monte Carlo validation of <b><i>ξ</i></b><sub><i>i</i></sub>—executes directly in the **Magma Online Calculator**.

### Console Output (`Magma V2.29`)

```text
=== STEALTH ABBE PROTOTYPE SETUP IN F_{p^12}^* (BLS12-381) ===
Building O(1) Short-Interval DLP LUT in F_{p^12}^* (Max Z = 13120, Entries = 13121)...
LUT in F_{p^12}^* constructed in 0.540 sec (Uncompressed footprint: 7.58 MB / 7.23 MiB).
Total Domain & Non-Systematic RS Setup completed in 0.730 sec.

--- VERIFYING TIER-1 CLEAN WINDOW GEOMETRY ---
  |W_1 cap W_2| = 4 (<= Delta_int = 4)
  |W_1 cap W_3| = 4 (<= Delta_int = 4)
  |W_1 cap W_4| = 4 (<= Delta_int = 4)
  |W_2 cap W_3| = 4 (<= Delta_int = 4)
  |W_2 cap W_4| = 4 (<= Delta_int = 4)
  |W_3 cap W_4| = 4 (<= Delta_int = 4)

Provisioning 4 Cohort Participants via simulated DKG/MPC...
Provisioning completed in 0.510 sec.

=== SCENARIO 1: BASELINE BROADCAST TO AUTHORIZED COHORT (MONOLITHIC KEM) ===
  [U_1 Authorized] RS Decode: true | wt(e_1) = 27 (<= aleph = 31) | KEM Digest & Schnorr Sig Valid: true | Key Match: true (0.180 sec)
  [U_2 Pre-Revoke] RS Decode: true | wt(e_2) = 27 | U_2 caches its own error vector e_U2 (wt = 27)

=== SCENARIO 2: TIER-1 INTRA-EPOCH REVOCATION (NAIVE U_2 WITHOUT CACHING) ===
  [U_2 REVOKED (Stateless)] RS Decode: false | Error Weight wt(e_2) = 39 (> aleph = 31) -> ACCESS BLOCKED!
  [U_1 LEGITIMATE]          RS Decode: true  | Error Weight wt(e_1) = 31 (<= aleph = 31) | Payload Match: true

=== SCENARIO 3A: ALGEBRAIC ODD COALITION (T = 3) OVER GF(256) ===
  Left 128B Error (w, m canceled): 0
  Semantic Attribute 79B Error:    0 (identical attributes!)
  Tier-1 Revocation 48B Error:     43 (> J(128,64) = 38 & aleph = 31)
  Algebraic Coalition RS Decode:   false -> COLLUSION DEFEATED BY TIER-1!

=== SCENARIO 3B: HOMOMORPHIC ODD COALITION (T = 3) IN G_T (BASE-3 CARRY OVERFLOW) ===
  Total 255B RS Core Error Weight (Base-3 Carry Avalanche in G_T): 255 / 255 | RS Decode: false

=== SCENARIO 4: EVEN COALITION (T = 2) MASK ANNIHILATION FAILURE ===
  Total 255B RS Core Error Weight (Unmasked w, m): 254 / 255 | RS Decode: false

==========================================================================
PART 8: DYNAMIC ENTROPY (xi_i) & MONOLITHIC KEM DEFENSE SUITE
==========================================================================

=== SCENARIO 5A: STATE-CACHING ATTACK ON STATIC TIER-1 (xi_i = 0) ===
  [Static Tier-1 State-Patch] Residual Error Weight wt(delta_rev) = 12 (<= aleph = 31) | RS Decode: true | Key Exposed: true

=== SCENARIO 5B: TIER-1 STATE-CACHING DEFEATED BY STREAM-SEEDED NOISE (wt(xi_i) = 22) ===
  [Frame 101 Pre-Revoke] U_2 Blind RS Decode: true | wt(e_pol + xi_101) = 30 (<= 31) | U_2 caches E_101
  [Frame 102 U_1 Legitimate] Blind RS Decode: true | wt(e_pol + xi_102) = 31 (<= 31) | KEM Valid: true
  [Frame 102 U_2 Direct]     Blind RS Decode: false | wt(e_rev + xi_102) = 39 (> 38 & 31) -> BLOCKED!
  [Frame 102 U_2 Patched]    Blind RS Decode: false | wt(delta_rev + xi_102 - xi_101) = 47 (> 38 & 31) -> CACHE PATCH DEFEATED!

=== SCENARIO 6: INTER-FRAME LINEAR ADDITION ATTACK (c'_102 + c'_103) ===
  Support Overlap |supp(xi_102) cap supp(xi_103)| = 4
  Combined Ephemeral Noise Weight wt(xi_102 + xi_103) = 40 (> aleph = 31)
  RS Decode on Inter-Frame Sum (c'_102 + c'_103): false -> INTER-FRAME ADDITION BLOCKED!

=== SCENARIO 7: RESILIENCE UNDER FULL kappa_102 COMPROMISE (WITH LOGGED sigma_102, Sigma_102) ===
  Residual Error on Target Frame 103: wt(xi_103 - xi_102) = 40 (> aleph = 31)
  Target Frame 103 RS Decode after Full kappa_102 Leak: false -> TARGET FRAME PROTECTED!

=== SCENARIO 8: ANALYTICAL & MONTE CARLO SUPPORT OVERLAP BOUND ===
  [Profile wt(xi)=20, w_pol<=11] Exact Pr[s >= 9]  = 1.635924364E-6 | Total Pr[wt <= 31] = 2.382234622E-6 (~ 2^-18.8)
  [Profile wt(xi)=22, w_pol<=9]  Exact Pr[s >= 13] = 7.912538399E-11 | Total Pr[wt <= 31] = 2.298592658E-10 (~ 2^-32.0)
  Theoretical E[s] = 1.898 | Empirical Mean Overlap (50000 pairs) = 1.904
  Empirical Minimum wt(xi_i + xi_j) across 50000 pairs: 35 (Threshold aleph = 31) | Collisions: 0

=== SCENARIO 9: POLICY-SCOPED SELECTIVE ACTIVATION (S = 0 FAST PATH) & TIER-2 RESET ===
  [Clean Policy / Post-Tier-2 Reset] Synthetic Noise wt(xi_i) = 0 | Zero-Syndrome Fast Check (S = 0): true
  [Clean Policy / Post-Tier-2 Reset] Berlekamp-Massey Bypassed | wt = 0 | Payload Match: true
```

### Verification Summary Table (Scenarios 1–9)

| Scenario | Operational / Adversarial Test Case | Observed Weight `wt(e)` | Bound (`ℵ = 31`, `J = 38`) | RS Decode | Security Verdict |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Sc. 1** | Baseline Authorized Broadcast (Monolithic KEM) | `27` (U<sub>1</sub>, U<sub>2</sub>) | `<= 31` | `true` | ✅ Validated (`0.180 s`) |
| **Sc. 2** | Stateless Tier-1 Intra-Epoch Revocation (`w_pert = 12`) | `39` (U<sub>2</sub>) / `31` (U<sub>1</sub>) | `> 38` / `<= 31` | `false` / `true` | 🛡️ U<sub>2</sub> Blocked, U<sub>1</sub> Decodes |
| **Sc. 3A** | Algebraic Odd Coalition (`T = 3`, Identical Semantic Attrs) | `43` | `> 38` | `false` | 🛡️ Cover-Free Amplification |
| **Sc. 3B** | Homomorphic Odd Coalition (`T = 3`, 4 Operands in `G_T`) | `255 / 255` | `> 38` | `false` | 🛡️ Base-3 Carry Avalanche |
| **Sc. 4** | Homomorphic Even Coalition (`T = 2`, Mask Self-Annihilation) | `254 / 255` | `> 38` | `false` | 🛡️ Masks `(w, m)` Intact |
| **Sc. 5A** | State-Caching Patch on Static Tier-1 (`xi_i = 0` Baseline) | `12` | `<= 31` | `true` | ⚠️ Vulnerable without `xi_i` |
| **Sc. 5B** | Naive Full-Vector Cache Patch with Stream-Seeded `xi_i` (`w_xi = 22`) | `31` (U<sub>1</sub>) / `39` (Dir) / `47` (Patch) | `<= 31` / `> 38` | `true` / `false` | 🛡️ Naive Patch Defeated (see Sc. 10) |
| **Sc. 6** | Inter-Frame Linear Addition (`c'_102 + c'_103`) | `40` (`overlap = 4`) | `> 31` | `false` | 🛡️ Frame Sum Blocked |
| **Sc. 7** | Target Frame 103 under Full `kappa_102` Compromise | `40` | `> 31` | `false` | 🛡️ Forward/Post Isolation |
| **Sc. 8** | Analytical Bound &amp; `50,000`-Pair Monte Carlo (`w_xi = 22`) | `min = 35` (`E[s] = 1.904`) | `> 31` | `0 collisions` | ✅ `Pr ≈ 2.30e-10 (~2^-32.0)` |
| **Sc. 9** | Policy-Scoped Fast Path (`S = 0`) &amp; Post-Tier-2 Reset | `0` | `0` | `true` (Bypass) | ⚡ BM Decoder Bypassed |

---

## Empirical Verification: Adaptive Denoising Break &amp; GGM/RASD Tier-1 Fix (`stealth-abbe-rasd-tier1.m`)

Executed over non-systematic <i>C</i><sub>RS</sub>[255, 192, 64]<sub>256</sub> (ℵ = 31, <i>J</i>(128, 64) = 38) for a 64-node cohort (<i>N</i> = 64, tree depth <i>D</i> = 6, 192 B/user co-path storage; total runtime **3.960 s** in **Magma V2.30-1**):

### Console Output (`Magma V2.30-1`)

```text
========================================================================
  SETUP COMPLETE: Non-systematic RS[255, 192, 64] over GF(256) (0.120s)
========================================================================

[PART 1] Adaptive Multi-Frame Denoising Break on Old Additive Tier-1
------------------------------------------------------------------------
  (1A) Disjoint xi (left half, 1 historical frame):
       Active U1 wt = 31 (<=31)           -> Decoded: true
       Revoked U2 direct wt = 39 (>38)    -> Blocked: true
       Revoked U2 naive patch wt = 49     -> Blocked: true
       Revoked U2 ADAPTIVE strip wt = 31  -> BROKEN (Decoded=true)!
  (1B) Full-codeword xi (7 historical frames, coordinate-wise mode):
       Exact recovery of pure e_pol_2     -> true (diff wt = 0)
       Revoked U2 ADAPTIVE mode wt = 29   -> BROKEN (Decoded=true)!

[PART 2] GGM Puncturable PRF (RASD) Tier-1 Fix (N = 64, D = 6)
------------------------------------------------------------------------
  [2.1] Exhaustive 64x64 = 4096 GGM/RASD key checks PASSED!
        Tree build + 64 user kits: 0.020s | User storage: 6 seeds (192 B)

  [2.2] Mode A (Synchronized Ethereum/DVT Slot, xi = 0, 0-byte header):
        Active U_5 blind scan found u_rev=17 via S=0 -> Exact payload: true
        Revoked U_17 direct wt = 254/255              -> Blocked: true
        Revoked U_17 inter-frame (110+111) wt = 255   -> Blocked: true
        Revoked U_17 key derivation attempt          -> Blocked: true

  [2.3] Mode B (Asynchronous Fuzzy Attr w_pol=4, w_xi=27, Pr~2^-70.8):
        Active U_5 blind scan + BM (wt=31<=31)       -> Decoded u_rev=17!
        Revoked U_17 AFTER full denoising wt=255/255  -> Blocked: true
        Revoked U_17 inter-frame (B1+B2) wt=50 (>38) -> Blocked: true

  [2.4] Worst-Case 63-Candidate Stealth Blind Scan Latency (Magma):
        Mode A (XOR + Syndrome S=0, 63 checks):  1.800 ms / frame
        Mode B (XOR + Full BM Decode, 63 tries): 8.000 ms / frame
        (Note: Pairing + GT-LUT unpack still executes strictly 1x/frame.)
========================================================================
  ALL ASSERTIONS PASSED (Total runtime: 3.960 s)
========================================================================
```

### Verification Summary Table (Scenario 10)

| Sub-Test | Regime / Adversarial Test Case | Observed Weight `wt(e)` | Active / Revoked Result | Security Verdict / Latency |
| :--- | :--- | :---: | :---: | :--- |
| **Sc. 10 (1A)** | Old Additive Tier-1 — Disjoint `xi_i` (1 hist. frame strip) | `31` (Adaptive U<sub>2</sub>) | Decoded (`<= 31`) | ❌ Broken (Prop. 3.1) |
| **Sc. 10 (1B)** | Old Additive Tier-1 — Uniform `xi_i` (7-frame mode denoise) | `29` (exact 255/255B) | Decoded (`<= 31`) | ❌ Broken (Prop. 3.1) |
| **Sc. 10 (2.1)** | GGM/RASD Tree (`N = 64`, `D = 6`, `192 B/user`) | `4,096 / 4,096` checks | `0.020 s` setup | ✅ Exact Co-Path Isolation |
| **Sc. 10 (2.2)** | **GGM/RASD Mode A** (Sync. Slot, `xi_i = 0`, 0B header) | `0` (U<sub>5</sub>) / `254–255` (U<sub>17</sub>) | U<sub>5</sub> via `S = 0` / U<sub>17</sub> Blocked | 🛡️ `<= 2^-128` · **1.800 ms/frame** |
| **Sc. 10 (2.3)** | **GGM/RASD Mode B** (Async. Fuzzy `w_pol = 4`, `w_xi = 27`) | `31` (U<sub>5</sub>) / `255` (Denoised) / `50` (Sum) | U<sub>5</sub> Decodes / U<sub>17</sub> Blocked | 🛡️ `~2^-70.8`/pair · **8.000 ms/frame** |

---

## Empirical Verification &amp; Cryptanalytic Benchmark (`benchmark-GT-LUT-vs-Kangaroo.m`)

- Memory-computation trade-off benchmarking script (10,000 trials) evaluating:
  - Variant 1: Direct uncompressed <i>O</i>(1) LUT (13,121 entries, 578 B/entry, 7.58 MB / 7.23 MiB).
  - Variant 2: Compressed 64-bit prefix <i>O</i>(1) LUT (13,121 entries, 10 B/entry, 131.2 KB / 128.1 KiB, 57.8× smaller memory footprint, L1/L2 cache-resident).
  - Variant 3: Distinguished Points / Kangaroo search (242 entries, 578 B/entry, 139.9 KB / 136.6 KiB, 54.2× smaller memory footprint).
  - Head-to-head online extraction timing across a full 256-block RS frame.

### Console Output (`Magma V2.29`)

```text
=== INITIALIZING BLS12-381 TARGET GROUP G_T subset F_{p^12}^* ===
Group G_T initialized in 0.190 sec (Max scalar Z = 13120).

=== VARIANT 1: DIRECT UNCOMPRESSED O(1) LUT IN F_{p^12}^* ===
  Precomputation Time:   0.540 sec
  Stored Table Entries:  13121 entries (578 B/entry: 576B F_{p^12} + 2B index)
  Memory Footprint:      7.58 MB (7.23 MiB)

=== VARIANT 2: COMPRESSED 64-BIT PREFIX O(1) LUT (L1/L2 CACHE-RESIDENT) ===
  Precomputation Time:   0.580 sec
  Stored Table Entries:  13121 entries (10 B/entry: 8B prefix + 2B index)
  64-Bit Collision-Free: true (Unique prefixes: 13121 / 13121)
  Memory Footprint:      131.2 KB (128.1 KiB)

=== VARIANT 3: DISTINGUISHED POINTS (KANGAROO) IN F_{p^12}^* ===
  Precomputation Time:   0.580 sec
  Stored DP Entries:     242 entries (Theoretical 2*sqrt(13120) ~ 229)
  Memory Footprint:      139.9 KB (136.6 KiB)

=== GENERATING 256 RANDOM TEST TARGETS g_T^(z_t) IN [0, 13120] ===

========================================================================================================
          SUMMARY BENCHMARK: DLP IN F_{p^12}^* (eta = 8, Z in [0, 13120], 256 Blocks = 1 Frame)
========================================================================================================
Metric                           | Direct Full LUT      | 64-Bit Prefix LUT    | Kangaroo (DP Variant)
--------------------------------------------------------------------------------------------------------
Stored Table Entries             | 13121                | 13121                | 242
Entry Size (Bytes)               | 578 B (Full F_p^12)  | 10 B (8B Key+2B Idx) | 578 B (Full F_p^12)
Memory Footprint (Decimal SI)    | 7.58 MB              | 131.2 KB             | 139.9 KB
Memory Footprint (Binary IEC)    | 7.23 MiB             | 128.1 KiB            | 136.6 KiB
Memory Reduction vs. Full LUT    | 1.0x (Baseline)      | 57.8x smaller        | 54.2x smaller
Offline Precomputation Time      | 0.540 sec            | 0.580 sec            | 0.580 sec
Avg F_{p^12} Muls / Block        | 0 (O(1) Hash Lookup) | 0 (O(1) Prefix Hash) | 112.5 muls
Online Time per Block (ms)       | 0.0010 ms            | 0.0044 ms            | 5.039 ms
Online Time per 256B Frame (sec) | 0.0003 sec           | 0.0011 sec           | 1.290 sec
Exact Recovery (256/256 blocks)  | true                 | true                 | true
========================================================================================================
```

### 📚 Academic Citation

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.23677112.svg)](https://doi.org/10.5281/zenodo.23677112)

If you utilize these scripts in your research, please cite the associated archive and preprint:

```bibtex
@misc{chmora2026stealthabbe,
  author       = {Andrey L. Chmora},
  title        = {Stealth ABBE: Carry-Free Homomorphic Packing, Key Aggregation and Blind Reed–Solomon Decoding},
  month        = {Dec},
  year         = {2026},
  publisher    = {Zenodo},
  doi          = {10.5281/zenodo.23677112},
  url          = {https://doi.org/10.5281/zenodo.23677112}
}
```
