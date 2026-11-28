from django.db import migrations, models
import django.db.models.deletion


def copiar_facultad_del_empleado(apps, schema_editor):
    Usuario = apps.get_model("usuarios", "Usuario")
    usuarios = Usuario.objects.filter(
        rol="SOLICITANTE",
        empleado__facultad_id__isnull=False,
        facultad__isnull=True,
    ).select_related("empleado")
    for usuario in usuarios.iterator():
        Usuario.objects.filter(pk=usuario.pk).update(
            facultad_id=usuario.empleado.facultad_id
        )


class Migration(migrations.Migration):

    dependencies = [
        ("inventario", "0003_facultad_codigo"),
        ("usuarios", "0004_usuario_facultades"),
    ]

    operations = [
        migrations.AddField(
            model_name="usuario",
            name="facultad",
            field=models.ForeignKey(
                blank=True,
                null=True,
                on_delete=django.db.models.deletion.PROTECT,
                related_name="solicitantes",
                to="inventario.facultad",
                verbose_name="facultad",
            ),
        ),
        migrations.RunPython(copiar_facultad_del_empleado, migrations.RunPython.noop),
    ]
