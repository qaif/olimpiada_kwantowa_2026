# WM-HTML-01 (11.12.2026): plik HTML jako interaktywna strona w piaskownicy. ``AddField``
# z ``default=False`` – istniejące materiały zostają kodem do pobrania, bez zmiany zachowania.

from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('workshop_materials', '0002_workshopmaterial_charset'),
    ]

    operations = [
        migrations.AddField(
            model_name='workshopmaterial',
            name='render_as_page',
            field=models.BooleanField(default=False, verbose_name='pokaż jako interaktywną stronę'),
        ),
    ]
