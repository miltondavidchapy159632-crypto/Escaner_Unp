import re
import unicodedata

from django.db import migrations, models
from django.db.models import Q
from django.db.models.functions import Upper


PALABRAS_OMITIDAS_CODIGO = {
    "A",
    "AL",
    "CON",
    "DE",
    "DEL",
    "E",
    "EN",
    "LA",
    "LAS",
    "LOS",
    "PARA",
    "POR",
    "Y",
}


def codigo_base(nombre):
    texto = unicodedata.normalize("NFKD", str(nombre or ""))
    texto = "".join(
        caracter for caracter in texto if not unicodedata.combining(caracter)
    ).upper()
    palabras = re.findall(r"[A-Z0-9]+", texto)
    iniciales = [
        palabra[0]
        for palabra in palabras
        if palabra != "FACULTAD" and palabra not in PALABRAS_OMITIDAS_CODIGO
    ]
    return ("F" + "".join(iniciales))[:20]


def poblar_codigos(apps, schema_editor):
    facultad = apps.get_model("inventario", "Facultad")
    usados = set()
    for registro in facultad.objects.order_by("pk"):
        base = codigo_base(registro.nombre)
        codigo = base
        numero = 2
        while codigo in usados:
            sufijo = str(numero)
            codigo = f"{base[: 20 - len(sufijo)]}{sufijo}"
            numero += 1
        registro.codigo = codigo
        registro.save(update_fields=["codigo"])
        usados.add(codigo)


class Migration(migrations.Migration):
    dependencies = [
        ("inventario", "0002_facultad_empleado_facultad_equipo_facultad"),
    ]

    operations = [
        migrations.AddField(
            model_name="facultad",
            name="codigo",
            field=models.CharField(
                editable=False, max_length=20, null=True, unique=True, verbose_name="código"
            ),
        ),
        migrations.RunPython(poblar_codigos, migrations.RunPython.noop),
        migrations.AlterField(
            model_name="facultad",
            name="codigo",
            field=models.CharField(
                editable=False, max_length=20, unique=True, verbose_name="código"
            ),
        ),
        migrations.AddConstraint(
            model_name="facultad",
            constraint=models.CheckConstraint(
                condition=Q(codigo=Upper("codigo")),
                name="chk_facultad_codigo_mayusculas",
            ),
        ),
    ]
