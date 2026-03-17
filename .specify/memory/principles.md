<!--
  Sync Impact Report
  ==================
  Version change: N/A (initial) → 1.0.0
  Modified principles: N/A (initial creation)
  Added sections:
    - Architecture Principle 1: Design for Simplicity
    - Architecture Principle 2: Secure by Default
    - Architecture Principle 3: Instrument for Observability
    - Architecture Principle 4: Establish Resource Identity
      and Accountability
    - Code Principle 1: Leverage Verified Modules
    - Code Principle 2: Validate Before Deployment
    - Code Principle 3: Write Secure Code by Default
    - Code Principle 4: Manage State with Care and Isolation
    - Implementation Approach 1: Progressive Complexity
    - Implementation Approach 2: Environment-Appropriate Isolation
    - Implementation Approach 3: Production Readiness
    - Governance section (full)
  Removed sections: N/A
  Templates requiring updates:
    - .specify/templates/plan-template.md ✅ no update needed
      (Principles Check section is dynamic)
    - .specify/templates/spec-template.md ✅ no update needed
      (scope/requirements aligned)
    - .specify/templates/tasks-template.md ✅ no update needed
      (tier-based structure compatible)
  Follow-up TODOs: None
-->

# Three-Tier AWS Application Infrastructure Principles

## Cloud Architecture Principles

### Design for Simplicity

A three-tier application spanning dev, qa, and prod environments
creates significant surface area for operational complexity.
Every additional component increases maintenance burden, blast
radius, and cost. Infrastructure MUST favor the simplest
architecture that satisfies requirements for each environment.
Complexity MUST be justified by a documented business or
technical need—never introduced speculatively.

- **Baseline** (dev): Single-zone deployments, minimal
  redundancy, smallest viable instance sizes. The frontend,
  backend, and database tiers each use the fewest resources
  needed for functional development and testing.
- **Enhanced** (qa/prod): Multi-zone deployments and
  right-sized resources added only where availability or
  performance requirements demand it. Each tier scales
  independently based on measured load, not projected guesses.

### Secure by Default

The three-tier architecture inherently creates trust boundaries
between the frontend (public-facing), backend (application
logic), and database (persistent data) tiers. Security controls
MUST enforce these boundaries at every layer. No resource may
be deployed with open or permissive access; least-privilege
MUST be the starting posture, with exceptions explicitly
documented and approved.

- **Baseline** (dev): Network segmentation between tiers using
  security groups and private subnets. Database tier accepts
  connections only from the backend tier. Encryption in transit
  for all inter-tier communication. No public access to backend
  or database tiers.
- **Enhanced** (qa/prod): All Baseline controls plus encryption
  at rest for all data stores, secrets management for
  credentials and API keys, IAM roles with scoped policies per
  tier, and automated security scanning integrated into the
  deployment pipeline.

### Instrument for Observability

With three application tiers across three environments,
diagnosing failures requires clear visibility into each tier's
health and the interactions between them. Infrastructure MUST
provide the telemetry needed to detect, diagnose, and resolve
issues without requiring ad-hoc access to running systems.
Observability investment MUST scale with environment
criticality.

- **Baseline** (dev): Cloud-native logging enabled for all
  tiers. Health checks configured on frontend and backend load
  balancers. Basic resource-level metrics (CPU, memory, disk)
  available through the cloud provider's default monitoring.
- **Enhanced** (qa/prod): All Baseline capabilities plus
  centralized log aggregation, custom application metrics,
  cross-tier request tracing, and alerting rules for SLO
  breaches. Production MUST have dashboards covering all three
  tiers with defined escalation paths for critical alerts.

### Establish Resource Identity and Accountability

Nine distinct deployment targets (three tiers × three
environments) require consistent, unambiguous resource
identification. Every provisioned resource MUST be traceable
to its environment, tier, owning team, and purpose through a
mandatory tagging and naming strategy. This enables accurate
cost attribution, incident response, and lifecycle management.

- **Baseline** (dev): Consistent naming convention encoding
  environment and tier (e.g., `dev-frontend-*`,
  `dev-backend-*`, `dev-database-*`). Minimum required tags:
  `Environment`, `Tier`, `ManagedBy`.
- **Enhanced** (qa/prod): All Baseline conventions plus
  additional tags for cost center, data classification, and
  backup policy. Automated tag enforcement through policy-as-code.
  Production resources MUST include an owner contact tag for
  incident escalation.

## IaC Code Principles

### Leverage Verified Modules

With three tiers replicated across three environments,
duplicating resource definitions leads to configuration drift
and maintenance overhead. Infrastructure code MUST prefer
reusable, version-pinned modules over inline resource
declarations. The project's `modules/` directory MUST contain
shared modules for each tier (frontend, backend, database) and
cross-cutting concerns (networking, security). Community modules
from the Terraform Registry (e.g., `terraform-aws-modules`)
SHOULD be evaluated before writing custom implementations.

- Pin module versions with exact constraints (`= X.Y.Z`) in
  production and qa environments. Module versions are NOT
  captured in `.terraform.lock.hcl`; exact pinning is the only
  reliable reproducibility mechanism.
- Dev environments MAY use compatible version constraints
  (`~> X.Y`) to facilitate testing of module upgrades before
  promoting to qa and prod.
- Common resources shared across environments MUST reside in a
  dedicated `common/` directory and be referenced by each
  environment's configuration.

### Validate Before Deployment

Infrastructure code MUST pass validation gates before any
deployment to any environment. Errors caught in code review
cost a fraction of errors caught in production. Validation
MUST be layered: syntax checking, static analysis, security
scanning, and plan review.

- Run `terraform validate` after every tier or module change
  to catch syntax and reference errors immediately.
- Run `terraform fmt -check` to enforce consistent code style
  across all contributors.
- Run static security analysis (Checkov or equivalent) to
  detect misconfigurations such as open security groups,
  unencrypted storage, or overly permissive IAM policies.
- Run `terraform plan` with the target environment's variable
  file and review the changeset before applying. No
  infrastructure change may be applied without a reviewed plan.

### Write Secure Code by Default

Terraform code MUST treat security as a default property, not
an afterthought. Sensitive values (database passwords, API
keys, certificates) MUST never appear in plain text in `.tf`
files, `.tfvars` files, or state outputs. Resource
configurations MUST default to the most restrictive posture
and explicitly open access only where justified.

- Mark all sensitive variables and outputs with
  `sensitive = true` in Terraform declarations.
- Use a secrets manager or environment variables to inject
  credentials at plan/apply time—never commit secrets to
  version control.
- Default security group rules MUST deny all traffic; allow
  rules are added explicitly per documented requirement.
- Backend and database tier resources MUST be placed in
  private subnets with no direct internet access by default.

### Manage State with Care and Isolation

Terraform state contains the full representation of deployed
infrastructure, including sensitive values. State files MUST
be stored remotely with encryption, access controls, and
locking enabled. Each environment (dev, qa, prod) MUST
maintain a separate state file to prevent cross-environment
blast radius and enable independent deployment lifecycles.

- Use a remote backend (S3 + DynamoDB) with server-side
  encryption and bucket versioning for state storage.
- Each environment folder (`environments/dev/`,
  `environments/qa/`, `environments/prod/`) MUST configure its
  own backend key to ensure complete state isolation.
- State locking MUST be enabled to prevent concurrent
  operations that could corrupt infrastructure state.
- Access to production state MUST be restricted to authorized
  principals only; dev and qa state MAY have broader team
  access for development velocity.

## Implementation Approaches

### Progressive Complexity

Infrastructure changes MUST flow through environments in
order: dev → qa → prod. Each environment serves a distinct
validation purpose in this pipeline. Dev validates functional
correctness and basic configuration. QA validates production
readiness under realistic conditions. Prod receives only
changes that have passed both prior stages. Skipping
environments is prohibited for any change that modifies
resource topology or security boundaries.

- **Dev**: Rapid iteration with minimal approval gates.
  Single-zone deployments, smallest instance sizes, relaxed
  scaling thresholds. Cost optimization takes priority over
  resilience. Serves as the first feedback loop for module
  changes and new resource additions.
- **QA**: Production-mirrored architecture at reduced scale.
  Multi-zone deployments, production-equivalent security
  controls, realistic data volumes for integration testing.
  Changes require plan review before apply.
- **Prod**: Full-scale deployment with all Enhanced controls
  active. Changes require reviewed plan, security scan
  clearance, and explicit approval. Deployment windows and
  rollback procedures MUST be documented.

### Environment-Appropriate Isolation

Each environment MUST be fully isolated at the infrastructure
level to prevent accidental cross-environment impact. Isolation
is achieved through separate directory structures, separate
state files, separate network boundaries, and separate IAM
boundaries. Shared modules provide consistency without coupling.

- Each environment lives in its own directory
  (`environments/dev/`, `environments/qa/`,
  `environments/prod/`) with its own provider configuration,
  backend configuration, and variable definitions.
- Modules in the `modules/` directory are consumed by all
  environments but MUST NOT contain environment-specific logic.
  Environment variance is expressed through input variables.
- Common foundational resources (e.g., shared IAM policies,
  organization-level configurations) reside in `common/` and
  are referenced where needed.
- Network isolation MUST ensure that no traffic path exists
  between environments unless explicitly architected and
  documented (e.g., shared CI/CD access).

### Production Readiness

Before any infrastructure is considered production-ready, it
MUST satisfy a defined readiness criteria set that validates
security, observability, reliability, and operational maturity.
This approach ensures that the gap between qa-validated and
prod-deployed infrastructure is minimal and well-understood.

- All three tiers (frontend, backend, database) MUST pass
  security scanning with no CRITICAL or HIGH findings.
- Monitoring and alerting MUST be configured for each tier
  with defined response procedures.
- Backup and recovery procedures MUST be documented and
  tested for the database tier.
- Deployment and rollback runbooks MUST exist before the
  first production apply.
- Cost estimates MUST be reviewed and approved before
  production deployment.

## Governance

**Authority and Precedence**: These principles represent the
foundational governance for all three-tier application
infrastructure development across dev, qa, and prod
environments. They supersede individual preferences, tactical
decisions, and conflicting guidance. When a decision is
ambiguous, these principles guide the resolution.

**Compliance and Accountability**: All infrastructure
specifications, implementation plans, and generated Terraform
code MUST demonstrate alignment with these principles. Code
reviews and automated checks (security scanning, validation
gates) verify ongoing compliance. Non-compliant code MUST NOT
be merged or applied.

**Justification for Complexity**: Architectural decisions that
extend beyond Baseline patterns require documented justification
explaining the business or technical need. Dev environments
MUST remain simple; qa environments mirror production controls
at reduced scale; prod environments justify added complexity
with measured requirements.

**Deviation and Exception Process**: Deviations from these
principles require explicit acknowledgment, documented
rationale, and appropriate approval. Exceptions are tracked
and periodically reviewed for patterns suggesting principle
amendments.

**Amendment and Evolution**: These principles evolve as project
requirements, technology capabilities, and operational
experience change. Amendments follow semantic versioning:
MAJOR for backward-incompatible governance changes or principle
removals, MINOR for new principles or materially expanded
guidance, PATCH for clarifications and wording refinements.
Amendments require stakeholder review and include migration
guidance when impacting existing infrastructure.

**Relationship to Operational Guidance**: These principles
establish WHAT outcomes are required and WHY they matter.
Operational guidance in project documentation addresses
day-to-day HOW. Principles remain stable; operational guidance
adapts more frequently to tooling and process changes.

**Version**: 1.0.0 | **Ratified**: 2026-02-20 | **Last Amended**: 2026-02-20
