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
  const facCatalogo = document.getElementById('facCatalogo');
  const facResumen = document.getElementById('facResumen');
  const facResumenContenido = document.getElementById('facResumenContenido');
  const tabsVista = Array.from(document.querySelectorAll('[data-fac-vista]'));

  let facultades = [];
  let tabla = null;
  let editandoId = null;
  let conectado = false;
  let vistaActual = 'catalogo';

  async function init() {
    conectarEventos();
    if (!TI.panel || TI.panel.seccionActual() === 'facultades') {
      const params = TI.panel ? TI.panel.params() : new URLSearchParams(window.location.search);
      await cargarVista(params);
    }
  }

  init().catch((err) => {
    console.error(err);
    TI.ui.showAlert('facAlert', `No se pudo cargar las facultades: ${err.message}`, 'danger', {
      timeout: 0,
    });
  });

  if (TI.panel && typeof TI.panel.registrar === 'function') {
    TI.panel.registrar('facultades', cargarVista);
  }

  async function cargarVista(params) {
    const consulta =
      params || (TI.panel ? TI.panel.params() : new URLSearchParams(window.location.search));
    const vista = consulta.get('vista') === 'resumen' ? 'resumen' : 'catalogo';
    mostrarVista(vista);
    TI.ui.hideAlert('facAlert');
    try {
      if (vista === 'resumen') {
        await cargarResumen();
      } else {
        await cargarTabla();
      }
    } catch (err) {
      console.error(err);
      TI.ui.showAlert('facAlert', `No se pudo cargar las facultades: ${err.message}`, 'danger', {
        timeout: 0,
      });
    }
  }

  function mostrarVista(vista) {
    vistaActual = vista;
    const esResumen = vista === 'resumen';
    facCatalogo.classList.toggle('d-none', esResumen);
    facResumen.classList.toggle('d-none', !esResumen);
    btnNuevo.classList.toggle('d-none', esResumen);
    tabsVista.forEach((tab) => {
      const activa = tab.dataset.facVista === vista;
      tab.classList.toggle('active', activa);
      tab.setAttribute('aria-selected', String(activa));
      tab.tabIndex = activa ? 0 : -1;
    });
  }

  function cambiarVista(vista) {
    if (vista === vistaActual) return;
    const url = new URL(window.location.href);
    url.searchParams.set('seccion', 'facultades');
    if (vista === 'resumen') {
      url.searchParams.set('vista', 'resumen');
    } else {
      url.searchParams.delete('vista');
    }
    window.history.pushState({ seccion: 'facultades', vista }, '', url.toString());
    if (TI.panel && typeof TI.panel.mostrar === 'function') {
      TI.panel.mostrar('facultades');
    }
  }

  async function cargarResumen() {
    if (typeof TI.resumenFacultades !== 'function') {
      throw new Error('El resumen de facultades no está disponible.');
    }
    const resumen = await TI.data.statsFacultades();
    facResumenContenido.innerHTML = TI.resumenFacultades(resumen, { completo: true });
  }

  function abrirInventario(id) {
    if (!id) return;
    const url = new URL(window.location.href);
    url.searchParams.set('seccion', 'equipos');
    ['codigo', 'equipo', 'solicitud', 'facultad', 'estado', 'vista'].forEach((param) =>
      url.searchParams.delete(param)
    );
    url.searchParams.set('facultad', id);
    window.history.pushState({ seccion: 'equipos' }, '', url.toString());
    if (TI.panel && typeof TI.panel.mostrar === 'function') {
      TI.panel.mostrar('equipos');
    }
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
    tabsVista.forEach((tab) => {
      tab.addEventListener('click', () => cambiarVista(tab.dataset.facVista));
      tab.addEventListener('keydown', (event) => {
        if (!['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(event.key)) return;
        event.preventDefault();
        const indice = tabsVista.indexOf(tab);
        let destino = indice;
        if (event.key === 'ArrowLeft') destino = (indice - 1 + tabsVista.length) % tabsVista.length;
        if (event.key === 'ArrowRight') destino = (indice + 1) % tabsVista.length;
        if (event.key === 'Home') destino = 0;
        if (event.key === 'End') destino = tabsVista.length - 1;
        tabsVista[destino].focus();
        cambiarVista(tabsVista[destino].dataset.facVista);
      });
    });
    facResumenContenido.addEventListener('click', (event) => {
      const boton = event.target.closest('.faculty-action[data-facultad]');
      if (boton) abrirInventario(boton.dataset.facultad);
    });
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
