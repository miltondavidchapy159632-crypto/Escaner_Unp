(function (window) {
  'use strict';

  const TI = window.TI;
  if (!TI.auth.get() || !TI.auth.isAdmin()) return;

  const esc = TI.utils.escapeHtml;
  const form = document.getElementById('facForm');
  const modal = new bootstrap.Modal(document.getElementById('facModal'));
  const tituloModal = document.getElementById('facModalTitulo');
  const btnNuevo = document.getElementById('facBtnNuevo');
  const btnSubmit = form.querySelector('button[type="submit"]');
  const inputCodigo = document.getElementById('facCodigo');

  let facultades = [];
  let tabla = null;
  let editandoId = null;
  let conectado = false;

  async function init() {
    conectarEventos();
    if (!TI.panel || TI.panel.seccionActual() === 'facultades') {
      await cargarTabla();
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('facAlert', `No se pudo cargar las facultades: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('facultades', cargarTabla);
  }

  async function cargarTabla() {
    facultades = await TI.data.listFacultades();

    if (!tabla) {
      tabla = new DataTable('#facTabla', {
        data: facultades,
        columns: [
          { data: 'codigo', render: (d) => `<strong>${esc(d)}</strong>` },
          { data: 'nombre', render: (d) => `<strong>${esc(d)}</strong>` },
          {
            data: 'activo',
            render: (activo) =>
              activo
                ? '<span class="pill pill-menta">Activa</span>'
                : '<span class="pill pill-gris">Inactiva</span>',
          },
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
          info: 'Mostrando _START_–_END_ de _TOTAL_ facultades',
          infoEmpty: 'Sin facultades registradas',
          zeroRecords: 'No se encontraron facultades',
          paginate: { first: 'Primero', last: 'Último', next: 'Siguiente', previous: 'Anterior' },
        },
      });
    } else {
      tabla.clear().rows.add(facultades).draw();
    }
  }

  function acciones(row) {
    const id = Number(row.id);
    const estado = row.activo
      ? `<button class="btn btn-sm btn-outline-secondary btn-estado" data-id="${id}" title="Desactivar facultad">
          <i class="bi bi-pause-circle"></i></button>`
      : `<button class="btn btn-sm btn-outline-success btn-estado" data-id="${id}" title="Activar facultad">
          <i class="bi bi-check-circle"></i></button>`;
    return `<div class="table-actions">
      <button class="btn btn-sm btn-outline-warning btn-editar" data-id="${id}" title="Editar facultad">
        <i class="bi bi-pencil"></i></button>${estado}
    </div>`;
  }

  function conectarEventos() {
    if (conectado) return;
    conectado = true;

    btnNuevo.addEventListener('click', prepararNuevo);
    form.addEventListener('submit', guardar);
    document.querySelector('#facTabla tbody').addEventListener('click', (event) => {
      const btnEditar = event.target.closest('.btn-editar');
      const btnEstado = event.target.closest('.btn-estado');
      if (btnEditar) abrirEdicion(Number(btnEditar.dataset.id));
      if (btnEstado) cambiarEstado(Number(btnEstado.dataset.id));
    });
  }

  function prepararNuevo() {
    editandoId = null;
    tituloModal.textContent = 'Nueva facultad';
    TI.ui.hideAlert('facModalAlert');
    form.reset();
    form.classList.remove('was-validated');
    inputCodigo.value = '';
    document.getElementById('facActivo').checked = true;
  }

  function abrirEdicion(id) {
    const facultad = facultades.find((item) => Number(item.id) === Number(id));
    if (!facultad) return;
    editandoId = facultad.id;
    tituloModal.textContent = `Editar facultad ${facultad.nombre}`;
    inputCodigo.value = facultad.codigo || '';
    document.getElementById('facNombre').value = facultad.nombre;
    document.getElementById('facActivo').checked = Boolean(facultad.activo);
    TI.ui.hideAlert('facModalAlert');
    form.classList.remove('was-validated');
    modal.show();
  }

  async function guardar(event) {
    event.preventDefault();
    TI.ui.hideAlert('facAlert');
    TI.ui.hideAlert('facModalAlert');

    if (!form.checkValidity()) {
      form.classList.add('was-validated');
      return;
    }

    const payload = {
      nombre: document.getElementById('facNombre').value.trim(),
      activo: document.getElementById('facActivo').checked,
    };
    btnSubmit.disabled = true;
    try {
      if (editandoId) {
        await TI.data.updateFacultad(editandoId, payload);
        TI.ui.showAlert('facAlert', 'Facultad actualizada correctamente.', 'success');
      } else {
        await TI.data.createFacultad(payload);
        TI.ui.showAlert('facAlert', 'Facultad registrada correctamente.', 'success');
      }
      modal.hide();
      await cargarTabla();
    } catch (err) {
      TI.ui.showAlert('facModalAlert', err.message, 'danger', { timeout: 0, scroll: false });
    } finally {
      btnSubmit.disabled = false;
    }
  }

  async function cambiarEstado(id) {
    const facultad = facultades.find((item) => Number(item.id) === Number(id));
    if (!facultad) return;
    try {
      await TI.data.updateFacultad(id, { activo: !facultad.activo });
      TI.ui.showAlert(
        'facAlert',
        `Facultad ${facultad.activo ? 'desactivada' : 'activada'} correctamente.`,
        'success'
      );
      await cargarTabla();
    } catch (err) {
      TI.ui.showAlert('facAlert', err.message, 'danger', { timeout: 0 });
    }
  }
})(window);
