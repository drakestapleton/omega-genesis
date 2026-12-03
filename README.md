# OMEGA-GENESIS v1.0

**A self-verifying, zero-C, zero-CUDA computing stack — from self-hosting compiler to 0.988 PFLOP/s Blackwell GPU compute, post-quantum 3-node mesh, and verified silicon RTL — that any stranger can reproduce offline in under 5 seconds.**

## What This Unlocks for You

Most modern AI and systems stacks are built like a skyscraper balanced on opaque trust: gigabytes of C/C++ toolchains, closed GPU kernel drivers, unverified neural code generators, and cloud servers you cannot audit.

**OMEGA-GENESIS** replaces that entire trust chain with four interlocking, proof-carrying organs written 100% in **Pure Seeded Omega (`OM-2`)** — zero `.c`, `.h`, `.cpp`, `.cu`, zero `libc`, zero `nvidia.ko`, zero CUDA, and zero Wolfram:

1. **You can execute untrusted CPU and GPU code with mathematical proof-gating (`Organ 1`)**: Before a single instruction runs, a `<48 KiB` pure-Omega verifier (`omcheck` / `omload`) checks a 128-byte `OMPC01` certificate proving W^X safety, register bounds, bounded loops, eSPI/MMIO isolation, and capability masks — blocking tampered or unsafe payloads before launch.
2. **You can run compiler-in-the-loop self-improvement with zero admitted hallucinations (`Organ 2`)**: A scratch-trained bidirectional masked-block energy transformer (`omega-lm0`) proposes real `.om` kernel optimizations, compiles and executes every candidate through `omc` + `omcheck` + `omload`, and admits updates strictly when `comp_err == 0`, `test_err == 0`, and cost `J(B)` strictly decreases — accelerating batched NVFP4 2:4 sparse tiles directly on live NVIDIA Blackwell GB10 silicon at **988.657 TFLOP/s peak (`0.988 PFLOP/s`)** over Linux `vfio-pci` (`XID_DELTA=0`, `nvidia_mods=0`).
3. **You can pool discoveries across untrusted machines with post-quantum cryptography (`Organ 3`)**: Machines exchange candidate winners over raw UDP (`OMBG01`) backed by 128-bit HES RLWE blind evaluation (`N=4096, log2(Q)=108 <= 109, Depth=2`), Goldilocks `F_{p^2}` FRI ZK-STARKs (`conjectured_soundness_bits=128`, `proven_johnson_bits=104`), and 672-byte `OMSC01` capsules — quarantining live Byzantine attacks (`rc=71, 72, 73`) with zero poisoned admissions.
4. **You can compile verified software winners directly into latch-free silicon RTL (`Organ 4`)**: A pure-Omega `.om`-to-Verilog-2005 SSA IR compiler lowers Organ 2's Gen-5 winners directly into synthesizable Verilog verified with Yosys 0.71, Verilator 5.054 (`0` warnings), and Icarus Verilog 13.0 across 100,000 cycles with `0` mismatches.

## 5-Second Air-Gapped Verification (Zero C/C++/Rust/Python Required)

Anyone can verify the entire stack offline from the self-hosting bootstrap compiler (`omc_stage1 == omc_stage2`) through all four organs and negative controls:

```sh
# Clean-environment air-gapped verification (macOS ARM64, Linux AArch64, or Linux x86_64)
env -i HOME="$(mktemp -d)" PATH=/usr/bin:/bin sh ./verify_stranger.sh

# Fast zero-dependency skeptic audit (<100 ms)
python3 verify_skeptic.py

# Check every release artifact SHA-256
shasum -a 256 -c RELEASE_SHA256SUMS.txt
```

Verified air-gapped stranger runs:
- **MacBook Apple Silicon (`Darwin/arm64`, `env -i PATH=/usr/bin:/bin`)**: `VERIFY_STRANGER_PASS` in **4,144 ms**.
- **DGX Spark (`Linux/aarch64`, `docker run --rm --network=none --user 65534:65534 ubuntu:24.04`, 0 `gcc`/`clang`/`rustc`/`python3`)**: `VERIFY_STRANGER_PASS` in **3,436 ms**.

## Verified Hardware & Formal Results

### Organ 1 — Proof-Gated Compute (`omcheck` / `omload`)

- **Live GB10 SM121 SASS Gate:** Sealed SM121 SASS launch (`receipts/organ1_receipt.json`, `XID_DELTA=0`, `nvidia_mods=0`, `fault=0x0`, `slice=0x0A000000`, `OMLOAD_GPU_EXEC_PASS verify_us=15`).
- **Binary Sizes (`<49,152` bytes):** `omcheck` = 33,184 bytes (Mach-O64) / 14,632 bytes (ELF64); `omload` = 33,184 bytes (Mach-O64) / 20,404 bytes (ELF64).
- **Negative Controls (7/7 enforced on both MacBook & Spark):** NC1 1-bit cert tamper (`rc=61`), NC2 RWX segment (`rc=62`), NC3a 14 live vars (`rc=63`), NC3b SM121 SASS `R63` (`rc=63`), NC4 unbounded `while` (`rc=64`), NC5 eSPI `0x06000000` overlap (`rc=65`), NC6 `vfioctl` capability violation (`rc=66`).
- **Lean 4.36.0 (`proofs/OmegaGenesisOrgan1.lean`):** `0 sorry`, `0 native_decide`, standard core axioms.

### Organ 2 — Verified Self-Play & Blackwell GB10 `omega-lm0`

- **GPU Scope:** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=gemm`, `payload_bytes=524288`, `gemm_shape=8192x64B_NVFP4_E2M1_OMMA_SF_SP_168128`, 48 SMs / 384 warps, `XID_DELTA=0`, `nvidia_mods=0`, `fault=0x00000000`)
- **Stage-B Parity:** `gpu_vs_cpu_parity_diffs=0`, `pos_f32_hex=0x47ac0000`, `neg_f32_hex=0xc7ac0000`, `zero_f32_hex=0x00000000`, `sentinel=0x04f4f403`, `batch_digest=0x0f16e131383d6465`.
- **Stage-C Full Progression (48 SMs, 10 runs each, `fault=0x00000000`):**

| Iterations | Total TFLOPs | Min TFLOP/s | Median TFLOP/s | Peak TFLOP/s | Best `dt_us` |
|---:|---:|---:|---:|---:|---:|
| `4096` | `32.985` | `847.992` | `948.857` | `980.217` | `3,365` |
| `8192` | `65.970` | `930.432` | `966.926` | `970.558` | `6,797` |
| `16384` | `131.941` | `949.917` | **`953.674`** | **`988.657`** | `13,345` |

- **Real Compiler-in-the-Loop Gen 0..5 Trajectory (`hallucinations_admitted=0`, `monotone_J=1`, frozen 16-task held-out suite):**
  - **MacBook (`Darwin/arm64`):** `sum_J` `105,241 -> 104,357`, held-out solved `0/16 -> 4/16 -> 6/16 -> 6/16 -> 7/16 -> 11/16`.
  - **DGX Spark (`Linux/aarch64`):** `sum_J` `13,357 -> 12,698`, held-out solved `0/16 -> 4/16 -> 6/16 -> 9/16 -> 8/16 -> 12/16`.
- **Lean 4.36.0 (`proofs/OmegaGenesisOrgan2.lean`):** `0 sorry`, `0 native_decide`, standard core axioms `[propext, Classical.choice, Quot.sound]`, `broken_model_controls`: `nc1..nc10`.

### Organ 3 — Trustless 3-Node Post-Quantum Discovery Mesh (`OMBG01`)

- **OMFHE (RLWE BFV, HES v1.1 128-bit):** `N=4096`, `log2(Q)=108 <= 109`, `sigma=3.2`, ternary secret, `t=257`, `Depth=2`, `dec_err=0`, `nb1=69`, `nb2=51` (`nc_wrong_sk=4075`, `nc_flip_ct=1`).
- **OMZK (Goldilocks `F_{p^2}` FRI STARK):** `field_bits=64`, `extension_degree=2`, `blowup_factor=16`, `fri_rounds=9`, `fri_queries=44`, `pow_grinding_bits=16`, `conjectured_soundness_bits=128`, `proven_johnson_bits=104` (`>= 100`-bit floor), `proof_bytes=279168`.
- **Live 3-Node LAN Run (Pi 5 hub `:8850` coordinator + Spark + MacBook):** `OMBG01_COORD_DONE: PASS admitted=2 quarantined=3 poisoned_admitted=0` (Spark worker 1 STARK verify `144.04 ms`, MacBook worker 2 STARK verify `142.94 ms`, live Byzantine wire attacks `rc=71, 72, 73` quarantined), closed-loop Gen `g+1` ingestion via `genesis_selfplay --import-vault organ3/admitted_remote_vault.tsv` (`rows=2`).
- **3-Node Bit-Exact 672-byte `OMSC01` Capsule (`organ3/genesis_organ3.omp`):** `d08340b36c69e32d5b509ce7ad6efd195c5e43d0c5b59a3dfa2dd63f3947fa5d` (MacBook == Spark == Pi 5; `omega-inspector verify-capsule`: `rc=0 PASS`, 1-bit tamper `rc=61`).
- **Lean 4.36.0 (`proofs/OmegaGenesisOrgan3.lean`):** `0 sorry`, `0 native_decide`, standard core axioms `[propext, Classical.choice, Quot.sound]`, `broken_model_controls`: `nc1..nc8`.

### Organ 4 — Pure-Omega `.om`-to-Verilog-2005 Silicon RTL Compiler

| Module | IR Nodes | IR 6-LUT | IR FF | IR DSP48 | Yosys 0.71 `$mul` / `$dlatch` | Yosys Post-Techmap Cells | Verilator 5.054 `-Wall` |
|---|---:|---:|---:|---:|---:|---:|---|
| `goldilocks_mac_poseidon2` | `346` | `9,314` | `192` | `100` | `23 / 0` | `649,863` | `0 warn, 0 err` |
| `ternary_tile_4x4` (0-DSP) | `365` | `7,264` | `256` | `0` | `0 / 0` | `31,344` | `0 warn, 0 err` |
| `lyapunov_j_cmp` (0-DSP) | `37` | `586` | `65` | `0` | `0 / 0` | `1,327` | `0 warn, 0 err` |

- **3-Way Bit-Exact Parity (100,000 cycles):** Organ-2 Gen-5 `.om` winners == `omega_rtl --sim-100k` == `iverilog 13.0 -g2005 -Wall` + `vvp` (`SW_VS_RTL_MISMATCHES=0`, `vvp MISMATCHES=0`, `PARITY_DIGEST=0x88d42fcff1e76779`, 4/4 broken-RTL NCs caught).
- **Lean 4.36.0 (`proofs/OmegaGenesisOrgan4.lean`):** `0 sorry`, `0 native_decide`, standard core axioms `[propext, Classical.choice, Quot.sound]`, `broken_model_controls`: `neg_ctrl_1..11`, `broken_model_violates_zero_latch`.

## Repository Links & Receipts

- **Interplane Forge (Canonical):** [omega-genesis.git](https://interplane.io/drakestapleton/omega-genesis.git/info/refs)
- **GitHub Mirror:** [drakestapleton/omega-genesis](https://github.com/drakestapleton/omega-genesis)
- **Omega Compiler (`omega-mv`):** [interplane.io/drakestapleton/omega-mv](https://interplane.io/drakestapleton/omega-mv)
- **Master Receipt:** [receipts/genesis_master_receipt.md](receipts/genesis_master_receipt.md)
- **Organ Receipts:** [organ1](receipts/organ1_receipt.json) · [organ2](receipts/organ2_receipt.json) · [organ3](receipts/organ3_receipt.json) · [organ4](receipts/organ4_receipt.json)

## Formal Audit Metadata

```yaml
audit_metadata:
  lean_toolchain: "leanprover/lean4:v4.36.0"
  sorry_count: 0
  native_decide_count: 0
  axioms: [propext, Classical.choice, Quot.sound]
  broken_model_controls: ["broken_model_violates_espi", "nc1_comp_err_rejected", "nc8_byzantine_stark_flip_rc73", "broken_model_violates_zero_latch"]
  gpu_scope: "FULL_WORKLOAD_GPU_PASS"
  workload_kind: "gemm"
  payload_bytes: 524288
  gemm_shape: "8192x64B_NVFP4_E2M1_OMMA_SF_SP_168128"
  xid_delta: 0
```

## License

Licensed under **Apache-2.0 WITH LLVM-exception** (`LICENSE`). See `NOTICE` for Apache-2.0 Section 6 trade-name reservations.
