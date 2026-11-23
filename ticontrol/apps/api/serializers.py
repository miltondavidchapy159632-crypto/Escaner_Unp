"""Serializers de la API.

La API expone un contrato en español y camelCase para que las cinco pantallas
existentes sigan funcionando sin duplicar la lógica de presentación. Los campos
de entrada aceptan las etiquetas visibles de la interfaz ("Laptop",
"En reparación", etc.) y también los códigos internos de la base de datos.
"""

import unicodedata

from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, models, transaction
from django.utils import timezone
from rest_framework import serializers

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento
from apps.usuarios.models import Usuario


def _normalizar_texto(valor: object) -> str:
    texto = unicodedata.normalize("NFKD", str(valor or "").strip())
    return "".join(ch for ch in texto if not unicodedata.combining(ch)).casefold()


def _codigo_choice(valor: object, choices, nombre_campo: str) -> str:
    """Acepta el código interno o la etiqueta visible de un TextChoices."""
    normalizado = _normalizar_texto(valor)
    for codigo, etiqueta in choices:
        if normalizado in {
            _normalizar_texto(codigo),
            _normalizar_texto(etiqueta),
        }:
            return codigo
    etiquetas = ", ".join(etiqueta for _, etiqueta in choices)
    raise serializers.ValidationError(
        f'El campo "{nombre_campo}" no es válido. Use uno de: {etiquetas}.'
    )


def _etiqueta(choices, codigo: str) -> str:
    return dict(choices).get(codigo, codigo)


def _validar_error_modelo(exc: DjangoValidationError):
    if hasattr(exc, "message_dict"):
        return exc.message_dict
    return {"detail": exc.messages}


class UsuarioResumenSerializer(serializers.ModelSerializer):
    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)

    class Meta:
        model = Usuario
        fields = ["id", "username", "nombre", "rol", "rolLabel", "email"]


class UsuarioResponseSerializer(serializers.Serializer):
    user = UsuarioResumenSerializer()


class UsuarioAdminSerializer(serializers.ModelSerializer):
    """Gestión de usuarios desde la pantalla de administración.

    ``password`` es write-only: obligatoria al crear y opcional al editar
    (solo se cambia si se envía). El username no se puede modificar una vez
    creado el usuario.
    """

    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    rol = serializers.CharField(max_length=20)
    password = serializers.CharField(
        write_only=True,
        required=False,
        min_length=4,
        help_text="Contraseña del usuario (obligatoria al crearlo).",
    )

    class Meta:
        model = Usuario
        fields = [
            "id",
            "username",
            "nombre",
            "first_name",
            "last_name",
            "email",
            "rol",
            "rolLabel",
            "is_active",
            "password",
        ]

    def validate_username(self, value):
        username = str(value or "").strip()
        if not username:
            raise serializers.ValidationError("El usuario es obligatorio.")
        qs = Usuario.objects.filter(username__iexact=username)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError(
                f"Ya existe un usuario con el nombre {username}."
            )
        return username

    def validate_rol(self, value):
        return _codigo_choice(value, Usuario.Rol.choices, "rol")

    def _admins_activos(self, excluir_pk=None):
        qs = Usuario.objects.filter(is_active=True).filter(
            models.Q(rol=Usuario.Rol.ADMIN) | models.Q(is_superuser=True)
        )
        if excluir_pk is not None:
            qs = qs.exclude(pk=excluir_pk)
        return qs

    def validate(self, attrs):
        request = self.context.get("request")

        if self.instance:
            if attrs.get("username", self.instance.username) != self.instance.username:
                raise serializers.ValidationError(
                    {"username": "El nombre de usuario no se puede modificar."}
                )
            if request and request.user.pk == self.instance.pk:
                if attrs.get("is_active", self.instance.is_active) is False:
                    raise serializers.ValidationError(
                        {"is_active": "No puedes desactivar tu propia cuenta."}
                    )
                if attrs.get("rol", self.instance.rol) != self.instance.rol:
                    raise serializers.ValidationError(
                        {"rol": "No puedes cambiar tu propio rol."}
                    )

            # El sistema no puede quedarse sin administradores activos.
            if self.instance.es_admin and (
                attrs.get("is_active", self.instance.is_active) is False
                or attrs.get("rol", self.instance.rol) != self.instance.rol
            ):
                if not self._admins_activos(excluir_pk=self.instance.pk).exists():
                    raise serializers.ValidationError(
                        {
                            "rol": (
                                "Debe existir al menos un administrador activo "
                                "en el sistema."
                            )
                        }
                    )
        else:
            if not attrs.get("password"):
                raise serializers.ValidationError(
                    {"password": "La contraseña es obligatoria al crear un usuario."}
                )

        return attrs

    def create(self, validated_data):
        password = validated_data.pop("password")
        usuario = Usuario(**validated_data)
        usuario.set_password(password)
        usuario.save()
        return usuario

    def update(self, instance, validated_data):
        password = validated_data.pop("password", None)
        for campo, valor in validated_data.items():
            setattr(instance, campo, valor)
        if password:
            instance.set_password(password)
        instance.save()
        return instance


class AreaSerializer(serializers.ModelSerializer):
    class Meta:
        model = Area
        fields = ["id", "nombre", "activo"]

    def validate_nombre(self, value):
        nombre = str(value or "").strip()
        if not nombre:
            raise serializers.ValidationError("El nombre del área es obligatorio.")
        qs = Area.objects.filter(nombre__iexact=nombre)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError(f"Ya existe un área llamada {nombre}.")
        return nombre


class EmpleadoSerializer(serializers.ModelSerializer):
    areaId = serializers.PrimaryKeyRelatedField(source="area", queryset=Area.objects.all())
    areaNombre = serializers.CharField(source="area.nombre", read_only=True)
    nombreCompleto = serializers.CharField(source="nombre_completo", read_only=True)

    class Meta:
        model = Empleado
        fields = [
            "id",
            "nombres",
            "apellidos",
            "documento",
            "cargo",
            "areaId",
            "areaNombre",
            "email",
            "activo",
            "nombreCompleto",
        ]

    def validate_documento(self, value):
        documento = str(value or "").strip()
        if not documento:
            raise serializers.ValidationError("El documento es obligatorio.")
        qs = Empleado.objects.filter(documento__iexact=documento)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError(
                f"Ya existe un empleado con el documento {documento}."
            )
        return documento


class EquipoSerializer(serializers.ModelSerializer):
    codigo = serializers.CharField(source="codigo_identificacion", max_length=50)
    tipo = serializers.CharField(max_length=30)
    serie = serializers.CharField(
        source="numero_serie",
        max_length=100,
        allow_blank=True,
        required=False,
    )
    fechaAdquisicion = serializers.DateField(source="fecha_adquisicion")
    estado = serializers.CharField(max_length=30)
    ubicacion = serializers.CharField(
        max_length=150, allow_blank=True, required=False
    )
    observaciones = serializers.CharField(allow_blank=True, required=False)
    creadoEn = serializers.DateTimeField(source="creado_en", read_only=True)
    actualizadoEn = serializers.DateTimeField(source="actualizado_en", read_only=True)
    disponible = serializers.BooleanField(read_only=True)
    asignacionActiva = serializers.SerializerMethodField()
    descripcion = serializers.SerializerMethodField()
    tipoCodigo = serializers.SerializerMethodField()
    estadoCodigo = serializers.SerializerMethodField()

    class Meta:
        model = Equipo
        fields = [
            "codigo",
            "tipo",
            "tipoCodigo",
            "marca",
            "modelo",
            "serie",
            "fechaAdquisicion",
            "estado",
            "estadoCodigo",
            "ubicacion",
            "observaciones",
            "disponible",
            "asignacionActiva",
            "descripcion",
            "creadoEn",
            "actualizadoEn",
        ]

    def validate_codigo(self, value):
        codigo = str(value or "").strip().upper()
        if not codigo:
            raise serializers.ValidationError("El código es obligatorio.")
        qs = Equipo.objects.filter(codigo_identificacion=codigo)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError(
                f"Ya existe un equipo con el código {codigo}."
            )
        return codigo

    def validate_tipo(self, value):
        return _codigo_choice(value, Equipo.Tipo.choices, "tipo")

    def validate_estado(self, value):
        return _codigo_choice(value, Equipo.Estado.choices, "estado")

    def validate_serie(self, value):
        serie = str(value or "").strip().upper()
        if serie:
            qs = Equipo.objects.filter(numero_serie=serie)
            if self.instance:
                qs = qs.exclude(pk=self.instance.pk)
            if qs.exists():
                raise serializers.ValidationError(
                    f"Ya existe un equipo con el número de serie {serie}."
                )
        return serie

    def validate_fechaAdquisicion(self, value):
        if value and value > timezone.localdate():
            raise serializers.ValidationError(
                "La fecha de adquisición no puede ser futura."
            )
        return value

    def validate(self, attrs):
        if self.instance:
            nuevo_codigo = attrs.get("codigo")
            if nuevo_codigo and nuevo_codigo != self.instance.codigo_identificacion:
                raise serializers.ValidationError(
                    {"codigo": "El código de identificación no se puede modificar."}
                )

            nuevo_estado = attrs.get("estado", self.instance.estado)
            if (
                nuevo_estado == Equipo.Estado.DADO_DE_BAJA
                and self.instance.asignaciones.filter(
                    fecha_devolucion__isnull=True
                ).exists()
            ):
                raise serializers.ValidationError(
                    {
                        "estado": (
                            "No se puede dar de baja un equipo con asignación "
                            "activa. Registre primero la devolución."
                        )
                    }
                )

        return attrs

    def get_asignacionActiva(self, obj) -> bool:
        return obj.asignacion_activa is not None

    def get_descripcion(self, obj) -> str:
        return f"{obj.get_tipo_display()} {obj.marca} {obj.modelo}".strip()

    def get_tipoCodigo(self, obj) -> str:
        return obj.tipo

    def get_estadoCodigo(self, obj) -> str:
        return obj.estado

    def to_representation(self, instance):
        data = super().to_representation(instance)
        # La interfaz usa la etiqueta visible; los códigos quedan disponibles
        # para integraciones y para la documentación OpenAPI.
        data["tipo"] = instance.get_tipo_display()
        data["estado"] = instance.get_estado_display()
        return data


class EquipoCodigoField(serializers.SlugRelatedField):
    """Relación por código de equipo, normalizando a mayúsculas."""

    def __init__(self, **kwargs):
        kwargs.setdefault("slug_field", "codigo_identificacion")
        kwargs.setdefault("queryset", Equipo.objects.all())
        super().__init__(**kwargs)

    def to_internal_value(self, data):
        return super().to_internal_value(str(data or "").strip().upper())


class AsignacionSerializer(serializers.ModelSerializer):
    equipoCodigo = EquipoCodigoField(source="equipo")
    empleadoId = serializers.PrimaryKeyRelatedField(
        source="empleado",
        queryset=Empleado.objects.filter(activo=True),
    )
    fechaEntrega = serializers.DateField(source="fecha_entrega")
    fechaPrevista = serializers.DateField(
        source="fecha_devolucion_prevista", required=False, allow_null=True
    )
    fechaDevolucion = serializers.DateField(
        source="fecha_devolucion", read_only=True
    )
    obsEntrega = serializers.CharField(
        source="observaciones_entrega", required=False, allow_blank=True
    )
    obsDevolucion = serializers.CharField(
        source="observaciones_devolucion", read_only=True
    )
    registradoPor = serializers.CharField(
        source="registrado_por.username", read_only=True
    )
    registradoPorNombre = serializers.CharField(
        source="registrado_por.nombre_completo", read_only=True
    )
    devueltoPor = serializers.CharField(
        source="devuelto_por.username", read_only=True, allow_null=True
    )
    devueltoPorNombre = serializers.CharField(
        source="devuelto_por.nombre_completo", read_only=True, allow_null=True
    )
    empleadoNombre = serializers.SerializerMethodField()
    empleadoDetalle = serializers.SerializerMethodField()
    areaNombre = serializers.SerializerMethodField()
    equipoDescripcion = serializers.SerializerMethodField()
    activa = serializers.SerializerMethodField()
    creadoEn = serializers.DateTimeField(source="creado_en", read_only=True)
    actualizadoEn = serializers.DateTimeField(source="actualizado_en", read_only=True)

    class Meta:
        model = Asignacion
        fields = [
            "id",
            "equipoCodigo",
            "empleadoId",
            "fechaEntrega",
            "fechaPrevista",
            "fechaDevolucion",
            "obsEntrega",
            "obsDevolucion",
            "registradoPor",
            "registradoPorNombre",
            "devueltoPor",
            "devueltoPorNombre",
            "empleadoNombre",
            "empleadoDetalle",
            "areaNombre",
            "equipoDescripcion",
            "activa",
            "creadoEn",
            "actualizadoEn",
        ]

    def validate_fechaEntrega(self, value):
        if value and value > timezone.localdate():
            raise serializers.ValidationError(
                "La fecha de entrega no puede ser futura."
            )
        return value

    def validate(self, attrs):
        equipo = attrs.get("equipo") or getattr(self.instance, "equipo", None)
        empleado = attrs.get("empleado") or getattr(self.instance, "empleado", None)
        fecha_entrega = attrs.get(
            "fecha_entrega",
            getattr(self.instance, "fecha_entrega", None),
        )
        fecha_prevista = attrs.get(
            "fecha_devolucion_prevista",
            getattr(self.instance, "fecha_devolucion_prevista", None),
        )

        if equipo and equipo.estado != Equipo.Estado.OPERATIVO:
            raise serializers.ValidationError(
                {
                    "equipoCodigo": (
                        f'El equipo {equipo.codigo_identificacion} está '
                        f'"{equipo.get_estado_display()}" y no se puede asignar.'
                    )
                }
            )
        if equipo and Asignacion.objects.filter(
            equipo=equipo, fecha_devolucion__isnull=True
        ).exclude(pk=getattr(self.instance, "pk", None)).exists():
            raise serializers.ValidationError(
                {
                    "equipoCodigo": (
                        f"El equipo {equipo.codigo_identificacion} ya tiene "
                        "una asignación activa."
                    )
                }
            )
        if empleado and not empleado.activo:
            raise serializers.ValidationError(
                {"empleadoId": "El responsable seleccionado no está activo."}
            )
        if fecha_prevista and fecha_entrega and fecha_prevista < fecha_entrega:
            raise serializers.ValidationError(
                {
                    "fechaPrevista": (
                        "La devolución prevista no puede ser anterior a la "
                        "fecha de entrega."
                    )
                }
            )
        return attrs

    def create(self, validated_data):
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            raise serializers.ValidationError("No hay un usuario en la sesión.")
        equipo = validated_data["equipo"]
        try:
            with transaction.atomic():
                equipo = Equipo.objects.select_for_update().get(pk=equipo.pk)
                if equipo.estado != Equipo.Estado.OPERATIVO:
                    raise serializers.ValidationError(
                        {
                            "equipoCodigo": (
                                f'El equipo {equipo.codigo_identificacion} está '
                                f'"{equipo.get_estado_display()}" y no se puede asignar.'
                            )
                        }
                    )
                if Asignacion.objects.filter(
                    equipo=equipo, fecha_devolucion__isnull=True
                ).exists():
                    raise serializers.ValidationError(
                        {
                            "equipoCodigo": (
                                f"El equipo {equipo.codigo_identificacion} ya "
                                "tiene una asignación activa."
                            )
                        }
                    )
                validated_data["equipo"] = equipo
                return Asignacion.objects.create(
                    registrado_por=request.user,
                    **validated_data,
                )
        except IntegrityError:
            raise serializers.ValidationError(
                {
                    "equipoCodigo": (
                        "El equipo ya tiene una asignación activa. "
                        "Actualice la pantalla e inténtelo de nuevo."
                    )
                }
            )

    def get_empleadoNombre(self, obj) -> str:
        return obj.empleado.nombre_completo

    def get_empleadoDetalle(self, obj) -> str:
        area = obj.empleado.area.nombre if obj.empleado.area else "Sin área"
        return f"{obj.empleado.nombre_completo} · {obj.empleado.cargo} ({area})"

    def get_areaNombre(self, obj) -> str:
        return obj.empleado.area.nombre if obj.empleado.area else "—"

    def get_equipoDescripcion(self, obj) -> str:
        return (
            f"{obj.equipo.get_tipo_display()} {obj.equipo.marca} "
            f"{obj.equipo.modelo}"
        ).strip()

    def get_activa(self, obj) -> bool:
        return obj.fecha_devolucion is None


class DevolucionSerializer(serializers.Serializer):
    fechaDevolucion = serializers.DateField()
    obsDevolucion = serializers.CharField(required=False, allow_blank=True, default="")

    def validate_fechaDevolucion(self, value):
        if value > timezone.localdate():
            raise serializers.ValidationError(
                "La fecha de devolución no puede ser futura."
            )
        return value

    def validate(self, attrs):
        asignacion = self.instance
        if asignacion is None:
            raise serializers.ValidationError("La asignación no existe.")
        if asignacion.fecha_devolucion is not None:
            raise serializers.ValidationError(
                "Esta asignación ya fue devuelta."
            )
        if attrs["fechaDevolucion"] < asignacion.fecha_entrega:
            raise serializers.ValidationError(
                {
                    "fechaDevolucion": (
                        "La fecha de devolución no puede ser anterior a la "
                        "fecha de entrega."
                    )
                }
            )
        return attrs


class MantenimientoSerializer(serializers.ModelSerializer):
    equipoCodigo = EquipoCodigoField(source="equipo")
    tecnico = serializers.SlugRelatedField(
        slug_field="username",
        queryset=Usuario.objects.filter(
            rol=Usuario.Rol.TECNICO, is_active=True
        ),
    )
    tipo = serializers.CharField(max_length=30)
    resultado = serializers.CharField(max_length=30)
    estadoAnterior = serializers.CharField(
        source="estado_anterior", read_only=True
    )
    estadoNuevo = serializers.CharField(source="estado_nuevo", read_only=True)
    registradoPor = serializers.CharField(
        source="registrado_por.username", read_only=True
    )
    registradoPorNombre = serializers.CharField(
        source="registrado_por.nombre_completo", read_only=True
    )
    tecnicoNombre = serializers.SerializerMethodField()
    equipoDescripcion = serializers.SerializerMethodField()
    tipoCodigo = serializers.SerializerMethodField()
    resultadoCodigo = serializers.SerializerMethodField()
    estadoAnteriorCodigo = serializers.SerializerMethodField()
    estadoNuevoCodigo = serializers.SerializerMethodField()
    creadoEn = serializers.DateTimeField(source="creado_en", read_only=True)
    actualizadoEn = serializers.DateTimeField(source="actualizado_en", read_only=True)

    class Meta:
        model = Mantenimiento
        fields = [
            "id",
            "equipoCodigo",
            "tecnico",
            "tecnicoNombre",
            "fecha",
            "tipo",
            "tipoCodigo",
            "descripcion",
            "observaciones",
            "resultado",
            "resultadoCodigo",
            "estadoAnterior",
            "estadoAnteriorCodigo",
            "estadoNuevo",
            "estadoNuevoCodigo",
            "registradoPor",
            "registradoPorNombre",
            "equipoDescripcion",
            "creadoEn",
            "actualizadoEn",
        ]

    def validate_fecha(self, value):
        if value and value > timezone.localdate():
            raise serializers.ValidationError(
                "La fecha del mantenimiento no puede ser futura."
            )
        return value

    def validate_tipo(self, value):
        return _codigo_choice(value, Mantenimiento.Tipo.choices, "tipo")

    def validate_resultado(self, value):
        return _codigo_choice(value, Equipo.Estado.choices, "resultado")

    def validate(self, attrs):
        equipo = attrs.get("equipo")
        resultado = attrs.get("resultado")
        if equipo and equipo.estado == Equipo.Estado.DADO_DE_BAJA:
            raise serializers.ValidationError(
                {
                    "equipoCodigo": (
                        f"El equipo {equipo.codigo_identificacion} está dado "
                        "de baja; no admite nuevas intervenciones."
                    )
                }
            )
        if (
            equipo
            and resultado == Equipo.Estado.DADO_DE_BAJA
            and Asignacion.objects.filter(
                equipo=equipo, fecha_devolucion__isnull=True
            ).exists()
        ):
            raise serializers.ValidationError(
                {
                    "resultado": (
                        "No se puede dar de baja un equipo con asignación "
                        "activa. Registre primero la devolución."
                    )
                }
            )
        return attrs

    def create(self, validated_data):
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            raise serializers.ValidationError("No hay un usuario en la sesión.")

        equipo = validated_data["equipo"]
        resultado = validated_data["resultado"]
        try:
            with transaction.atomic():
                equipo = Equipo.objects.select_for_update().get(pk=equipo.pk)
                if equipo.estado == Equipo.Estado.DADO_DE_BAJA:
                    raise serializers.ValidationError(
                        {
                            "equipoCodigo": (
                                f"El equipo {equipo.codigo_identificacion} "
                                "está dado de baja; no admite nuevas intervenciones."
                            )
                        }
                    )
                if (
                    resultado == Equipo.Estado.DADO_DE_BAJA
                    and Asignacion.objects.filter(
                        equipo=equipo, fecha_devolucion__isnull=True
                    ).exists()
                ):
                    raise serializers.ValidationError(
                        {
                            "resultado": (
                                "No se puede dar de baja un equipo con "
                                "asignación activa. Registre primero la devolución."
                            )
                        }
                    )

                estado_anterior = equipo.estado
                mantenimiento = Mantenimiento(
                    equipo=equipo,
                    tecnico=validated_data["tecnico"],
                    registrado_por=request.user,
                    fecha=validated_data["fecha"],
                    tipo=validated_data["tipo"],
                    descripcion=validated_data["descripcion"],
                    observaciones=validated_data.get("observaciones", ""),
                    resultado=resultado,
                    estado_anterior=estado_anterior,
                    estado_nuevo=resultado,
                )
                try:
                    mantenimiento.full_clean()
                except DjangoValidationError as exc:
                    raise serializers.ValidationError(_validar_error_modelo(exc))

                mantenimiento.save()
                equipo.estado = resultado
                equipo.save(update_fields=["estado", "actualizado_en"])
                return mantenimiento
        except IntegrityError as exc:
            raise serializers.ValidationError(
                "No fue posible registrar la intervención; intente de nuevo."
            ) from exc

    def get_tecnicoNombre(self, obj) -> str:
        return obj.tecnico.nombre_completo

    def get_equipoDescripcion(self, obj) -> str:
        return (
            f"{obj.equipo.get_tipo_display()} {obj.equipo.marca} "
            f"{obj.equipo.modelo}"
        ).strip()

    def get_tipoCodigo(self, obj) -> str:
        return obj.tipo

    def get_resultadoCodigo(self, obj) -> str:
        return obj.resultado

    def get_estadoAnteriorCodigo(self, obj) -> str:
        return obj.estado_anterior

    def get_estadoNuevoCodigo(self, obj) -> str:
        return obj.estado_nuevo

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data["tipo"] = instance.get_tipo_display()
        data["resultado"] = dict(Equipo.Estado.choices).get(
            instance.resultado, instance.resultado
        )
        data["estadoAnterior"] = dict(Equipo.Estado.choices).get(
            instance.estado_anterior, instance.estado_anterior
        )
        data["estadoNuevo"] = dict(Equipo.Estado.choices).get(
            instance.estado_nuevo, instance.estado_nuevo
        )
        return data


class LoginSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=150)
    password = serializers.CharField(write_only=True, trim_whitespace=False)
    remember = serializers.BooleanField(required=False, default=False)
