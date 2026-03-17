# Infrastructure Specification: Three-Tier Application

**Spec ID**: `001-three-tier-app`
**Created**: 2026-02-20
**Status**: Draft
**Input**: User description: "I need infrastructure for my application. The frontend will be static. The backend is written in Node.js and I will be using PostgreSQL with it. Logging and monitoring are crucial. Application should have 99.95% uptime."

## Executive Summary *(mandatory)*

This specification defines the infrastructure requirements for a
three-tier web application consisting of a static frontend, a
Node.js backend API, and a PostgreSQL database. The infrastructure
spans three isolated environments (dev, qa, prod) with a 99.95%
uptime target for production. Centralized logging and monitoring
are first-class requirements across all tiers and environments.

## Problem Statement *(mandatory)*

### Current State

No cloud infrastructure exists for this application. The
application components (static frontend, Node.js backend,
PostgreSQL database) require a production-grade hosting platform
with environment isolation, observability, and high availability.

### Desired State

Cloud-managed infrastructure delivering a three-tier application
with environment-appropriate controls: minimal overhead for
development, production-mirrored validation in QA, and full
high-availability with comprehensive observability in production.
All infrastructure managed through Infrastructure as Code with
isolated state per environment.

### Business Impact

**Benefits**: 99.95% production uptime enables reliable user
experience; centralized logging and monitoring reduce mean time
to detection and resolution; environment isolation prevents
dev/qa incidents from affecting production; IaC enables
repeatable, auditable deployments.

**Risks if not implemented**: Manual infrastructure management
leads to configuration drift; lack of monitoring delays incident
response; missing environment isolation risks production
stability; absence of IaC prevents reproducible deployments.

## Clarifications

### Session 2026-02-20

- Q: Does the backend need outbound internet access to call external APIs? → A: Yes, the backend calls third-party APIs; outbound internet access from private subnets is required.
- Q: What is the production database backup retention period? → A: 1-day retention (minimal cost, covers immediate failures).
- Q: What compute approach for the Node.js backend? → A: Virtual machines (traditional, full control).
- Q: What is the log retention policy? → A: 30 days total (active only, delete after 30 days).

## Infrastructure Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Infrastructure MUST provide a virtual private
  network with public and private subnet tiers for network
  segmentation across at least two availability zones in
  production. Private subnets MUST have outbound internet
  access (via NAT gateway or equivalent) to enable backend
  communication with third-party APIs.
- **FR-002**: Infrastructure MUST provide object storage with
  content delivery network integration to serve the static
  frontend with low-latency global access.
- **FR-003**: Infrastructure MUST provide virtual machine-based
  compute resources capable of running Node.js backend services
  with auto-scaling based on load. Instances MUST be managed
  through an auto-scaling group with health checks.
- **FR-004**: Infrastructure MUST provide a managed relational
  database service running PostgreSQL with automated daily
  backups (1-day retention) and multi-zone redundancy in
  production.
- **FR-005**: Infrastructure MUST provide a load balancer in
  front of the backend compute tier with health checks and
  TLS termination.
- **FR-006**: Infrastructure MUST provide centralized log
  aggregation collecting logs from all three application tiers
  (frontend CDN access logs, backend application logs, database
  slow query and connection logs). Logs MUST be retained for
  30 days and automatically deleted thereafter.
- **FR-007**: Infrastructure MUST provide monitoring dashboards
  and alerting for infrastructure health metrics (CPU, memory,
  disk, network) and application-level metrics (request rate,
  error rate, latency) across all tiers.
- **FR-008**: Infrastructure MUST provide a secrets management
  service for storing database credentials, API keys, and
  other sensitive configuration.
- **FR-009**: Infrastructure MUST maintain three isolated
  environments (dev, qa, prod) with no shared network paths
  or state between them.
- **FR-010**: Infrastructure MUST provide DNS management for
  routing traffic to the frontend and backend tiers.

### Non-Functional Requirements

#### Performance

- Backend API response latency MUST be p95 < 200ms, p99 < 500ms
  under normal load.
- Static frontend assets MUST be served with p95 latency < 50ms
  via content delivery network.
- Database query response time MUST be p95 < 100ms for indexed
  queries.
- Backend compute tier MUST support at least 1,000 concurrent
  connections in production.

#### Availability

- Production environment MUST achieve 99.95% uptime measured
  over a 30-day rolling window (maximum 21.9 minutes downtime
  per month).
- Production database MUST be deployed across multiple
  availability zones with automatic failover.
- Production backend compute MUST run across at least two
  availability zones.
- Recovery Time Objective (RTO): < 1 hour for full service
  restoration in production.
- Recovery Point Objective (RPO): < 15 minutes for database
  data loss in production.
- Dev and QA environments: best-effort availability with no
  formal SLO; single-zone deployment acceptable.

#### Security

- All data at rest MUST be encrypted using AES-256 or equivalent.
- All data in transit MUST use TLS 1.2 or higher.
- Database tier MUST reside in private subnets with no direct
  internet access; connections allowed only from the backend
  compute tier.
- Backend compute tier MUST reside in private subnets; only the
  load balancer is publicly accessible. Outbound internet access
  from backend private subnets MUST be routed through a NAT
  gateway or equivalent to support third-party API calls.
  Egress rules MUST restrict outbound traffic to required
  destinations where feasible.
- Static frontend served through content delivery network MUST
  enforce HTTPS-only access.
- IAM policies MUST follow least-privilege: each tier receives
  only the permissions required for its function.
- Database credentials and sensitive configuration MUST be stored
  in a managed secrets service and rotated at least every 90 days
  in production.

#### Scalability

- Backend compute tier MUST auto-scale horizontally from a
  minimum of 2 instances to a maximum of 10 instances in
  production based on CPU utilization (scale out at 70%,
  scale in at 30%).
- Dev environment: fixed single instance; QA environment:
  minimum 1, maximum 3 instances.
- Database MUST support vertical scaling (instance size changes)
  with minimal downtime.
- Object storage for static frontend MUST handle unlimited
  concurrent reads without provisioned capacity.

## Service Level Objectives (SLOs) *(mandatory)*

- **Availability**: 99.95% uptime for the production environment
  measured over a 30-day rolling window. Downtime is defined as
  the load balancer health check failing for all backend
  instances simultaneously.
- **Latency**: 95th percentile backend API response time < 200ms
  measured at the load balancer for production traffic.
- **Error Rate**: Less than 0.1% of backend requests return 5xx
  errors measured over a 1-hour window.
- **Recovery**: Full service restoration within 1 hour of a
  production outage (RTO). Database data loss limited to
  15 minutes (RPO).
- **Log Availability**: Application and infrastructure logs MUST
  be searchable within 5 minutes of generation in production.
- **Alert Response**: Critical alerts MUST fire within 5 minutes
  of threshold breach; monitoring dashboards MUST reflect
  current state within 1-minute granularity.

## Cost Constraints *(mandatory)*

### Budget

Cost targets are per-environment monthly estimates. Actual budget
will be finalized during the planning phase after cloud-specific
service selection. Rough targets:

- **Dev**: Minimize cost; use smallest viable instance sizes and
  single-zone deployments. Target < $200/month.
- **QA**: Moderate cost; production-like architecture at reduced
  scale. Target < $500/month.
- **Prod**: Right-sized for availability and performance targets.
  Target < $2,000/month initially, scaling with traffic.

### Cost Optimization

- Use reserved or savings-plan pricing for baseline production
  compute and database capacity.
- Scale dev and QA environments down or stop outside business
  hours where possible.
- Delete logs after 30 days (no archival required).
- Use content delivery network caching to reduce origin compute
  load for static assets.
- Right-size compute instances based on actual utilization data
  collected during QA load testing.

## Success Criteria *(mandatory)*

### Code Validation

- [ ] All infrastructure resources are defined with correct
      region and availability zone placement.
- [ ] Infrastructure code passes syntax validation and linting
      with zero errors.
- [ ] All resources include required tags: Environment, Tier,
      ManagedBy, Project.
- [ ] Module versions are pinned with exact constraints for qa
      and prod environments.
- [ ] No hardcoded secrets or credentials in infrastructure code.

### Security Validation

- [ ] Security scanning reports zero CRITICAL and zero HIGH
      findings across all environments.
- [ ] Encryption is enabled at rest and in transit for all data
      stores and communication paths.
- [ ] IAM policies follow least privilege; no wildcard resource
      or action grants in production.
- [ ] Database is not reachable from the public internet in any
      environment.
- [ ] Backend compute is not directly accessible from the public
      internet; traffic flows through the load balancer only.

### Performance Validation

- [ ] Backend API p95 latency < 200ms confirmed through load
      testing in QA environment.
- [ ] Auto-scaling triggers correctly, adding instances when CPU
      exceeds 70% and removing when below 30%.
- [ ] Static frontend content serves with p95 < 50ms latency
      measured from content delivery network edge.
- [ ] Database failover completes within the managed service's
      documented failover window in production.

### Operational Validation

- [ ] Centralized logging collects and indexes logs from all
      three tiers within 5 minutes of generation.
- [ ] Monitoring dashboards display real-time metrics for each
      tier (CPU, memory, request rate, error rate, latency).
- [ ] Alerts fire within 5 minutes of threshold breach for
      critical conditions (instance down, error rate spike,
      database connection failure).
- [ ] Database backups run on schedule and a restore test
      completes successfully in a non-production environment.
- [ ] Each environment (dev, qa, prod) is fully independent;
      destroying one environment does not impact others.

## Assumptions

- Application traffic is primarily read-heavy (approximately
  80% reads, 20% writes) based on typical web application
  patterns.
- The static frontend is a single-page application or static
  site built separately; infrastructure only needs to host and
  serve the built artifacts.
- The Node.js backend is stateless; session state (if any) is
  stored in the database or a cache layer, not in local memory.
- No regulatory compliance frameworks (HIPAA, PCI-DSS, SOC 2)
  apply to this application initially. Compliance can be added
  as a future enhancement.
- Initial production traffic is moderate (< 1,000 requests per
  second); auto-scaling handles growth beyond this baseline.
- A single cloud region is sufficient; multi-region deployment
  is not required for the 99.95% availability target.
- Business hours are assumed to be 24/7 for production; dev and
  QA environments may have reduced hours.

## Out of Scope

- Application code build and deployment pipelines (CI/CD). This
  specification covers infrastructure provisioning only.
- Application-level caching layer (e.g., in-memory cache). Can
  be added as a future enhancement if performance testing
  indicates need.
- Email or notification services.
- Domain name registration (assumes domain already owned).
- Multi-region or disaster recovery to a secondary region.
- Container orchestration platforms (compute approach is
  VM-based as clarified).

## Dependencies

- A registered domain name for DNS configuration.
- Built static frontend artifacts available for deployment to
  object storage.
- Node.js backend application packaged and ready for deployment
  to the compute platform.
- PostgreSQL database schema and migration scripts maintained
  by the application team.

## Notes

- Logging and monitoring are treated as first-class
  infrastructure concerns per the user's emphasis. They appear
  in functional requirements (FR-006, FR-007), SLOs, and
  success criteria.
- The three-environment strategy (dev, qa, prod) with isolated
  state aligns with the principles defined in
  `.specify/memory/principles.md`.