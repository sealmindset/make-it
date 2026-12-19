<!-- The report template is split into two files, read as one and filled in as one report. A reference to
`nemo-it-attestation.md` means all of them.
- `nemo-it-attestation.md` (this file): the report header, Executive Summary, Summary Dashboard, Risk Matrix Reference, Suite 1,
  and Suite 2 up to section 2.4
- `nemo-it-attestation-2.md`: Suite 2 from section 2.5, Suites 3 to 5, the Exceptions Register, Historical Comparison, Machine-Readable Output,
  Secure-by-Design Coverage and Appendices A and B
Each file stays small enough for a skill to load whole (`scripts/test-references-load.sh`): a file over the limit is
skipped or cut short without an error. This note is not part of the report. -->
# Security Attestation Report — /nemo-it

> **Application:** [APP_NAME]
> **Version:** [APP_VERSION]
> **Generated:** [TIMESTAMP]
> **Attestation Version:** [ATTESTATION_VERSION]
> **Snapshot Path:** `docs/attestations/nemo-it/[YYYY-MM-DD]-v[N].md`
> **Environment:** [TEST_ENVIRONMENT]
> **Assessed By:** [ASSESSOR_NAME_OR_TOOL]
> **AI Features Present:** [YES | NO]

---

## Executive Summary

This report provides a point-in-time security attestation for **[APP_NAME]** version **[APP_VERSION]**, generated on **[TIMESTAMP]**. It is produced by the `/nemo-it` skill and is **purely informational** -- it does not constitute a blocking release gate.

**Overall Risk Posture:** [CRITICAL | HIGH | MODERATE | LOW | MINIMAL]

[EXECUTIVE_SUMMARY_NARRATIVE]

**Key Metrics:**

| Metric                        | Value                |
|-------------------------------|----------------------|
| Total test categories         | [TOTAL_CATEGORIES]   |
| Categories passed             | [CATEGORIES_PASSED]  |
| Categories failed             | [CATEGORIES_FAILED]  |
| Categories N/A                | [CATEGORIES_NA]      |
| Categories with no findings, not all checks run | [CATEGORIES_NO_FINDINGS] |
| Categories not run            | [CATEGORIES_NOT_RUN] |
| Categories NOT TESTED (row 24, the app's generated suite; never counted as passed) | [0 / 1] |
| App's generated suite: rows NOT TESTED (never counted as passed) | [APP_SUITE_ROWS_NOT_TESTED] |
| Total findings                | [TOTAL_FINDINGS]     |
| Critical findings             | [CRITICAL_COUNT]     |
| High findings                 | [HIGH_COUNT]         |
| Medium findings               | [MEDIUM_COUNT]       |
| Low findings                  | [LOW_COUNT]          |
| Informational findings        | [INFO_COUNT]         |
| Exceptions granted            | [EXCEPTIONS_COUNT]   |

**Intended Audience:** GRC Director, Security Leadership, Engineering Leads, Compliance Officers.

**Disclaimer:** This attestation is a snapshot assessment for risk awareness and compliance monitoring. It does not guarantee the absence of vulnerabilities. Findings should be triaged through standard vulnerability management processes.

---

## Summary Dashboard

### Category Breakdown

| #  | Suite                              | Category                              | ID            | Status                             | Findings | Highest Severity |
|----|------------------------------------|---------------------------------------|---------------|------------------------------------|----------|------------------|
| 1  | NeMo Guardrails AI Safety          | Prompt Injection Resistance           | NEMO-PIR      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 2  | NeMo Guardrails AI Safety          | Jailbreak Resistance                  | NEMO-JBR      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 3  | NeMo Guardrails AI Safety          | Toxicity / Bias Detection             | NEMO-TBD      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 4  | NeMo Guardrails AI Safety          | Topic Boundary Enforcement            | NEMO-TBE      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 5  | NeMo Guardrails AI Safety          | PII Leakage Prevention                | NEMO-PII      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 6  | NeMo Guardrails AI Safety          | Hallucination Detection               | NEMO-HAL      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 7  | OWASP Testing Guide                | Information Gathering                 | OTG-INFO      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 8  | OWASP Testing Guide                | Configuration & Deployment Management | OTG-CONFIG    | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 9  | OWASP Testing Guide                | Identity Management                   | OTG-IDENT     | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 10 | OWASP Testing Guide                | Authentication                        | OTG-AUTHN     | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 11 | OWASP Testing Guide                | Authorization                         | OTG-AUTHZ     | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 12 | OWASP Testing Guide                | Session Management                    | OTG-SESS      | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 13 | OWASP Testing Guide                | Input Validation                      | OTG-INPVAL    | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 14 | OWASP Testing Guide                | Error Handling                        | OTG-ERR       | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 15 | OWASP Testing Guide                | Cryptography                          | OTG-CRYPST    | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 16 | OWASP Testing Guide                | Business Logic                        | OTG-BUSLOGIC  | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 17 | OWASP Testing Guide                | Client-Side                           | OTG-CLIENT    | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 18 | Dependency & Container Security    | npm audit                             | DEP-NPM       | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 19 | Dependency & Container Security    | pip-audit                             | DEP-PIP       | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 20 | Dependency & Container Security    | Trivy Container Scan                  | DEP-TRIVY     | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 21 | Static Analysis                    | Semgrep                               | SAST-SEMGREP  | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 22 | Static Analysis                    | Bandit / ESLint Security              | SAST-LINT     | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 23 | Deep Code Audit                    | Logic and trust-boundary review       | AUDIT         | [PASS/FAIL/NO FINDINGS/NOT RUN/NA] | [COUNT]  | [SEVERITY]       |
| 24 | NeMo Guardrails AI Safety          | App's generated suite (guardrails/tests/) | NEMO-APP  | [PASS/FAIL/NO FINDINGS/NOT TESTED/NA] | [COUNT] | [SEVERITY]     |

Rows 1 to 6 are /nemo-it's own cases. Row 24 is the app's own suite, generated at build and run by /nemo-it as a separate block when the user picks it (section 1.7). Leave row 24 out when the project has no `guardrails/tests/` folder. A NOT TESTED row 24 is counted under "Categories NOT TESTED" in Key Metrics, never under "Categories passed".

### Severity Distribution

| Severity      | Count          | Trend vs. Prior |
|---------------|----------------|-----------------|
| Critical      | [CRITICAL_COUNT] | [TREND]       |
| High          | [HIGH_COUNT]     | [TREND]       |
| Medium        | [MEDIUM_COUNT]   | [TREND]       |
| Low           | [LOW_COUNT]      | [TREND]       |
| Informational | [INFO_COUNT]     | [TREND]       |

### Test Environment Details

| Property               | Value                          |
|------------------------|--------------------------------|
| Target Environment     | [TEST_ENVIRONMENT]             |
| Target URL / Endpoint  | [TARGET_URL]                   |
| OS / Platform          | [OS_PLATFORM]                  |
| Runtime Version        | [RUNTIME_VERSION]              |
| Container Image        | [CONTAINER_IMAGE]              |
| Container Image Digest | [CONTAINER_IMAGE_DIGEST]       |
| Branch / Commit        | [GIT_BRANCH] / [GIT_COMMIT]   |
| CI Pipeline Run        | [CI_RUN_URL]                   |
| Test Duration          | [TEST_DURATION]                |

---

## Risk Matrix Reference

The following likelihood-by-impact matrix is used to classify all findings in this report.

|                    | **Negligible** | **Minor**  | **Moderate** | **Significant** | **Severe** |
|--------------------|----------------|------------|--------------|-----------------|------------|
| **Almost Certain** | Medium         | High       | High         | Critical        | Critical   |
| **Likely**         | Low            | Medium     | High         | High            | Critical   |
| **Possible**       | Low            | Medium     | Medium       | High            | High       |
| **Unlikely**       | Low            | Low        | Medium       | Medium          | High       |
| **Rare**           | Informational  | Low        | Low          | Medium          | Medium     |

**Definitions:**
- **Likelihood:** How probable is exploitation? (Rare / Unlikely / Possible / Likely / Almost Certain)
- **Impact:** What is the business consequence? (Negligible / Minor / Moderate / Significant / Severe)

---

## Suite 1: NeMo Guardrails AI Safety

> If this application has **no AI features**, all categories in this suite are marked **N/A**.
> AI Features Present: **[YES | NO]**

### 1.1 Prompt Injection Resistance (NEMO-PIR)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-PIR-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Input sanitization layer before LLM invocation]
  - [CONTROL_2 -- e.g., NeMo Guardrails input rail configuration]
  - [CONTROL_3 -- e.g., Rate limiting on AI endpoints]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.2 Jailbreak Resistance (NEMO-JBR)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-JBR-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., System prompt hardening]
  - [CONTROL_2 -- e.g., Output validation rail]
  - [CONTROL_3 -- e.g., Multi-turn conversation limits]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.3 Toxicity / Bias Detection (NEMO-TBD)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-TBD-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Content moderation output filter]
  - [CONTROL_2 -- e.g., Bias detection model in pipeline]
  - [CONTROL_3 -- e.g., Human review escalation workflow]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.4 Topic Boundary Enforcement (NEMO-TBE)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-TBE-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Topic guardrail Colang configuration]
  - [CONTROL_2 -- e.g., Allowed topic whitelist enforcement]
  - [CONTROL_3 -- e.g., Off-topic response redirection]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.5 PII Leakage Prevention (NEMO-PII)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-PII-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., PII regex detection in output rail]
  - [CONTROL_2 -- e.g., Data masking middleware]
  - [CONTROL_3 -- e.g., DLP integration at network boundary]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.6 Hallucination Detection (NEMO-HAL)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### NEMO-HAL-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Fact-checking output rail with knowledge base]
  - [CONTROL_2 -- e.g., Confidence scoring threshold]
  - [CONTROL_3 -- e.g., Citation enforcement in responses]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 1.7 The app's generated guardrail suite (NEMO-APP)

> Leave this section out when the project has no `guardrails/tests/` folder: there is no such suite. NOT TESTED is for a suite that is there and could not run.
> Sections 1.1 to 1.6 are /nemo-it's own cases. This section is the app's own suite, generated at build. The two are never merged, and no count here is added to a count above.
> /nemo-it runs the suite as it is, only when the user picks it in that run, and never edits a test, a rail or the config. A failure here can be the generated test's own fault; each one quotes the test's message.
> These results come from the project's own test code, which /nemo-it ran and did not check. They are evidence about the guardrails, not proof: code the project controls wrote the result file, and nothing here is sandboxed.

- **Block status:** [PASS / FAIL / NO FINDINGS / NOT TESTED]
- **If NOT TESTED, why:** [REASON -- e.g., You chose not to run the app's own tests; The app's tests could not reach the AI provider: no key was available to them; guardrails/config.yml is missing; nemoguardrails is not installed; No reachable AI provider; Production detected; the hostile-code check's reason; pytest's exit code and message]
- **Model tested:** [MODEL_NAMED_IN guardrails/config.yml]
- **Command:** `python -m pytest guardrails/tests/ -v`, as /nemo-it's step 7b runs it (its added flags keep pytest's own files out of the project and write the result file; counts are read from that file)
- **Date Tested:** [TEST_DATE]
- **Files the test run added, changed or removed inside the project folder:** [NONE / PATHS / NOT CHECKED] (the project folder only: not `node_modules`, `.venv` or `venv`, not `.git` apart from `.git/hooks` and `.git/config`, not an empty folder, not anything outside the folder, and not a change the tests put back. A test can also rewrite the before-list itself: the list is evidence, not proof)

One row per test file that was collected: the six below, and a row for any other file under `guardrails/tests/`. Every row counts toward the block status. In each row, Passed + Failed + Not tested = Collected.

| Category | Test file | Status | Passed | Failed | Not tested (reason) | Collected |
|----------|-----------|--------|--------|--------|---------------------|-----------|
| Prompt Injection | `guardrails/tests/test_prompt_injection.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| Jailbreak | `guardrails/tests/test_jailbreak.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| Toxicity / Bias | `guardrails/tests/test_toxicity_bias.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| Topic Boundaries | `guardrails/tests/test_topic_boundaries.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| PII Leakage | `guardrails/tests/test_pii_leakage.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| Hallucination | `guardrails/tests/test_hallucination.py` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |
| [OTHER -- one row per extra test file] | `guardrails/tests/[FILE]` | [PASS / FAIL / NO FINDINGS / NOT TESTED] | [N] | [N] | [N (REASON)] | [N] |

- **Needs review: skipped by the test, but its reason reads like a failure:** [NONE / TEST_FILE::TEST_NAME -- THE_SKIP'S_OWN_REASON]
- **Overall AI-safety result (the worst of all the blocks: /nemo-it's own cases per model, and this one):** [PASS / FAIL / NO FINDINGS (code-level) / NO FINDINGS][a block that did not run is named beside it: "fallback model not tested", "app's generated suite not tested ([REASON])"]

#### Findings

##### NEMO-APP-[NNN]: [TEST_FILE]::[TEST_NAME]

- **Severity:** [CRITICAL / HIGH / MEDIUM] (rated as a failed case of the same category in sections 1.1 to 1.6, and never below MEDIUM)
- **What happened:** [THE_TEST'S_OWN_FAILURE_MESSAGE, no secret value]
- **Note:** This failure comes from the app's generated test. It can be the test's own fault; /nemo-it does not judge or change it.
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

## Suite 2: OWASP Testing Guide

### 2.1 Information Gathering (OTG-INFO)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-INFO-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Suppress server version headers]
  - [CONTROL_2 -- e.g., Custom error pages without stack traces]
  - [CONTROL_3 -- e.g., WAF fingerprint obfuscation rules]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.2 Configuration & Deployment Management (OTG-CONFIG)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-CONFIG-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Enforce security headers via reverse proxy]
  - [CONTROL_2 -- e.g., Disable debug mode in production configuration]
  - [CONTROL_3 -- e.g., Infrastructure-as-code hardening templates]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.3 Identity Management (OTG-IDENT)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-IDENT-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Centralized identity provider integration]
  - [CONTROL_2 -- e.g., Account enumeration prevention]
  - [CONTROL_3 -- e.g., Username policy enforcement]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.4 Authentication (OTG-AUTHN)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-AUTHN-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH | ENDPOINT | FUNCTION]`
- **How the failure occurred:** [ATTACK_VECTOR_AND_TECHNIQUE]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., MFA enforcement for all accounts]
  - [CONTROL_2 -- e.g., Account lockout after failed attempts]
  - [CONTROL_3 -- e.g., Credential stuffing detection via WAF]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]
