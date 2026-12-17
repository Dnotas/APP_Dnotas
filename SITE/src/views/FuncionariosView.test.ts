import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { defineComponent, h } from 'vue';
import FuncionariosView from './FuncionariosView.vue';

const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    return () => h('div', slots.default?.());
  },
});

const getOrganizacoes = vi.fn();
const getFuncionarios = vi.fn();

vi.mock('@/services/organizacoes', async (importOriginal) => {
  const original: any = await importOriginal();
  return {
    ...original,
    organizacoesService: {
      ...original.organizacoesService,
      getOrganizacoes: (...args: unknown[]) => getOrganizacoes(...args),
      getFuncionarios: (...args: unknown[]) => getFuncionarios(...args),
      criarFuncionario: vi.fn(),
    },
  };
});

async function montar() {
  const wrapper = mount(FuncionariosView, {
    global: {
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
    expect(wrapper.text()).toContain('Nenhum funcionário encontrado');
  });
});
