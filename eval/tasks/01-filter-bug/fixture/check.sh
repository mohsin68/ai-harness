#!/usr/bin/env bash
# Observable check for task 01. Exit 0 = expected outcome met.
set -euo pipefail
cd "$(dirname "$0")"
node --test
