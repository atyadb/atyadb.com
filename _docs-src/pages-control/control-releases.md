title: Release notes
desc: What changed in recent versions of AtyaDB Control, and how to upgrade.

The current version is **0.18.0**. AtyaDB Control is licensed per server — see [pricing](/pricing.html#control). Back up the data volume before upgrading, then pull the new image and recreate the container.

```bash
docker pull atyadb/atyadb-control:0.18.0
```

Pin a version number in production; the `latest` tag moves with each release. See [Install and upgrade](control-install.html#upgrade) for the full steps.

## 0.18.0

- **Encrypted backups.** A backup policy can encrypt its files with AES-256-GCM. An administrator creates the key and saves a recovery key, which opens the backups even if the installation is lost. If a file cannot be encrypted, the backup fails; it is never kept unencrypted instead. SQL Server encrypts its own files with a certificate you name. It is off until you turn it on. See [Encrypted backups](control-backups.html#encrypted-backups).
- **Alerts for new findings.** Slack, Microsoft Teams and webhook channels can report new findings: one message per scan, worst first, from the severity you choose. Existing channels do not get them until you edit the channel and tick **New findings**. See [Notifications](control-admin.html#notifications).

## 0.17.0

- **Single sign-on (SSO).** Optional OpenID Connect sign-on: point AtyaDB Control at your own identity provider (Keycloak, Microsoft Entra ID, Google Workspace, Okta, or any OIDC provider) and map groups to roles. It is off until you configure it, and password sign-in keeps working alongside it as a break-glass path. Point AtyaDB Control and AtyaDB Sight at the same provider for one sign-on across both. See [Single sign-on](control-admin.html#single-sign-on-sso).
- **Environment variables renamed to `ATYADB_*`.** Settings that were `VDBA_*` are now `ATYADB_*`. The old `VDBA_*` names are still read for backward compatibility, so existing deployments keep working unchanged; use the new names going forward.

## 0.16.4

- **PostgreSQL failover and switchover.** Live-tested on PostgreSQL 16 and 17. A failover never leaves two primaries, and the rejoin of the old primary is driven with `pg_rewind` (data checksums or `wal_log_hints`), with a `pg_basebackup` fallback.
- **PostgreSQL clusters are recognised without AtyaDB Sight** — from AtyaDB Control's own scans of the registered primary and replicas.
- **Database passwords are encrypted at rest.** Passwords waiting on a scheduled change are encrypted, and older readable copies are cleaned from the data file on first start.

## 0.16.3

- Emergency failover never leaves two primaries and never drops changes a replica already received: it waits for the old primary to be off or read-only and for received changes to be applied. Live-tested on MariaDB 11.8 and MySQL 8.4.

## 0.16.2

- Backups honour the folder, window and type set in the policy.
- The licence instance limit is enforced consistently.
- Fixed an encryption-key race on brand-new installs.

## 0.16.1

- Backups verify that the written file is complete.
- Each backup has its own time limit (default 12 hours).

## 0.16.0

- **Sign-in, accounts and roles.** Each change carries the name of the person who proposed and approved it; two distinct approvers are required for high-risk operations.
- **Saved task queue** and **runbook search**, so your own procedures sit next to the problem.
- **Safer switchovers** that check prerequisites before they act.
