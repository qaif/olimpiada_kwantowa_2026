# WM-HTML-01: Materiały z warsztatów – plik HTML jako interaktywna strona

## 0. Cel i granice

Prowadzący warsztaty przysłał samodzielną aplikację HTML (laboratorium nierówności Bella/CHSH:
jeden plik ok. 12 KB, `<style>` i jeden `<script>` w środku, bez zasobów z sieci, bez pamięci
przeglądarki). Wgrana jako materiał „plik” jest dziś – zgodnie z WM-FMT-01 § 3 – **kodem do pobrania**
(`text/plain` w załączniku) i podglądem kodu w `<pre>`. Dla ucznia to bezużyteczne: aplikację trzeba
otworzyć w przeglądarce.

Zadanie pozwala koordynatorowi **oznaczyć plik HTML** jako „Pokaż jako interaktywną stronę”;
uczestnik otwiera go wtedy jednym kliknięciem. Granice:

- dotyczy wyłącznie `kind=file` z `file_format=html` (format rozpoznany po treści przy wgrywaniu);
  SVG – nie (obrazek nie potrzebuje skryptów, podgląd kodu SVG jest),
- domyślnie wyłączone; HTML bez oznaczenia zachowuje się **dokładnie** jak przed zadaniem,
- dostęp się nie zmienia: te same bramki co pobranie (`MaterialsAccessMixin`,
  `services.visible_materials`),
- bez nowych zależności i bez JavaScriptu po naszej stronie.

## 1. Model zagrożeń

Plik od prowadzącego otwarty **z originu serwisu** wykonałby cudzy skrypt z sesją uczestnika:
odczyt ciasteczek dostępnych skryptom (`csrftoken`), `fetch` do API i paneli serwisu z ciasteczkami
sesji (odczyt danych, akcje w imieniu ucznia), podmiana strony na fałszywe logowanie. Podpisany
adres magazynu też nie wchodzi w grę: magazyn na produkcji to `<domena>:9000` – ten sam host dla
ciasteczek – i Caddy daje mu CSP `sandbox` bez `allow-scripts` właśnie po to, żeby nic się tam nie
wykonało (WM-FMT-01 § 3).

Rozwiązanie: stronę podaje **aplikacja** osobnym widokiem, z polityką CSP `sandbox` **bez**
`allow-same-origin`. Dokument dostaje wtedy origin nieprzezroczysty (opaque): nie czyta ciasteczek,
`localStorage` ani `sessionStorage` serwisu, każde żądanie do serwisu jest dla niego cross-origin,
a `connect-src 'none'` i tak nie pozwala mu wysłać niczego.

## 2. Model danych

`WorkshopMaterial.render_as_page` – `BooleanField(default=False)`, migracja
`workshop_materials.0003_workshopmaterial_render_as_page` (`AddField`). Właściwości:

- `can_render_as_page` – plik HTML (`kind=file`, `file_format == formats.PAGE_FORMAT`),
- `serves_as_page` – `render_as_page and can_render_as_page`; flaga na innym formacie (np. wpisana
  ręcznie w bazie) **nie** robi z pliku strony,
- `clean()` – `ValidationError` (`render_as_page`, kod `not_html`) dla flagi poza HTML-em,
- `format_label` – „Strona interaktywna (HTML)” zamiast „HTML jako kod”, gdy `serves_as_page`.

## 3. Widok i nagłówki

`GET /warsztaty/materialy/<id>/strona/` (`web:workshop-material-page`,
`apps.web.views.workshop_materials.WorkshopMaterialPageView`): `MaterialsAccessMixin` (przełącznik
→ 404, anonim → logowanie, konto bez roli w konkursie → 403, cudzy/szkic/niegotowy → 404), potem
`serves_as_page` (inaczej 404). Treść idzie strumieniem z `MaterialStorage.open` (kawałki 64 KB).
Otwarcie liczy się jako wyświetlenie (`stats.record_view`, bez koordynatora); błąd magazynu → 503
z tymi samymi nagłówkami i bez licznika. Nagłówki (`apps.workshop_materials.page.PAGE_HEADERS`):

| Nagłówek | Wartość |
|---|---|
| `Content-Type` | `text/html; charset=<charset materiału albo utf-8>` |
| `Content-Security-Policy` | `sandbox allow-scripts allow-modals allow-popups allow-downloads; default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:; font-src data:; media-src data: blob:; connect-src 'none'; form-action 'none'; base-uri 'none'; frame-ancestors 'self'` |
| `X-Frame-Options` | `SAMEORIGIN` (zgodnie z `frame-ancestors 'self'`; dla starszych przeglądarek) |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `no-referrer` |
| `Cache-Control` | `private, no-store` (+ `no-cache, must-revalidate, max-age=0` z `add_never_cache_headers`) |
| `Cross-Origin-Resource-Policy` | `same-origin` |
| `Cross-Origin-Opener-Policy` | `unsafe-none` – dokument ma origin nieprzezroczysty i nic do ochrony przed `window.opener`, a `same-origin` odcinałoby aplikacji okna, które sama otwiera; karta z „Otwórz” i tak ma `rel="noopener"` |
| `Content-Disposition` | brak (to strona, nie załącznik) |

Flagi piaskownicy: `allow-scripts` (aplikacja), `allow-modals` (`alert`/`confirm`), `allow-popups`
(okno dziedziczy piaskownicę – nie ma `allow-popups-to-escape-sandbox`), `allow-downloads` (eksport
wyników). Świadomie **bez** `allow-same-origin`, `allow-forms`, `allow-top-navigation`.

**Jedna polityka, bez dublowania.** Dwie polityki CSP przeglądarka egzekwuje razem (przecięcie) –
globalna polityka serwisu (nonce, bez `'unsafe-inline'`) zablokowałaby skrypt aplikacji, a
`X-Frame-Options: DENY` – ramkę. Dlatego:

1. `ContentSecurityPolicyMiddleware` dokleja CSP tylko odpowiedzi, która jej nie ma (bez zmian),
2. `XFrameOptionsMiddleware` nie nadpisuje istniejącego `X-Frame-Options` (bez zmian),
3. `SecurityMiddleware` ustawia `nosniff`, `Referrer-Policy` i COOP przez `setdefault` (bez zmian),
4. Caddy (`deploy/Caddyfile` i bloki aplikacji w `scripts/render_caddyfile.sh`) dokłada odpowiedziom
   aplikacji wyłącznie HSTS, `nosniff` i `Referrer-Policy: same-origin` – bez CSP,
   `X-Frame-Options` i COOP; pilnuje tego test. Konfiguracji proxy zadanie **nie zmienia**.
   `Referrer-Policy: same-origin` z proxy, gdyby wygrało z `no-referrer`, znaczy dla dokumentu
   o originie nieprzezroczystym to samo: żadne żądanie nie jest z nim same-origin, więc `Referer`
   nie wychodzi nigdzie.

## 4. Strona uczestnika

- **Lista** (`/warsztaty/materialy/`): karta ma etykietę „Strona interaktywna (HTML)” i przyciski
  „Otwórz” (strona w nowej karcie, `target="_blank" rel="noopener noreferrer"`) i „Zobacz” (strona
  materiału). Nie ma „Pobierz” ani „HTML jako kod”.
- **Strona materiału** (`/warsztaty/materialy/<id>/`): „Otwórz” (nowa karta), drugorzędne „Pobierz plik
  HTML” (dotychczasowe pobranie: `text/plain` w załączniku) i ramka
  `<iframe sandbox="allow-scripts allow-modals allow-popups allow-downloads" referrerpolicy="no-referrer">`
  o wysokości 80 % okna (min. 30 rem). Kod aplikacji nigdy nie trafia do DOM-u strony serwisu (podgląd
  kodu jest wtedy pominięty). Sama strona materiału nie liczy wyświetlenia – liczy je żądanie ramki.
- **`frame-src`** globalnej polityki to zamknięta lista dostawców osadzeń. Widok strony materiału
  wpisuje do `request._csp_frame_sources` (`apps.web.middleware.CSP_FRAME_SOURCES_ATTR`) **pełny adres
  strony** (ze ścieżką), a `build_policy(frame_sources=…)` dokłada go do `frame-src` tej jednej
  odpowiedzi. `'self'` nie dochodzi; pozostałe strony mają politykę co do bajtu dawną.
- Podgląd koordynatora (`…/materials/<id>/preview/`) pokazuje – jak dotąd – kod, także dla szkicu:
  strona w ramce istnieje tylko dla opublikowanego, gotowego materiału.

## 5. Formularz koordynatora

Pole „Pokaż jako interaktywną stronę” (z podpowiedzią o piaskownicy i o tym, że działa tylko plik
samodzielny) jest **wyłącznie** w formularzu edycji materiału, który jest plikiem HTML. Nowy materiał
go nie ma (format znany dopiero po sprawdzeniu treści), inny format – też nie; wartość wysłana mimo
to nie ma do czego trafić. Zmiana trafia do audytu (`workshop_material.updated`, pole
`render_as_page`).

## 6. Testy

`apps/workshop_materials/tests/test_page.py`: anonim → logowanie; konto bez roli i uczestnik innego
konkursu → 403; przełącznik wyłączony, szkic, plik w skanie/odrzucony, materiał innego konkursu → 404;
HTML bez flagi – 404 i zachowanie jak dotąd (podgląd kodu, „HTML jako kod” na liście); flaga na PDF-ie
– 404; nagłówki (dokładnie jedna CSP = `PAGE_POLICY`, bez `allow-same-origin`, bez nonce'a,
`X-Frame-Options: SAMEORIGIN`, `nosniff`, `no-referrer`, CORP, COOP, `private`+`no-store`, bez
`Content-Disposition`); wyświetlenie liczone bez koordynatora; 503 przy awarii magazynu; ramka
z `sandbox` i `frame-src` z adresem strony (bez `'self'`), inne strony bez niego; lista z „Otwórz”;
formularz (pole tylko przy HTML-u, ignorowane przy PDF-ie, brak w nowym materiale); `clean()` dla SVG,
PDF i odnośnika; nagłówki bloków aplikacji w `deploy/Caddyfile` i `scripts/render_caddyfile.sh`.

## 7. Wdrożenie

Migracja `0003` (dodanie kolumny z wartością domyślną – bez przestoju). Po wdrożeniu koordynator
zaznacza pole w „Zmień” przy materiale albo operator w powłoce Django:

```
python manage.py shell -c "from apps.workshop_materials.models import WorkshopMaterial as M; m = M.objects.get(pk=24); assert m.can_render_as_page, m.file_format; m.render_as_page = True; m.save(update_fields=['render_as_page', 'updated_at']); print(m.pk, m.serves_as_page, m.is_visible)"
```

## 8. Dokumentacja

PODRĘCZNIK-ORGANIZATORA § 4.11 (pole i piaskownica), PODRĘCZNIK-UCZESTNIKA (materiały z warsztatów),
WM-FMT-01 § 3 (wyjątek od „HTML nigdy jako strona”), CHANGELOG v0.60.0.
