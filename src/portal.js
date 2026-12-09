/**
 * Все адреса почтового портала — в одном месте.
 * Если mail.ru / VK снова перенесут почту, править нужно только этот файл.
 */
const START_URL = 'https://e.mail.ru';

// Хосты, на которых открывается сама почта.
const MAIL_HOSTS = ['e.mail.ru', 'win.mail.ru', 'my.mail.ru', 'app.workspace.vk.ru'];

// Домены портала (вместе с поддоменами): открываются внутри приложения
// и получают разрешения (уведомления, камера, микрофон и т.п.).
const TRUSTED_DOMAINS = ['mail.ru', 'vk.ru', 'vk.com'];

// Хосты предпросмотра вложений: открываются в приложении, но без разрешений портала.
const PREVIEW_HOSTS = ['android.clients.google.com'];

// Страницы входа, на которых работает автовход.
const LOGIN_PAGES = [
  { host: 'id.vk.ru', path: '/auth' },
  { host: 'account.mail.ru', path: '/login' },
];

// Промежуточные хосты авторизации, на которых цепочка может зависнуть.
const REDIRECT_HOSTS = ['o2.mail.ru', 'auth.mail.ru'];
const REDIRECT_TITLE = /sota|redirect|перенаправл/i;

const LOGOUT_URL_PATTERNS = [
  '*://account.mail.ru/user/logout*',
  '*://account.mail.ru/logout*',
  '*://auth.mail.ru/cgi-bin/logout*',
  '*://id.vk.ru/logout*',
];

// Запросы авторизации, которые иногда прилетают как «скачивание файла».
const AUTH_DOWNLOAD_HOSTS = ['o2.mail.ru', 'auth.mail.ru', 'account.mail.ru', 'id.vk.ru', 'id.vk.com'];

// Домены, куки которых удаляются при повторном входе.
const COOKIE_DOMAINS = /(^|\.)(mail\.ru|vk\.ru|vk\.com|mycdn\.me)$/i;

function parse(url) {
  try { return new URL(url); } catch (e) { return null; }
}

function isTrustedUrl(url) {
  const u = parse(url);
  return !!u && u.protocol === 'https:' &&
    TRUSTED_DOMAINS.some(d => u.hostname === d || u.hostname.endsWith('.' + d));
}

function isPreviewUrl(url) {
  const u = parse(url);
  return !!u && u.protocol === 'https:' && PREVIEW_HOSTS.includes(u.hostname);
}

function isMailUrl(url) {
  const u = parse(url);
  return !!u && u.protocol === 'https:' && MAIL_HOSTS.includes(u.hostname);
}

function isLoginUrl(url) {
  const u = parse(url);
  return !!u && u.protocol === 'https:' && LOGIN_PAGES.some(p =>
    u.hostname === p.host && (u.pathname === p.path || u.pathname.startsWith(p.path + '/')));
}

// Только известные промежуточные страницы: незнакомый адрес не перезагружаем.
function isStuckCandidate(url, title) {
  const u = parse(url);
  if (!u || !isTrustedUrl(url) || isLoginUrl(url)) return false;
  return REDIRECT_HOSTS.includes(u.hostname) || REDIRECT_TITLE.test(title || '');
}

function isAuthDownload(url) {
  const u = parse(url);
  return !!u && AUTH_DOWNLOAD_HOSTS.includes(u.hostname);
}

// Страница портала (а не вложение), которую сервер отдал как «скачивание»:
// например https://e.mail.ru/inbox?...&wssa_auth_type=token → файл «inbox».
function isPageDownload(url) {
  return isMailUrl(url) && /^\/(mail\/?)?((inbox|messages\/inbox)\/?)?$/.test(new URL(url).pathname);
}

function composeUrl(mailto) {
  return `${START_URL}/compose/?mailto=${encodeURIComponent(mailto)}`;
}

module.exports = {
  START_URL, LOGOUT_URL_PATTERNS, COOKIE_DOMAINS,
  isTrustedUrl, isPreviewUrl, isMailUrl, isLoginUrl, isStuckCandidate, isAuthDownload, isPageDownload, composeUrl,
};
