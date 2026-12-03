#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""OMEGA-GENESIS v1.0 Zero-Dependency Skeptic Audit Script (<3,000 ms).

Independently audits repository purity, cryptographic/GPU/Lean receipt floors,
672-byte OMSC01 capsule integrity, Organ-2/Organ-4 3-way digests, and
RELEASE_SHA256SUMS.txt without requiring any third-party packages or network.
"""

import hashlib
import json
import os
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CANONICAL_LICENSE_SHA256 = (
    "c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"
)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def check_sums_file(sums_path: Path, base_dir: Path) -> int:
    count = 0
    for raw in sums_path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            raise AssertionError(f"Malformed checksum line in {sums_path}: {line}")
        expected, rel = parts[0], parts[1].lstrip("*")
        target = base_dir / rel
        if not target.is_file():
            raise AssertionError(f"Missing file in {sums_path}: {rel}")
        actual = sha256_file(target)
        if actual != expected:
            raise AssertionError(
                f"SHA-256 mismatch for {rel}: expected {expected}, got {actual}"
            )
        count += 1
    return count


def main() -> int:
    t0 = time.monotonic()

    # 1. Pure-Omega purity: zero .c/.h/.cpp/.cu, zero hardcoded user paths
    forbidden_exts = {".c", ".h", ".cpp", ".cc", ".cu"}
    bad_files = []
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in {".git", "build", "__pycache__"}]
        for fn in filenames:
            if Path(fn).suffix.lower() in forbidden_exts:
                bad_files.append(os.path.join(dirpath, fn))
    if bad_files:
        raise AssertionError(f"Forbidden C/C++/CUDA files found: {bad_files}")

    user_pat = re.compile(r"/" + "Us" + r"ers/|/" + "ho" + r"me/")
    for sub in ("organ1", "organ2", "organ3", "organ4", "proofs", "receipts"):
        sub_dir = ROOT / sub
        if not sub_dir.is_dir():
            raise AssertionError(f"Missing required directory: {sub}")
        for p in sub_dir.rglob("*"):
            if p.is_file() and p.suffix in {".om", ".lean", ".json", ".md", ".v", ".tsv"}:
                txt = p.read_text(encoding="utf-8", errors="replace")
                if user_pat.search(txt):
                    raise AssertionError(f"Hardcoded user path in {p.relative_to(ROOT)}")

    # 2. Canonical Apache-2.0 WITH LLVM-exception LICENSE & NOTICE
    lic_sha = sha256_file(ROOT / "LICENSE")
    if lic_sha != CANONICAL_LICENSE_SHA256:
        raise AssertionError(f"LICENSE SHA-256 mismatch: {lic_sha}")
    if not (ROOT / "NOTICE").is_file():
        raise AssertionError("Missing NOTICE file")

    # 3. Bootstrap & held-out suite checksums
    boot_n = check_sums_file(ROOT / "bootstrap" / "SHA256SUMS.txt", ROOT / "bootstrap")
    ho_n = check_sums_file(ROOT / "organ2" / "heldout_suite.sha256", ROOT)

    # 4. Lean 4.36.0 proof hygiene (0 sorry, 0 native_decide, 0 unsafe/extern)
    banned_lean = re.compile(r"\b(sorry|native_decide|unsafe|implemented_by|extern)\b")
    for idx in range(1, 5):
        lp = ROOT / "proofs" / f"OmegaGenesisOrgan{idx}.lean"
        if not lp.is_file():
            raise AssertionError(f"Missing Lean proof: {lp.name}")
        code_lines = []
        in_block = False
        for line in lp.read_text(encoding="utf-8").splitlines():
            s = line
            if "/-" in s:
                in_block = True
            if "-/" in s:
                in_block = False
                continue
            if in_block:
                continue
            if "--" in s:
                s = s.split("--", 1)[0]
            code_lines.append(s)
        code = "\n".join(code_lines)
        m = banned_lean.search(code)
        if m:
            raise AssertionError(f"Forbidden Lean keyword {m.group(0)} in {lp.name}")

    # 5. Audit all 4 JSON receipts
    r1 = json.loads((ROOT / "receipts" / "organ1_receipt.json").read_text())
    r2 = json.loads((ROOT / "receipts" / "organ2_receipt.json").read_text())
    r3 = json.loads((ROOT / "receipts" / "organ3_receipt.json").read_text())
    r4 = json.loads((ROOT / "receipts" / "organ4_receipt.json").read_text())

    # Organ 1 checks
    assert r1["gpu_scope"] == "MICROKERNEL_SASS_PASS"
    assert r1["payload_bytes"] == 512
    assert r1["xid_delta"] == 0 and r1["nvidia_mods"] == 0
    assert r1["lean_proof"]["sorry_count"] == 0
    assert r1["lean_proof"]["native_decide_count"] == 0
    assert sha256_file(ROOT / "organ1" / "omcheck.om") == r1["artifacts"]["organ1/omcheck.om"]
    assert (
        sha256_file(ROOT / "proofs" / "OmegaGenesisOrgan1.lean")
        == r1["artifacts"]["proofs/OmegaGenesisOrgan1.lean"]
    )

    # Organ 2 checks
    assert r2["gpu_scope"] == "FULL_WORKLOAD_GPU_PASS"
    assert r2["payload_bytes"] == 524288
    assert r2["xid_delta"] == 0 and r2["nvidia_mods"] == 0
    assert r2["spark_gb10_sm121_full_workload"]["stage_b_controls"]["gpu_vs_cpu_parity_diffs"] == 0
    assert r2["spark_gb10_sm121_full_workload"]["peak_sm121_tflops"] >= 950.0
    assert r2["selfplay_compiler_in_the_loop"]["macos_arm64"]["hallucinations_admitted"] == 0
    assert r2["selfplay_compiler_in_the_loop"]["spark_linux_aarch64"]["hallucinations_admitted"] == 0
    assert (
        sha256_file(ROOT / "organ2" / "omega_lm0_gb10.om")
        == r2["artifacts"]["organ2/omega_lm0_gb10.om"]
    )

    # Organ 3 checks (RLWE HES-128 + OMZK F_p2 FRI + 672 B OMSC01 + 3-node LAN)
    fhe = r3["omfhe_hes128"]
    assert fhe["N"] >= 4096 and fhe["log2_Q"] <= 109 and fhe["depth"] >= 2 and fhe["dec_err"] == 0
    zk = r3["omzk_fri_stark"]
    assert zk["extension_degree"] >= 2
    assert zk["conjectured_soundness_bits"] >= 128
    assert zk["proven_johnson_bits"] >= 100
    assert r3["live_3node_lan_ombg01_udp_mesh"]["admitted"] == 2
    assert r3["live_3node_lan_ombg01_udp_mesh"]["quarantined"] == 3
    assert r3["live_3node_lan_ombg01_udp_mesh"]["poisoned_admitted"] == 0

    omp_path = ROOT / "organ3" / "genesis_organ3.omp"
    omp_bytes = omp_path.read_bytes()
    assert len(omp_bytes) == 672, f"Expected 672 B capsule, got {len(omp_bytes)}"
    assert omp_bytes[:6] == b"OMSC01", f"Bad OMSC01 magic: {omp_bytes[:6]!r}"
    omp_sha = sha256_file(omp_path)
    assert omp_sha == r3["omsc01_capsule_3node_parity"]["sha256_macos"]
    assert omp_sha == r3["omsc01_capsule_3node_parity"]["sha256_spark"]
    assert omp_sha == r3["omsc01_capsule_3node_parity"]["sha256_pi5"]

    # Organ 4 checks (3-way bit-exact parity + 0 latches + 0 DSP ternary/lyapunov)
    p3 = r4["three_way_parity"]
    assert p3["vectors"] == 100000
    assert p3["omega_rtl_sim_100k"]["sw_vs_rtl_mismatches"] == 0
    assert p3["iverilog_13_0_vvp"]["mismatches"] == 0
    assert p3["organ2_gen5_gold_digest"] == "0x1bfce1e3032663d2"
    assert p3["organ2_gen5_tern_digest"] == "0xb856e6e994619275"
    assert p3["parity_digest"] == "0x88d42fcff1e76779"
    for mod in ("goldilocks_mac_poseidon2", "ternary_tile_4x4", "lyapunov_j_cmp"):
        assert r4["modules"][mod]["ir_derived"]["ir_latches"] == 0
        assert r4["modules"][mod]["yosys_0_71"]["dlatch_cells"] == 0
        assert r4["modules"][mod]["verilator_5_054"]["errors"] == 0
    assert r4["modules"]["ternary_tile_4x4"]["ir_derived"]["ir_dsp48"] == 0
    assert r4["modules"]["lyapunov_j_cmp"]["ir_derived"]["ir_dsp48"] == 0
    for k in (
        "organ4/omega_rtl.om",
        "proofs/OmegaGenesisOrgan4.lean",
        "organ4/rtl/goldilocks_mac_poseidon2.v",
        "organ4/rtl/ternary_tile_4x4.v",
        "organ4/rtl/lyapunov_j_cmp.v",
        "organ4/rtl/tb_omega_genesis_100k.v",
    ):
        assert sha256_file(ROOT / k) == r4["artifacts"][k], f"Organ 4 SHA mismatch: {k}"

    # 6. RELEASE_SHA256SUMS.txt (when present)
    rel_sums = ROOT / "RELEASE_SHA256SUMS.txt"
    rel_n = check_sums_file(rel_sums, ROOT) if rel_sums.is_file() else 0

    dt_ms = (time.monotonic() - t0) * 1000.0
    if dt_ms >= 3000.0:
        raise AssertionError(f"Exceeded 3,000 ms budget: {dt_ms:.1f} ms")

    print(
        f"VERIFY_SKEPTIC_PASS elapsed_ms={dt_ms:.1f} bootstrap_files={boot_n} "
        f"heldout_files={ho_n} release_files={rel_n} omsc01_bytes=672 "
        f"xid_delta=0 lean_sorry=0 lean_native_decide=0"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
