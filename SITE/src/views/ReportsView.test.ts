import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { defineComponent, h } from 'vue';
import ReportsView from './ReportsView.vue';

const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    return () => h('div', slots.default?.());
  },
});

const solicitacao = {
  id: 7,
  cliente_cnpj: '12.345.678/0001-90',
  tipo_periodo: 'dia_unico',
  data_inicio: '2026-12-10T00:00:00',
  data_fim: '2026-12-10T00:00:00',
  data_solicitacao: '2026-12-11T10:00:00',
  status: 'pendente',
  observacoes: null,
};

function respostaPendentes(data: unknown[]) {
  return {
    ok: true,
    status: 200,
    json: async () => ({ success: true, data }),
  };
}

const montados: { unmount: () => void }[] = [];

async function montar() {
  const wrapper = mount(ReportsView, {
    attachTo: document.body,
    global: {
      stubs: { AppLayout: AppLayoutStub },
    },
  });
  montados.push(wrapper);
  await flushPromises();
  return wrapper;
}

describe('ReportsView', () => {
  let fetchMock: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    vi.spyOn(console, 'log').mockImplementation(() => {});
    vi.spyOn(console, 'error').mockImplementation(() => {});
    window.alert = vi.fn();
    fetchMock = vi.fn().mockResolvedValue(respostaPendentes([]));
    vi.stubGlobal('fetch', fetchMock);
  });

  afterEach(() => {
    montados.splice(0).forEach((w) => w.unmount());
    vi.restoreAllMocks();
    vi.unstubAllGlobals();
  });

  it('mostra "Nenhuma solicitação pendente" quando a lista vem vazia', async () => {
    const wrapper = await montar();
    expect(fetchMock).toHaveBeenCalledWith(
      expect.stringContaining('/api/admin/solicitacoes/pendentes')
    );
    expect(wrapper.text()).toContain('Nenhuma solicitação pendente');
  });

  it('lista solicitações e abre o modal de processamento', async () => {
    fetchMock.mockResolvedValue(respostaPendentes([solicitacao]));
    const wrapper = await montar();

    expect(wrapper.text()).toContain('12.345.678/0001-90');
    expect(wrapper.text()).not.toContain('Nenhuma solicitação pendente');

    const processar = wrapper.findAll('button').find((b) => b.text() === 'Processar');
    expect(processar).toBeDefined();
    await processar!.trigger('click');
    await flushPromises();

    expect(wrapper.text()).toContain('Processar Relatório');
    expect(wrapper.text()).toContain('Salvar Relatório');
  });

  it('envia o relatório processado e recarrega a lista', async () => {
    fetchMock.mockResolvedValueOnce(respostaPendentes([solicitacao]));
    const wrapper = await montar();

    const processar = wrapper.findAll('button').find((b) => b.text() === 'Processar');
    await processar!.trigger('click');
    await flushPromises();

    fetchMock.mockResolvedValueOnce({
      ok: true,
      status: 200,
      json: async () => ({ success: true }),
    });
    fetchMock.mockResolvedValueOnce(respostaPendentes([]));

    const salvar = wrapper.findAll('button').find((b) => b.text() === 'Salvar Relatório');
    await salvar!.trigger('click');
    await flushPromises();

    const postCall = fetchMock.mock.calls.find(([, init]) => init?.method === 'POST');
    expect(postCall).toBeDefined();
    expect(postCall![0]).toContain('/api/admin/relatorios/processar/7');
    const body = JSON.parse(postCall![1].body);
    expect(body.processado_por).toBe('Sistema');
    expect(body.relatorios_dados).toHaveLength(1);
    expect(window.alert).toHaveBeenCalledWith('Relatório processado com sucesso!');
    expect(wrapper.text()).toContain('Nenhuma solicitação pendente');
  });
});
