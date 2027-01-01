title: Backups and restore drills
desc: Scheduled backups per engine, where the file is written, per-backup limits, and restore drills that prove a backup can be recovered.

AtyaDB Control can run scheduled backups and prove they work with restore drills. A backup you have never restored is a hope, not a plan — so test one before you rely on it.

## Scheduled backups

Set a backup **policy** per server: the type, the schedule, the folder and the window it may run in.

- **SQL Server** writes its own backup file, server-side.
- For **PostgreSQL, MySQL, MariaDB and MongoDB**, the file is saved where AtyaDB Control runs, using each engine's own tooling.
- Each backup has its own **time limit** (default 12 hours) so a stuck job cannot run forever.
- A completed backup is checked to confirm the written file is **complete**.

!!! warning "Always test a restore"
    A backup is only as good as your last successful restore. Use a restore drill, or restore to a spare server, before you depend on it.

## Restore drills

A restore drill stands up a throwaway target, restores the chosen backup into it, checks the result and tears it down — so you learn whether the backup can actually be recovered, and roughly how long it takes, without touching production.

## Encrypted backups

From version 0.18.0, AtyaDB Control can encrypt backup files with AES-256-GCM. It is off by default.

1. An administrator opens **Backups** and creates the backup key.
2. Save the **recovery key** somewhere else, such as a password manager.
3. Tick **Encrypt the backup files** in each server's policy. Backups made from then on end in `.atya`.

!!! warning
    If the installation is lost, nobody can open its encrypted backups without the recovery key.

- Use a backup folder **outside the data folder**. The data folder also holds the key, so a copy of the whole folder would contain both.
- An unencrypted copy is in the backup folder while a backup or restore drill runs, so leave room for both files. It is deleted afterwards.
- If a file cannot be encrypted, the backup fails. It is never kept unencrypted instead.
- The backup key cannot be replaced yet.
- **SQL Server** encrypts its own files with a certificate on that server, which you name in the policy. Back up the certificate and its private key too. Restore drills cannot test these backups.

To restore a backup by hand, decrypt it first. This needs only the image and the recovery key:

```bash
docker run --rm -it --user 0 -v /srv/db-backups:/backups atyadb/atyadb-control:0.18.0 \
  python -W ignore -m app.backups.vault decrypt \
  /backups/orders/20270102T010000.dump.atya /backups/orders.dump
```

With the Windows app, run `AtyaDB-Control.exe --decrypt-backup <file.atya> <output>`.

## Policies and retention

The backup policy controls the folder, the allowed window and the backup type, and these are honoured on every run. Keep backups off the database host where you can, and apply your own retention to the destination.

## Across engines

| Engine | Where the file is written |
| --- | --- |
| SQL Server | The server writes its own backup file |
| PostgreSQL | Where AtyaDB Control runs |
| MySQL / MariaDB | Where AtyaDB Control runs |
| MongoDB | Where AtyaDB Control runs |

Backups and restores run through an executor login you control and are recorded in the [audit log](control-admin.html#audit-log).
