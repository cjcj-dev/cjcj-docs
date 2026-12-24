#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SITE_DIR="${SITE_DIR:-${ROOT_DIR}/site}"

if [[ -n "${MDBOOK_BIN:-}" ]]; then
    MDBOOK="${MDBOOK_BIN}"
elif command -v mdbook >/dev/null 2>&1; then
    MDBOOK="$(command -v mdbook)"
else
    echo "Error: mdbook not found in PATH (set MDBOOK_BIN or install mdbook v0.5.4)." >&2
    exit 1
fi

echo "Using mdbook: $("${MDBOOK}" --version)"

# Sync shared theme assets into all three books
for book in guide api tools; do
    mkdir -p "${ROOT_DIR}/books/${book}/theme"
    cp "${ROOT_DIR}/theme/custom.css" \
       "${ROOT_DIR}/theme/book-switcher.css" \
       "${ROOT_DIR}/theme/book-switcher.js" \
       "${ROOT_DIR}/books/${book}/theme/"
done

rm -rf "${SITE_DIR}"
mkdir -p "${SITE_DIR}"

# Build all 3 standalone mdBooks directly into site/{guide,api,tools}
for book in guide api tools; do
    echo "==> Building books/${book} -> ${SITE_DIR}/${book}"
    "${MDBOOK}" build "${ROOT_DIR}/books/${book}" --dest-dir "${SITE_DIR}/${book}"
done

# Copy unified portal landing page
cp "${ROOT_DIR}/portal/index.html" "${SITE_DIR}/index.html"

# Replace site/guide/index.html with a canonical redirect to first_understanding/basic.html
# so all relative links inside the first chapter (at depth 1) always resolve accurately.
cat > "${SITE_DIR}/guide/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>仓颉 (cjcj) 开发指南</title>
    <link rel="canonical" href="first_understanding/basic.html">
    <meta http-equiv="refresh" content="0; url=first_understanding/basic.html">
    <script>window.location.replace("first_understanding/basic.html" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="first_understanding/basic.html">仓颉 (cjcj) 开发指南 · 初识仓颉语言</a>…</p>
</body>
</html>
EOF

# Replace site/api/index.html with a canonical redirect to std/std_module_overview.html
# so all relative links inside the first chapter (at depth 1) always resolve accurately.
cat > "${SITE_DIR}/api/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>仓颉 (cjcj) API 参考手册</title>
    <link rel="canonical" href="std/std_module_overview.html">
    <meta http-equiv="refresh" content="0; url=std/std_module_overview.html">
    <script>window.location.replace("std/std_module_overview.html" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="std/std_module_overview.html">仓颉编程语言标准库概述</a>…</p>
</body>
</html>
EOF

# Legacy compatibility redirects for pre-v0.0.6 single-book URLs
mkdir -p "${SITE_DIR}/dev-guide/first_understanding"
cat > "${SITE_DIR}/dev-guide/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>跳转至开发指南</title>
    <meta http-equiv="refresh" content="0; url=../guide/">
    <script>window.location.replace("../guide/" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="../guide/">仓颉 (cjcj) 开发指南</a>…</p>
</body>
</html>
EOF

cat > "${SITE_DIR}/dev-guide/first_understanding/basic.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>跳转至初识仓颉语言</title>
    <meta http-equiv="refresh" content="0; url=../../guide/first_understanding/basic.html">
    <script>window.location.replace("../../guide/first_understanding/basic.html" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="../../guide/first_understanding/basic.html">初识仓颉语言</a>…</p>
</body>
</html>
EOF

echo "Build complete: ${SITE_DIR}"
