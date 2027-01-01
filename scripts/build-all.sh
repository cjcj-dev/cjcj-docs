#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH='' cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
SITE_DIR="${SITE_DIR-${ROOT_DIR}-site}"

refuse() {
    printf 'Error: unsafe SITE_DIR (%s): %q\n' "$1" "$SITE_DIR" >&2
    exit 1
}

[[ -n "${SITE_DIR//[[:space:]]/}" && "$SITE_DIR" != *[[:cntrl:]]* ]] || refuse 'empty or invalid path'
[[ -n "${HOME:-}" && -d "$HOME" ]] || refuse 'cannot determine home'
home=$(realpath -e -- "$HOME") || refuse 'cannot resolve home'
dest=$(realpath -m -- "$SITE_DIR") || refuse 'cannot resolve destination'
logical=$(realpath -ms -- "$SITE_DIR") || refuse 'cannot normalize destination'
[[ -n "$dest" && "$dest" == "$logical" && "$dest" != / ]] || refuse 'root or symlink alias'
[[ "$home/" != "$dest/"* ]] || refuse 'home or its ancestor'
[[ "$ROOT_DIR/" != "$dest/"* && "$dest/" != "$ROOT_DIR/"* ]] || refuse 'overlaps checkout'

check_destination() {
    local marker="$dest/.cjcj-docs-site" entry
    [[ "$(realpath -m -- "$dest")" == "$dest" ]] || refuse 'destination changed'
    [[ ! -L "$dest" ]] || refuse 'symlink'
    [[ -e "$dest" ]] || return 0
    [[ -d "$dest" ]] || refuse 'not a directory'
    entry=$(find "$dest" -mindepth 1 -print -quit) || refuse 'cannot inspect directory'
    if [[ -n "$entry" ]]; then
        [[ -f "$marker" && ! -L "$marker" ]] || refuse 'unowned directory'
        cmp -s "$marker" <<< 'cjcj-docs' || refuse 'invalid ownership marker'
    fi
}
check_destination

if [[ -n "${MDBOOK_BIN:-}" ]]; then
    MDBOOK="${MDBOOK_BIN}"
elif command -v mdbook >/dev/null 2>&1; then
    MDBOOK="$(command -v mdbook)"
else
    echo "Error: mdbook not found in PATH (set MDBOOK_BIN or install mdbook v0.5.4)." >&2
    exit 1
fi

"${MDBOOK}" --version

parent=$(dirname -- "$dest")
mkdir -p -- "$parent"
[[ "$(realpath -e -- "$parent")" == "$parent" ]] || refuse 'parent changed'
work=$(mktemp -d -- "$parent/.docs-build.XXXXXXXX")
# Never recursively remove a caller-supplied path. Keep a backup if publication fails.
cleanup() {
    if [[ -e "$work/previous" && -d "$work/site" ]]; then
        if [[ -e "$dest" || -L "$dest" ]] || ! mv -T -- "$work/previous" "$dest"; then
            echo "Previous site retained in $work/previous" >&2
            return 1
        fi
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
stage="$work/site"
mkdir "$stage"

# Stage the shared theme without writing into the checkout.
for book in guide api tools; do
    mkdir -p "$work/$book/theme"
    cp -R "$ROOT_DIR/books/$book/"{book.toml,src} "$work/$book/"
    cp "${ROOT_DIR}/theme/custom.css" \
       "${ROOT_DIR}/theme/book-switcher.css" \
       "${ROOT_DIR}/theme/book-switcher.js" \
       "$work/$book/theme/"
    echo "==> Building books/$book -> $dest/$book"
    "${MDBOOK}" build "$work/$book" --dest-dir "$stage/$book"
    test -s "$stage/$book/index.html"
    test -s "$stage/$book/toc.html"
done

# Copy unified portal landing page
cp "${ROOT_DIR}/portal/index.html" "$stage/index.html"

# Replace site/guide/index.html with a canonical redirect to first_understanding/basic.html
# so all relative links inside the first chapter (at depth 1) always resolve accurately.
cat > "$stage/guide/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>cjcj 开发指南</title>
    <link rel="canonical" href="first_understanding/basic.html">
    <meta http-equiv="refresh" content="0; url=first_understanding/basic.html">
    <script>window.location.replace("first_understanding/basic.html" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="first_understanding/basic.html">cjcj 开发指南 · 初识仓颉语言</a>…</p>
</body>
</html>
EOF

# Replace site/api/index.html with a canonical redirect to std/std_module_overview.html
# so all relative links inside the first chapter (at depth 1) always resolve accurately.
cat > "$stage/api/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>cjcj API 参考手册</title>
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
mkdir -p "$stage/dev-guide/first_understanding"
cat > "$stage/dev-guide/index.html" <<'EOF'
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <title>跳转至开发指南</title>
    <meta http-equiv="refresh" content="0; url=../guide/">
    <script>window.location.replace("../guide/" + window.location.hash);</script>
</head>
<body>
    <p>正在跳转至 <a href="../guide/">cjcj 开发指南</a>…</p>
</body>
</html>
EOF

cat > "$stage/dev-guide/first_understanding/basic.html" <<'EOF'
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

echo cjcj-docs > "$stage/.cjcj-docs-site"
check_destination
if [[ -d "$dest" ]]; then
    mv -T -- "$dest" "$work/previous"
fi
mv -T -- "$stage" "$dest"
echo "Build complete: $dest"
