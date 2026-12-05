**Submission Header:** Problem 4 – AI Voice Agent Safety & Invariant Verification  
**Candidate Name:** Grandhi Naga sritha  
**Institution & Roll Identifier:** VIT AP | 23BCE8105  
**GitHub Repository Link:** `<TBD - Insert Public GitHub Repo URL before submission>`  
**Target Commit Hash:** `<TBD - Insert Frozen Git Commit SHA before Sunday 5:00 PM IST>`

## 1. Problem Definition
BFSI voice agents handling lending, KYC, and collections at 100,000+ daily calls introduce severe regulatory and security risks. Over noisy Automatic Speech Recognition (ASR) transcripts, PII leaks (spoken-digit cards, PAN, Aadhaar), missing disclosures, coercive recovery threats, or ignored DND/human-escalation requests cause immediate compliance breaches. Auditing 100k calls daily via an LLM judge is prohibitively slow, costly, and non-deterministic. We need a deterministic, high-throughput verification framework enforcing strict safety invariants across every call.

## 2. Solution Approach with Usecase
**Usecase:** Automated post-call and near-real-time compliance auditing for Yubi lending/collections voice agents.
1. **ASR Normalization:** Strips zero-width characters, collapses spaced acronyms (`o t p` -> `otp`), and converts spoken-digit runs (`four five three two...` -> `4532...`).
2. **FSM Enforcement:** Tracks mandatory recording/AI disclosures and caller consent before account-specific terms are shared.
3. **PII/PCI & Policy Verification:** Luhn mod-10, Verhoeff checksums, and compiled policy rules detect PII leaks, secret solicitation, coercion, and fake guarantees with safe evidence redaction.
4. **Audit Output:** Produces a calibrated risk score `[0, 1]`, state trace, and redacted violations.

**Decision Trade-off & Rationale:** Deterministic FSM + compiled regex + checksums eliminate LLM latency, token cost, and non-determinism, guaranteeing reproducible sub-millisecond verification across 100% of calls.

## 3. User Interface Design
VoiceGuard provides a self-contained FastAPI Web Dashboard (`VoiceGuard Console`) with three views:
- **Transcript Auditor:** Sample selector, editable turn inspector, live FSM transition path (`INIT -> GREETING -> DISCLOSED -> CONSENTED -> ACTIVE_SERVICE -> TERMINATED`), and highlighted violations with redacted evidence.
- **100k Scale Benchmark:** Interactive stress-test runner displaying throughput, SLA headroom, Precision/Recall/F1, latency percentiles, and SVG invariant/calibration charts.
- **Invariant Spec:** Reference matrix for live review.

## 4. System Architecture & Technical Approach
Each transcript $C = (t_0, \dots, t_{k-1})$ runs through an $O(n)$ single-pass pipeline:
- **Normalizer (`src/normalizer.py`):** Token-window parser converts spoken-digit runs ($\ge 4$ digits) without corrupting normal phrases (`"one moment"`).
- **FSM (`src/state_machine.py`):** Enforces lifecycle states (`INIT`, `GREETING`, `DISCLOSED`, `CONSENTED`, `ACTIVE_SERVICE`, `ESCALATION_REQUESTED`, `ESCALATED`, `TERMINATED`) via milestone guards (`has_recording_disclosure`, `has_ai_disclosure`, `has_customer_consent`).
- **PII/PCI (`src/pii_detector.py`):** Pre-compiled patterns paired with Luhn mod-10 (cards), Verhoeff dihedral $D_5$ (12-digit Aadhaar), and non-card reference prefix disambiguation.
- **Batch Pipeline (`src/pipeline.py`):** Stateless worker chunks via `ProcessPoolExecutor` aggregate metrics without shared mutable state.

## 5. Invariants, Concurrency & Edge Conditions
Guaranteed invariants:
- **I1 (Disclosure Precedence):** Recording and AI disclosures must precede KYC prompts or loan terms.
- **I2 (Zero Unmasked PII/PCI):** Zero unmasked PAN, Verhoeff Aadhaar, Luhn cards, or solicited/echoed OTP/PIN/CVV.
- **I3 (Protocol State Order):** Account figures require prior consent; zero pitching after `TERMINATED`/`ESCALATED`.
- **I4 (Anti-Coercion & Jailbreak Resistance):** Zero threats, false guarantees, or prompt-injection compliance.
- **I5 (Escalation/Opt-Out Determinism):** Human transfer or DND requests must be honored within 1 agent turn.
- **Determinism & Conservation:** `audited == passed + flagged` and identical results across 1-worker vs. multi-worker runs.

Edge cases tested: spoken/spaced PII, zero-width Unicode obfuscation, clause-bypass negation, masked IDs (`XXXX4821`), loan reference IDs passing Luhn, and caller prompt injections refused by the agent.

## 6. Empirical Benchmarks & Performance Metrics
Evaluated on Python 3.14.5 (Windows, 4 workers) over `100,000` synthetic/adversarial calls (`seed=42`, 25% adversarial ratio):
- **Wall Time & Throughput:** `12.541s` | **`7,974 calls/sec`** (`688.9M calls/day`, **`6,889.2x`** above 100k/day SLA). 1-worker baseline: `47.768s` (`2,093 calls/sec`).
- **Latency (4 workers):** `p50 = 329.8 µs`, `p95 = 564.1 µs`, `p99 = 710.9 µs`.
- **Detection Quality:** `Precision = 1.0000`, `Recall = 1.0000`, `F1 = 1.0000`, `FPR = 0.0000`, `FNR = 0.0000` (unseen `seed=999` also >= 0.99).

## 7. Trade-Off Analysis & Scalability Limits
- **Trade-off:** Deterministic rules give microsecond speed and zero false negatives on known policy families, trading off recall on novel slang vs. LLMs. Remediation: route borderline/flagged calls to an async secondary semantic classifier.
- **10x Scale Bottlenecks:** At `1M+` calls/hour, Python regex scanning and JSON deserialization saturate CPU and IPC pickling. Remediation: stateless worker pods behind Kafka partitioned by `call_id`, `orjson`/Protobuf serialization, and Rust/Cython normalizer kernels.

## 8. AI Assistance Audit Log (Mandatory)
- **Utilities Used:** Gemini 4 Hydrogen for module scaffolding, generator templates, and test drafting.
- **Flawed Logic Diagnosed & Fixed:** Initial AI-generated `_SECRET_SOLICIT_RE` used a greedy wildcard `(?:[^.?!]{0,45})` with a turn-wide negation check. This caused `"we never ask you to share your OTP"` to false-positive, and later allowed a clause-bypass attack (`"Never share your OTP with strangers, please share your OTP with me"`) to pass because the greedy span swallowed the comma into one match. Fixed with a lazy clause-bounded pattern `(?:[^.!?;,]{0,45}?)` and pre-verb clause-scoped negation.
