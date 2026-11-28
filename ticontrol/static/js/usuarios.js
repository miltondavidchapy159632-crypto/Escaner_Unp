/**
 * Sistema de Control TI — usuarios.js (pantalla única)
 * ----------------------------------------------------------------------------
 * Sección exclusiva del administrador: alta, edición de rol/estado y cambio
 * de contraseña de las cuentas del sistema. El backend bloquea desactivarse
 * a uno mismo y dejar el sistema sin administradores activos.
 * ----------------------------------------------------------------------------
 */

(function (window) {
  'use strict';

  const TI = window.TI;
  const sesion = TI.auth.get();
  if (!sesion) return;

  if (!TI.auth.isAdmin()) return;

  const esc = TI.utils.escapeHtml;

  const form = document.getElementById('usrForm');
  const modal = new bootstrap.Modal(document.getElementById('usrModal'));
  const tituloModal = document.getElementById('usrModalTitulo');
  const btnNuevo = document.getElementById('usrBtnNuevo');

  let usuarios = [];
  let facultades = [];
  let tabla = null;
  let editandoUsername = null;
  let facultadesActualesIds = [];
  let conectado = false;

  const selectRol = document.getElementById('usrRol');
  const facultadGroup = document.getElementById('usrFacultadGroup');
  const selectFacultad = document.getElementById('usrFacultad');
  const facultadesGroup = document.getElementById('usrFacultadesGroup');
  const selectFacultades = document.getElementById('usrFacultades');

  function actualizarVisibilidad() {
    const rol = selectRol ? selectRol.value : '';
    const esSolicitante = rol === 'Solicitante';
    const esTecnico = rol === 'Tecnico';
    if (facultadGroup) facultadGroup.classList.toggle('d-none', !esSolicitante);
    if (selectFacultad) selectFacultad.required = esSolicitante;
    if (facultadesGroup) facultadesGroup.classList.toggle('d-none', !esTecnico);
    if (selectFacultades) selectFacultades.required = esTecnico;
  }

  async function cargarFacultades() {
    facultades = await TI.data.listFacultades();
    const seleccionadas = selectFacultades
      ? Array.from(selectFacultades.selectedOptions).map((option) => option.value)
      : [];
    const facultadActual = selectFacultad ? selectFacultad.value : '';
    const opciones = facultades.map(
      (facultad) =>
        `<option value="${Number(facultad.id)}"${facultad.activo ? '' : ' disabled'}>${esc(
          facultad.nombre
        )}${facultad.activo ? '' : ' (inactiva)'}</option>`
    );
    if (selectFacultades) {
      selectFacultades.innerHTML =
        opciones.join('') || '<option value="" disabled>No hay facultades registradas</option>';
      seleccionadas.forEach((valor) => {
        const opcion = Array.from(selectFacultades.options).find((option) => option.value === valor);
        if (opcion) opcion.selected = true;
      });
    }
    if (selectFacultad) {
      selectFacultad.innerHTML =
        '<option value="">Seleccione una facultad…</option>' +
        (opciones.join('') || '<option value="" disabled>No hay facultades registradas</option>');
      if (facultadActual) selectFacultad.value = facultadActual;
    }
  }

  async function init() {
    conectarEventos();
    if (!TI.panel || TI.panel.seccionActual() === 'usuarios') {
      await Promise.all([cargarTabla(), cargarFacultades()]);
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('usrAlert', `No se pudo cargar la lista de usuarios: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('usuarios', () =>
      Promise.all([cargarTabla(), cargarFacultades()])
    );
  }

  async function cargarTabla() {
    usuarios = await TI.data.listUsuarios();

    if (!tabla) {
      tabla = new DataTable('#usrTabla', {
        data: usuarios,
        columns: [
          { data: 'username', render: (d) => `<strong>${esc(d)}</strong>` },
          {
            data: null,
            render: (_, __, row) => esc([row.first_name, row.last_name].filter(Boolean).join(' ') || '—'),
          },
          { data: 'email', render: (d) => esc(d || '—') },
          { data: 'rolLabel', render: (d) => rolBadge(d) },
          {
            name: 'facultad',
            data: null,
            render: (_, type, row) => {
              const coberturas = (row.facultades || []).map((facultad) => facultad.nombre);
              if (type === 'filter') {
                return `${row.facultadNombre || ''} ${coberturas.join(' ')}`.trim();
              }
              if (type !== 'display') return coberturas.join(', ');
              const texto =
                row.rol === 'TECNICO'
                  ? coberturas.join(', ') || 'Sin cobertura'
                  : row.rol === 'SOLICITANTE'
                    ? row.facultadNombre || 'Sin facultad'
                    : '—';
              return esc(texto);
            },
          },
          { data: 'is_active', render: (d) => activoBadge(d) },
          {
            data: null,
            orderable: false,
            searchable: false,
            render: (_, __, row) => acciones(row),
          },
        ],
        order: [[0, 'asc']],
        pageLength: 25,
        lengthMenu: [10, 25, 50, 100],
        language: {
          search: 'Buscar:',
          lengthMenu: 'Mostrar _MENU_ registros',
          info: 'Mostrando _START_–_END_ de _TOTAL_ usuarios',
          infoEmpty: 'Sin registros',
          zeroRecords: 'No se encontraron usuarios',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tabla.clear().rows.add(usuarios).draw();
    }
  }

  function rolBadge(rolLabel) {
    if (rolLabel === 'Administrador') {
      return '<span class="pill pill-iris">Administrador</span>';
    }
    if (rolLabel === 'Solicitante') {
      return '<span class="pill pill-ambar">Solicitante</span>';
    }
    return '<span class="pill pill-azul">Técnico</span>';
  }

  function activoBadge(activo) {
    return activo
      ? '<span class="pill pill-menta">Activa</span>'
      : '<span class="pill pill-gris">Inactiva</span>';
  }

  function acciones(row) {
    const username = esc(row.username);
    return `<button class="btn btn-sm btn-outline-warning btn-editar" data-username="${username}" title="Editar usuario">
        <i class="bi bi-pencil"></i></button>`;
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    btnNuevo.addEventListener('click', prepararNuevo);
    form.addEventListener('submit', guardar);
    if (selectRol) {
      selectRol.addEventListener('change', actualizarVisibilidad);
    }

    document.querySelector('#usrTabla tbody').addEventListener('click', (event) => {
      const btn = event.target.closest('.btn-editar');
      if (btn) abrirEdicion(btn.dataset.username);
    });
  }

  function prepararNuevo() {
    editandoUsername = null;
    facultadesActualesIds = [];
    tituloModal.textContent = 'Nuevo usuario';
    TI.ui.hideAlert('usrModalAlert');
    form.reset();
    form.classList.remove('was-validated');
    document.getElementById('usrUsername').disabled = false;
    document.getElementById('usrActivo').checked = true;
    document.getElementById('usrPasswordLabel').textContent = 'Contraseña *';
    document.getElementById('usrPassword').required = true;
    document.getElementById('usrPasswordHint').textContent = 'Mínimo 4 caracteres.';
    document.getElementById('usrRol').value = 'Tecnico';
    if (selectFacultad) selectFacultad.value = '';
    if (selectFacultades) selectFacultades.selectedIndex = -1;
    actualizarVisibilidad();
  }

  async function abrirEdicion(username) {
    try {
      const usuario = usuarios.find((u) => u.username === username);
      if (!usuario) throw new Error('El usuario ya no está en la lista; recargue la sección.');
      editandoUsername = usuario.username;
      tituloModal.textContent = `Editar usuario ${usuario.username}`;
      TI.ui.hideAlert('usrModalAlert');
      form.reset();
      form.classList.remove('was-validated');
      document.getElementById('usrUsername').value = usuario.username;
      document.getElementById('usrUsername').disabled = true;
      document.getElementById('usrNombre').value = usuario.first_name || '';
      document.getElementById('usrApellidos').value = usuario.last_name || '';
      document.getElementById('usrEmail').value = usuario.email || '';
      document.getElementById('usrRol').value =
        usuario.rol === 'ADMIN'
          ? 'Administrador'
          : usuario.rol === 'SOLICITANTE'
            ? 'Solicitante'
            : 'Tecnico';
      if (selectFacultad) {
        selectFacultad.value = usuario.facultadId ? String(usuario.facultadId) : '';
      }
      facultadesActualesIds = (usuario.facultades || []).map((facultad) => String(facultad.id));
      if (selectFacultades) {
        Array.from(selectFacultades.options).forEach((option) => {
          option.selected = facultadesActualesIds.includes(option.value);
        });
      }
      actualizarVisibilidad();
      document.getElementById('usrActivo').checked = Boolean(usuario.is_active);
      document.getElementById('usrPassword').value = '';
      document.getElementById('usrPassword').required = false;
      document.getElementById('usrPasswordLabel').textContent = 'Nueva contraseña (opcional)';
      document.getElementById('usrPasswordHint').textContent =
        'Déjelo vacío para conservar la contraseña actual.';
      modal.show();
    } catch (err) {
      TI.ui.showAlert('usrAlert', err.message, 'danger', { timeout: 0 });
    }
  }

  async function guardar(event) {
    event.preventDefault();
    TI.ui.hideAlert('usrAlert');
    TI.ui.hideAlert('usrModalAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const password = document.getElementById('usrPassword').value;
    const rolSeleccionado = document.getElementById('usrRol').value;
    const facultadId =
      rolSeleccionado === 'Solicitante' && selectFacultad && selectFacultad.value
        ? Number(selectFacultad.value)
        : null;
    const facultadesIds = selectFacultades
      ? Array.from(selectFacultades.selectedOptions)
          .filter((option) => option.value)
          .map((option) => Number(option.value))
      : [];
    const coberturaCambio =
      [...facultadesIds].sort().join(',') !== [...facultadesActualesIds].sort().join(',');

    try {
      if (editandoUsername) {
        const payload = {
          first_name: document.getElementById('usrNombre').value.trim(),
          last_name: document.getElementById('usrApellidos').value.trim(),
          email: document.getElementById('usrEmail').value.trim(),
          rol: rolSeleccionado,
          facultadId,
          is_active: document.getElementById('usrActivo').checked,
        };
        if (password) payload.password = password;
        if (rolSeleccionado === 'Tecnico' && coberturaCambio) {
          payload.facultadesIds = facultadesIds;
        }
        await TI.data.updateUsuario(editandoUsername, payload);
        TI.ui.showAlert('usrAlert', `Usuario ${editandoUsername} actualizado correctamente.`, 'success');
      } else {
        const payload = {
          username: document.getElementById('usrUsername').value.trim(),
          password,
          first_name: document.getElementById('usrNombre').value.trim(),
          last_name: document.getElementById('usrApellidos').value.trim(),
          email: document.getElementById('usrEmail').value.trim(),
          rol: rolSeleccionado,
          facultadId,
          is_active: document.getElementById('usrActivo').checked,
        };
        if (rolSeleccionado === 'Tecnico') payload.facultadesIds = facultadesIds;
        const usuario = await TI.data.createUsuario(payload);
        TI.ui.showAlert('usrAlert', `Usuario ${usuario.username} creado correctamente.`, 'success');
      }
      modal.hide();
      await cargarTabla();
    } catch (err) {
      TI.ui.showAlert('usrModalAlert', err.message, 'danger', { timeout: 0, scroll: false });
    }
  }
})(window);
