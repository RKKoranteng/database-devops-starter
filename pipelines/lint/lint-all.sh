#!/usr/bin/env bash
# Lints every schema file: runs the linter's self-test first, so a broken rule can't wave changes
# through, then lints every .sql file under schema/ except the unit tests in schema/unit-test/.
# Exits non-zero on a self-test failure or a policy violation.
#
# Usage (from the repo root): bash pipelines/lint/lint-all.sh
# Set SKIP_SQUAWK=1 on machines without Squawk.
set -euo pipefail

echo "== Lint self-test"
bash pipelines/lint/test-lint.sh

echo
mapfile -t files < <(find schema -name '*.sql' -not -path 'schema/unit-test/*' | sort)
echo "== Linting ${#files[@]} schema files"
bash pipelines/lint/lint-schema.sh "${files[@]}"
