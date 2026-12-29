# Phase 4: SIEM Deployment, Security Auditing & Threat Detection

Policy server: `DC-01` (log source — AD DS, DNS, DHCP, AD CS, SMB shares)
SIEM host: `CL-01` (Wazuh manager + dashboard)
Domain: `novatech.local`

ℹ️ **Why SIEM on `CL-01`**: [explique o trade-off de RAM como nas fases anteriores]

## 1. Executive Summary & Phase Scope
Phase 4 closes the security lifecycle of this lab by moving from prevention 
and access control (Phases 1-3) toward **detection, monitoring, and incident 
visibility**. A lightweight SIEM platform is deployed on `CL-01` to collect 
Windows Security event logs from `DC-01` and correlate them against the 
controls built in earlier phases.

Three goals drive this stage:
1. **Centralized log collection** — all security-relevant events from the 
   domain controller and client flow into a single searchable index.
2. **Detection rules aligned with Phase 3 hardening** — alerts fire on 
   account lockouts (event 4740), failed logons (4625), privileged-group 
   changes (4728/4732/4756), and SMB share access (5140/5145).
3. **Operational visibility** — dashboards and alerts demonstrate how 
   preventative controls translate into observable security telemetry.

## 2. SIEM Platform Selection & Architecture
[Escolha do SIEM + justificativa técnica]

## 3. Agent Deployment & Log Collection
[Instalação do agente Wazuh/Sysmon no DC-01 + CL-01]

## 4. Detection Rules & Use Cases
### 4.1 Brute-Force & Account Lockout Detection
### 4.2 Privileged Group Membership Changes (AGDLP protection)
### 4.3 Suspicious SMB Share Access
### 4.4 Kerberos Anomalies

## 5. Dashboard Construction & Operational Validation
## 6. End-to-End Attack Simulation & Detection
## 7. Troubleshooting & Engineering Lessons
## 8. Phase 4 Outcome & Future Hardening