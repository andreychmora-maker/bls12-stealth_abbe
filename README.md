# Stealth ABBE: Attribute-Based Broadcast Encryption (Magma Verification Prototype)

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.23824328.svg)](https://doi.org/10.5281/zenodo.23824328)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

[![Magma Compatible](https://img.shields.io/badge/Language-Magma%20V2.29--10%20%7C%20V2.30--1-blue.svg)](http://magma.maths.usyd.edu.au/calc/)
[![Code Rate](https://img.shields.io/badge/Code%20Rate-R%3D0.75-green.svg)]()

**Stealth ABBE** is a formally analyzed Attribute-Based Broadcast Encryption framework combining additively homomorphic (exponential) ElGamal encryption with non-systematic Reed&ndash;Solomon error-correcting codes, monolithic KEM encapsulation, policy-scoped ephemeral half-radius blind noise, a zero-header **GGM Puncturable PRF (Root-Anchored Subset Difference, RASD)** adaptive Tier-1 quarantine mechanism, and Tier-2 hard epoch rotation.

This repository contains the full algebraic verification prototype and benchmarking suite implemented for the **Magma Computational Algebra System**. The core verification script (`stealth-abbe-GT.m`) executes over the cyclotomic target subgroup <b>G</b><sub><i>T</i></sub> &sub; <b>F</b><sup>*</sup><sub><i>p</i><sup>12</sup></sub> of the **BLS12-381** pairing-friendly elliptic curve, featuring cost-free Frobenius conjugation, carry-free Base-3 homomorphic packing, non-systematic MDS coding, and legacy additive Tier-1 / stream-seeded ablations (**Scenarios 1&ndash;9**). The companion script `stealth-abbe-rasd-tier1.m` (**Scenario 10**) empirically confirms the adaptive multi-frame denoising barrier on purely additive Tier-1 shifting (Proposition 3.1) and verifies the **GGM/RASD Tier-1 quarantine architecture** across both synchronized (Mode A) and asynchronous fuzzy-attribute (Mode B) regimes, replacing the redundant cover-free revocation sub-block. Additionally, `benchmark-GT-LUT-vs-Kangaroo.m` provides an empirical comparison of memory-computation trade-offs for short-interval discrete logarithm extraction.

### Benchmark: Short-Interval DLP Extraction in <b>G</b><sub><i>T</i></sub> &sub; <b>F</b><sup>*</sup><sub><i>p</i><sup>12</sup></sub>

Evaluated on BLS12-381 for &eta; = 8 (<i>Z</i> &isin; [0, 13,120], <i>N</i><sub>blk</sub> = 256 blocks per <i>C</i><sub>RS</sub>[256, 192, 65]<sub>256</sub> broadcast frame, averaged over 10,000 trials):

| Metric | Variant 1: Direct Full LUT | Variant 2: 64-Bit Prefix LUT (L1/L2 Cache) | Variant 3: Kangaroo (Distinguished Points) |
| :--- | :---: | :---: | :---: |
| **Stored Table Entries** | 13,121 | 13,121 (Collision-free) | 242 (<i>D</i><sub>mod</sub> = 57) |
| **Entry Size** | 578 B (576 B <b>F</b><sub><i>p</i><sup>12</sup></sub> + 2 B Index) | **10 B** (8 B Key + 2 B Index) | 578 B (576 B <b>F</b><sub><i>p</i><sup>12</sup></sub> + 2 B Index) |
| **Memory Footprint (SI / IEC)** | 7.58 MB (7.23 MiB) | **131.2 KB (128.1 KiB)** | 139.9 KB (136.6 KiB) |
| **Memory Reduction Factor** | 1.0&times; (Baseline) | **57.8&times; smaller** | 54.2&times; smaller |
| **Offline Precomputation Time** | 0.540 s | 0.580 s | 0.580 s |
| **Avg. <b>F</b><sub><i>p</i><sup>12</sup></sub> Muls / Block** | 0 (<i>O</i>(1) Hash Lookup) | **0 (<i>O</i>(1) Prefix Hash)** | 112.5 muls |
| **Online Time per Block** | 0.0010 ms | **0.0044 ms** | 5.039 ms |
| **Online Time per 256 B Frame** | 0.0003 s | **0.0011 s** | 1.290 s |
| **Exact Frame Recovery** | `true` (256/256) | `true` (256/256) | `true` (256/256) |

---

## 🚀 Key Architectural Features

### 1. **Non-Systematic Reed&ndash;Solomon Puncturing Defense (Rate <i>R</i> = 0.75) &amp; Monolithic KEM:**
- Employs a non-systematic [255, 192, 64]<sub>256</sub> cyclic Reed&ndash;Solomon core embedded in a 256-byte container (<i>C</i><sub>RS</sub>[256, 192, 65]<sub>256</sub>) over <b>F</b><sub>256</sub> with a Berlekamp&ndash;Massey unique decoding radius of &alefsym; = 31 symbol errors.
- Converts the systematic generator matrix <b>G</b><sub>std</sub> into a dense non-systematic generator <b>G</b><sub>ns</sub> = <b>Q</b><b>G</b><sub>std</sub> via a dense invertible scrambling matrix <b>Q</b> &isin; GL<sub>192</sub>(<b>F</b><sub>256</sub>) (denoted `S_mat` in `stealth-abbe-GT.m`) to enforce a 64-byte MDS puncturing margin (&delta; = 64 bytes), neutralizing direct linear matrix inversion attacks.
- Encapsulates the 256-bit session key (&kappa;&#770;<sub><i>i</i></sub>, 32 B), SHA-256 integrity digest (&kappa;&#771;<sub><i>i</i></sub>, 32 B), Broadcast Roster (<i>B</i>, 64 B), session salt (&sigma;<sub><i>i</i></sub>, 16 B), and compact Schnorr signature (&Sigma;<sub><i>i</i></sub>, 48 B) into a single 192-byte monolithic payload (&kappa;<sub><i>i</i></sub>) with **0-byte** external header overhead.

### 2. **Policy-Scoped Ephemeral Half-Radius Blind Noise (<b>&xi;</b><sub><i>i</i></sub>) &amp; Support Overlap Bounds:**
- **Support Intersection &amp; Byte Cancellations:** To neutralize inter-frame linear ciphertext addition (<b>c</b>&prime;<sub><i>i</i></sub> + <b>c</b>&prime;<sub><i>j</i></sub>) in asynchronous Mode B, the broadcaster injects stream-seeded ephemeral blind noise of weight <i>w</i><sub>&xi;</sub>. Under inter-frame addition, the combined error weight is wt(<b>&xi;</b><sub><i>i</i></sub> + <b>&xi;</b><sub><i>j</i></sub>) = 2&middot;<i>w</i><sub>&xi;</sub> &minus; <i>s</i> &minus; <i>c</i>, where <i>s</i> is the support intersection size (<i>s</i> ~ Hypergeometric(<i>n</i><sub>rs</sub> = 255, <i>K</i> = <i>w</i><sub>&xi;</sub>, <i>n</i><sub>draw</sub> = <i>w</i><sub>&xi;</sub>)) and <i>c</i> is the byte cancellation count over <b>F</b><sub>256</sub><sup>*</sup> (<i>c</i> ~ Binomial(<i>s</i>, 1/255)).
- **Exact Single-Pair Tail Probabilities** (wt(<b>&xi;</b><sub><i>i</i></sub> + <b>&xi;</b><sub><i>j</i></sub>) &le; 31 over the 255-symbol cyclic RS core):
  - **RASD Mode B Baseline** wt(<b>&xi;</b><sub><i>i</i></sub>) = 27, <i>w</i><sub>pol</sub> &le; 4 (E[<i>s</i>] &approx; 2.859): Pr[wt &le; 31] = **4.89 &times; 10<sup>&minus;22</sup> (&approx; 2<sup>&minus;70.79</sup>)** (&approx; 4.53 &times; 10<sup>&minus;22</sup> &approx; 2<sup>&minus;70.9</sup> for <i>n</i> = 256).
  - **Exact-Match Mode B Limit** wt(<b>&xi;</b><sub><i>i</i></sub>) = 31, <i>w</i><sub>pol</sub> = 0: Pr[wt &le; 31] = **3.15 &times; 10<sup>&minus;32</sup> (&approx; 2<sup>&minus;104.65</sup>)** (&approx; 2.85 &times; 10<sup>&minus;32</sup> &approx; 2<sup>&minus;104.8</sup> for <i>n</i> = 256); remains &approx; 1.46 &times; 10<sup>&minus;26</sup> (&approx; 2<sup>&minus;85.82</sup>) even at the full-code Johnson radius <i>J</i>(255, 192) = 34.
  - Optional wide fuzzy-attribute profiles: wt(<b>&xi;</b><sub><i>i</i></sub>) = 22, <i>w</i><sub>pol</sub> &le; 9 (E[<i>s</i>] &approx; 1.898): Pr[wt &le; 31] = 2.30 &times; 10<sup>&minus;10</sup> (&approx; 2<sup>&minus;32.0</sup>); wt(<b>&xi;</b><sub><i>i</i></sub>) = 20, <i>w</i><sub>pol</sub> &le; 11 (E[<i>s</i>] &approx; 1.569): Pr[wt &le; 31] = 2.38 &times; 10<sup>&minus;6</sup> (&approx; 2<sup>&minus;18.7</sup>).
- **Fast-Path Bypass:** For clean policies or synchronized RASD Mode A (<b>&xi;</b><sub><i>i</i></sub> = <b>0</b>), a fast zero-syndrome check (<b>S</b> = <b>0</b>) bypasses Berlekamp&ndash;Massey evaluation completely.

### 3. **Two-Tier Cryptographic Revocation &amp; Adaptive GGM/RASD Quarantine:**
- **Impossibility of Purely Additive Tier-1 Shifting (Proposition 3.1):** Purely additive policy shifting (<b>p</b><sub>&tau;</sub> = <b>p</b><sub>0</sub> + <b>&delta;</b><sub><i>i</i></sub>)&mdash;including cover-free subset assignments&mdash;fails against an adaptive revoked node retaining pre-revocation transcripts: the adversary isolates its static offset <b>e</b><sub>pol,<i>i</i></sub> in **1 frame** (disjoint <b>&xi;</b><sub>&tau;</sub>) or **7 frames** via coordinate-wise mode denoising (uniform <b>&xi;</b><sub>&tau;</sub>), dropping its residual error weight to **wt = 31** / **wt = 29 &le; &alefsym;** (decoded). A universal Jensen&ndash;AM&ndash;GM bound confirms this barrier across all code rates for <i>N</i> &ge; 4, rendering static cover-free revocation sub-blocks both insufficient and redundant.
- **Tier-1 Quarantine &mdash; Zero-Header GGM Puncturable PRF (RASD, <i>r</i><sub>cum</sub> &le; 1):** Each user stores only <i>D</i> = &lceil;log<sub>2</sub> <i>N</i>&rceil; sibling seeds from a per-epoch binary GGM tree (**192 B** for <i>N</i> = 64; **320 B** for <i>N</i> = 1,024). Any active node U<sub><i>j</i></sub> (<i>j</i> &ne; <i>u</i>) derives the quarantine key <i>K</i><sub><i>u</i></sub> in &le; <i>D</i> PRG steps, whereas revoked U<sub><i>u</i></sub> has no path to <i>K</i><sub><i>u</i></sub>. Preserves the **0-byte visible revocation header**, <i>O</i>(1) frame size (24.1&ndash;48.0 KiB), and **1&times; pairing + <b>G</b><sub><i>T</i></sub> LUT unpack per frame**:
  - **Mode A (Synchronized Slot / DVT, <b>&xi;</b><sub><i>i</i></sub> = <b>0</b>):** Per-slot pad <b>&Delta;</b><sub><i>u</i>,<i>i</i></sub> = PRF(<i>K</i><sub><i>u</i></sub>, epoch || slot<sub><i>i</i></sub> || attempt<sub><i>i</i></sub>) achieves whole-window PRG/PRF confidentiality (**&le; 2<sup>&minus;128</sup>** under standard symmetric primitives), resolved blindly via <b>S</b> = <b>0</b> in **1.600 ms/frame** (63 checks in Magma; tens of microseconds in C/Rust).
  - **Mode B (Asynchronous Fuzzy Attributes, <i>w</i><sub>pol</sub> &le; 4, <i>w</i><sub>&xi;</sub> = 27 over <i>n</i> = 255):** Static epoch pad <b>&Delta;</b><sub><i>u</i></sub> = PRF(<i>K</i><sub><i>u</i></sub>, epoch) requires no static revocation sub-block, freeing the error budget for <i>w</i><sub>&xi;</sub> = 27 sampled over all <i>n</i> = 255 codeword coordinates (**&approx; 2<sup>&minus;70.79</sup>/pair** against inter-frame addition; up to <i>w</i><sub>&xi;</sub> = 31 at <i>w</i><sub>pol</sub> = 0), resolved blindly in **8.000 ms/frame** in Magma while blocking adaptive U<sub><i>u</i></sub> at **255/255** errors even after full denoising.
- **Tier-2 (Inter-Epoch Hard Reset &amp; Multi-Compromise Escalation Trigger):** Scheduled epoch rotation&mdash;or deterministic escalation upon cumulative exposure (<i>r</i><sub>cum</sub> &ge; 2) or reaching the certified Mode B frame budget <i>Q</i><sub>max</sub>&mdash;rotates the cohort blocker (<b>w</b> &rarr; <b>w</b>&prime;), blinding mask (<b>m</b> &rarr; <b>m</b>&prime;), and GGM epoch root (<i>L</i><sub>&epsilon;</sub> &rarr; <i>L</i>&prime;<sub>&epsilon;</sub>), permanently sealing the epoch boundary (&approx; 128 left-half errors) and resetting <b>&xi;</b><sub><i>i</i></sub> = <b>0</b>.

### 4. **Cyclotomic ElGamal Engine (BLS12-381):**
- Block-wise additive ElGamal aggregation over BLS12-381 using carry-free Base-3 scalar embedding with ternary weights 3<sup>0</sup>, 3<sup>1</sup>, &hellip;, 3<sup>7</sup> (&eta; = 8, max scalar <i>Z</i> = 13,120).
- Implements split-key pairing projection cancelled via cost-free cyclotomic inversion using Frobenius conjugation (<i>A</i><sup>&minus;1</sup> = <i>A</i><sup><i>p</i><sup>6</sup></sup>), followed by <i>O</i>(1) lookup-table (LUT) or Kangaroo short-interval discrete logarithm recovery.

### 5. **Two-Layer Collusion Resistance:**
- **Base-3 Carry Avalanche &amp; Mask Preservation:** Homomorphic aggregation of odd (<i>T</i> = 3) or even (<i>T</i> = 2) coalitions in <b>G</b><sub><i>T</i></sub> either triggers inter-digit ternary carries (3 = 10<sub>3</sub>, 4 = 11<sub>3</sub>) or leaves the global masks (<b>w</b>, <b>m</b>) uncancelled, causing a catastrophic 254&ndash;255 / 255-symbol decoding failure.
- **Separate-Pair Unpacking &amp; Tier-2 Sealing:** Coalitions unpacking disjoint ciphertext pairs into <b>F</b><sub>256</sub><sup><i>n</i></sup> remain blocked by cohort-blocker mismatches (<b>w</b><sub>target</sub> + <b>w</b><sub>other</sub>), preserved attribute discrepancies on unauthorized profiles, and mandatory Tier-2 blocker rotation (<b>w</b> &rarr; <b>w</b>&prime;, expected discrepancy &approx; 127.5 &gt; <i>J</i>(128, 64) = 38) whenever cumulative compromise reaches <i>r</i><sub>cum</sub> &ge; 2.

---

## 🛠️ Repository Structure

- `stealth-abbe-GT.m` &mdash; Standalone end-to-end Magma verification script (**Scenarios 1&ndash;9**) containing:
  - BLS12-381 <b>G</b><sub><i>T</i></sub> &sub; <b>F</b><sup>*</sup><sub><i>p</i><sup>12</sup></sub> domain setup, Frobenius conjugation, simulated DKG/MPC split-key provisioning, and <i>O</i>(1) Short-Interval DLP lookup table (LUT) generator (13,121 entries).
  - Non-systematic RS [255, 192, 64]<sub>256</sub> (in 256 B container) encoder, zero-syndrome fast check (<b>S</b> = <b>0</b>), and guarded Berlekamp&ndash;Massey decoder.
  - Monolithic KEM encapsulation and verification functions (&kappa;&#770; || &kappa;&#771; || <i>B</i> || &sigma; || &Sigma;).
  - Stream-seeded PRG generator for policy-scoped ephemeral half-radius blind noise (<b>&xi;</b><sub><i>i</i></sub>), validated across 50,000 random frame pairs (Theoretical E[<i>s</i>] = 1.898, Empirical Mean Overlap = 1.904, Empirical Minimum wt = 35 &gt; 31, Collisions = 0).
  - 9 operational &amp; adversarial scenarios (including legacy additive/cover-free Tier-1 ablations superseded by Scenario 10):
    - **Scenarios 1&ndash;2:** Baseline authorized broadcast &amp; stateless Tier-1 intra-epoch revocation (wt = 39 &gt; 31 vs. wt = 31 &le; 31).
    - **Scenarios 3A, 3B &amp; 4:** Algebraic odd coalition (<i>T</i> = 3 in <b>F</b><sub>256</sub>, wt = 43 &gt; 38), homomorphic odd coalition (<i>T</i> = 3 in <b>G</b><sub><i>T</i></sub>, Base-3 carry avalanche 255 / 255), and even coalition (<i>T</i> = 2, unmasked <b>w</b>, <b>m</b>: 254 / 255).
    - **Scenarios 5A&ndash;5B:** State-caching vulnerability reproduction on static Tier-1 (<b>&xi;</b><sub><i>i</i></sub> = <b>0</b>, wt = 12 &le; 31) and naive full-vector patch mitigation via stream-seeded blind noise (wt(<b>&xi;</b><sub><i>i</i></sub>) = 22: legitimate U<sub>1</sub> decoded at wt = 31 &le; 31; revoked U<sub>2</sub> blocked at wt = 39 &gt; 38 direct and wt = 47 &gt; 38 naive patch).
    - **Scenarios 6&ndash;9:** Inter-frame linear addition defense (<b>c</b>&prime;<sub>102</sub> + <b>c</b>&prime;<sub>103</sub>), full &kappa;<sub>102</sub> compromise resilience on target Frame 103, exact hypergeometric &amp; 50,000-pair Monte Carlo overlap verification, and <b>S</b> = <b>0</b> zero-syndrome fast-path bypass.
- `stealth-abbe-rasd-tier1.m` &mdash; Companion Magma V2.29-6 / V2.30-1 verification &amp; latency benchmarking script (**Scenario 10**, updated in `v2.0.2`) containing:
  - Strict bounded-distance RS decoding (`DecodeBounded`) verifying `IsZeroSyndrome(cw)` and `Weight(vec + cw) le aleph` for deterministic rejection of out-of-radius vectors across Magma V2.29-6 and V2.30-1.
  - **Part 1 (Proposition 3.1 Break):** Reproduces the adaptive multi-frame denoising break on purely additive Tier-1 under both disjoint <b>&xi;</b><sub><i>i</i></sub> (1 frame &rarr; wt = 31, decoded) and full-codeword uniform <b>&xi;</b><sub><i>i</i></sub> (7-frame coordinate-wise mode &rarr; exact 255/255 B recovery, wt = 29, decoded).
  - **Part 2 (GGM/RASD Tier-1 Fix):** Builds a depth-6 binary GGM tree (<i>N</i> = 64, 192 B/user), runs 64 &times; 64 = 4,096 exhaustive key derivation/non-derivability assertions, validates **Mode A** (<b>&xi;</b><sub><i>i</i></sub> = <b>0</b>, <b>S</b> = <b>0</b> blind scan) and **Mode B** (<i>w</i><sub>pol</sub> = 4, <i>w</i><sub>&xi;</sub> = 27 sampled over all <i>n</i> = 255 coordinates, &approx; 2<sup>&minus;70.79</sup>/pair), and benchmarks worst-case 63-candidate zero-header blind scanning using dedicated slot-domain (`MasksA`) and epoch-domain (`MasksB`) masks with `assert hits eq 1;` enforced in both loops.
- `benchmark-GT-LUT-vs-Kangaroo.m` &mdash; Standalone 10,000-trial memory-computation benchmark comparing Direct Full LUT, Compressed 64-Bit Prefix LUT, and Distinguished Points (Kangaroo) DLP extraction in <b>F</b><sup>*</sup><sub><i>p</i><sup>12</sup></sub>.

---

## ⚙️ Getting Started &amp; Verification

To run the reference prototypes and verify all 10 security scenarios, open your Magma environment (or the [Magma Online Calculator](http://magma.maths.usyd.edu.au/calc/)) and execute:

```magma
load "stealth-abbe-GT.m";
load "stealth-abbe-rasd-tier1.m";
load "benchmark-GT-LUT-vs-Kangaroo.m";
```

## Empirical Verification &amp; Cryptanalytic Benchmark (`stealth-abbe-GT.m`)

The complete Stealth ABBE verification suite&mdash;including cyclotomic <b>G</b><sub><i>T</i></sub> &sub; <b>F</b><sup>*</sup><sub><i>p</i><sup>12</sup></sub> short-interval DLP extraction on BLS12-381, legacy additive Tier-1 ablations, and 50,000-pair Monte Carlo validation of <b>&xi;</b><sub><i>i</i></sub>&mdash;executes directly in the **Magma Online Calculator**.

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

### Verification Summary Table (Scenarios 1&ndash;9)

| Scenario | Operational / Adversarial Test Case | Observed Weight wt(<b>e</b>) | Bound (&alefsym; = 31, <i>J</i> = 38) | RS Decode | Security Verdict |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Sc. 1** | Baseline Authorized Broadcast (Monolithic KEM) | 27 (U<sub>1</sub>, U<sub>2</sub>) | &le; 31 | `true` | ✅ Validated (0.180 s) |
| **Sc. 2** | Legacy Additive Tier-1 Ablation (Stateless, <i>w</i><sub>pert</sub> = 12) | 39 (U<sub>2</sub>) / 31 (U<sub>1</sub>) | &gt; 38 / &le; 31 | `false` / `true` | 🛡️ Stateless Blocked (Legacy) |
| **Sc. 3A** | Legacy Algebraic Odd Coalition Ablation (<i>T</i> = 3, 48 B Sub-Block) | 43 | &gt; 38 | `false` | 🛡️ Legacy Sub-Block Ablation |
| **Sc. 3B** | Homomorphic Odd Coalition (<i>T</i> = 3, 4 Operands in <b>G</b><sub><i>T</i></sub>) | 255 / 255 | &gt; 38 | `false` | 🛡️ Base-3 Carry Avalanche |
| **Sc. 4** | Homomorphic Even Coalition (<i>T</i> = 2, Mask Self-Annihilation) | 254 / 255 | &gt; 38 | `false` | 🛡️ Masks (<b>w</b>, <b>m</b>) Intact |
| **Sc. 5A** | State-Caching Patch on Legacy Static Tier-1 (<b>&xi;</b><sub><i>i</i></sub> = <b>0</b>) | 12 | &le; 31 | `true` | ⚠️ Vulnerable without <b>&xi;</b><sub><i>i</i></sub> |
| **Sc. 5B** | Legacy Additive Tier-1 Naive Cache Patch with <b>&xi;</b><sub><i>i</i></sub> (<i>w</i><sub>&xi;</sub> = 22) | 31 (U<sub>1</sub>) / 39 (Dir) / 47 (Patch) | &le; 31 / &gt; 38 | `true` / `false` | 🛡️ Naive Patch Defeated (Broken in Sc. 10) |
| **Sc. 6** | Inter-Frame Linear Addition (<b>c</b>&prime;<sub>102</sub> + <b>c</b>&prime;<sub>103</sub>) | 40 (overlap = 4) | &gt; 31 | `false` | 🛡️ Frame Sum Blocked |
| **Sc. 7** | Target Frame 103 under Full &kappa;<sub>102</sub> Compromise | 40 | &gt; 31 | `false` | 🛡️ Forward/Post Isolation |
| **Sc. 8** | Analytical Bound &amp; 50,000-Pair Monte Carlo (<i>w</i><sub>&xi;</sub> = 22) | min = 35 (E[<i>s</i>] = 1.904) | &gt; 31 | 0 collisions | ✅ Pr &approx; 2.30 &times; 10<sup>&minus;10</sup> (&approx; 2<sup>&minus;32.0</sup>) |
| **Sc. 9** | Policy-Scoped Fast Path (<b>S</b> = <b>0</b>) &amp; Post-Tier-2 Reset | 0 | 0 | `true` (Bypass) | ⚡ BM Decoder Bypassed |

---

## Empirical Verification: Scenario 10 &mdash; Adaptive Denoising Break &amp; GGM/RASD Tier-1 Fix (`stealth-abbe-rasd-tier1.m`, `v2.0.2`)

Executed over non-systematic <i>C</i><sub>RS</sub>[255, 192, 64]<sub>256</sub> (&alefsym; = 31, <i>J</i>(255, 192) = 34, <i>J</i>(128, 64) = 38) for a 64-node cohort (<i>N</i> = 64, tree depth <i>D</i> = 6, 192 B/user co-path storage; Mode B blind noise sampled over all <i>n</i> = 255 coordinates; total runtime **4.010 s** in **Magma V2.30-1**):

### Console Output (`Magma V2.30-1`, `v2.0.2`)

```text
========================================================================
  SETUP COMPLETE: Non-systematic RS[255, 192, 64] over GF(256) (0.110s)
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

  [2.3] Mode B (Asynchronous Fuzzy Attr w_pol=4, w_xi=27 over n=255, Pr~2^-70.79):
        Active U_5 blind scan + BM (wt=30<=31)       -> Decoded u_rev=17!
        Revoked U_17 AFTER full denoising wt=255/255  -> Blocked: true
        Revoked U_17 inter-frame (B1+B2) wt=53 (>38) -> Blocked: true

  [2.4] Worst-Case 63-Candidate Stealth Blind Scan Latency (Magma):
        Mode A (XOR + Syndrome S=0, 63 checks):  1.600 ms / frame
        Mode B (XOR + Full BM Decode, 63 tries): 8.000 ms / frame
        (Note: Pairing + GT-LUT unpack still executes strictly 1x/frame.)
========================================================================
  ALL ASSERTIONS PASSED (Total runtime: 4.010 s)
========================================================================
```

### Verification Summary Table (Scenario 10)

| Sub-Test | Regime / Adversarial Test Case | Observed Weight wt(<b>e</b>) | Active / Revoked Result | Security Verdict / Latency |
| :--- | :--- | :---: | :---: | :--- |
| **Sc. 10 (1A)** | Old Additive Tier-1 &mdash; Disjoint <b>&xi;</b><sub><i>i</i></sub> (1 hist. frame strip) | 31 (Adaptive U<sub>2</sub>) | Decoded (&le; 31) | ❌ Broken (Prop. 3.1) |
| **Sc. 10 (1B)** | Old Additive Tier-1 &mdash; Uniform <b>&xi;</b><sub><i>i</i></sub> (7-frame mode denoise) | 29 (exact 255/255 B) | Decoded (&le; 31) | ❌ Broken (Prop. 3.1) |
| **Sc. 10 (2.1)** | GGM/RASD Tree (<i>N</i> = 64, <i>D</i> = 6, 192 B/user) | 4,096 / 4,096 checks | 0.020 s setup | ✅ Exact Co-Path Isolation |
| **Sc. 10 (2.2)** | **GGM/RASD Mode A** (Sync. Slot, <b>&xi;</b><sub><i>i</i></sub> = <b>0</b>, 0 B header) | 0 (U<sub>5</sub>) / 254&ndash;255 (U<sub>17</sub>) | U<sub>5</sub> via <b>S</b> = <b>0</b> / U<sub>17</sub> Blocked | 🛡️ &le; 2<sup>&minus;128</sup> &middot; **1.600 ms/frame** |
| **Sc. 10 (2.3)** | **GGM/RASD Mode B** (Async. Fuzzy <i>w</i><sub>pol</sub> = 4, <i>w</i><sub>&xi;</sub> = 27, <i>n</i> = 255) | 30 (U<sub>5</sub>) / 255 (Denoised) / 53 (Sum) | U<sub>5</sub> Decodes / U<sub>17</sub> Blocked | 🛡️ &approx; 2<sup>&minus;70.79</sup>/pair &middot; **8.000 ms/frame** |

---

## Empirical Verification &amp; Cryptanalytic Benchmark (`benchmark-GT-LUT-vs-Kangaroo.m`)

- Memory-computation trade-off benchmarking script (10,000 trials) evaluating:
  - Variant 1: Direct uncompressed <i>O</i>(1) LUT (13,121 entries, 578 B/entry, 7.58 MB / 7.23 MiB).
  - Variant 2: Compressed 64-bit prefix <i>O</i>(1) LUT (13,121 entries, 10 B/entry, 131.2 KB / 128.1 KiB, 57.8&times; smaller memory footprint, L1/L2 cache-resident).
  - Variant 3: Distinguished Points / Kangaroo search (242 entries, 578 B/entry, 139.9 KB / 136.6 KiB, 54.2&times; smaller memory footprint).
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
  title        = {Stealth ABBE: Carry-Free Homomorphic Packing, Key Aggregation and Blind Reed--Solomon Decoding},
  month        = {Dec},
  year         = {2026},
  publisher    = {Zenodo},
  doi          = {10.5281/zenodo.23677112},
  url          = {https://doi.org/10.5281/zenodo.23677112}
}
```
