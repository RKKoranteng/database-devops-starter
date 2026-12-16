# Schema changes

- [Deploying schema changes](#deploying-schema-changes)
- [Adding a schema change](#adding-a-schema-change)
- [Objects that already exist](#objects-that-already-exist)
- [Writing tests](#writing-tests)
- [Linting schema changes](#linting-schema-changes)
- [Running it locally](#running-it-locally)
- [Adding or disabling rules](#adding-a-schema-change)

## Deploying schema changes

The **Deploy PostgreSQL Schema** job ([deploy-schema.Jenkinsfile](pipelines/jenkins/deploy-schema.Jenkinsfile)) uses Liquibase to apply [schema/changelog.yaml](schema/changelog.yaml) to an environment's database. Only the files listed in the changelog run, top to bottom, so other SQL files in `schema/` are ignored. Liquibase records each applied changeset in its `DATABASECHANGELOG` table and skips it on later runs, so each deploy only applies new changes.

It starts automatically after a successful provisioning run, or by hand with *Build with Parameters*. Each stage waits for the one before it, so nothing reaches the environment's database until the change has passed lint and been tested on a throwaway one:

![jenkins-deploy-schema](../assets/jenkins-deploy-schema.png)

```
Check tools ──► Checks (side by side) ──► Show pending ──► Preview SQL ──► Approve ──► Update ──► Show history
                ├─ Lint SQL                  changes                        (prod
                └─ Test on throwaway database                                only)
                     1. Create scratch database
                     2. Update
                     3. Test rollback
                     4. Re-apply
                     5. Unit tests (schema/unit-test)
                     The scratch database is always dropped afterwards
```

What each stage proves:

| Stage / step | What it proves | Fails when |
|---|---|---|
| Check tools | Liquibase, its Postgres driver and Git Bash are installed on the Jenkins machine | One of them is missing |
| Lint SQL | Every changeset has a rollback and follows policy; risky patterns are flagged | A policy rule is broken |
| 1. Create scratch database | An empty `<database>_ci` database exists on the dev server | The dev server can't be reached |
| 2. Update | Every changeset applies to an empty database | Any changeset errors |
| 3. Test rollback | Every `--rollback` runs, and together they undo everything | A rollback errors, or a table, view, index, sequence, procedure or function is left behind |
| 4. Re-apply | The changelog can be re-applied cleanly after a rollback | A changeset errors, or the number applied differs from step 2 |
| 5. Unit tests | Every object behaves as its test cases expect (see [Writing tests](#writing-tests)) | Any test file errors |
| Show pending changes | Lists the changesets that are about to run | The database can't be reached |
| Preview SQL | Writes the exact SQL that will run to `pending-changes.sql`, saved with the build | Liquibase can't generate it |
| Approve (prod only) | Someone has read the SQL and approved the deploy | Nobody approves |
| Update | Applies only the pending changesets | A changeset errors |

The throwaway database always goes on the dev server, so testing never touches test or prod. Unit tests only run there, never against a real environment's database.

## Adding a schema change

1. Name the file after the object it creates, one object per file, e.g. `schema/tables/payments.sql` or `schema/indexes/idx_payments_order_id.sql`. Later changes to that object (e.g. an `ALTER TABLE`) go in the same file as a new changeset below the existing ones. If such a change depends on an object listed later in the changelog, put it in a new file listed after that object instead, because a file's changesets run at that file's position in the changelog. Never rename or move a file after it has been applied: Liquibase identifies changesets partly by file path and would try to run them again.
1. Add an `include` for it to [schema/changelog.yaml](../schema/changelog.yaml), after anything it depends on. A file that isn't listed never runs.
1. Write it as [Liquibase formatted SQL](https://docs.liquibase.com/concepts/changelogs/sql-format.html), starting with `--liquibase formatted sql`. Give every changeset a unique `author:id` and a `--rollback`.
1. Tables and indexes: never edit or drop and recreate them. Change them with a new changeset (`ALTER TABLE`, `CREATE INDEX`), so data is kept. Create and drop indexes `CONCURRENTLY`, with `runInTransaction:false` on the changeset, so they don't block writes.
1. Views, procedures, functions and triggers: use `CREATE OR REPLACE` with `runOnChange:true`, then edit the file in place for later changes (`CREATE OR REPLACE TRIGGER` needs Postgres 14+). Add a `DROP ... IF EXISTS` before the `CREATE` in the same changeset only when `OR REPLACE` can't do the change: when you remove, rename or reorder a view's columns, or change a procedure's or function's parameters, which would otherwise create a second version alongside the old one.
1. Add `splitStatements:false` to any changeset with a plpgsql body, so Liquibase doesn't split it at the semicolons.
1. Never edit a changeset that has already run unless it is `runOnChange`. Add a new changeset instead, or Liquibase fails with a checksum error.
1. Add or update a test case for the object in `schema/unit-test/` (see [Writing tests](#writing-tests)).

## Objects that already exist

Liquibase only knows about changes it applied itself. If an object was created some other way (by hand, or before you adopted Liquibase), its `CREATE` will fail. Either run `liquibase changelog-sync` once against that database to mark the changelog as already applied, or guard the changeset with a precondition:

```sql
--changeset you:create-table-legacy
--preconditions onFail:MARK_RAN
--precondition-sql-check expectedResult:0 SELECT count(*) FROM pg_tables WHERE schemaname = 'public' AND tablename = 'legacy'
CREATE TABLE legacy (...);
```

## Writing tests

Test cases live in [schema/unit-test/](../schema/unit-test/), in the same folders as the objects they test, one file per object named `<object>_test.sql`. For example, `schema/procedures/place_order.sql` is tested by `schema/unit-test/procedures/place_order_test.sql`.

The schema deploy job runs every `.sql` file under `schema/unit-test/` with [pipelines/deploy-test/run-sql-tests.sh](../pipelines/deploy-test/run-sql-tests.sh), on the throwaway database after the schema has been applied, rolled back and applied again. They never run against a real environment's database. There's nothing to register: a new file is picked up automatically. Test files aren't Liquibase changesets, so don't list them in `changelog.yaml`. They aren't linted either.

How a test file works:

- **Plain SQL.** Each file runs in its own transaction, which is rolled back afterwards, so tests can't see each other's data and don't need to clean up.
- **A test fails when any statement errors.** Use `RAISE EXCEPTION` in a `DO` block for a failed check.
- **Make test data unique** (e.g. emails like `test.<object>@example.com`), so a test doesn't depend on other rows.
- **Don't use `COMMIT` or `ROLLBACK`.** The runner handles the transaction.

A check that something works:

```sql
CALL place_order(cid, 42.50);
IF NOT EXISTS (SELECT 1 FROM orders WHERE customer_id = cid AND status = 'pending') THEN
    RAISE EXCEPTION 'place_order did not create a pending order';
END IF;
```

A check that something is rejected. Catch the expected error in an inner block; any other error, or no error, fails the test:

```sql
BEGIN
    INSERT INTO orders (customer_id, status, total_amount) VALUES (cid, 'lost', 10);
    RAISE EXCEPTION 'an invalid status was accepted';
EXCEPTION WHEN check_violation THEN
    NULL;  -- expected
END;
```

Both snippets go inside a `DO $$ ... END $$;` block. See the [sample tests](../schema/unit-test/) for complete files.

`now()` stays the same for the whole transaction. To test something time-based, such as a trigger that sets `updated_at`, insert the row with an old timestamp first, then check that it changed (see [trg_orders_updated_at_test.sql](../schema/unit-test/triggers/trg_orders_updated_at_test.sql)).

To run the tests against your own database, set `PGHOST`, `PGDATABASE`, `PGUSER` and `PGPASSWORD`, then run `bash pipelines/deploy-test/run-sql-tests.sh` from the repo root. Each file's changes are rolled back, but use a disposable database anyway.

## Linting schema changes

The **Lint SQL** step of the schema deploy job checks every SQL file in `schema/` except the unit tests, using [pipelines/lint/lint-all.sh](pipelines/lint/lint-all.sh). It runs the lint self-test first, so a rule that stops working fails the build.

[pipelines/lint/lint-schema.sh](../pipelines/lint/lint-schema.sh) has its own rules, and can also run [Squawk](https://squawkhq.com/docs/rules), a Postgres migration linter, as a second layer. Jenkins currently skips Squawk (`SKIP_SQUAWK=1`).

**Policy rules** fail the build:

| Rule | Flags |
|---|---|
| `missing-rollback` | A changeset without a `--rollback`. Use `--rollback empty` when a change can't be undone |
| `concurrent-in-transaction` | `CREATE`/`DROP INDEX CONCURRENTLY` in a changeset without `runInTransaction:false` |

**Risk rules** set the risk level to `high` but don't fail the build:

| Rule | Flags | Why it's risky |
|---|---|---|
| `drop-table` | `DROP TABLE` | Data loss; breaks code still using the table |
| `drop-column` | `ALTER TABLE ... DROP [COLUMN]` | Data loss; breaks code still using the column |
| `change-column-type` | `ALTER COLUMN ... TYPE` | Usually rewrites the table under an exclusive lock |
| `set-not-null` | `ALTER COLUMN ... SET NOT NULL` | Scans the table under an exclusive lock |
| `validating-constraint` | `ADD FOREIGN KEY` or `CHECK` without `NOT VALID` | Scans the table under lock to validate |
| `unique-constraint-without-index` | `ADD UNIQUE` or `PRIMARY KEY` without `USING INDEX` | Builds the index under an exclusive lock |
| `blocking-index` | `CREATE INDEX` without `CONCURRENTLY` | Blocks writes while the index builds. Not flagged for a table created in the same changeset |
| `foreign-key-without-index` | A foreign key column with no index starting with it | Deletes and key updates on the referenced table scan this table |
| Squawk rules | See the [Squawk rule list](https://squawkhq.com/docs/rules) | Overlaps the rules above and adds more, such as renames and new columns with volatile defaults |

Changesets with `splitStatements:false` (procedures, functions and other plpgsql bodies) are not checked for risk rules, because their statements are code that runs later, not schema changes.

With no findings, the risk level is `low`. The last line of the lint output shows it, e.g. `risk-level=high`.

## Running it locally

```bash
npm install --global squawk-cli@1
bash pipelines/lint/lint-schema.sh schema/tables/orders.sql
```

Without Squawk installed, `SKIP_SQUAWK=1 bash pipelines/lint/lint-schema.sh <files>` runs only this repo's own rules. Each finding is labelled with its rule name, e.g. `[drop-column]`.

## Adding or disabling rules

Step-by-step instructions, with a worked example, are in [schema-lint-rules.md](schema-lint-rules.md). In short:

- **Turn off one of this repo's rules:** add its name to [pipelines/lint/disabled-rules.txt](../pipelines/lint/disabled-rules.txt) with a comment saying why, and remove it from the expected list in `test-lint.sh`.
- **Add a rule:** detect it in `changesets.awk`, give it a message in `lint-schema.sh`, add a sample changeset that triggers it, and add it to the expected list in `test-lint.sh`.
- **Test:** `SKIP_SQUAWK=1 bash pipelines/lint/test-lint.sh`. The Lint SQL step runs the same self-test before every lint, so a rule that stops firing fails the build.