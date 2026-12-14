# Security Attestation Report — /nemo-it -- part 2 of 2

Continues `nemo-it-attestation.md` (same folder), which says how the two files fit together. This file holds the rest of the report template, from section 2.5 (Authorization) of Suite 2 to Appendix B. Fill it in the same way and write it into the same report, straight after section 2.4: this heading and note are not part of the report.

---

### 2.5 Authorization (OTG-AUTHZ)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-AUTHZ-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., RBAC policy enforcement at API gateway]
  - [CONTROL_2 -- e.g., IDOR protection via indirect references]
  - [CONTROL_3 -- e.g., Privilege escalation monitoring alerts]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.6 Session Management (OTG-SESS)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-SESS-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Secure cookie attributes (HttpOnly, Secure, SameSite)]
  - [CONTROL_2 -- e.g., Session timeout enforcement]
  - [CONTROL_3 -- e.g., Session fixation protection via token rotation]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.7 Input Validation (OTG-INPVAL)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-INPVAL-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Server-side input validation and sanitization]
  - [CONTROL_2 -- e.g., WAF rules for XSS/SQLi/command injection patterns]
  - [CONTROL_3 -- e.g., Parameterized queries for all database access]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.8 Error Handling (OTG-ERR)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-ERR-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Centralized error handling middleware]
  - [CONTROL_2 -- e.g., Generic error responses in production]
  - [CONTROL_3 -- e.g., Error logging to SIEM without client exposure]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.9 Cryptography (OTG-CRYPST)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-CRYPST-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Enforce TLS 1.2+ with strong cipher suites]
  - [CONTROL_2 -- e.g., Key management via HSM or cloud KMS]
  - [CONTROL_3 -- e.g., Certificate pinning for critical endpoints]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.10 Business Logic (OTG-BUSLOGIC)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-BUSLOGIC-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Workflow state machine enforcement]
  - [CONTROL_2 -- e.g., Server-side business rule validation]
  - [CONTROL_3 -- e.g., Anomaly detection on transaction patterns]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 2.11 Client-Side (OTG-CLIENT)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tests Run:** [TEST_COUNT]
- **Tests Passed:** [TESTS_PASSED]
- **Findings:** [FINDING_COUNT]

#### Findings

##### OTG-CLIENT-[NNN]: [FINDING_TITLE]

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
  - [CONTROL_1 -- e.g., Content Security Policy (CSP) headers]
  - [CONTROL_2 -- e.g., Subresource Integrity (SRI) for external scripts]
  - [CONTROL_3 -- e.g., DOM-based XSS prevention via trusted types]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

## Suite 3: Dependency & Container Security

### 3.1 npm audit (DEP-NPM)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tool Version:** [NPM_AUDIT_VERSION]
- **Total Dependencies Scanned:** [DEP_COUNT]
- **Findings:** [FINDING_COUNT]

#### Findings

##### DEP-NPM-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION -- e.g., CVE identifier, affected package, vulnerable version range]
- **Where it occurred:** `[PACKAGE_NAME@VERSION]` in `[LOCKFILE_PATH]`
- **How the failure occurred:** [VULNERABILITY_TYPE -- e.g., prototype pollution, ReDoS, path traversal]
- **Root cause analysis:** [ROOT_CAUSE -- e.g., transitive dependency from package X]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Upgrade to patched version]
  - [CONTROL_2 -- e.g., Override resolution in package.json]
  - [CONTROL_3 -- e.g., WAF rule to block exploitation pattern]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 3.2 pip-audit (DEP-PIP)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tool Version:** [PIP_AUDIT_VERSION]
- **Total Dependencies Scanned:** [DEP_COUNT]
- **Findings:** [FINDING_COUNT]

#### Findings

##### DEP-PIP-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION -- e.g., CVE identifier, affected package, vulnerable version range]
- **Where it occurred:** `[PACKAGE_NAME==VERSION]` in `[REQUIREMENTS_PATH]`
- **How the failure occurred:** [VULNERABILITY_TYPE -- e.g., deserialization flaw, SSRF, arbitrary code execution]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Pin to patched version]
  - [CONTROL_2 -- e.g., Network segmentation to limit blast radius]
  - [CONTROL_3 -- e.g., Runtime application self-protection (RASP)]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 3.3 Trivy Container Scan (DEP-TRIVY)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tool Version:** [TRIVY_VERSION]
- **Image Scanned:** [CONTAINER_IMAGE]
- **OS Packages Scanned:** [OS_PKG_COUNT]
- **Language Packages Scanned:** [LANG_PKG_COUNT]
- **Findings:** [FINDING_COUNT]

#### Findings

##### DEP-TRIVY-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **What happened:** [DETAILED_DESCRIPTION -- e.g., CVE identifier, affected OS/language package, fixed version if available]
- **Where it occurred:** `[PACKAGE_NAME]` in `[IMAGE_LAYER]`
- **How the failure occurred:** [VULNERABILITY_TYPE -- e.g., privilege escalation, RCE, information disclosure]
- **Root cause analysis:** [ROOT_CAUSE -- e.g., outdated base image, unpatched OS library]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Rebuild with updated base image]
  - [CONTROL_2 -- e.g., Use distroless or minimal base image]
  - [CONTROL_3 -- e.g., Runtime container security monitoring]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

## Suite 4: Static Analysis

### 4.1 Semgrep (SAST-SEMGREP)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tool Version:** [SEMGREP_VERSION]
- **Rulesets Used:** [RULESET_LIST]
- **Files Scanned:** [FILE_COUNT]
- **Findings:** [FINDING_COUNT]

#### Findings

##### SAST-SEMGREP-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **Rule ID:** [SEMGREP_RULE_ID]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH]:[LINE_NUMBER]` in function `[FUNCTION_NAME]`
- **How the failure occurred:** [CODE_PATTERN_AND_RISK -- e.g., hardcoded secret, unsafe deserialization, SQL concatenation]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Secret scanning in CI/CD pipeline]
  - [CONTROL_2 -- e.g., Code refactoring to use safe API]
  - [CONTROL_3 -- e.g., Pre-commit hook enforcement]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

### 4.2 Bandit / ESLint Security (SAST-LINT)

- **Status:** [PASS / FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Tool Version:** [BANDIT_OR_ESLINT_VERSION]
- **Plugins / Configs:** [PLUGIN_LIST -- e.g., eslint-plugin-security, bandit default profile]
- **Files Scanned:** [FILE_COUNT]
- **Findings:** [FINDING_COUNT]

#### Findings

##### SAST-LINT-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFO]
- **Rule ID:** [LINT_RULE_ID]
- **What happened:** [DETAILED_DESCRIPTION]
- **Where it occurred:** `[FILE_PATH]:[LINE_NUMBER]` in function `[FUNCTION_NAME]`
- **How the failure occurred:** [CODE_PATTERN_AND_RISK -- e.g., eval usage, subprocess shell=True, non-literal regex]
- **Root cause analysis:** [ROOT_CAUSE]
- **Risk matrix entry:**
  - Likelihood: [LIKELIHOOD]
  - Impact: [IMPACT]
  - Risk Level: **[RISK_LEVEL]**
- **Compensating controls:**
  - [CONTROL_1 -- e.g., Replace unsafe function with safe alternative]
  - [CONTROL_2 -- e.g., Input validation before dynamic evaluation]
  - [CONTROL_3 -- e.g., Sandbox execution environment]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [LINK_OR_REFERENCE_TO_RAW_OUTPUT]

---

## Suite 5: Deep Code Audit

### 5.1 Logic and trust-boundary review (AUDIT)

- **Status:** [FAIL / NO FINDINGS / NOT RUN / NA]
- **Date Tested:** [TEST_DATE]
- **Method:** security-audit skill (Cloudflare, vendored at [VENDORED_COMMIT]), profile [quick / standard / deep]
- **Commit audited:** [SOURCE_REF]
- **Run folder:** [AUDIT_RUN_DIR]
- **Agents used:** [AGENT_COUNT]
- **Records:** [CONFIRMED_COUNT] confirmed, [NEEDS_VALIDATION_COUNT] need validation, [REJECTED_COUNT] ruled out
- **Coverage:** [COVERAGE_STATEMENT_FROM_REPORT -- partial for a quick or scoped run; the reason when it did not finish]

#### Findings

##### AUDIT-[NNN]: [FINDING_TITLE]

- **Severity:** [CRITICAL / HIGH / MEDIUM / LOW / INFORMATIONAL]
- **Fingerprint:** [RECORD_FINGERPRINT]
- **What:** [PLAIN_LANGUAGE_DESCRIPTION]
- **Where:** [FILE_PATH:LINE -- entry point to the line where the check is missing]
- **How:** [WHO_CAN_DO_IT, WHAT_THEY_SEND, WHAT_THEY_GET -- and the scanner that also reported it, if any]
- **Root cause:** [THE_RULE_THE_CODE_SHOULD_ENFORCE_AND_DOES_NOT]
- **Risk matrix:**
  - Likelihood: [1-5] -- [JUSTIFICATION]
  - Impact: [1-5] -- [JUSTIFICATION]
  - Risk Level: **[RISK_LEVEL]**
- **Remediation:** [SMALLEST_FIX_AND_THE_TEST_THAT_PROVES_IT]
- **Remediation type:** [PROGRAMMATIC_FIX | TECHNOLOGICAL_CONTROL | PROCESS_CONTROL | ACCEPT_RISK]
- **Evidence:** [AUDIT_RUN_DIR]/findings.json

### 5.2 Needs validation

Leads the audit could not settle from the code alone. They have no severity, are not counted above, and /fix-it does not act on them.

| Title | Where | The fact still unknown | Safe way to settle it |
|-------|-------|------------------------|-----------------------|
| [TITLE] | [FILE_PATH:LINE] | [UNRESOLVED_FACT] | [VALIDATION_PLAN] |

---

## Exceptions Register

Exceptions document accepted risks where findings will not be remediated within standard SLA timelines.

| Exception ID     | Finding ID          | Severity | Justification                  | Compensating Control           | Expiration Date     | Approved By        |
|------------------|---------------------|----------|--------------------------------|--------------------------------|---------------------|--------------------|
| [EXCEPTION_ID]   | [FINDING_ID]        | [SEV]    | [JUSTIFICATION]                | [COMPENSATING_CONTROL]         | [EXPIRATION_DATE]   | [APPROVER]         |

---

## Historical Comparison

| Metric              | Prior ([PRIOR_DATE]) | Current ([CURRENT_DATE]) | Delta   |
|---------------------|----------------------|--------------------------|---------|
| Total Findings      | [PRIOR_TOTAL]        | [CURRENT_TOTAL]          | [DELTA] |
| Critical            | [PRIOR_CRITICAL]     | [CURRENT_CRITICAL]       | [DELTA] |
| High                | [PRIOR_HIGH]         | [CURRENT_HIGH]           | [DELTA] |
| Medium              | [PRIOR_MEDIUM]       | [CURRENT_MEDIUM]         | [DELTA] |
| Low                 | [PRIOR_LOW]          | [CURRENT_LOW]            | [DELTA] |
| Informational       | [PRIOR_INFO]         | [CURRENT_INFO]           | [DELTA] |
| Open Exceptions     | [PRIOR_EXCEPTIONS]   | [CURRENT_EXCEPTIONS]     | [DELTA] |

---

## Machine-Readable Output (Optional)

If generated, machine-readable artifacts are stored alongside this attestation:

| Format    | File                                                            | Purpose                              |
|-----------|-----------------------------------------------------------------|--------------------------------------|
| JSON      | `docs/attestations/nemo-it/[YYYY-MM-DD]-v[N].json`             | Programmatic consumption, dashboards |
| JUnit XML | `docs/attestations/nemo-it/[YYYY-MM-DD]-v[N]-junit.xml`        | CI/CD integration, test reporting    |

---

## Secure-by-Design Coverage (/make-it Cross-Reference)

This section maps each finding to whether it **would have been prevented** if the application
had been built (or retrofitted) using the `/make-it` skill's guardrails. This helps teams
understand the value of secure-by-design practices vs. post-hoc scanning.

### Prevention Classification

| Classification | Meaning |
|---------------|---------|
| **Prevented by /make-it** | This finding would NOT exist in an app built by /make-it. The guardrail or safety control is built into the framework by default. |
| **Reduced by /make-it** | /make-it includes controls that reduce the severity or likelihood of this finding, but cannot fully eliminate it (e.g., dependency vulnerabilities that emerge after build time). |
| **Not covered by /make-it** | This is a net-new gap that /make-it does not currently address. Consider proposing an enhancement to the /make-it guardrails. |

### Finding Prevention Matrix

| Finding ID | Severity | Category | Prevention Status | /make-it Control |
|-----------|----------|----------|-------------------|-----------------|
| [FINDING_ID] | [SEV] | [CATEGORY] | [PREVENTED / REDUCED / NOT_COVERED] | [GUARDRAIL_REFERENCE or "N/A"] |

### AI Safety Prevention Summary (if AI features present)

| AI Safety Control | /make-it Provides | Status in This App |
|-------------------|-------------------|-------------------|
| Input sanitization (sanitizePromptInput) | Yes -- lib/ai/sanitize.ts, called by BaseAgent | [PRESENT / ABSENT] |
| Delimiter tags (`<user_input>`) | Yes -- all prompts use delimiter pattern | [PRESENT / ABSENT] |
| System prompt hardening (anti-injection) | Yes -- safety block appended to all agent prompts | [PRESENT / ABSENT] |
| Output validation (validateAgentOutput) | Yes -- lib/ai/validate.ts, schema + range checks | [PRESENT / ABSENT] |
| Output encoding (XSS prevention) | Yes -- escaped rendering, no dangerouslySetInnerHTML | [PRESENT / ABSENT] |
| AI rate limiting (per-user) | Yes -- lib/ai/rate-limit.ts middleware on AI routes | [PRESENT / ABSENT] |
| Prompt size validation | Yes -- enforced in BaseAgent before AI call | [PRESENT / ABSENT] |
| PII masking before AI submission | Yes -- lib/ai/pii-masker.ts with pseudonymization | [PRESENT / ABSENT] |
| AI error sanitization | Yes -- lib/ai/errors.ts, generic client messages | [PRESENT / ABSENT] |
| Conversation history limits | Yes -- AI_MAX_HISTORY_TURNS with server-side storage | [PRESENT / ABSENT] |
| NeMo Guardrails test suite | Yes -- 60 or more tests generated at build in guardrails/tests/; check AI09 confirms they exist and runs none of them; /fix-it runs them when it verifies a fix. /nemo-it runs them too when it has a live AI provider and the user picks it in that run: this attestation shows them in their own block (section 1.7), apart from /nemo-it's own cases. With no reachable AI provider, or read-only against a live system, /nemo-it's own cases are code-level checks (never a pass). Generated tests that were not picked or could not run are NOT TESTED | [PRESENT / ABSENT] |
| AI safety attestation | No -- /nemo-it writes it, in docs/attestations/nemo-it/ | [PRESENT / ABSENT] |

### Coverage Statistics

| Metric | Count | Percentage |
|--------|-------|-----------|
| Findings prevented by /make-it | [COUNT] | [PCT]% |
| Findings reduced by /make-it | [COUNT] | [PCT]% |
| Findings not covered by /make-it | [COUNT] | [PCT]% |
| Total findings | [TOTAL] | 100% |

> **Interpretation:** If [PCT_PREVENTED]% of findings would have been prevented by /make-it,
> this demonstrates the value of secure-by-design development practices. The remaining
> [PCT_NOT_COVERED]% represent areas where operational controls, dependency management,
> or /make-it enhancements are needed.

---

## Appendix A: Tool Versions and Configuration

| Tool            | Version              | Configuration / Rulesets                  |
|-----------------|----------------------|-------------------------------------------|
| NeMo Guardrails | [NEMO_VERSION]       | [NEMO_CONFIG_PATH]                        |
| OWASP ZAP / Manual | [ZAP_VERSION]     | [ZAP_POLICY]                              |
| npm audit       | [NPM_VERSION]        | [AUDIT_LEVEL]                             |
| pip-audit       | [PIP_AUDIT_VERSION]  | [PIP_AUDIT_FLAGS]                         |
| Trivy           | [TRIVY_VERSION]      | [TRIVY_FLAGS]                             |
| Semgrep         | [SEMGREP_VERSION]    | [SEMGREP_RULESETS]                        |
| Bandit          | [BANDIT_VERSION]     | [BANDIT_PROFILE]                          |
| ESLint          | [ESLINT_VERSION]     | [ESLINT_CONFIG_PATH]                      |

A tool that did not run shows **not run** and the reason in place of its version.

## Appendix B: Glossary

| Term                    | Definition                                                                                          |
|-------------------------|-----------------------------------------------------------------------------------------------------|
| Compensating Control    | An alternative safeguard that reduces risk when the primary control is not feasible                  |
| Programmatic Fix        | A code-level change that directly resolves the vulnerability                                        |
| Technological Control   | An infrastructure or platform-level control (WAF, DLP, RASP) that mitigates the risk               |
| Process Control         | An organizational procedure (review cadence, manual check) that reduces likelihood or impact        |
| Accept Risk             | Formal acknowledgment that the residual risk is within tolerance and no further action is planned    |
| PASS                    | Every check in the category ran, and none failed                                                    |
| NO FINDINGS             | Some checks in the category did not run; the ones that ran found nothing. Not a pass                |
| NOT RUN                 | No check in the category ran (tool missing or not picked, app not running, read-only scan); the reason is stated. Not a pass |
| NOT TESTED | The app's generated suite, one of its files or one of its cases did not run (not picked by the user, a missing file or tool, no reachable AI provider or no key available to the tests, read-only scan, a provider error); the reason is stated. Not a pass, and not a fail |
| N/A                     | Category is not applicable to this application (e.g., no AI features for NeMo suite)                |

---

*This attestation is informational only and does not constitute a release gate. It is intended to support GRC oversight and continuous risk monitoring. Findings should be triaged through the organization's standard vulnerability management process.*

*Template version: 1.3.0 | Skill: /nemo-it | Added: the app's generated guardrail suite as its own block (1.7), and the NOT TESTED status*
