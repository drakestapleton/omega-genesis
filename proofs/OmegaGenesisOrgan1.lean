/-!
SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
OmegaGenesisOrgan1.lean — Standalone Lean 4.36.0 Formal Proof of Organ 1 (omcheck + omload)
Zero Mathlib, zero sorry, zero native_decide, standard core axioms only.

Model-to-system link:
  Mirrors organ1/omcheck.om (verify_loaded_cert, scan_sm121_sass, verify_slice_cap)
  and organ1/omload.om / organ1/omload_macos.om (verify_gate).
-/

namespace OmegaGenesisOrgan1

def OMPC_MAGIC    : Nat := 0x0100313043504d4f
def ESPI_BASE     : Nat := 0x06000000
def ESPI_END      : Nat := 0x06010000
def CPU_ARENA_MAX : Nat := 0x01000000
def GPU_ARENA_MAX : Nat := 0x10000000
def CAP_ALLOWED   : Nat := 15
def MAX_REGS_LIM  : Nat := 12
def SM121_GPR_MAX : Nat := 61

structure Cert where
  magic          : Nat
  kind           : Nat      -- 0 = CPU, 1 = GPU SM121
  payLen         : Nat
  livePayLen     : Nat
  certHashOk     : Bool
  payHashOk      : Bool
  mapsRwx        : Nat
  liveBinRwx     : Nat
  maxRegs        : Nat
  regOver        : Nat
  sassGprMax     : Nat      -- max active SM121 GPR (<= 61 for 64-reg mode)
  sassHasExit    : Bool
  unboundedLoops : Nat
  sliceBase      : Nat
  sliceLen       : Nat
  capMask        : Nat
  deriving Repr, DecidableEq

def arenaMax (kind : Nat) : Nat :=
  if kind == 1 then GPU_ARENA_MAX else CPU_ARENA_MAX

def espiDisjoint (base len : Nat) : Bool :=
  decide (base + len ≤ ESPI_BASE ∨ ESPI_END ≤ base)

def sassOk (c : Cert) : Bool :=
  if c.kind == 1 then
    decide (c.sassGprMax ≤ SM121_GPR_MAX) && c.sassHasExit
  else
    true

def verifyGate (c : Cert) : Nat :=
  if c.magic != OMPC_MAGIC || c.payLen != c.livePayLen || !c.certHashOk || !c.payHashOk then
    61
  else if c.mapsRwx != 0 || c.liveBinRwx != 0 then
    62
  else if c.maxRegs > MAX_REGS_LIM || c.regOver != 0 || !sassOk c then
    63
  else if c.unboundedLoops != 0 then
    64
  else if c.sliceLen == 0 || c.sliceBase + c.sliceLen > arenaMax c.kind || !espiDisjoint c.sliceBase c.sliceLen then
    65
  else if c.capMask > CAP_ALLOWED then
    66
  else
    0

def ValidPolicy (c : Cert) : Prop :=
  c.magic = OMPC_MAGIC ∧
  c.payLen = c.livePayLen ∧
  c.certHashOk = true ∧
  c.payHashOk = true ∧
  c.mapsRwx = 0 ∧
  c.liveBinRwx = 0 ∧
  c.maxRegs ≤ MAX_REGS_LIM ∧
  c.regOver = 0 ∧
  sassOk c = true ∧
  c.unboundedLoops = 0 ∧
  c.sliceLen > 0 ∧
  c.sliceBase + c.sliceLen ≤ arenaMax c.kind ∧
  (c.sliceBase + c.sliceLen ≤ ESPI_BASE ∨ ESPI_END ≤ c.sliceBase) ∧
  c.capMask ≤ CAP_ALLOWED

theorem verifyGate_sound (c : Cert) (h : verifyGate c = 0) : ValidPolicy c := by
  unfold verifyGate at h
  split at h
  · exact absurd h (by decide)
  · split at h
    · exact absurd h (by decide)
    · split at h
      · exact absurd h (by decide)
      · split at h
        · exact absurd h (by decide)
        · split at h
          · exact absurd h (by decide)
          · split at h
            · exact absurd h (by decide)
            · rename_i h1 h2 h3 h4 h5 h6
              simp only [Bool.or_eq_true, Bool.not_eq_true', bne_iff_ne, decide_eq_true_eq,
                beq_iff_eq, not_or, Decidable.not_not, Bool.not_eq_false] at h1 h2 h3 h4 h5 h6
              have hdisj : c.sliceBase + c.sliceLen ≤ ESPI_BASE ∨ ESPI_END ≤ c.sliceBase := by
                have := h5.2
                unfold espiDisjoint at this
                exact of_decide_eq_true this
              exact ⟨h1.1.1.1, h1.1.1.2, h1.1.2, h1.2, h2.1, h2.2,
                Nat.le_of_not_lt h3.1.1, h3.1.2, h3.2, h4,
                Nat.pos_of_ne_zero h5.1.1, Nat.le_of_not_lt h5.1.2, hdisj,
                Nat.le_of_not_lt h6⟩

theorem verifyGate_complete (c : Cert) (h : ValidPolicy c) : verifyGate c = 0 := by
  rcases h with ⟨hm, hpl, hch, hph, hrwx, hbrwx, hmr, hro, hsass, hunb, hsl, hsb, hespi, hcap⟩
  unfold verifyGate
  have h1 : (c.magic != OMPC_MAGIC || c.payLen != c.livePayLen || !c.certHashOk || !c.payHashOk) = false := by
    simp [hm, hpl, hch, hph]
  have h2 : (c.mapsRwx != 0 || c.liveBinRwx != 0) = false := by
    simp [hrwx, hbrwx]
  have h3 : (c.maxRegs > MAX_REGS_LIM || c.regOver != 0 || !sassOk c) = false := by
    simp [Nat.not_lt.mpr hmr, hro, hsass]
  have h4 : (c.unboundedLoops != 0) = false := by
    simp [hunb]
  have hdisj : espiDisjoint c.sliceBase c.sliceLen = true := by
    unfold espiDisjoint
    exact decide_eq_true hespi
  have h5 : (c.sliceLen == 0 || c.sliceBase + c.sliceLen > arenaMax c.kind || !espiDisjoint c.sliceBase c.sliceLen) = false := by
    have hsl0 : (c.sliceLen == 0) = false := by
      simp [Nat.ne_of_gt hsl]
    have hsb0 : decide (c.sliceBase + c.sliceLen > arenaMax c.kind) = false := by
      simp [Nat.not_lt.mpr hsb]
    simp [hsl0, hsb0, hdisj]
  simp [h1, h2, h3, h4, h5, Nat.not_lt.mpr hcap]

theorem verifyGate_iff_valid (c : Cert) : verifyGate c = 0 ↔ ValidPolicy c :=
  ⟨verifyGate_sound c, verifyGate_complete c⟩

theorem wx_enforced (c : Cert) (h : verifyGate c = 0) : c.mapsRwx = 0 ∧ c.liveBinRwx = 0 := by
  have hv := verifyGate_sound c h
  exact ⟨hv.2.2.2.2.1, hv.2.2.2.2.2.1⟩

theorem regs_enforced (c : Cert) (h : verifyGate c = 0) :
    c.maxRegs ≤ MAX_REGS_LIM ∧ c.regOver = 0 ∧ sassOk c = true := by
  have hv := verifyGate_sound c h
  exact ⟨hv.2.2.2.2.2.2.1, hv.2.2.2.2.2.2.2.1, hv.2.2.2.2.2.2.2.2.1⟩

theorem espi_never_overlaps (c : Cert) (h : verifyGate c = 0) :
    c.sliceBase + c.sliceLen ≤ ESPI_BASE ∨ ESPI_END ≤ c.sliceBase := by
  have hv := verifyGate_sound c h
  exact hv.2.2.2.2.2.2.2.2.2.2.2.2.1

-- Concrete Valid CPU & GPU Certificates
def validCpuCert : Cert :=
  { magic := OMPC_MAGIC, kind := 0, payLen := 4096, livePayLen := 4096,
    certHashOk := true, payHashOk := true, mapsRwx := 0, liveBinRwx := 0,
    maxRegs := 5, regOver := 0, sassGprMax := 0, sassHasExit := true,
    unboundedLoops := 0, sliceBase := 0x00100000, sliceLen := 0x00010000, capMask := 1 }

def validGpuCert : Cert :=
  { magic := OMPC_MAGIC, kind := 1, payLen := 512, livePayLen := 512,
    certHashOk := true, payHashOk := true, mapsRwx := 0, liveBinRwx := 0,
    maxRegs := 0, regOver := 0, sassGprMax := 55, sassHasExit := true,
    unboundedLoops := 0, sliceBase := 0x0A000000, sliceLen := 0x00100000, capMask := 1 }

theorem valid_cpu_admitted : verifyGate validCpuCert = 0 := by decide
theorem valid_gpu_admitted : verifyGate validGpuCert = 0 := by decide

-- 8 Broken-Certificate Negative Controls (rc = 61..66)
def nc1TamperedHash : Cert := { validCpuCert with certHashOk := false }
def nc2RwxSegment   : Cert := { validCpuCert with liveBinRwx := 1 }
def nc3RegOver13    : Cert := { validCpuCert with maxRegs := 13 }
def nc4SassGpr63    : Cert := { validGpuCert with sassGprMax := 63 }
def nc5UnboundedLp  : Cert := { validCpuCert with unboundedLoops := 1 }
def nc6EspiOverlap  : Cert := { validGpuCert with sliceBase := 0x06000000, sliceLen := 4096 }
def nc7DisallowedCp : Cert := { validCpuCert with capMask := 16 }
def nc8MissingExit  : Cert := { validGpuCert with sassHasExit := false }

theorem neg_ctrl_1_tampered_hash  : verifyGate nc1TamperedHash = 61 := by decide
theorem neg_ctrl_2_rwx_segment    : verifyGate nc2RwxSegment   = 62 := by decide
theorem neg_ctrl_3_reg_over_13    : verifyGate nc3RegOver13    = 63 := by decide
theorem neg_ctrl_4_sass_gpr_63    : verifyGate nc4SassGpr63    = 63 := by decide
theorem neg_ctrl_5_unbounded_loop : verifyGate nc5UnboundedLp  = 64 := by decide
theorem neg_ctrl_6_espi_overlap   : verifyGate nc6EspiOverlap  = 65 := by decide
theorem neg_ctrl_7_disallowed_cap : verifyGate nc7DisallowedCp = 66 := by decide
theorem neg_ctrl_8_missing_exit   : verifyGate nc8MissingExit  = 63 := by decide

-- Broken-model non-vacuity control: a broken verifier that skips the eSPI check admits nc6
def brokenVerifySkipEspi (c : Cert) : Nat :=
  if c.magic != OMPC_MAGIC || c.payLen != c.livePayLen || !c.certHashOk || !c.payHashOk then 61
  else if c.mapsRwx != 0 || c.liveBinRwx != 0 then 62
  else if c.maxRegs > MAX_REGS_LIM || c.regOver != 0 || !sassOk c then 63
  else if c.unboundedLoops != 0 then 64
  else if c.sliceLen == 0 || c.sliceBase + c.sliceLen > arenaMax c.kind then 65
  else if c.capMask > CAP_ALLOWED then 66
  else 0

theorem broken_model_violates_espi :
    brokenVerifySkipEspi nc6EspiOverlap = 0 ∧ ¬ValidPolicy nc6EspiOverlap := by
  constructor
  · decide
  · intro h
    have hok := verifyGate_complete nc6EspiOverlap h
    have hbad : verifyGate nc6EspiOverlap = 65 := neg_ctrl_6_espi_overlap
    rw [hok] at hbad
    exact absurd hbad (by decide)

#print axioms verifyGate_sound
#print axioms verifyGate_complete
#print axioms verifyGate_iff_valid
#print axioms broken_model_violates_espi

end OmegaGenesisOrgan1
