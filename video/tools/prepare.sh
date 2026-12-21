#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p .work/analysis
cp -R ../code ../data ../docs ../models ../report .work/analysis/
cd .work/analysis
Rscript ../../tools/data.R
