/* Minimal cross-book navigation bar injector for cjcj-docs */
(function () {
    "use strict";

    function detectCurrentBook() {
        var path = (window.location && window.location.pathname) ? window.location.pathname : "";
        if (/(?:^|\/)api(?:\/|$)/.test(path)) {
            return "api";
        }
        if (/(?:^|\/)tools(?:\/|$)/.test(path)) {
            return "tools";
        }
        if (/(?:^|\/)guide(?:\/|$)/.test(path)) {
            return "guide";
        }
        var title = document.title || "";
        if (title.indexOf("API") !== -1) {
            return "api";
        }
        if (title.indexOf("工具指南") !== -1) {
            return "tools";
        }
        return "guide";
    }

    function injectBookSwitcher() {
        if (document.getElementById("cjcj-book-switcher")) {
            return;
        }
        var menuBar = document.getElementById("mdbook-menu-bar") || document.getElementById("menu-bar");
        if (!menuBar || !menuBar.parentNode) {
            return;
        }

        var root = (typeof path_to_root === "string") ? path_to_root : "";
        var current = detectCurrentBook();

        var items = [
            { id: "home", label: "首页", href: root + "../" },
            { id: "guide", label: "开发指南", href: root + "../guide/" },
            { id: "api", label: "API 参考", href: root + "../api/" },
            { id: "tools", label: "工具指南", href: root + "../tools/" }
        ];

        var nav = document.createElement("nav");
        nav.id = "cjcj-book-switcher";
        nav.className = "cjcj-book-switcher";
        nav.setAttribute("aria-label", "cjcj 文档导航");

        for (var i = 0; i < items.length; i++) {
            if (i > 0) {
                var sep = document.createElement("span");
                sep.className = "cjcj-book-switcher__sep";
                sep.setAttribute("aria-hidden", "true");
                sep.textContent = "·";
                nav.appendChild(sep);
            }
            var item = items[i];
            var a = document.createElement("a");
            a.className = "cjcj-book-switcher__link" + (item.id === current ? " is-active" : "");
            a.href = item.href;
            a.textContent = item.label;
            if (item.id === current) {
                a.setAttribute("aria-current", "page");
            }
            nav.appendChild(a);
        }

        menuBar.parentNode.insertBefore(nav, menuBar.nextSibling);
    }

    if (document.readyState === "loading") {
        document.addEventListener("DOMContentLoaded", injectBookSwitcher);
    } else {
        injectBookSwitcher();
    }
})();
