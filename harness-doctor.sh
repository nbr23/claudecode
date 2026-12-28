#!/usr/bin/env bash
set -euo pipefail

if (($# == 0)); then
  mapfile -t pins < /home/node/.tools/harness-versions
  set -- "${pins[@]}"
fi
if (($# != 8)); then
  echo "expected four CLI version pins" >&2
  exit 1
fi

failed=0
if [[ $(id -u) == 1000 ]]; then
  echo "ok    runtime uid 1000"
else
  echo "FAIL  expected uid 1000, got $(id -u)" >&2
  failed=1
fi

if probe=$(mktemp /home/node/.cache/doctor.XXXXXXXX) && rm -- "$probe"; then
  echo "ok    cache writable"
else
  echo "FAIL  cache write" >&2
  failed=1
fi

while (($#)); do
  if output=$(timeout 15 "$1" --version 2>&1) &&
    [[ $output =~ [0-9]+\.[0-9]+\.[0-9]+ ]]; then
    actual=${BASH_REMATCH[0]}
  else
    actual=unavailable
  fi
  if [[ $actual == "$2" ]]; then
    echo "ok    $1 $actual"
  else
    echo "FAIL  $1 expected $2, got $actual" >&2
    failed=1
  fi
  shift 2
done

if shellcheck --version >/dev/null; then
  echo "ok    shellcheck"
else
  echo "FAIL  shellcheck" >&2
  failed=1
fi

node <<'JS' || failed=1
for (const name of ["playwright", "puppeteer"]) {
  try {
    require.resolve(name)
    console.log("ok   ", name)
  } catch {
    console.error("FAIL ", name)
    process.exitCode = 1
  }
}

async function render() {
  const browser = await require("playwright").chromium.launch({
    executablePath: "/usr/bin/chromium", args: ["--no-sandbox"]
  })
  try {
    const page = await browser.newPage()
    await page.setContent("<main>local test</main>")
    await page.getByText("local test").waitFor({ state: "visible", timeout: 3000 })
    await page.screenshot()
    console.log("ok    Chromium render")
  } finally {
    await browser.close()
  }
}

render().catch(error => {
  console.error("FAIL  Chromium render", error.message)
  process.exitCode = 1
})
JS
exit "$failed"
