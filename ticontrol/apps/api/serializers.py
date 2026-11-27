"""Serializers de la API.

La API expone un contrato en español y camelCase para que las cinco pantallas
existentes sigan funcionando sin duplicar la lógica de presentación. Los campos
de entrada aceptan las etiquetas visibles de la interfaz ("Laptop",
"En reparación", etc.) y también los códigos internos de la base de datos.
"""

import unicodedata

from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, models, transaction
from django.utils import timezone
from rest_framework import serializers

from apps.asignaciones.models import Asignacion
from apps.inventario.models import Area, Empleado, Equipo
from apps.mantenimiento.models import Mantenimiento, SolicitudMantenimiento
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


def _validar_email_unico(valor: str, instancia: Usuario | None = None) -> str:
    email = str(valor or "").strip().lower()
    if not email:
        return email
    cuentas = Usuario.objects.filter(email__iexact=email)
    if instancia and instancia.pk:
        cuentas = cuentas.exclude(pk=instancia.pk)
    if cuentas.exists():
        raise serializers.ValidationError("Ya existe un usuario con este correo.")
    return email


class UsuarioResumenSerializer(serializers.ModelSerializer):
    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    empleadoId = serializers.IntegerField(source="empleado_id", read_only=True)

    class Meta:
        model = Usuario
        fields = [
            "id",
            "username",
            "nombre",
            "rol",
            "rolLabel",
            "email",
            "empleadoId",
        ]


class UsuarioResponseSerializer(serializers.Serializer):
    user = UsuarioResumenSerializer()


class PerfilUsuarioSerializer(serializers.ModelSerializer):
    """Identidad y metadatos de la cuenta para la sección Mi perfil."""

    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    nombres = serializers.CharField(source="first_name", read_only=True)
    apellidos = serializers.CharField(source="last_name", read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    activo = serializers.BooleanField(source="is_active", read_only=True)
    fechaRegistro = serializers.DateTimeField(source="date_joined", read_only=True)
    ultimoAcceso = serializers.DateTimeField(
        source="last_login", read_only=True, allow_null=True
    )

    class Meta:
        model = Usuario
        fields = [
            "id",
            "username",
            "nombre",
            "nombres",
            "apellidos",
            "email",
            "rol",
            "rolLabel",
            "activo",
            "fechaRegistro",
            "ultimoAcceso",
        ]


class PerfilEdicionSerializer(serializers.ModelSerializer):
    """Campos que el usuario autenticado puede cambiar de su propia cuenta."""

    class Meta:
        model = Usuario
        fields = ["first_name", "last_name", "email"]
        extra_kwargs = {
            "first_name": {"required": False, "allow_blank": True},
            "last_name": {"required": False, "allow_blank": True},
            "email": {"required": False, "allow_blank": True},
        }

    def validate_email(self, value):
        email = _validar_email_unico(value, self.instance)
        if not email:
            raise serializers.ValidationError(
                "El correo electrónico es obligatorio para iniciar sesión."
            )
        return email

    def validate(self, attrs):
        no_permitidos = sorted(set(self.initial_data) - set(self.fields))
        if no_permitidos:
            raise serializers.ValidationError(
                {
                    campo: "Este campo no se puede editar desde Mi perfil."
                    for campo in no_permitidos
                }
            )
        return attrs


class UsuarioAdminSerializer(serializers.ModelSerializer):
    """Gestión de usuarios desde la pantalla de administración.

    ``password`` es write-only: obligatoria al crear y opcional al editar
    (solo se cambia si se envía). El username no se puede modificar una vez
    creado el usuario.
    """

    nombre = serializers.CharField(source="nombre_completo", read_only=True)
    rolLabel = serializers.CharField(source="get_rol_display", read_only=True)
    rol = serializers.CharField(max_length=20)
    empleadoId = serializers.PrimaryKeyRelatedField(
        source="empleado",
        queryset=Empleado.objects.filter(activo=True),
        required=False,
        allow_null=True,
    )
    empleadoNombre = serializers.CharField(
        source="empleado.nombre_completo",
        read_only=True,
        default="",
    )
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
            "empleadoId",
            "empleadoNombre",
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

    def validate_email(self, value):
        email = _validar_email_unico(value, self.instance)
        if not email:
            raise serializers.ValidationError(
                "El correo electrónico es obligatorio para iniciar sesión."
            )
        return email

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

        rol_final = attrs.get(
            "rol", getattr(self.instance, "rol", Usuario.Rol.TECNICO)
        )
        email_final = str(
            attrs.get("email", getattr(self.instance, "email", "")) or ""
        ).strip()
        if not email_final:
            raise serializers.ValidationError(
                {"email": "El correo electrónico es obligatorio para iniciar sesión."}
            )
        empleado_final = attrs.get(
            "empleado", getattr(self.instance, "empleado", None)
        )
        if rol_final == Usuario.Rol.SOLICITANTE and empleado_final is None:
            raise serializers.ValidationError(
                {
                    "empleadoId": (
                        "Un usuario con rol Solicitante debe tener un empleado asociado."
                    )
                }
            )
        if empleado_final is not None:
            ocupado = Usuario.objects.filter(empleado=empleado_final)
            if self.instance:
                ocupado = ocupado.exclude(pk=self.instance.pk)
            if ocupado.exists():
                raise serializers.ValidationError(
                    {
                        "empleadoId": (
                            "Este empleado ya está asociado a otro usuario."
                        )
                    }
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
    solicitudId = serializers.PrimaryKeyRelatedField(
        source="solicitud_vinculada",
        queryset=SolicitudMantenimiento.objects.all(),
        required=False,
        allow_null=True,
        write_only=True,
    )
    solicitudOrigenId = serializers.SerializerMethodField()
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
            "solicitudId",
            "solicitudOrigenId",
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
        request = self.context.get("request")
        if (
            request
            and request.user.is_authenticated
            and not request.user.es_admin
            and resultado == Equipo.Estado.DADO_DE_BAJA
        ):
            raise serializers.ValidationError(
                {
                    "resultado": (
                        "Solo un administrador puede confirmar la baja "
                        "definitiva de un equipo."
                    )
                }
            )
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
        solicitud = attrs.get("solicitud_vinculada")
        if solicitud is not None:
            self._validar_solicitud_vinculada(
                solicitud,
                equipo,
                attrs["tecnico"],
                request.user if request else None,
            )
        return attrs

    def _validar_solicitud_vinculada(self, solicitud, equipo, tecnico, user):
        errors = {}
        if equipo and solicitud.equipo_id != equipo.pk:
            errors["solicitudId"] = (
                f"La solicitud #{solicitud.pk} pertenece al equipo "
                f"{solicitud.equipo.codigo_identificacion}, no a "
                f"{equipo.codigo_identificacion}."
            )
        if solicitud.mantenimiento_id is not None:
            errors["solicitudId"] = (
                f"La solicitud #{solicitud.pk} ya tiene una intervención asociada."
            )
        if solicitud.estado in (
            SolicitudMantenimiento.Estado.RESUELTA,
            SolicitudMantenimiento.Estado.CANCELADA,
        ):
            errors["solicitudId"] = (
                f"La solicitud #{solicitud.pk} está "
                f"{solicitud.get_estado_display().lower()} y no puede vincularse."
            )
        if (
            solicitud.tecnico_asignado_id is not None
            and solicitud.tecnico_asignado_id != tecnico.pk
        ):
            errors["solicitudId"] = (
                f"La solicitud #{solicitud.pk} está asignada a otro técnico."
            )
        if (
            user
            and user.es_tecnico
            and solicitud.tecnico_asignado_id is not None
            and solicitud.tecnico_asignado_id != user.pk
        ):
            errors["solicitudId"] = (
                f"La solicitud #{solicitud.pk} está asignada a otro técnico."
            )
        if errors:
            raise serializers.ValidationError(errors)

    def create(self, validated_data):
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            raise serializers.ValidationError("No hay un usuario en la sesión.")

        equipo = validated_data["equipo"]
        resultado = validated_data["resultado"]
        solicitud = validated_data.pop("solicitud_vinculada", None)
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

                if solicitud is not None:
                    sol = SolicitudMantenimiento.objects.select_for_update().get(
                        pk=solicitud.pk
                    )
                    self._validar_solicitud_vinculada(
                        sol,
                        equipo,
                        validated_data["tecnico"],
                        request.user,
                    )
                    sol.mantenimiento = mantenimiento
                    if sol.tecnico_asignado_id is None:
                        sol.tecnico_asignado = mantenimiento.tecnico
                    if resultado == Equipo.Estado.EN_REPARACION:
                        sol.estado = SolicitudMantenimiento.Estado.EN_PROCESO
                    else:
                        sol.estado = SolicitudMantenimiento.Estado.RESUELTA
                    sol.save(
                        update_fields=[
                            "mantenimiento",
                            "tecnico_asignado",
                            "estado",
                            "actualizado_en",
                        ]
                    )

                return mantenimiento
        except IntegrityError as exc:
            raise serializers.ValidationError(
                "No fue posible registrar la intervención; intente de nuevo."
            ) from exc

    def get_solicitudOrigenId(self, obj) -> int | None:
        try:
            return obj.solicitud_origen.pk
        except SolicitudMantenimiento.DoesNotExist:
            return None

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
    username = serializers.CharField(
        max_length=254,
        help_text="Correo electrónico registrado en la cuenta.",
    )
    password = serializers.CharField(write_only=True, trim_whitespace=False)
    remember = serializers.BooleanField(required=False, default=False)


class CambioPasswordSerializer(serializers.Serializer):
    """Cambio de contraseña self-service con validación de Django."""

    passwordActual = serializers.CharField(write_only=True, trim_whitespace=False)
    passwordNueva = serializers.CharField(
        write_only=True, trim_whitespace=False, min_length=8
    )
    passwordConfirmacion = serializers.CharField(
        write_only=True, trim_whitespace=False
    )

    def validate_passwordActual(self, value):
        user = self.context["request"].user
        if not user.check_password(value):
            raise serializers.ValidationError(
                "La contraseña actual no es correcta."
            )
        return value

    def validate(self, attrs):
        nueva = attrs["passwordNueva"]
        if nueva != attrs["passwordConfirmacion"]:
            raise serializers.ValidationError(
                {
                    "passwordConfirmacion": (
                        "La confirmación no coincide con la nueva contraseña."
                    )
                }
            )
        if nueva == attrs["passwordActual"]:
            raise serializers.ValidationError(
                {
                    "passwordNueva": (
                        "La nueva contraseña debe ser diferente a la actual."
                    )
                }
            )

        try:
            validate_password(nueva, self.context["request"].user)
        except DjangoValidationError as exc:
            raise serializers.ValidationError(
                {"passwordNueva": list(exc.messages)}
            ) from exc
        return attrs


class SolicitudMantenimientoSerializer(serializers.ModelSerializer):
    equipoCodigo = EquipoCodigoField(source="equipo")
    equipoDescripcion = serializers.SerializerMethodField()
    solicitante = serializers.CharField(
        source="solicitante.username", read_only=True
    )
    solicitanteNombre = serializers.CharField(
        source="solicitante.nombre_completo", read_only=True
    )
    prioridad = serializers.CharField(
        max_length=20,
        required=False,
        default=SolicitudMantenimiento.Prioridad.MEDIA,
    )
    prioridadCodigo = serializers.SerializerMethodField()
    estado = serializers.CharField(
        max_length=20,
        required=False,
        default=SolicitudMantenimiento.Estado.PENDIENTE,
    )
    estadoCodigo = serializers.SerializerMethodField()
    tecnicoAsignado = serializers.SlugRelatedField(
        source="tecnico_asignado",
        slug_field="username",
        queryset=Usuario.objects.filter(
            rol=Usuario.Rol.TECNICO, is_active=True
        ),
        required=False,
        allow_null=True,
    )
    tecnicoAsignadoNombre = serializers.SerializerMethodField()
    mantenimientoId = serializers.PrimaryKeyRelatedField(
        source="mantenimiento",
        queryset=Mantenimiento.objects.all(),
        required=False,
        allow_null=True,
    )
    creadoEn = serializers.DateTimeField(source="creado_en", read_only=True)
    actualizadoEn = serializers.DateTimeField(
        source="actualizado_en", read_only=True
    )

    class Meta:
        model = SolicitudMantenimiento
        fields = [
            "id",
            "equipoCodigo",
            "equipoDescripcion",
            "solicitante",
            "solicitanteNombre",
            "descripcion",
            "prioridad",
            "prioridadCodigo",
            "estado",
            "estadoCodigo",
            "tecnicoAsignado",
            "tecnicoAsignadoNombre",
            "mantenimientoId",
            "creadoEn",
            "actualizadoEn",
        ]

    def validate_prioridad(self, value):
        return _codigo_choice(
            value, SolicitudMantenimiento.Prioridad.choices, "prioridad"
        )

    def validate_estado(self, value):
        return _codigo_choice(
            value, SolicitudMantenimiento.Estado.choices, "estado"
        )

    def validate(self, attrs):
        request = self.context.get("request")
        user = getattr(request, "user", None)

        if not self.instance:
            equipo = attrs.get("equipo")
            if equipo and equipo.estado == Equipo.Estado.DADO_DE_BAJA:
                raise serializers.ValidationError(
                    {
                        "equipoCodigo": (
                            f"El equipo {equipo.codigo_identificacion} está "
                            "dado de baja; no admite solicitudes."
                        )
                    }
                )
            if user and user.es_solicitante:
                if not user.empleado_id:
                    raise serializers.ValidationError(
                        "Tu cuenta no tiene un empleado asociado."
                    )
                tiene_asignacion = Asignacion.objects.filter(
                    equipo=equipo,
                    empleado_id=user.empleado_id,
                    fecha_devolucion__isnull=True,
                ).exists()
                if not tiene_asignacion:
                    raise serializers.ValidationError(
                        {
                            "equipoCodigo": (
                                "Solo puedes reportar fallas de equipos que "
                                "tengas asignados actualmente."
                            )
                        }
                    )
                attrs["estado"] = SolicitudMantenimiento.Estado.PENDIENTE
                attrs.pop("tecnico_asignado", None)
                attrs.pop("mantenimiento", None)
            elif user and user.es_admin:
                if attrs.get("mantenimiento") is not None:
                    raise serializers.ValidationError(
                        {
                            "mantenimientoId": (
                                "La intervención se vincula al resolver una "
                                "solicitud existente."
                            )
                        }
                    )
                if attrs.get("estado") in {
                    SolicitudMantenimiento.Estado.RESUELTA,
                    SolicitudMantenimiento.Estado.CANCELADA,
                }:
                    raise serializers.ValidationError(
                        {
                            "estado": (
                                "Una solicitud nueva debe iniciar en estado "
                                "Pendiente o En proceso."
                            )
                        }
                    )
                if (
                    attrs.get("estado")
                    == SolicitudMantenimiento.Estado.EN_PROCESO
                    and attrs.get("tecnico_asignado") is None
                ):
                    raise serializers.ValidationError(
                        {
                            "tecnicoAsignado": (
                                "Asigna un técnico para iniciar la solicitud."
                            )
                        }
                    )
        else:
            self._validar_actualizacion(self.instance, attrs, user)

        return attrs

    def _validar_actualizacion(self, instance, attrs, user):
        if not user or not user.is_authenticated:
            raise serializers.ValidationError("No hay un usuario en la sesión.")

        estado_actual = instance.estado
        estado_nuevo = attrs.get("estado", estado_actual)

        if user.es_solicitante:
            if set(attrs) - {"estado"}:
                raise serializers.ValidationError(
                    "Solo puedes cancelar tu solicitud pendiente."
                )
            if estado_actual != SolicitudMantenimiento.Estado.PENDIENTE:
                raise serializers.ValidationError(
                    "Solo se pueden cancelar solicitudes en estado Pendiente."
                )
            if estado_nuevo != SolicitudMantenimiento.Estado.CANCELADA:
                raise serializers.ValidationError(
                    {
                        "estado": (
                            "Un solicitante solo puede cambiar el estado a Cancelada."
                        )
                    }
                )
            return

        if user.es_tecnico:
            if set(attrs) & {"equipo", "descripcion", "prioridad"}:
                raise serializers.ValidationError(
                    "Un técnico solo puede gestionar el estado y su asignación."
                )
            if "tecnico_asignado" in attrs and attrs["tecnico_asignado"] != user:
                raise serializers.ValidationError(
                    {
                        "tecnicoAsignado": (
                            "No puedes asignar la solicitud a otro técnico."
                        )
                    }
                )
            if estado_nuevo == SolicitudMantenimiento.Estado.CANCELADA:
                raise serializers.ValidationError(
                    {
                        "estado": (
                            "Solo el solicitante o el administrador pueden "
                            "cancelar una solicitud."
                        )
                    }
                )
            if (
                estado_actual == SolicitudMantenimiento.Estado.PENDIENTE
                and instance.tecnico_asignado_id in {None, user.pk}
            ):
                transiciones = {
                    SolicitudMantenimiento.Estado.PENDIENTE,
                    SolicitudMantenimiento.Estado.EN_PROCESO,
                }
            elif (
                estado_actual == SolicitudMantenimiento.Estado.EN_PROCESO
                and instance.tecnico_asignado_id == user.pk
            ):
                transiciones = {
                    SolicitudMantenimiento.Estado.EN_PROCESO,
                    SolicitudMantenimiento.Estado.RESUELTA,
                }
            else:
                raise serializers.ValidationError(
                    "La solicitud no está disponible para este técnico."
                )
        elif user.es_admin:
            if set(attrs) & {"equipo", "descripcion"}:
                raise serializers.ValidationError(
                    "El equipo y la descripción no se pueden modificar."
                )
            transiciones = {
                SolicitudMantenimiento.Estado.PENDIENTE: {
                    SolicitudMantenimiento.Estado.PENDIENTE,
                    SolicitudMantenimiento.Estado.EN_PROCESO,
                    SolicitudMantenimiento.Estado.CANCELADA,
                    SolicitudMantenimiento.Estado.RESUELTA,
                },
                SolicitudMantenimiento.Estado.EN_PROCESO: {
                    SolicitudMantenimiento.Estado.EN_PROCESO,
                    SolicitudMantenimiento.Estado.CANCELADA,
                    SolicitudMantenimiento.Estado.RESUELTA,
                },
            }.get(estado_actual, set())
        else:
            raise serializers.ValidationError("El rol no puede gestionar solicitudes.")

        if estado_nuevo not in transiciones:
            raise serializers.ValidationError(
                {
                    "estado": (
                        f"No se puede cambiar de {instance.get_estado_display()} "
                        f"a {dict(SolicitudMantenimiento.Estado.choices).get(estado_nuevo, estado_nuevo)}."
                    )
                }
            )

        tecnico = attrs.get("tecnico_asignado", instance.tecnico_asignado)
        if user.es_tecnico and tecnico is None:
            tecnico = user
        mantenimiento = attrs.get("mantenimiento", instance.mantenimiento)

        if (
            "mantenimiento" in attrs
            and estado_nuevo != SolicitudMantenimiento.Estado.RESUELTA
        ):
            raise serializers.ValidationError(
                {
                    "mantenimientoId": (
                        "La intervención solo se vincula al resolver la solicitud."
                    )
                }
            )
        if (
            estado_nuevo
            in {
                SolicitudMantenimiento.Estado.EN_PROCESO,
                SolicitudMantenimiento.Estado.RESUELTA,
            }
            and tecnico is None
            and not (
                estado_nuevo == SolicitudMantenimiento.Estado.RESUELTA
                and mantenimiento is not None
            )
        ):
            raise serializers.ValidationError(
                {"tecnicoAsignado": "La solicitud debe tener un técnico asignado."}
            )
        if (
            instance.mantenimiento_id
            and "tecnico_asignado" in attrs
            and attrs["tecnico_asignado"] != instance.mantenimiento.tecnico
        ):
            raise serializers.ValidationError(
                {
                    "tecnicoAsignado": (
                        "El técnico debe coincidir con la intervención registrada."
                    )
                }
            )
        if estado_nuevo == SolicitudMantenimiento.Estado.RESUELTA:
            if mantenimiento is None:
                raise serializers.ValidationError(
                    {
                        "mantenimientoId": (
                            "Para resolver la solicitud debes vincular una intervención."
                        )
                    }
                )
            if mantenimiento.equipo_id != instance.equipo_id:
                raise serializers.ValidationError(
                    {
                        "mantenimientoId": (
                            "La intervención pertenece a otro equipo."
                        )
                    }
                )
            if mantenimiento.resultado == Equipo.Estado.EN_REPARACION:
                raise serializers.ValidationError(
                    {
                        "mantenimientoId": (
                            "La intervención registra el equipo en reparación."
                        )
                    }
                )
            if (
                SolicitudMantenimiento.objects.filter(
                    mantenimiento=mantenimiento
                )
                .exclude(pk=instance.pk)
                .exists()
            ):
                raise serializers.ValidationError(
                    {
                        "mantenimientoId": (
                            "La intervención ya está vinculada a otra solicitud."
                        )
                    }
                )
            if user.es_tecnico and mantenimiento.tecnico_id != user.pk:
                raise serializers.ValidationError(
                    {
                        "mantenimientoId": (
                            "Solo puedes vincular tus propias intervenciones."
                        )
                    }
                )
            if tecnico is not None and tecnico.pk != mantenimiento.tecnico_id:
                raise serializers.ValidationError(
                    {
                        "tecnicoAsignado": (
                            "El técnico asignado debe coincidir con la intervención."
                        )
                    }
                )

    def create(self, validated_data):
        request = self.context.get("request")
        user = request.user
        with transaction.atomic():
            equipo = Equipo.objects.select_for_update().get(
                pk=validated_data["equipo"].pk
            )
            if equipo.estado == Equipo.Estado.DADO_DE_BAJA:
                raise serializers.ValidationError(
                    {
                        "equipoCodigo": (
                            f"El equipo {equipo.codigo_identificacion} está "
                            "dado de baja; no admite solicitudes."
                        )
                    }
                )
            if user.es_solicitante:
                tiene_asignacion = Asignacion.objects.filter(
                    equipo=equipo,
                    empleado_id=user.empleado_id,
                    fecha_devolucion__isnull=True,
                ).exists()
                if not tiene_asignacion:
                    raise serializers.ValidationError(
                        {
                            "equipoCodigo": (
                                "Solo puedes reportar fallas de equipos que "
                                "tengas asignados actualmente."
                            )
                        }
                    )
            validated_data["equipo"] = equipo
            validated_data["solicitante"] = user
            try:
                return super().create(validated_data)
            except IntegrityError as exc:
                raise serializers.ValidationError(
                    "No fue posible registrar la solicitud; intente de nuevo."
                ) from exc

    def update(self, instance, validated_data):
        request = self.context.get("request")
        user = request.user
        with transaction.atomic():
            locked = SolicitudMantenimiento.objects.select_for_update().get(
                pk=instance.pk
            )
            self._validar_actualizacion(locked, validated_data, user)
            estado_nuevo = validated_data.get("estado", locked.estado)
            if (
                user.es_tecnico
                and locked.tecnico_asignado_id is None
                and estado_nuevo
                in {
                    SolicitudMantenimiento.Estado.EN_PROCESO,
                    SolicitudMantenimiento.Estado.RESUELTA,
                }
            ):
                validated_data["tecnico_asignado"] = user
            if estado_nuevo == SolicitudMantenimiento.Estado.RESUELTA:
                mantenimiento = validated_data.get("mantenimiento", locked.mantenimiento)
                if validated_data.get("tecnico_asignado", locked.tecnico_asignado) is None:
                    validated_data["tecnico_asignado"] = mantenimiento.tecnico
            try:
                return super().update(locked, validated_data)
            except IntegrityError as exc:
                raise serializers.ValidationError(
                    "No fue posible actualizar la solicitud; intente de nuevo."
                ) from exc

    def get_equipoDescripcion(self, obj) -> str:
        return (
            f"{obj.equipo.get_tipo_display()} {obj.equipo.marca} "
            f"{obj.equipo.modelo}"
        ).strip()

    def get_prioridadCodigo(self, obj) -> str:
        return obj.prioridad

    def get_estadoCodigo(self, obj) -> str:
        return obj.estado

    def get_tecnicoAsignadoNombre(self, obj) -> str:
        return (
            obj.tecnico_asignado.nombre_completo
            if obj.tecnico_asignado
            else ""
        )

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data["prioridad"] = instance.get_prioridad_display()
        data["estado"] = instance.get_estado_display()
        return data
