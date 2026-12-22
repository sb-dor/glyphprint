/// The settings page. It contains no settings: the script asks for them with
/// the admin key taken from the address after `#`.
const settingsPage = r'''
<!doctype html>
<html lang="ru">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>glyphprint bridge</title>
<style>
  :root { color-scheme: light dark; }
  body { font: 16px/1.45 system-ui, sans-serif; max-width: 38rem; margin: 2rem auto; padding: 0 1rem; }
  h1 { font-size: 1.35rem; }
  h2 { font-size: 1rem; margin: 1.6rem 0 .4rem; }
  input, textarea, button { font: inherit; padding: .4rem .55rem; box-sizing: border-box; }
  input, textarea { border: 1px solid #8888; border-radius: 6px; background: transparent; color: inherit; }
  textarea, .wide { width: 100%; }
  button { border: 1px solid #8888; border-radius: 6px; cursor: pointer; }
  .printer { display: grid; grid-template-columns: 1fr 1.4fr 5rem auto auto; gap: .4rem; margin-bottom: .4rem; }
  .printer input { min-width: 0; }
  .hint { opacity: .7; font-size: .85rem; margin: .25rem 0; }
  .row { display: flex; gap: .4rem; }
  #status { min-height: 1.5rem; white-space: pre-wrap; }
  .error { color: #c62828; }
  @media (max-width: 34rem) { .printer { grid-template-columns: 1fr 1fr; } }
</style>
<h1>glyphprint bridge</h1>
<div id="status" role="status"></div>
<form id="form" hidden>
  <h2 data-t="printers"></h2>
  <p class="hint" data-t="printersHint"></p>
  <div id="printers"></div>
  <button type="button" id="add" data-t="add"></button>

  <h2 data-t="origins"></h2>
  <p class="hint" data-t="originsHint"></p>
  <textarea id="origins" rows="3" spellcheck="false"></textarea>

  <h2 data-t="token"></h2>
  <p class="hint" data-t="tokenHint"></p>
  <div class="row">
    <input id="token" class="wide" spellcheck="false" autocomplete="off">
    <button type="button" id="copy" data-t="copy"></button>
  </div>

  <h2 data-t="port"></h2>
  <input id="port" type="number" min="1" max="65535" required>

  <p><button type="submit" data-t="save"></button></p>
</form>
<script>
'use strict';
const texts = {
  ru: {
    printers: 'Принтеры', printersHint: 'Имя, по которому печатает приложение, IP-адрес и порт.',
    name: 'Имя', host: 'IP-адрес', add: 'Добавить принтер', remove: 'Удалить', test: 'Тест',
    origins: 'Адреса веб-приложения', originsHint: 'По одному в строке, например https://kassa.example.com',
    token: 'Токен', tokenHint: 'Этот токен впишите в настройках кассы.', copy: 'Копировать',
    port: 'Порт моста', save: 'Сохранить', saved: 'Сохранено.',
    restart: 'Сохранено. Новый порт заработает после перезапуска моста.',
    copied: 'Токен скопирован.', printed: 'Отправлено на принтер.',
    failed: 'Не напечаталось: принтер недоступен. Проверьте IP и порт.',
    saveFirst: 'Сначала сохраните изменения.', duplicate: 'Имена принтеров не должны повторяться.',
    noKey: 'Откройте эту страницу по ссылке, которую мост пишет при запуске.',
    offline: 'Мост не отвечает.',
    stale: 'Настройки изменили в другом окне. Обновите страницу и повторите.'
  },
  en: {
    printers: 'Printers', printersHint: 'The name your app prints to, the IP address and the port.',
    name: 'Name', host: 'IP address', add: 'Add printer', remove: 'Remove', test: 'Test',
    origins: 'Web app addresses', originsHint: 'One per line, for example https://kassa.example.com',
    token: 'Token', tokenHint: 'Enter this token in the settings of your web app.', copy: 'Copy',
    port: 'Bridge port', save: 'Save', saved: 'Saved.',
    restart: 'Saved. The new port is used after the bridge restarts.',
    copied: 'Token copied.', printed: 'Sent to the printer.',
    failed: 'Not printed: the printer cannot be reached. Check the IP and port.',
    saveFirst: 'Save your changes first.', duplicate: 'Printer names must differ.',
    noKey: 'Open this page with the link the bridge prints when it starts.',
    offline: 'The bridge does not answer.',
    stale: 'The settings were changed elsewhere. Reload the page and try again.'
  }
};
const t = texts[navigator.language.startsWith('ru') ? 'ru' : 'en'];
document.documentElement.lang = t === texts.ru ? 'ru' : 'en';
for (const e of document.querySelectorAll('[data-t]')) e.textContent = t[e.dataset.t];
const $ = (id) => document.getElementById(id);

// The key leaves the address bar at once and lives as long as the tab.
if (location.hash.length > 1) {
  sessionStorage.setItem('key', location.hash.slice(1));
  history.replaceState(null, '', location.pathname);
}
// A link pasted into an open tab changes only the part after "#".
addEventListener('hashchange', () => location.reload());
let dirty = false;
let revision = '';

function show(text, error) {
  $('status').textContent = text;
  $('status').className = error ? 'error' : '';
}

async function call(method, path, body) {
  const headers = { authorization: 'Bearer ' + (sessionStorage.getItem('key') || '') };
  if (body) headers['content-type'] = 'application/json';
  try {
    const response = await fetch(path, { method, headers, body: body && JSON.stringify(body) });
    return [response.status, await response.json().catch(() => ({}))];
  } catch (e) {
    return [0, {}];
  }
}

function input(value, label) {
  const e = document.createElement('input');
  e.value = value;
  e.placeholder = label;
  e.setAttribute('aria-label', label);
  e.required = true;
  return e;
}

function button(label, onClick) {
  const e = document.createElement('button');
  e.type = 'button';
  e.textContent = label;
  e.addEventListener('click', onClick);
  return e;
}

function addPrinter(name, address) {
  const at = address.lastIndexOf(':');
  const row = document.createElement('div');
  row.className = 'printer';
  const nameInput = input(name, t.name);
  const port = input(at < 0 ? '9100' : address.slice(at + 1), 'Port');
  port.type = 'number';
  port.min = 1;
  port.max = 65535;
  row.append(
    nameInput,
    input(at < 0 ? address : address.slice(0, at), t.host),
    port,
    button(t.test, async () => {
      if (dirty) return show(t.saveFirst, true);
      const [status] = await call('POST', 'settings/test/' + encodeURIComponent(nameInput.value));
      show(status === 200 ? t.printed : status === 0 ? t.offline : t.failed, status !== 200);
    }),
    button(t.remove, () => { row.remove(); dirty = true; })
  );
  $('printers').append(row);
}

$('add').addEventListener('click', () => { addPrinter('', ''); dirty = true; });
$('form').addEventListener('input', () => { dirty = true; });
$('copy').addEventListener('click', async () => {
  await navigator.clipboard.writeText($('token').value);
  show(t.copied);
});

$('form').addEventListener('submit', async (event) => {
  event.preventDefault();
  const printers = Object.create(null);
  for (const row of $('printers').children) {
    const [name, host, port] = [...row.querySelectorAll('input')].map((e) => e.value.trim());
    if (name in printers) return show(t.duplicate, true);
    printers[name] = host + ':' + port;
  }
  const [status, body] = await call('PUT', 'settings/config', {
    revision,
    port: Number($('port').value),
    token: $('token').value.trim(),
    origins: $('origins').value.split('\n').map((s) => s.trim()).filter(Boolean),
    printers
  });
  if (status === 200) {
    dirty = false;
    revision = body.revision;
    show(body.restartNeeded ? t.restart : t.saved);
  } else {
    const known = { 0: t.offline, 401: t.noKey, 409: t.stale };
    show(known[status] || body.message || String(status), true);
  }
});

(async () => {
  const [status, config] = await call('GET', 'settings/config');
  if (status !== 200) return show(status === 0 ? t.offline : t.noKey, true);
  for (const [name, address] of Object.entries(config.printers)) addPrinter(name, address);
  $('origins').value = config.origins.join('\n');
  $('token').value = config.token;
  $('port').value = config.port;
  revision = config.revision;
  $('form').hidden = false;
})();
</script>
</html>
''';
