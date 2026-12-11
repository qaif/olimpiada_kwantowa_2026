"""Plik HTML jako interaktywna strona – w piaskownicy, bez originu serwisu (WM-HTML-01).

Prowadzący warsztaty przysyłają czasem **samodzielną aplikację HTML** (jeden plik: ``<style>``
i ``<script>`` w środku, bez zasobów z sieci) – np. laboratorium nierówności CHSH. Jako „kod do
pobrania” (WM-FMT-01) jest bezużyteczna dla ucznia, a otwarta zwyczajnie z naszego originu
wykonałaby cudzy skrypt **z sesją uczestnika**: odczyt ``csrftoken``, ``fetch`` do API serwisu
z ciasteczkami, podmiana strony. Dlatego strona idzie wyłącznie tym modułem i wyłącznie dla pliku,
który koordynator świadomie oznaczył (``WorkshopMaterial.render_as_page``).

**Model bezpieczeństwa.** Bajty pliku podaje aplikacja (widok ``workshop-material-page``, te same
bramki co pobranie), a odpowiedź niesie własną politykę ``PAGE_POLICY``:

- ``sandbox`` **bez** ``allow-same-origin`` – dokument dostaje origin nieprzezroczysty (opaque).
  Nie czyta ciasteczek serwisu, ``localStorage`` ani ``sessionStorage``, a każde żądanie do serwisu
  jest dla niego cross-origin (bez odczytu odpowiedzi). Flagi: ``allow-scripts`` (to jest
  aplikacja), ``allow-modals`` (``alert``/``confirm``), ``allow-popups`` (odnośnik w nowej karcie –
  okno dziedziczy piaskownicę, bo nie ma ``allow-popups-to-escape-sandbox``), ``allow-downloads``
  (eksport wyników do pliku). Bez ``allow-forms``, ``allow-top-navigation`` i ``allow-same-origin``,
- ``default-src 'none'`` i ``connect-src 'none'`` – strona nie wczyta niczego z sieci i nic nie
  wyśle (``fetch``, WebSocket, ``sendBeacon``); skrypty i style wyłącznie inline, obrazy, czcionki
  i media wyłącznie z ``data:``/``blob:``. To jest warunek dla autora: działa tylko plik
  samodzielny – mówi o tym podpowiedź pola w formularzu koordynatora,
- ``form-action 'none'``, ``base-uri 'none'`` – bez formularzy i bez podmiany bazy adresów,
- ``frame-ancestors 'self'`` (+ ``X-Frame-Options: SAMEORIGIN`` dla starszych przeglądarek) –
  stronę osadza wyłącznie strona materiału serwisu (``<iframe sandbox>``), nikt obcy.

Pozostałe nagłówki: ``nosniff``, ``Referrer-Policy: no-referrer``, ``Cache-Control: private,
no-store`` (dokłada też ``MaterialsAccessMixin``), ``Cross-Origin-Resource-Policy: same-origin``
i **bez** ``Content-Disposition`` (to ma być strona, nie załącznik).
``Cross-Origin-Opener-Policy: unsafe-none`` – świadomie, a nie domyślne ``same-origin`` Django.
COOP chroni okno z originem, którego ktoś mógłby nadużyć przez uchwyt ``window.opener``; ten dokument
ma origin nieprzezroczysty i nic do ochrony. ``same-origin`` przy originie nieprzezroczystym
odcinałoby za to aplikacji uchwyt do okien, które sama otwiera (``allow-popups``), a karta z „Otwórz”
i tak otwiera się z ``rel="noopener"``. HTML zabrania też COOP innego niż ``unsafe-none`` dokumentowi
ładowanemu w kontekście, który już jest w piaskownicy – ``unsafe-none`` nie zależy od tej reguły.

**Dlaczego żadna warstwa nie dokleja drugiej polityki.** Dwie polityki CSP przeglądarka egzekwuje
**razem** (przecięcie) – globalna polityka serwisu (nonce, bez ``'unsafe-inline'``) zablokowałaby
skrypt inline aplikacji. ``ContentSecurityPolicyMiddleware`` dokleja nagłówek wyłącznie wtedy, gdy
odpowiedź go nie ma; ``XFrameOptionsMiddleware`` – tak samo; ``SecurityMiddleware`` ustawia
``nosniff``, ``Referrer-Policy`` i COOP przez ``setdefault``. Caddy (``deploy/Caddyfile``, bloki
aplikacji) dokłada odpowiedziom aplikacji tylko HSTS, ``nosniff`` i ``Referrer-Policy: same-origin``
– bez CSP, ``X-Frame-Options`` i COOP; pilnuje tego test (``test_page.py``). ``same-origin`` od
proxy, gdyby wygrało z ``no-referrer``, znaczy dla dokumentu o originie nieprzezroczystym to samo:
żadne żądanie nie jest z nim same-origin, więc ``Referer`` nie wychodzi nigdzie.

**Treść** idzie strumieniem z magazynu (``MaterialStorage.open``) kawałkami ``CHUNK_BYTES`` – plik
HTML może mieć do ``WORKSHOP_FILE_MAX_MB`` (osadzone obrazy ``data:``), a wątek gunicorna nie
trzyma go w pamięci w całości.
"""

from __future__ import annotations

import logging
from collections.abc import Iterator

from django.http import HttpResponse, StreamingHttpResponse

from . import formats
from .models import WorkshopMaterial
from .storage import MaterialStorage

logger = logging.getLogger(__name__)

#: Flagi piaskownicy – **te same** w nagłówku CSP i w atrybucie ``sandbox`` ramki na stronie
#: materiału (szablon ``web/workshop_materials/detail.html``). Kolejność bez znaczenia.
SANDBOX_FLAGS = "allow-scripts allow-modals allow-popups allow-downloads"

#: Polityka strony – patrz docstring modułu. Jedna linia, bo idzie do nagłówka bez zmian.
PAGE_POLICY = "; ".join(
    [
        f"sandbox {SANDBOX_FLAGS}",
        "default-src 'none'",
        "script-src 'unsafe-inline'",
        "style-src 'unsafe-inline'",
        "img-src data: blob:",
        "font-src data:",
        "media-src data: blob:",
        "connect-src 'none'",
        "form-action 'none'",
        "base-uri 'none'",
        "frame-ancestors 'self'",
    ]
)

#: Nagłówki odpowiedzi poza ``Content-Type`` i CSP. ``Cache-Control`` dokłada też widok
#: (``add_never_cache_headers`` w ``MaterialsAccessMixin``) – oba zestawy mają ``private`` i ``no-store``.
PAGE_HEADERS = {
    "Content-Security-Policy": PAGE_POLICY,
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "SAMEORIGIN",
    "Referrer-Policy": "no-referrer",
    "Cache-Control": "private, no-store",
    "Cross-Origin-Resource-Policy": "same-origin",
    "Cross-Origin-Opener-Policy": "unsafe-none",
}

#: Kawałek strumienia z magazynu do klienta.
CHUNK_BYTES = 64 * 1024


def content_type(material: WorkshopMaterial) -> str:
    """``text/html`` w kodowaniu rozpoznanym przy wgrywaniu (HTML przyjmujemy wyłącznie w UTF-8)."""
    return f"text/html; charset={material.charset or formats.CHARSET_UTF8}"


def _chunks(stream) -> Iterator[bytes]:
    try:
        while chunk := stream.read(CHUNK_BYTES):
            yield chunk
    finally:
        stream.close()


def page_response(material: WorkshopMaterial, storage: MaterialStorage) -> HttpResponse:
    """Odpowiedź z bajtami pliku i nagłówkami piaskownicy. Wołający sprawdził dostęp i ``serves_as_page``.

    Magazyn niedostępny → 503 z krótkim tekstem (też z piaskownicą: to ta sama ramka na stronie
    materiału), zamiast 500 – uczestnik odświeży, a operator ma ostrzeżenie w logu.
    """
    try:
        stream = storage.open(material.object_key)
    except Exception:  # noqa: BLE001 - awaria magazynu nie może dać 500 w ramce na stronie materiału
        logger.warning("Nie udało się otworzyć pliku materiału #%s jako strony.", material.pk, exc_info=True)
        response = HttpResponse(
            "Strona jest chwilowo niedostępna – odśwież za chwilę.",
            content_type="text/plain; charset=utf-8",
            status=503,
        )
    else:
        response = StreamingHttpResponse(_chunks(stream), content_type=content_type(material))
    for name, value in PAGE_HEADERS.items():
        response[name] = value
    return response
