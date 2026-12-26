import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { createTestingPinia } from '@pinia/testing';
import { defineComponent, h } from 'vue';
import FuncionariosView from './FuncionariosView.vue';

const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    return () => h('div', slots.default?.());
  },
});

const getOrganizacoes = vi.fn();
const getFuncionarios = vi.fn();
const atualizarFuncionario = vi.fn().mockResolvedValue({ success: true });
const buscarContagemChamados = vi.fn().mockResolvedValue({ success: true, contagem: {} });

vi.mock('@/services/organizacoes', async (importOriginal) => {
  const original: any = await importOriginal();
  return {
    ...original,
    organizacoesService: {
      ...original.organizacoesService,
      getOrganizacoes: (...args: unknown[]) => getOrganizacoes(...args),
      getFuncionarios: (...args: unknown[]) => getFuncionarios(...args),
      criarFuncionario: vi.fn(),
      atualizarFuncionario: (...args: unknown[]) => atualizarFuncionario(...args),
      buscarContagemChamados: (...args: unknown[]) => buscarContagemChamados(...args),
    },
  };
});

async function montar() {
  const wrapper = mount(FuncionariosView, {
    global: {
      plugins: [createTestingPinia()],
      stubs: { AppLayout: AppLayoutStub },
    },
  });
  await flushPromises();
  return wrapper;
}

describe('FuncionariosView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    getOrganizacoes.mockResolvedValue({
      success: true,
      organizacoes: [
        { id: 'o1', nome: 'Matriz' },
        { id: 'o2', nome: 'Filial Sul' },
      ],
    });
    getFuncionarios.mockImplementation(async (organizacaoId: string) => {
      const porFilial: Record<string, any[]> = {
        o1: [
          { id: 'f1', nome: 'Ana Silva', email: 'ana@dn.com', cargo: 'Analista', role: 'admin', ativo: true, organizacao_id: 'o1' },
        ],
        o2: [
          { id: 'f2', nome: 'Bruno Costa', email: 'bruno@dn.com', cargo: 'Atendente', role: 'operator', ativo: false, organizacao_id: 'o2' },
        ],
      };
      return { success: true, funcionarios: porFilial[organizacaoId] ?? [] };
    });
  });

  it('lista funcionários de todas as filiais', async () => {
    const wrapper = await montar();
    expect(wrapper.text()).toContain('Ana Silva');
    expect(wrapper.text()).toContain('Bruno Costa');
  });

  it('filtra funcionários pelo texto de busca (nome ou email)', async () => {
    const wrapper = await montar();
    await wrapper.find('#search').setValue('bruno@');
    expect(wrapper.text()).toContain('Bruno Costa');
    expect(wrapper.text()).not.toContain('Ana Silva');
  });

  it('filtra funcionários pela filial selecionada', async () => {
    const wrapper = await montar();
    await wrapper.find('#filial').setValue('o1');
    expect(wrapper.text()).toContain('Ana Silva');
    expect(wrapper.text()).not.toContain('Bruno Costa');
  });

  it('filtra funcionários pela função', async () => {
    const wrapper = await montar();
    await wrapper.find('#role').setValue('operator');
    expect(wrapper.text()).toContain('Bruno Costa');
    expect(wrapper.text()).not.toContain('Ana Silva');
  });

  it('mostra o estado vazio quando nada bate com a busca', async () => {
    const wrapper = await montar();
    await wrapper.find('#search').setValue('inexistente');
    expect(wrapper.text()).toContain('Nenhum membro do time encontrado');
  });

  it('ativar/desativar persiste de verdade via atualizarFuncionario', async () => {
    const wrapper = await montar();
    await wrapper.find('[aria-label="Desativar membro do time"]').trigger('click');
    await flushPromises();

    expect(atualizarFuncionario).toHaveBeenCalledWith('f1', { ativo: false }, undefined);
    expect(wrapper.text()).toContain('Inativo');
  });

  it('não desativa na tela quando o backend recusa', async () => {
    atualizarFuncionario.mockResolvedValueOnce({ success: false, error: 'Falha' });
    const wrapper = await montar();
    await wrapper.find('[aria-label="Desativar membro do time"]').trigger('click');
    await flushPromises();

    expect(wrapper.text()).toContain('Ativo');
  });

  it('mostra a contagem de chamados em andamento e finalizados por funcionário', async () => {
    buscarContagemChamados.mockResolvedValueOnce({
      success: true,
      contagem: { f1: { em_andamento: 3, finalizados: 10 } },
    });
    const wrapper = mount(FuncionariosView, {
      global: {
        plugins: [
          createTestingPinia({
            initialState: { auth: { user: { organizacao_id: 'o1', role: 'admin' } } },
          }),
        ],
        stubs: { AppLayout: AppLayoutStub },
      },
    });
    await flushPromises();

    expect(buscarContagemChamados).toHaveBeenCalledWith('o1', false, undefined);
    expect(wrapper.text()).toContain('Em andamento: 3');
    expect(wrapper.text()).toContain('Finalizados: 10');
    // f2 não tem entrada na contagem retornada: mostra 0, não quebra
    expect(wrapper.text()).toContain('Em andamento: 0');
  });

  it('dono (super_admin da matriz) pede a contagem cruzando todas as filiais', async () => {
    mount(FuncionariosView, {
      global: {
        plugins: [
          createTestingPinia({
            initialState: { auth: { user: { organizacao_id: 'matriz-master', role: 'super_admin' } } },
          }),
        ],
        stubs: { AppLayout: AppLayoutStub },
      },
    });
    await flushPromises();

    expect(buscarContagemChamados).toHaveBeenCalledWith('matriz-master', true, undefined);
  });
});
