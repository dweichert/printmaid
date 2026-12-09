#!/usr/bin/env bash
# Runs printmaid against stubbed mmdc/plantuml (tests/stubs), so the tests
# need only pandoc and a PDF engine. PRINTMAID_REAL_TOOLS=1 uses the real ones.
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
bin="$root/bin/printmaid"
out="$here/out"
rm -rf "$out" && mkdir -p "$out"

export PRINTMAID_STUB_LOG="$out/stub.log"
if [ "${PRINTMAID_REAL_TOOLS:-0}" != 1 ]; then
  export PATH="$here/stubs:$PATH"
  export PRINTMAID_CHROME="$here/stubs/fake-chrome"
fi

passed=0
failed=0

pass() { passed=$((passed + 1)); echo "ok   $1"; }
fail() { failed=$((failed + 1)); echo "FAIL $1"; [ -z "${2:-}" ] || sed 's/^/     /' <<<"$2"; }

is_pdf() {
  [ -s "$1" ] && [ "$(head -c 5 "$1")" = "%PDF-" ]
}

expect_ok() {
  local name="$1"; shift
  local log
  if log="$("$@" 2>&1)"; then pass "$name"; else fail "$name" "$log"; fi
}

expect_fail() {
  local name="$1" pattern="$2"; shift 2
  local log
  if log="$("$@" 2>&1)"; then
    fail "$name (should have failed)" "$log"
  elif grep -q -- "$pattern" <<<"$log"; then
    pass "$name"
  else
    fail "$name (unexpected message)" "$log"
  fi
}

expect_ok "--version" "$bin" --version
expect_ok "--help" "$bin" --help
expect_ok "--check" "$bin" --check
expect_fail "unknown option" "unknown option" "$bin" --nope x.md
expect_fail "missing input" "file not found" "$bin" "$out/missing.md"
expect_fail "unknown engine" "unsupported engine" "$bin" -e wkhtmltopdf "$root/examples/example.md"

printf '# Plain\n\nNo diagrams here.\n' > "$out/plain.md"
expect_ok "plain document" "$bin" "$out/plain.md"
if is_pdf "$out/plain.pdf"; then pass "plain document is a PDF"; else fail "plain document is a PDF"; fi

"$bin" -t forest -o "$out/example.native" "$root/examples/example.md" -- -t native >"$out/native.log" 2>&1
native="$(cat "$out/example.native" "$out/native.log" 2>/dev/null)"
images="$(grep -c 'printmaid-[0-9a-f]*\.' <<<"$native")"
if [ "$images" -eq 4 ]; then pass "filter turns 4 diagram blocks into images"; else fail "filter turns 4 diagram blocks into images (got $images)" "$native"; fi
if grep -q '"fig-sequence"' <<<"$native" && grep -q 'Figure' <<<"$native"; then
  pass "caption and id become a figure"
else
  fail "caption and id become a figure" "$native"
fi
if grep -q 'CodeBlock' <<<"$native" && grep -q 'printmaid examples/example.md' <<<"$native"; then
  pass "other code blocks are kept"
else
  fail "other code blocks are kept" "$native"
fi

if [ "${PRINTMAID_REAL_TOOLS:-0}" != 1 ]; then
  if grep -q '"executablePath": ".*/fake-chrome"' "$PRINTMAID_STUB_LOG.puppeteer.json" 2>/dev/null; then
    pass "browser is passed to mmdc"
  else
    fail "browser is passed to mmdc" "$(cat "$PRINTMAID_STUB_LOG")"
  fi
  if grep -q -- '--theme forest' "$PRINTMAID_STUB_LOG"; then pass "mermaid theme is passed to mmdc"; else fail "mermaid theme is passed to mmdc" "$(cat "$PRINTMAID_STUB_LOG")"; fi
  if [ "$(grep -c '^@startuml' "$PRINTMAID_STUB_LOG.plantuml-input")" -eq 2 ]; then
    pass "@startuml is added when missing"
  else
    fail "@startuml is added when missing" "$(cat "$PRINTMAID_STUB_LOG.plantuml-input")"
  fi
fi

for engine in typst xelatex lualatex pdflatex; do
  if ! command -v "$engine" >/dev/null 2>&1; then
    echo "skip example with $engine (not installed)"
    continue
  fi
  if ! "$bin" -e "$engine" -o "$out/plain-$engine.pdf" "$out/plain.md" >/dev/null 2>&1; then
    echo "skip example with $engine (cannot build even a plain document; TeX packages missing?)"
    continue
  fi
  expect_ok "example with $engine" "$bin" -e "$engine" -o "$out/example-$engine.pdf" "$root/examples/example.md"
  if is_pdf "$out/example-$engine.pdf"; then pass "example with $engine is a PDF"; else fail "example with $engine is a PDF"; fi
done

echo
echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
