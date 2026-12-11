"""Plik HTML jako interaktywna strona w piaskownicy (WM-HTML-01) – ``/warsztaty/materialy/<id>/strona/``.

Przedmiotem jest to, od czego zależy bezpieczeństwo cudzego skryptu wykonywanego „u nas”:

- stronę dostaje dokładnie ten, kto może pobrać plik (te same bramki), i tylko materiał oznaczony
  przez koordynatora – HTML bez oznaczenia zostaje kodem do pobrania, jak przed WM-HTML-01,
- odpowiedź ma **jedną** politykę CSP z ``sandbox`` bez ``allow-same-origin`` (żadna warstwa nie
  dokleja drugiej, która zablokowałaby skrypt inline), bez ``X-Frame-Options: DENY`` i bez
  ``Content-Disposition``; strona materiału osadza ją w ``<iframe sandbox>`` i dopuszcza w swoim
  ``frame-src`` wyłącznie jej adres,
- proxy (``deploy/Caddyfile``) nie dokłada odpowiedziom aplikacji CSP ani ``X-Frame-Options``,
- pole „Pokaż jako interaktywną stronę” istnieje wyłącznie przy pliku HTML.
"""

from __future__ import annotations

import os
import re
from pathlib import Path

import pytest
from django.conf import settings
from django.core.exceptions import ValidationError

from apps.accounts.models import CompetitionRole
from apps.accounts.tests.factories import ParticipantFactory, UserFactory
from apps.tenancy.tests.factories import grant_membership
from apps.workshop_materials import page as page_module
from apps.workshop_materials.models import MaterialKind, MaterialStatus, WorkshopMaterial

from .helpers import FakeMaterialStorage, enable, key_of, make_material, workshops_page_for

pytestmark = pytest.mark.django_db

LIST = "/warsztaty/materialy/"
COORDINATOR = "/coordinator/workshops/materials/"
APP_HTML = (
    "<!doctype html><html><head><meta charset='utf-8'><style>body{margin:0}</style></head>"
    "<body><h1>Nierówność CHSH – |S| ≤ 2</h1><script>document.title = 'lab';</script></body></html>"
).encode()


@pytest.fixture
def ready(competition):
    enable(competition)
    workshops_page_for(competition)
    return competition


def html_material(competition, *, render_as_page: bool = True, **kwargs) -> WorkshopMaterial:
    return make_material(
        competition,
        kind=MaterialKind.FILE,
        file_format="html",
        content=APP_HTML,
        title="Laboratorium CHSH",
        charset="utf-8",
        render_as_page=render_as_page,
        **kwargs,
    )


def page_url(material) -> str:
    return f"{LIST}{material.pk}/strona/"


def body(response) -> bytes:
    return b"".join(response.streaming_content)


# --- bramki -------------------------------------------------------------------------------------


def test_anonymous_is_sent_to_the_login_page(client_for, ready):
    response = client_for(ready).get(page_url(html_material(ready)))

    assert response.status_code == 302
    assert response["Location"].startswith("/login/?next=")


def test_account_without_a_role_in_this_competition_is_403(client_for, ready, other_competition):
    material = html_material(ready)
    outsider = client_for(ready)
    outsider.force_login(UserFactory())
    profile = ParticipantFactory(competition=other_competition)
    grant_membership(profile.user, other_competition, CompetitionRole.PARTICIPANT)
    foreign_participant = client_for(ready)
    foreign_participant.force_login(profile.user)

    assert outsider.get(page_url(material)).status_code == 403
    assert foreign_participant.get(page_url(material)).status_code == 403


def test_flag_off_is_404(participant_client, competition):
    workshops_page_for(competition)
    material = html_material(competition)

    assert participant_client.get(page_url(material)).status_code == 404


@pytest.mark.parametrize(
    ("published", "status"),
    [(False, MaterialStatus.READY), (True, MaterialStatus.SCANNING), (True, MaterialStatus.REJECTED)],
)
def test_drafts_and_unscanned_pages_are_404(participant_client, ready, published, status):
    material = html_material(ready, published=published, status=status)

    assert participant_client.get(page_url(material)).status_code == 404


def test_material_of_another_competition_is_404(participant_client, ready, other_competition):
    enable(other_competition)
    foreign = html_material(other_competition)

    assert participant_client.get(page_url(foreign)).status_code == 404


def test_html_without_the_flag_keeps_the_old_behaviour(participant_client, ready):
    material = html_material(ready, render_as_page=False)

    assert participant_client.get(page_url(material)).status_code == 404
    detail = participant_client.get(f"{LIST}{material.pk}/").content.decode()
    assert "<iframe" not in detail
    assert "&lt;script&gt;" in detail  # podgląd kodu jak dotąd
    listing = participant_client.get(LIST).content.decode()
    assert "HTML jako kod" in listing
    assert page_url(material) not in listing


def test_flag_on_another_format_is_ignored(participant_client, ready):
    """Flaga na nie-HTML-u (np. wpisana ręcznie w bazie) nie robi z pliku strony."""
    material = make_material(ready, kind=MaterialKind.FILE, render_as_page=True)

    assert participant_client.get(page_url(material)).status_code == 404


# --- odpowiedź ----------------------------------------------------------------------------------


def test_page_is_served_with_exactly_one_sandbox_policy(participant_client, ready):
    material = html_material(ready)

    response = participant_client.get(page_url(material))

    assert response.status_code == 200
    assert body(response) == APP_HTML
    assert response["Content-Type"] == "text/html; charset=utf-8"
    policies = [value for name, value in response.items() if name.lower() == "content-security-policy"]
    assert policies == [page_module.PAGE_POLICY]
    policy = policies[0]
    assert "sandbox allow-scripts allow-modals allow-popups allow-downloads" in policy
    assert "allow-same-origin" not in policy
    assert "script-src 'unsafe-inline'" in policy
    assert "connect-src 'none'" in policy
    assert "frame-ancestors 'self'" in policy
    assert "nonce-" not in policy  # globalna polityka serwisu nie wygrała
    assert response["X-Frame-Options"] == "SAMEORIGIN"
    assert response["X-Content-Type-Options"] == "nosniff"
    assert response["Referrer-Policy"] == "no-referrer"
    assert response["Cross-Origin-Resource-Policy"] == "same-origin"
    assert response["Cross-Origin-Opener-Policy"] == "unsafe-none"
    cache = response["Cache-Control"]
    assert "private" in cache
    assert "no-store" in cache
    assert "Content-Disposition" not in response


def test_opening_counts_a_view_but_not_the_coordinators(participant_client, coordinator_client, ready):
    material = html_material(ready)

    body(participant_client.get(page_url(material)))
    body(coordinator_client.get(page_url(material)))

    material.refresh_from_db()
    assert material.view_count == 1
    assert material.viewers.count() == 1


def test_storage_failure_is_503_inside_the_sandbox(participant_client, ready):
    material = html_material(ready)
    del FakeMaterialStorage.objects[material.object_key]

    response = participant_client.get(page_url(material))

    assert response.status_code == 503
    assert response["Content-Security-Policy"] == page_module.PAGE_POLICY
    material.refresh_from_db()
    assert material.view_count == 0


# --- strona materiału i lista ---------------------------------------------------------------------


def test_detail_embeds_the_page_in_a_sandboxed_frame_only(participant_client, ready):
    material = html_material(ready)

    response = participant_client.get(f"{LIST}{material.pk}/")

    html = response.content.decode()
    url = page_url(material)
    assert f'<iframe class="workshop-page" src="{url}" sandbox="{page_module.SANDBOX_FLAGS}"' in html
    assert f'href="{url}" target="_blank" rel="noopener noreferrer"' in html
    # Kod aplikacji nie trafia do DOM-u strony serwisu – ani jako znaczniki, ani jako podgląd.
    assert "document.title" not in html
    # ``frame-src`` dopuszcza dokładnie adres tej strony (ze ścieżką), nie ``'self'``.
    frame_src = re.search(r"frame-src ([^;]*)", response["Content-Security-Policy"]).group(1).split()
    assert response.wsgi_request.build_absolute_uri(url) in frame_src
    assert "'self'" not in frame_src
    # Sama strona materiału nie jest wyświetleniem – liczy je żądanie ramki.
    material.refresh_from_db()
    assert material.view_count == 0


def test_other_pages_keep_the_closed_frame_src(participant_client, ready):
    response = participant_client.get(LIST)

    assert "/strona/" not in re.search(r"frame-src ([^;]*)", response["Content-Security-Policy"]).group(1)


def test_listing_offers_open_instead_of_html_as_code(participant_client, ready):
    material = html_material(ready)

    html = participant_client.get(LIST).content.decode()

    assert "Strona interaktywna (HTML)" in html
    assert "HTML jako kod" not in html
    assert f'href="{page_url(material)}" target="_blank" rel="noopener noreferrer"' in html


# --- formularz koordynatora i model -------------------------------------------------------------


def edit(client, material, **extra):
    data = {"workshop": key_of(0), "title": material.title, "description": "", "is_published": "on"}
    return client.post(f"{COORDINATOR}{material.pk}/edit/", {**data, **extra})


def test_coordinator_turns_an_html_file_into_a_page(coordinator_client, ready):
    material = html_material(ready, render_as_page=False)
    form = coordinator_client.get(f"{COORDINATOR}{material.pk}/edit/").content.decode()
    assert 'name="render_as_page"' in form

    assert edit(coordinator_client, material, render_as_page="on").status_code == 302

    material.refresh_from_db()
    assert material.render_as_page is True


def test_checkbox_is_absent_and_ignored_for_other_files(coordinator_client, ready):
    material = make_material(ready, kind=MaterialKind.FILE)  # PDF
    form = coordinator_client.get(f"{COORDINATOR}{material.pk}/edit/").content.decode()
    assert 'name="render_as_page"' not in form

    assert edit(coordinator_client, material, render_as_page="on").status_code == 302

    material.refresh_from_db()
    assert material.render_as_page is False


def test_new_material_form_has_no_page_checkbox(coordinator_client, ready):
    assert 'name="render_as_page"' not in coordinator_client.get(f"{COORDINATOR}new/").content.decode()


@pytest.mark.parametrize(
    ("kind", "file_format"), [(MaterialKind.FILE, "svg"), (MaterialKind.FILE, "pdf"), (MaterialKind.LINK, "")]
)
def test_model_rejects_the_flag_outside_html(kind, file_format):
    material = WorkshopMaterial(kind=kind, file_format=file_format, render_as_page=True)

    with pytest.raises(ValidationError) as error:
        material.clean()

    assert error.value.error_dict["render_as_page"][0].code == "not_html"


# --- proxy --------------------------------------------------------------------------------------

#: Blok aplikacji: ``handle { reverse_proxy web:8000 {…} }`` i zaraz za nim ``header { … }``.
APP_HEADER_BLOCK = re.compile(
    r"^    handle \{\n        reverse_proxy web:8000 \{\n(?:.*\n)*?    \}\n"
    r"    header \{\n((?:        .*\n)*?)    \}$",
    re.M,
)


def _repo_file(*parts: str) -> Path:
    path = Path(settings.BASE_DIR).parent.joinpath(*parts)
    if not path.exists():
        if os.environ.get("CI"):
            pytest.fail(f"{'/'.join(parts)} nie znaleziony w CI – test proxy nie może być pominięty")
        pytest.skip(f"{'/'.join(parts)} poza zasięgiem testu (obraz z samym backendem)")
    return path


@pytest.mark.parametrize(
    ("parts", "blocks"), [(("deploy", "Caddyfile"), 1), (("scripts", "render_caddyfile.sh"), 2)]
)
def test_proxy_adds_no_csp_or_frame_options_to_app_responses(parts, blocks):
    """Caddy nie może dołożyć drugiej CSP (przecięcie zablokowałoby skrypt) ani ``X-Frame-Options``."""
    text = _repo_file(*parts).read_text(encoding="utf-8")

    found = APP_HEADER_BLOCK.findall(text)

    assert len(found) == blocks
    for block in found:
        names = re.findall(r"^\s+([A-Za-z-]+) ", block, re.M)
        assert names == ["Strict-Transport-Security", "X-Content-Type-Options", "Referrer-Policy"]
    if parts[0] == "deploy":
        site = re.search(r"^\{\$SITE_DOMAIN\} \{\n(.*?)\n\}$", text, re.S | re.M).group(1)
        for header in ("Content-Security-Policy", "X-Frame-Options", "Cross-Origin-Opener-Policy"):
            assert header not in site


def test_coordinator_panel_links_to_the_running_page(coordinator_client, ready):
    """Podgląd koordynatora pokazuje kod – uruchomioną aplikację otwiera „Otwórz jako stronę”."""
    page = html_material(ready)
    code = html_material(ready, render_as_page=False, index=1)
    draft = html_material(ready, published=False, index=1)
    listing = coordinator_client.get(COORDINATOR).content.decode()
    assert listing.count("Otwórz jako stronę") == 1
    assert page_url(page) in listing
    assert page_url(code) not in listing and page_url(draft) not in listing
    form = coordinator_client.get(f"{COORDINATOR}{page.pk}/edit/").content.decode()
    assert page_url(page) in form
    draft_form = coordinator_client.get(f"{COORDINATOR}{draft.pk}/edit/").content.decode()
    assert page_url(draft) not in draft_form and "otworzy się po publikacji" in draft_form
