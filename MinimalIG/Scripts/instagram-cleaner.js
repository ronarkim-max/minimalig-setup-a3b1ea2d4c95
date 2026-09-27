(() => {
    'use strict';
    if (window.top !== window || location.protocol !== 'https:' ||
        !['www.instagram.com', 'instagram.com'].includes(location.hostname)) return;
    if (window.MinimalIG) return;

    const defaults = {
        minimalMode: true, hideReels: true, hideExplore: true,
        hideSuggestedPosts: true, hideSuggestedAccounts: true,
        blockReelsRoutes: true, blockExploreRoutes: true,
        hideHomeFeed: false, keepStories: true, disableVideoAutoplay: true,
        showSearch: true, showNotifications: true, showCreate: false, debugLogging: false
    };
    let settings = { ...defaults, ...window.__minimalIGOptions, keepStories: true };
    const hidden = new Set();
    const autoplayAttributes = new Map();
    const userPlayback = new WeakMap();
    let storiesRoots = [], timer = null, observer = null, lastRoute = '', lastStatus = '';
    const marker = 'data-minimalig-hidden';
    const normalize = value => (value || '').replace(/\s+/g, ' ').trim().toLowerCase();
    const labels = {
        profile: ['profile', '프로필', '내 프로필'],
        following: ['following', '팔로잉'],
        search: ['search', '검색'],
        reels: ['reels', '릴스'],
        explore: ['explore', '탐색', '둘러보기'],
        notifications: ['notifications', '알림'],
        create: ['create', 'new post', '만들기', '새 게시물'],
        suggestedPosts: ['suggested for you', 'suggested posts', 'recommended posts', '회원님을 위한 추천', '추천 게시물'],
        suggestedAccounts: ['suggested for you', 'suggested accounts', 'discover people', '회원님을 위한 추천', '추천 계정', '사람 찾아보기'],
        threads: ['threads', 'open threads', 'threads 열기']
    };
    function log(text) { if (settings.debugLogging) console.debug('[MinimalIG] ' + text); }
    function pathOf(anchor) {
        try {
            const url = new URL(anchor.getAttribute('href'), location.href);
            return url.origin === location.origin ? url.pathname.toLowerCase() : '';
        } catch { return ''; }
    }
    function matches(path, base) { return path === base || path.startsWith(base + '/'); }
    function detectRoute() {
        const path = location.pathname.toLowerCase();
        if (matches(path, '/stories')) return 'stories';
        if (matches(path, '/direct')) return 'messages';
        if (matches(path, '/explore/search') || matches(path, '/search')) return 'search';
        if (matches(path, '/reels')) return 'reels';
        if (matches(path, '/explore')) return 'explore';
        if (matches(path, '/accounts') || matches(path, '/challenge') || matches(path, '/checkpoint')) return 'settings';
        if (path === '/') return 'home';
        return 'profile-or-post';
    }
    function isBlockedURL(value) {
        try {
            const url = new URL(value, location.href);
            if (url.origin !== location.origin || !settings.minimalMode) return false;
            const path = url.pathname.toLowerCase();
            if (path === '/explore' || path === '/explore/' || matches(path, '/explore/search') || matches(path, '/search')) return false;
            return (settings.blockReelsRoutes && matches(path, '/reels')) ||
                (settings.blockExploreRoutes && matches(path, '/explore'));
        } catch { return false; }
    }
    function accessibleNames(element) {
        return [element.getAttribute('aria-label'), element.getAttribute('title'),
            ...Array.from(element.querySelectorAll('svg title, svg[aria-label], img[alt]'), child =>
                child.getAttribute('aria-label') || child.getAttribute('alt') || child.textContent),
            element.textContent].map(normalize);
    }
    function hasLabel(element, names) { return accessibleNames(element).some(name => names.includes(name)); }
    function visible(element) {
        return element.isConnected && !element.closest('[hidden], [aria-hidden="true"]') &&
            getComputedStyle(element).display !== 'none' && element.getClientRects().length > 0;
    }
    function findStoriesTray() {
        const anchors = Array.from(document.querySelectorAll('a[href]')).filter(anchor =>
            matches(pathOf(anchor), '/stories') && !anchor.closest('article, [role="dialog"]') &&
            (anchor.querySelector('img') || /stor|스토리/i.test(anchor.getAttribute('aria-label') || '')));
        const roots = new Set();
        for (const anchor of anchors) {
            const container = anchor.closest('[role="list"], ul, section, [aria-label="Stories"], [aria-label="스토리"]');
            // A broad wrapper that also owns feed articles cannot be a tray root.
            roots.add(container && !container.querySelector('article') ? container : anchor);
        }
        // Semantic button-only trays; do not infer from random class names.
        for (const candidate of document.querySelectorAll('[aria-label="Stories"], [aria-label="스토리"]')) {
            if (!candidate.closest('article, [role="dialog"]') && !candidate.querySelector('article') &&
                candidate.querySelector('img') && candidate.querySelector('button, [role="button"], a')) roots.add(candidate);
        }
        return Array.from(roots);
    }
    function protectStoriesTray() { storiesRoots = findStoriesTray(); return storiesRoots; }
    function touchesStories(element) {
        return storiesRoots.some(root => element === root || element.contains(root) || root.contains(element)) ||
            !!element.closest('[role="dialog"]') ||
            !!element.querySelector('a[href^="/stories/"]');
    }
    function hide(element) {
        if (!element || touchesStories(element) || ['HTML', 'BODY', 'MAIN'].includes(element.tagName)) return;
        element.setAttribute(marker, 'true'); hidden.add(element);
    }
    function restoreHidden() {
        for (const element of hidden) element.removeAttribute(marker);
        hidden.clear();
    }
    function navigationControls() {
        const candidates = Array.from(document.querySelectorAll('a[href], button, [role="button"], [role="link"]'));
        const navigationAnchors = candidates.filter(node => node.tagName === 'A' &&
            [ '/', '/direct/inbox/', '/direct/', '/explore/', '/reels/' ].includes(pathOf(node)));
        return candidates.filter(node => {
            if (node.closest('article, [role="dialog"], [role="listbox"]')) return false;
            if (node.closest('nav, [role="navigation"], header, footer')) return true;
            // Instagram can use unlabelled div navigation. Require both Home and DM
            // destinations in a small common container; never climb into main/body.
            let container = node.parentElement;
            for (let depth = 0; container && depth < 3; depth++, container = container.parentElement) {
                if (container.matches('main, body, [role="main"]') || container.querySelector('article')) break;
                const links = navigationAnchors.filter(link => container.contains(link));
                if (links.some(link => pathOf(link) === '/') &&
                    (links.some(link => matches(pathOf(link), '/direct')) ||
                    links.filter(link => matches(pathOf(link), '/explore') || matches(pathOf(link), '/reels')).length >= 2)) return true;
            }
            return false;
        });
    }
    function hideReelsNavigation(controls) {
        if (settings.hideReels) controls.filter(node => matches(pathOf(node), '/reels') || hasLabel(node, labels.reels)).forEach(hide);
    }
    function followingControl() {
        return Array.from(document.querySelectorAll('a[href], [role="menuitem"], [role="tab"], button')).find(node =>
            visible(node) && hasLabel(node, labels.following) &&
            !node.closest('article, [role="dialog"]') &&
            !!node.closest('nav, header, [role="navigation"], [role="menu"], [role="tablist"]'));
    }
    function followingConfirmed() {
        // A query string is not evidence: Instagram can silently ignore it.
        return Array.from(document.querySelectorAll('header h1, main h1, [role="main"] h1, header h2, header button[aria-haspopup], header [role="button"][aria-haspopup], [aria-current], [aria-selected="true"]'))
            .some(node => visible(node) && !node.closest('article, [role="dialog"]') && hasLabel(node, labels.following) &&
                (!node.hasAttribute('aria-current') || ['page', 'true'].includes(node.getAttribute('aria-current'))));
    }
    function followingMenuOpener() {
        return Array.from(document.querySelectorAll('header [aria-haspopup="menu"], header [aria-haspopup="true"], [role="banner"] [aria-haspopup]'))
            .find(node => visible(node) && hasLabel(node, ['instagram']) && !node.closest('article'));
    }
    let followingAttempted = false;
    function selectFollowing() {
        const control = followingControl();
        if (control) { control.click(); return true; }
        const opener = followingMenuOpener();
        if (!opener) return false;
        opener.click();
        let tries = 0;
        const retry = () => {
            if (detectRoute() !== 'home' || !settings.minimalMode) return;
            const item = followingControl();
            if (item) item.click(); else if (++tries < 10) setTimeout(retry, 150);
        };
        setTimeout(retry, 100);
        return true;
    }
    function followingOnly() {
        if (followingConfirmed()) {
            followingAttempted = false;
            try { sessionStorage.removeItem('minimalig-following-attempt'); } catch {}
            return;
        }
        // Never hide main or its generic children: unrecognised Story trays live there.
        // Filter post cards only. Story links, dialogs and their ancestors are protected.
        document.querySelectorAll('main article, main [role="article"], [role="main"] article, [role="main"] [role="article"]').forEach(hide);
        for (const link of document.querySelectorAll('main a[href], [role="main"] a[href]')) {
            if (!['/p', '/reel', '/tv'].some(base => matches(pathOf(link), base))) continue;
            hide(link.closest('article, [role="article"]') || link);
        }
        if (!followingAttempted && (followingControl() || followingMenuOpener())) {
            followingAttempted = true;
            let tried = true;
            try { tried = sessionStorage.getItem('minimalig-following-attempt') === '1'; sessionStorage.setItem('minimalig-following-attempt', '1'); } catch {}
            if (!tried) setTimeout(() => { if (detectRoute() === 'home' && !followingConfirmed()) selectFollowing(); }, 0);
        }
        const main = document.querySelector('main, [role="main"]');
        if (main && !document.querySelector('input[type="password"]')) {
            const notice = document.createElement('div'); notice.id = 'minimalig-feed-notice';
            const button = document.createElement('button'); button.textContent = '팔로잉 피드 열기';
            button.addEventListener('click', () => {
                if (!selectFollowing()) message.textContent = 'Instagram 상단 메뉴에서 팔로잉을 선택해 주세요. 웹에서 이 메뉴가 제공되지 않으면 팔로잉 피드를 열 수 없습니다.';
            });
            const message = document.createElement('p'); message.textContent = '추천 게시물은 숨깁니다. 팔로잉 화면이 열리면 게시물이 표시됩니다.';
            notice.append(button, message); main.append(notice);
        }
    }
    function ownHeading(container, names) {
        // Never match arbitrary captions, comments, usernames or DM text.
        return Array.from(container.querySelectorAll('h1, h2, h3, [role="heading"], header > span'))
            .some(node => names.includes(normalize(node.textContent)) &&
                !node.closest('figcaption, [role="dialog"]') &&
                node.closest('article, section, aside') === container);
    }
    function hideSuggestedPosts() {
        if (!settings.hideSuggestedPosts) return;
        for (const article of document.querySelectorAll('main article, [role="main"] article')) {
            if (ownHeading(article, labels.suggestedPosts)) hide(article);
        }
        for (const section of document.querySelectorAll('main section, [role="main"] section')) {
            if (ownHeading(section, labels.suggestedPosts) && section.querySelector('article') &&
                !section.querySelector('[role="feed"]')) hide(section);
        }
    }
    function hideSuggestedAccounts() {
        if (!settings.hideSuggestedAccounts) return;
        for (const section of document.querySelectorAll('main section, main aside, [role="main"] section, [role="main"] aside')) {
            if (ownHeading(section, labels.suggestedAccounts) && !section.querySelector('article') &&
                section.querySelector('a[href]') && !section.closest('article')) hide(section);
        }
    }
    function hideHomeFeed() {
        if (settings.hideHomeFeed) document.querySelectorAll('main article, [role="main"] article').forEach(hide);
    }
    function searchScopes(route) {
        if (route === 'search' || route === 'explore') return Array.from(document.querySelectorAll('main, [role="main"]'));
        return Array.from(document.querySelectorAll('[role="dialog"], [role="search"], section')).filter(scope => {
            const input = scope.querySelector('input[type="search"], input[placeholder], input[aria-label]');
            return input && visible(input) && (input.type === 'search' || labels.search.includes(normalize(input.placeholder)) ||
                labels.search.includes(normalize(input.getAttribute('aria-label'))));
        });
    }
    function hideSearchMediaRecommendations(route) {
        // Search account links and follow controls remain intact, even when Explore is blocked.
        for (const scope of searchScopes(route)) {
            for (const anchor of scope.querySelectorAll('a[href]')) {
                const path = pathOf(anchor);
                if (!['/p', '/reel', '/reels', '/tv'].some(base => matches(path, base))) continue;
                if (storiesRoots.some(root => anchor.contains(root) || root.contains(anchor))) continue;
                // A search dialog is intentionally handled separately from feed hide().
                anchor.setAttribute(marker, 'true'); hidden.add(anchor);
            }
        }
    }
    function shouldStopVideo(video) {
        return settings.minimalMode && settings.disableVideoAutoplay && detectRoute() === 'home' &&
            storiesRoots.length > 0 && !!video.closest('article') && !touchesStories(video) &&
            !video.closest('[role="dialog"]') && (userPlayback.get(video) || 0) < Date.now();
    }
    function restoreAutoplay() {
        for (const [video, value] of autoplayAttributes) {
            if (value === null) video.removeAttribute('autoplay'); else video.setAttribute('autoplay', value);
        }
        autoplayAttributes.clear();
    }
    function disableAutoplay() {
        for (const video of document.querySelectorAll('article video')) {
            if (!shouldStopVideo(video)) continue;
            if (!autoplayAttributes.has(video)) autoplayAttributes.set(video, video.getAttribute('autoplay'));
            video.removeAttribute('autoplay');
            if (!video.paused) video.pause();
        }
    }
    function installStyle() {
        if (document.getElementById('minimalig-style') || !document.documentElement) return;
        const style = document.createElement('style'); style.id = 'minimalig-style';
        style.textContent = window.__minimalIGCSS || '[data-minimalig-hidden="true"] { display:none !important; }';
        (document.head || document.documentElement).appendChild(style);
    }
    function sanitizeInstagramUI() {
        observer?.disconnect();
        try {
            installStyle();
            restoreHidden(); restoreAutoplay();
            const route = detectRoute();
            if (route !== lastRoute) { log('Route changed: ' + route); lastRoute = route; }
            protectStoriesTray();
            document.getElementById('minimalig-feed-notice')?.remove();
            if (!settings.minimalMode) return;
            if (isBlockedURL(location.href)) { location.replace('/'); return; }
            // No changes within Story viewer/auth/settings. DM gets nav-only cleanup.
            if (route === 'stories' || route === 'settings') return;
            const controls = navigationControls();

            // Keep Instagram navigation intact; only remove the Reels entry.
            hideReelsNavigation(controls);

            if (route !== 'messages') hideSearchMediaRecommendations(route);
            if (route === 'home') {
                followingOnly();
                hideSuggestedPosts(); hideSuggestedAccounts(); hideHomeFeed(); disableAutoplay();
            }
            const status = `${route}; stories=${storiesRoots.length > 0}; hidden=${hidden.size}`;
            if (status !== lastStatus) { log(status); lastStatus = status; }
        } catch {
            // Restore our changes on any selector/runtime failure.
            restoreHidden(); restoreAutoplay(); log('Cleaner error; original content restored');
        } finally { document.documentElement?.removeAttribute('data-minimalig-pending'); observeInstagramDOM(); }
    }
    function schedule() {
        if (timer !== null) return;
        timer = true;
        queueMicrotask(() => { timer = null; sanitizeInstagramUI(); });
    }
    function observeInstagramDOM() {
        if (!document.documentElement) return;
        if (!observer) observer = new MutationObserver(schedule);
        observer.observe(document.documentElement, {
            childList: true, subtree: true, characterData: true, attributes: true,
            attributeFilter: ['href', 'aria-label', 'aria-current', 'aria-selected', 'role', 'alt', 'placeholder', 'autoplay']
        });
    }
    // SPA URLs: wrap both methods, observe history traversal, and check URL locally
    // as a fallback. The interval makes no network requests.
    for (const name of ['pushState', 'replaceState']) {
        const original = history[name];
        history[name] = function(state, title, url) {
            if (url != null && isBlockedURL(url)) {
                location.replace('/'); return;
            }
            const result = original.apply(this, arguments); schedule(); return result;
        };
    }
    window.addEventListener('popstate', schedule);
    window.addEventListener('pageshow', schedule);
    let lastURL = location.href;
    setInterval(() => {
        if (!document.hidden && location.href !== lastURL) { lastURL = location.href; schedule(); }
    }, 1000);
    document.addEventListener('play', event => {
        if (event.target instanceof HTMLVideoElement && shouldStopVideo(event.target)) event.target.pause();
    }, true);
    function allowUserPlayback(event) {
        if (!event.isTrusted || !event.target.closest || event.target.closest('[role="dialog"]')) return;
        const control = event.target.closest('button, [role="button"]');
        const targetsPlayer = event.target.closest('video') || (control &&
            (control.querySelector('video') || hasLabel(control, ['play', 'play video', '재생', '동영상 재생'])));
        if (!targetsPlayer) return;
        const article = event.target.closest('article');
        if (article) article.querySelectorAll('video').forEach(video => userPlayback.set(video, Date.now() + 60 * 60 * 1000));
    }
    document.addEventListener('pointerdown', allowUserPlayback, true);
    document.addEventListener('keydown', event => { if (['Enter', ' '].includes(event.key)) allowUserPlayback(event); }, true);
    window.MinimalIG = Object.freeze({
        detectRoute, findStoriesTray, sanitizeInstagramUI, isBlockedURL,
        updateSettings(next) { settings = { ...defaults, ...next, keepStories: true }; sanitizeInstagramUI(); }
    });
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', sanitizeInstagramUI, { once: true });
    else sanitizeInstagramUI();
})();
