# ADNE SQLite data model

![ADNE SQLite entity–relationship diagram](erd.svg)

The app executes [schema.sql](schema.sql) when it creates the database. The SQL file defines keys, checks and indexes. Each connection enables foreign keys.

| Relationship | Cardinality | Delete behavior |
| --- | --- | --- |
| Career → Course | 1 to 0..n | Restrict while courses reference the career |
| Academic cycle → Course | 1 to 0..n | Restrict while courses reference the cycle |
| Course → Rubric | 1 to 0..n | Cascade |
| Rubric → Evaluation | 1 to 0..n | Cascade |
| Course → Schedule block | 0..1 to 0..n | Clear the optional link and retain the block label |

`student_profile` stores at most one row. It doubles as the durable onboarding marker. `settings` stores preferences, the daily phrase, the runner high score and local Drive metadata. Drive metadata belongs to the device and is excluded from portable backups.

`schedule_blocks` stores one row per weekday. A shared `group_key` groups the rows belonging to the same editable block. The repository validates intersection using `existing.start_minute < new.end_minute AND existing.end_minute > new.start_minute` and replaces all rows in a group in one transaction.

Backup version 1 wraps the portable table rows in JSON. Restore replaces them inside a transaction, revalidates grading limits and schedule overlaps, and rolls back on error.
