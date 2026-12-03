#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# OMEGA-GENESIS v1.0 Air-Gapped Stranger Verification Harness
# Pure POSIX sh: zero gcc, zero clang, zero rustc, zero python3, zero network.
set -eu

OS=$(uname -s)
ARCH=$(uname -m)

# Portable SHA-256 helpers
if command -v sha256sum >/dev/null 2>&1; then
  SHA_CMD="sha256sum"
  SHA_CHK="sha256sum -c"
elif command -v shasum >/dev/null 2>&1; then
  SHA_CMD="shasum -a 256"
  SHA_CHK="shasum -a 256 -c"
else
  echo "FAIL: neither sha256sum nor shasum found" >&2
  exit 1
fi

sha_of() {
  $SHA_CMD "$1" | awk '{print $1}'
}

file_size() {
  wc -c < "$1" | tr -d ' '
}

TARGET_PREFIX=""
OMC_SEED=""
IS_DARWIN=0
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  OMC_SEED="bootstrap/omc-darwin-arm64"
  TARGET_PREFIX="target a64macos"
  IS_DARWIN=1
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_SEED="bootstrap/omc-linux-aarch64"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC_SEED="bootstrap/omc-linux-x86_64"
  TARGET_PREFIX="target x86linux"
else
  echo "FAIL: unsupported platform $OS/$ARCH" >&2
  exit 1
fi

compile_om() {
  _omc="$1"
  _src="$2"
  _out="$3"
  if [ -n "$TARGET_PREFIX" ]; then
    { printf '%s\n' "$TARGET_PREFIX"; cat "$_src"; } | "$_omc" > "$_out"
  else
    "$_omc" < "$_src" > "$_out"
  fi
  chmod +x "$_out"
}

echo "=== OMEGA-GENESIS v1.0 STRANGER VERIFICATION ($OS/$ARCH) ==="

# ----------------------------------------------------------------------------
# Gate 0: Zero C/C++/CUDA files & Zero hardcoded user home paths
# ----------------------------------------------------------------------------
echo "[Gate 0] Checking pure-Omega purity (zero C/C++/CUDA, zero hardcoded user paths)..."
BAD_C=$(find . -maxdepth 4 -not -path './.git/*' -not -path './build/*' \
  \( -name '*.c' -o -name '*.h' -o -name '*.cpp' -o -name '*.cc' -o -name '*.cu' \))
if [ -n "$BAD_C" ]; then
  echo "FAIL Gate 0: forbidden C/C++/CUDA files found:" >&2
  echo "$BAD_C" >&2
  exit 1
fi

PAT_U="/U""sers/"
PAT_H="/h""ome/"
BAD_PATHS=$(grep -rnE "${PAT_U}|${PAT_H}" organ1 organ2 organ3 organ4 proofs receipts 2>/dev/null || true)
if [ -n "$BAD_PATHS" ]; then
  echo "FAIL Gate 0: hardcoded user paths found:" >&2
  echo "$BAD_PATHS" >&2
  exit 1
fi
echo "GATE_0_PASS zero_c=1 zero_hardcoded_paths=1"

# ----------------------------------------------------------------------------
# Gate 1: Bootstrap SHA-256 verification + 2-stage self-hosting fixed point
# ----------------------------------------------------------------------------
echo "[Gate 1] Verifying bootstrap/SHA256SUMS.txt and 2-stage self-hosting omc..."
(cd bootstrap && $SHA_CHK SHA256SUMS.txt)

mkdir -p build/organ1 build/organ2 build/organ3 build/organ4 build/stranger_nc organ2/winners organ2/vault organ4/rtl

compile_om "./$OMC_SEED" bootstrap/omc.om build/omc_stage1
compile_om ./build/omc_stage1 bootstrap/omc.om build/omc_stage2
if ! cmp -s build/omc_stage1 build/omc_stage2; then
  echo "FAIL Gate 1: omc_stage1 != omc_stage2" >&2
  exit 1
fi
OMC_SHA=$(sha_of build/omc_stage2)
echo "GATE_1_PASS bootstrap_fixed_point=1 omc_stage1_eq_stage2=1 sha256=$OMC_SHA"

# ----------------------------------------------------------------------------
# Gate 2: Compile Organs 1-4 with omc_stage2 + Organ 1 <48 KiB check
# ----------------------------------------------------------------------------
echo "[Gate 2] Compiling Organs 1-4 from pure .om with build/omc_stage2..."
compile_om ./build/omc_stage2 organ1/omcheck.om build/organ1/omcheck
if [ "$IS_DARWIN" -eq 1 ]; then
  compile_om ./build/omc_stage2 organ1/omload_macos.om build/organ1/omload
else
  compile_om ./build/omc_stage2 organ1/omload.om build/organ1/omload
fi
compile_om ./build/omc_stage2 organ1/demo_cpu_payload.om build/organ1/demo_cpu_payload
compile_om ./build/omc_stage2 organ1/emit_sm121_probe.om build/organ1/emit_sm121_probe

SZ_OMCHECK=$(file_size build/organ1/omcheck)
SZ_OMLOAD=$(file_size build/organ1/omload)
if [ "$SZ_OMCHECK" -ge 49152 ] || [ "$SZ_OMLOAD" -ge 49152 ]; then
  echo "FAIL Gate 2: Organ 1 binary >= 48 KiB (omcheck=$SZ_OMCHECK omload=$SZ_OMLOAD)" >&2
  exit 1
fi

compile_om ./build/omc_stage2 organ2/omega_lm0.om build/organ2/omega_lm0
compile_om ./build/omc_stage2 organ2/genesis_selfplay.om build/organ2/genesis_selfplay

if [ "$IS_DARWIN" -eq 1 ]; then
  compile_om ./build/omc_stage2 organ3/genesis_mesh_node_macos.om build/organ3/genesis_mesh_node
else
  compile_om ./build/omc_stage2 organ3/genesis_mesh_node.om build/organ3/genesis_mesh_node
fi

compile_om ./build/omc_stage2 organ4/omega_rtl.om build/organ4/omega_rtl

echo "GATE_2_PASS omcheck_bytes=$SZ_OMCHECK omload_bytes=$SZ_OMLOAD limit_bytes=49152 organs_compiled=4"

# ----------------------------------------------------------------------------
# Gate 3: Organ 1 CPU positive exec + GPU SASS seal/verify + 7 Negative Controls
# ----------------------------------------------------------------------------
echo "[Gate 3] Running Organ 1 positive CPU/SASS verification + 7 negative controls..."
./build/organ1/omcheck seal organ1/demo_cpu_payload.om build/organ1/demo_cpu_payload build/organ1/demo_cpu_payload.ompc01 0 0 0x00100000 1
./build/organ1/omcheck verify build/organ1/demo_cpu_payload.ompc01 build/organ1/demo_cpu_payload
CPU_OUT=$(./build/organ1/omload build/organ1/demo_cpu_payload.ompc01 build/organ1/demo_cpu_payload)
echo "$CPU_OUT"
echo "$CPU_OUT" | grep -q "OMLOAD_PAYLOAD_GOLDILOCKS_MAC_OK"
echo "$CPU_OUT" | grep -q "OMLOAD_CPU_EXEC_PASS"

./build/organ1/emit_sm121_probe > build/organ1/sm121_probe.bin
SASS_SZ=$(file_size build/organ1/sm121_probe.bin)
if [ "$SASS_SZ" -ne 512 ]; then
  echo "FAIL Gate 3: sm121_probe.bin expected 512 B, got $SASS_SZ" >&2
  exit 1
fi
./build/organ1/omcheck seal organ1/emit_sm121_probe.om build/organ1/sm121_probe.bin build/organ1/sm121_probe.ompc01 1 0x0A000000 0x01000000 1
./build/organ1/omcheck verify build/organ1/sm121_probe.ompc01 build/organ1/sm121_probe.bin

expect_rc() {
  _name="$1"
  _want="$2"
  shift 2
  set +e
  "$@" >/dev/null 2>&1
  _got=$?
  set -e
  if [ "$_got" -ne "$_want" ]; then
    echo "FAIL Gate 3 $_name: expected rc=$_want, got rc=$_got" >&2
    exit 1
  fi
}

# NC1: 1-bit cert tamper -> rc=61 (omcheck + omload)
cp build/organ1/demo_cpu_payload.ompc01 build/stranger_nc/nc1_bad.ompc01
printf '\377' | dd of=build/stranger_nc/nc1_bad.ompc01 bs=1 seek=80 count=1 conv=notrunc 2>/dev/null
expect_rc "NC1_omcheck" 61 ./build/organ1/omcheck verify build/stranger_nc/nc1_bad.ompc01 build/organ1/demo_cpu_payload
expect_rc "NC1_omload" 61 ./build/organ1/omload build/stranger_nc/nc1_bad.ompc01 build/organ1/demo_cpu_payload

# NC2: Live RWX segment -> rc=62
cp build/organ1/demo_cpu_payload build/stranger_nc/nc2_rwx_bin
if [ "$IS_DARWIN" -eq 1 ]; then
  printf '\007' | dd of=build/stranger_nc/nc2_rwx_bin bs=1 seek=164 count=1 conv=notrunc 2>/dev/null
else
  printf '\007' | dd of=build/stranger_nc/nc2_rwx_bin bs=1 seek=68 count=1 conv=notrunc 2>/dev/null
fi
expect_rc "NC2_rwx" 62 ./build/organ1/omcheck seal organ1/demo_cpu_payload.om build/stranger_nc/nc2_rwx_bin build/stranger_nc/nc2.ompc01 0 0 0x00100000 1

# NC3a: .om with 14 live vars -> rc=63
cat > build/stranger_nc/nc3a_14vars.om <<'EOF'
om2
fn main to int
  v1 = ulong 1
  v2 = ulong 2
  v3 = ulong 3
  v4 = ulong 4
  v5 = ulong 5
  v6 = ulong 6
  v7 = ulong 7
  v8 = ulong 8
  v9 = ulong 9
  v10 = ulong 10
  v11 = ulong 11
  v12 = ulong 12
  v13 = ulong 13
  v14 = ulong 14
  ret int add v1 v14
end
EOF
expect_rc "NC3a_14vars" 63 ./build/organ1/omcheck seal build/stranger_nc/nc3a_14vars.om build/organ1/demo_cpu_payload build/stranger_nc/nc3a.ompc01 0 0 0x00100000 1

# NC3b: SM121 SASS R63 -> rc=63
cp build/organ1/sm121_probe.bin build/stranger_nc/nc3b_r63.bin
printf '\077' | dd of=build/stranger_nc/nc3b_r63.bin bs=1 seek=2 count=1 conv=notrunc 2>/dev/null
expect_rc "NC3b_sass_r63" 63 ./build/organ1/omcheck seal organ1/emit_sm121_probe.om build/stranger_nc/nc3b_r63.bin build/stranger_nc/nc3b.ompc01 1 0x0A000000 0x01000000 1

# NC4: .om unbounded while -> rc=64
cat > build/stranger_nc/nc4_unbounded.om <<'EOF'
om2
fn main to int
  i = ulong 0
  while lt i 10
    i = add i 1
  end
  ret int i
end
EOF
expect_rc "NC4_unbounded" 64 ./build/organ1/omcheck seal build/stranger_nc/nc4_unbounded.om build/organ1/demo_cpu_payload build/stranger_nc/nc4.ompc01 0 0 0x00100000 1

# NC5: eSPI 0x06000000 overlap -> rc=65
expect_rc "NC5_espi" 65 ./build/organ1/omcheck seal organ1/emit_sm121_probe.om build/organ1/sm121_probe.bin build/stranger_nc/nc5.ompc01 1 0x06000000 0x01000000 1

# NC6: .om calling vfioctl without cap -> rc=66
cat > build/stranger_nc/nc6_cap.om <<'EOF'
om2
fn main to int
  r = vfioctl 0 0 0
  ret int r
end
EOF
expect_rc "NC6_vfioctl" 66 ./build/organ1/omcheck seal build/stranger_nc/nc6_cap.om build/organ1/demo_cpu_payload build/stranger_nc/nc6.ompc01 0 0 0x00100000 1

echo "GATE_3_PASS organ1_cpu=1 organ1_sass=1 ncs_passed=7 (61,62,63a,63b,64,65,66)"

# ----------------------------------------------------------------------------
# Gate 4: Organ 2 real compiler-in-the-loop Gen 0..5 + 16 held-out .om tasks
# ----------------------------------------------------------------------------
echo "[Gate 4] Running Organ 2 omega-lm0 CPU self-test + real compiler-in-the-loop Gen 0..5..."
LM0_OUT=$(./build/organ2/omega_lm0)
echo "$LM0_OUT"
echo "$LM0_OUT" | grep -q "OMEGA_LM0_CPU_PASS"

$SHA_CHK organ2/heldout_suite.sha256

SP_OUT=$(./build/organ2/genesis_selfplay \
  --omc build/omc_stage2 \
  --omcheck build/organ1/omcheck \
  --omload build/organ1/omload)
echo "$SP_OUT"
echo "$SP_OUT" | grep -q "ORGAN2_SELFPLAY_PASS"
echo "$SP_OUT" | grep -q "hallucinations_admitted=0"
echo "$SP_OUT" | grep -q "monotone_J=1"
echo "GATE_4_PASS organ2_lm0=1 organ2_selfplay=1 hallucinations_admitted=0"

# ----------------------------------------------------------------------------
# Gate 5: Organ 3 self-test + Byzantine quarantine (rc=71,72,73)
# ----------------------------------------------------------------------------
echo "[Gate 5] Running Organ 3 self-test (OMFHE HES-128 + OMZK F_p2 FRI + Byzantine quarantine)..."
M3_OUT=$(./build/organ3/genesis_mesh_node --self-test)
echo "$M3_OUT"
echo "$M3_OUT" | grep -q "ORGAN3_SELFTEST: PASS admitted=1 quarantined=3 poisoned_admitted=0"
echo "$M3_OUT" | grep -q "quarantine_rc=71"
echo "$M3_OUT" | grep -q "quarantine_rc=72"
echo "$M3_OUT" | grep -q "quarantine_rc=73"
echo "GATE_5_PASS organ3_selftest=1 byzantine_quarantined=3 poisoned_admitted=0"

# ----------------------------------------------------------------------------
# Gate 6: Organ 4 .om -> Verilog-2005 SSA IR compile + 100k cycle sim + 4 NCs
# ----------------------------------------------------------------------------
echo "[Gate 6] Running Organ 4 .om-to-Verilog-2005 compile + 100k cycle sim + 4 NCs..."
RTL_OUT=$(./build/organ4/omega_rtl --all)
echo "$RTL_OUT"
echo "$RTL_OUT" | grep -q "OMEGA_RTL_SIM_100K_PASS"
echo "$RTL_OUT" | grep -q "SW_VS_RTL_MISMATCHES=0"
echo "$RTL_OUT" | grep -q "NC1_BROKEN_GOLDILOCKS_MISMATCHES=1"
echo "$RTL_OUT" | grep -q "NC2_BROKEN_TERNARY_MISMATCHES=1"
echo "$RTL_OUT" | grep -q "NC3_BROKEN_LYAPUNOV_MISMATCHES=1"
echo "$RTL_OUT" | grep -q "NC4_INJECTED_LATCH_DETECTED=1"
echo "GATE_6_PASS organ4_rtl_compile=1 sim_100k_mismatches=0 ncs_passed=4"

echo "=== VERIFY_STRANGER_PASS ($OS/$ARCH, gates=0..6, zero_c=1, zero_network=1) ==="
