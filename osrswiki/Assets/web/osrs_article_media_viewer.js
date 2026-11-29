(function () {
    'use strict';
    if (window.__osrsArticleMediaViewer) {
        return;
    }
    window.__osrsArticleMediaViewer = true;

    var IMAGE_EXT = /\.(gif|jpe?g|png|webp|svg|bmp|tiff?)(?:$|[?#])/i;
    var FILE_NS = /^(file|media|image):/i;
    var MIN_INTRINSIC = 100;
    var MIN_MARKED = 64;
    var CONTENT_SELECTOR = '.infobox-image, .thumb, .thumbinner, figure, .gallerybox, .gallery';
    var EXCLUDE_SELECTOR = [
        '.mw-kartographer-map',
        '.osrs-native-map',
        '.maplibre',
        '[hidden]',
        '.osrs-switcher-pool',
        '.infobox-switch-pool',
        '.navbox',
        '.infobox-bonuses',
        '.infobox-bonuses-image',
        '.scp',
        '.wikitable',
        '.mw-editsection',
        '.nomobile'
    ].join(', ');

    function decodeTitle(title) {
        try {
            return decodeURIComponent(String(title || '').replace(/_/g, ' '));
        } catch (error) {
            return String(title || '').replace(/_/g, ' ');
        }
    }

    function pageNameFromPath(pathname) {
        if (!pathname) {
            return '';
        }
        if (pathname.indexOf('/w/') === 0) {
            return decodeTitle(pathname.slice(3));
        }
        if (pathname.indexOf('/wiki/') === 0) {
            return decodeTitle(pathname.slice(6));
        }
        return '';
    }

    function isFileNamespace(name) {
        return FILE_NS.test(name || '');
    }

    function isImageFileName(name) {
        return IMAGE_EXT.test(name || '');
    }

    function absoluteUrl(value) {
        if (!value) {
            return '';
        }
        try {
            return new URL(value, document.baseURI).href;
        } catch (error) {
            return String(value);
        }
    }

    function wikiFileTitleFromHref(href) {
        try {
            var url = new URL(href, document.baseURI);
            var name = pageNameFromPath(url.pathname);
            if (isFileNamespace(name) && isImageFileName(name)) {
                return 'File:' + name.replace(/^[^:]+:/, '');
            }
        } catch (error) {
            return '';
        }
        return '';
    }

    function originalFromThumb(src) {
        try {
            var url = new URL(src, document.baseURI);
            var parts = url.pathname.split('/').filter(Boolean);
            var thumbIndex = parts.indexOf('thumb');
            var imagesIndex = parts.indexOf('images');
            if (thumbIndex >= 0 && imagesIndex >= 0 && parts.length > thumbIndex + 3) {
                var hash1 = parts[thumbIndex + 1];
                var hash2 = parts[thumbIndex + 2];
                var filename = parts[thumbIndex + 3];
                var rebuilt = parts.slice(0, imagesIndex + 1).concat([hash1, hash2, filename]);
                url.pathname = '/' + rebuilt.join('/');
                url.search = '';
                url.hash = '';
                return url.href;
            }
            return url.href;
        } catch (error) {
            return src;
        }
    }

    function currentSrc(image) {
        var candidates = [
            image.getAttribute('data-osrs-deferred-src'),
            image.getAttribute('data-src'),
            image.currentSrc,
            image.getAttribute('src')
        ];
        for (var index = 0; index < candidates.length; index += 1) {
            var src = candidates[index] || '';
            if (src && src.indexOf('data:') !== 0) {
                return src;
            }
        }
        return '';
    }

    function captionFor(image, link) {
        var figure = image.closest('figure');
        if (figure) {
            var figcaption = figure.querySelector('figcaption');
            if (figcaption && figcaption.textContent.trim()) {
                return figcaption.textContent.trim();
            }
        }
        var gallerybox = image.closest('.gallerybox');
        if (gallerybox) {
            var galleryText = gallerybox.querySelector('.gallerytext');
            if (galleryText && galleryText.textContent.trim()) {
                return galleryText.textContent.trim();
            }
        }
        var thumbinner = image.closest('.thumbinner');
        if (thumbinner) {
            var thumbcaption = thumbinner.querySelector('.thumbcaption');
            if (thumbcaption && thumbcaption.textContent.trim()) {
                return thumbcaption.textContent.trim();
            }
        }
        return (image.getAttribute('alt') ||
            image.getAttribute('title') ||
            (link && link.getAttribute('title')) ||
            '').trim();
    }

    function parsePx(value) {
        var number = parseInt(value || '0', 10);
        return isFinite(number) && number > 0 ? number : 0;
    }

    function imageSizeHint(image) {
        var fileW = parsePx(image.getAttribute('data-file-width'));
        var fileH = parsePx(image.getAttribute('data-file-height'));
        var attrW = parsePx(image.getAttribute('width'));
        var attrH = parsePx(image.getAttribute('height'));
        var natW = image.naturalWidth || 0;
        var natH = image.naturalHeight || 0;
        return {
            intrinsic: Math.max(fileW, fileH, natW, natH),
            marked: Math.max(attrW, attrH)
        };
    }

    function isIconFileName(name) {
        var normalized = decodeTitle(name || '').replace(/^File:/i, '').toLowerCase();
        if (/(^|[\s_])icon(s)?([\s_.]|$)/.test(normalized)) {
            return true;
        }
        if (/^coins([\s_]|$|\d)/.test(normalized)) {
            return true;
        }
        if (/\bbadge\b/.test(normalized)) {
            return true;
        }
        return false;
    }

    function canonicalFileKey(title, src) {
        if (title) {
            return decodeTitle(title).replace(/^File:/i, '').replace(/_/g, ' ').toLowerCase();
        }
        return (src || '').toLowerCase();
    }

    function isSkippedImage(image) {
        if (!image || image.tagName !== 'IMG') {
            return true;
        }
        if (image.closest('.mw-kartographer-map, .osrs-native-map, .maplibre')) {
            return true;
        }
        if (image.closest('[hidden], .osrs-switcher-pool, .infobox-switch-pool')) {
            return true;
        }
        var hint = imageSizeHint(image);
        if (hint.intrinsic === 1 && hint.marked <= 1) {
            return true;
        }
        var src = currentSrc(image);
        if (!src || src.indexOf('data:') === 0) {
            return true;
        }
        return false;
    }

    function fileTitleFromImage(image, link) {
        if (link) {
            var fromHref = wikiFileTitleFromHref(link.getAttribute('href') || link.href || '');
            if (fromHref) {
                return fromHref;
            }
        }
        var src = currentSrc(image);
        try {
            var url = new URL(src, document.baseURI);
            var parts = url.pathname.split('/').filter(Boolean);
            var name = parts[parts.length - 1] || '';
            name = name.replace(/^\d+px-/, '');
            name = name.replace(/\.svg\.png$/i, '.svg');
            if (isImageFileName(name)) {
                return 'File:' + decodeTitle(name);
            }
        } catch (error) {
            return '';
        }
        return '';
    }

    function isWikiImageSource(src) {
        return /\/images\//.test(src || '') && isImageFileName(src);
    }

    function articleLinkWrapsImage(link) {
        if (!link) {
            return false;
        }
        var href = link.getAttribute('data-osrs-article-href') ||
            link.getAttribute('href') ||
            link.href ||
            '';
        try {
            var url = new URL(href, document.baseURI);
            var name = pageNameFromPath(url.pathname);
            if (!name || isFileNamespace(name) || /^special:/i.test(name)) {
                return false;
            }
            return url.pathname.indexOf('/w/') === 0 || url.pathname.indexOf('/wiki/') === 0;
        } catch (error) {
            return false;
        }
    }

    function isContentPlacement(image) {
        return !!(image.closest(CONTENT_SELECTOR));
    }

    function isExcludedContainer(image) {
        return !!(image.closest(EXCLUDE_SELECTOR));
    }

    function shouldCollect(image, link) {
        if (isSkippedImage(image)) {
            return false;
        }
        if (isExcludedContainer(image)) {
            return false;
        }
        var title = fileTitleFromImage(image, link);
        if (isIconFileName(title)) {
            return false;
        }
        var src = currentSrc(image);
        if (!isWikiImageSource(src) && !title) {
            return false;
        }
        if (isContentPlacement(image)) {
            return true;
        }
        if (image.closest('.inventory-image')) {
            return false;
        }
        var hint = imageSizeHint(image);
        return hint.intrinsic >= MIN_INTRINSIC || hint.marked >= MIN_MARKED;
    }

    function itemFromImage(image) {
        if (!image) {
            return null;
        }
        var src = currentSrc(image);
        var link = image.closest('a');
        var title = fileTitleFromImage(image, link);
        if (!src && !title) {
            return null;
        }
        var hint = imageSizeHint(image);
        return {
            thumbnailUrl: absoluteUrl(src),
            originalUrl: originalFromThumb(src),
            fileTitle: title,
            caption: captionFor(image, link),
            width: hint.intrinsic || hint.marked || 0,
            height: hint.intrinsic || hint.marked || 0
        };
    }

    function collect() {
        var root = document.querySelector('#mw-content-text, .mw-parser-output') || document.body;
        if (!root || !root.querySelectorAll) {
            return [];
        }
        var images = root.querySelectorAll('img');
        var items = [];
        var seen = {};
        for (var index = 0; index < images.length; index += 1) {
            var image = images[index];
            var link = image.closest('a');
            if (!shouldCollect(image, link)) {
                continue;
            }
            var item = itemFromImage(image);
            if (!item) {
                continue;
            }
            var key = canonicalFileKey(item.fileTitle, item.originalUrl || item.thumbnailUrl);
            if (!key || seen[key]) {
                continue;
            }
            seen[key] = true;
            items.push(item);
        }
        return items;
    }

    function indexOfItem(item, items) {
        if (!item) {
            return -1;
        }
        var key = canonicalFileKey(item.fileTitle, item.originalUrl || item.thumbnailUrl);
        for (var index = 0; index < items.length; index += 1) {
            var candidate = canonicalFileKey(
                items[index].fileTitle,
                items[index].originalUrl || items[index].thumbnailUrl
            );
            if (key && candidate === key) {
                return index;
            }
        }
        return -1;
    }

    function post(payload) {
        if (window.osrsArticleMediaViewerBridge &&
            typeof window.osrsArticleMediaViewerBridge.open === 'function') {
            window.osrsArticleMediaViewerBridge.open(JSON.stringify(payload));
            return true;
        }
        if (window.webkit &&
            window.webkit.messageHandlers &&
            window.webkit.messageHandlers.osrsArticleMediaViewer) {
            window.webkit.messageHandlers.osrsArticleMediaViewer.postMessage(payload);
            return true;
        }
        return false;
    }

    function openFromImage(image) {
        var item = itemFromImage(image);
        if (!item) {
            return false;
        }
        var gallery = collect();
        var index = indexOfItem(item, gallery);
        var items = gallery;
        if (index < 0) {
            items = [item];
            index = 0;
        }
        var rect = image.getBoundingClientRect();
        return post({
            action: 'open',
            index: index,
            items: items,
            sourceRect: {
                x: rect.x,
                y: rect.y,
                width: rect.width,
                height: rect.height
            }
        });
    }

    function onClick(event) {
        var target = event.target;
        if (target && target.nodeType === 3) {
            target = target.parentElement;
        }
        if (!target || !target.closest) {
            return;
        }
        var image = target.closest('img');
        var link = target.closest('a');
        if (!image && link) {
            image = link.querySelector('img');
        }
        if (!image) {
            return;
        }
        if (articleLinkWrapsImage(image.closest('a') || link)) {
            return;
        }
        var src = currentSrc(image);
        var fileTitle = fileTitleFromImage(image, image.closest('a') || link);
        if (!fileTitle && !isWikiImageSource(src)) {
            return;
        }
        event.preventDefault();
        event.stopPropagation();
        event.stopImmediatePropagation();
        openFromImage(image);
    }

    document.addEventListener('click', onClick, true);
    window.osrsCollectArticleMedia = collect;
    window.osrsOpenArticleMedia = openFromImage;
})();
