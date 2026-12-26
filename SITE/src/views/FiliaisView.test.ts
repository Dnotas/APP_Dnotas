import { describe, it, expect, vi, beforeEach } from 'vitest';
import { mount, flushPromises } from '@vue/test-utils';
import { defineComponent, h } from 'vue';
import FiliaisView from './FiliaisView.vue';

const AppLayoutStub = defineComponent({
  setup(_props, { slots }) {
    return () => h('div', slots.default?.());
  },
});

const getFiliais = vi.fn();

vi.mock('@/services/organizacoes', async (importOriginal) => {
  const original: any = await importOriginal();
  return {
    ...original,
    organizacoesService: {
      ...original.organizacoesService,
      getFiliais: (...args: unknown[]) => getFiliais(...args),
      criarFilial: vi.fn(),
    },
  };
});

async function montar() {
  const wrapper = mount(FiliaisView, {
    global: {
      stubs: { AppLayout: AppLayoutStub },
    },
  });
  await flushPromises();
  return wrapper;
}

describe('FiliaisView', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    getFiliais.mockResolvedValue({
      success: true,
      filiais: [
        { id: '1', nome: 'Matriz', ativo: true },
        { id: '2', nome: 'Filial Sul', ativo: false },
      ],
    });
  });

  it('filtra filiais pelo texto de busca', async () => {
    const wrapper = await montar();
    expect(wrapper.text()).toContain('Matriz');
    expect(wrapper.text()).toContain('Filial Sul');

    await wrapper.find('#search').setValue('sul');
    expect(wrapper.text()).toContain('Filial Sul');
    expect(wrapper.text()).not.toContain('Matriz');
  });

  it('filtra filiais pelo status', async () => {
    const wrapper = await montar();
    await wrapper.find('#status').setValue('false');
    expect(wrapper.text()).toContain('Filial Sul');
    expect(wrapper.text()).not.toContain('Matriz');
  });

  it('mostra o estado vazio quando nada bate com a busca', async () => {
    const wrapper = await montar();
    await wrapper.find('#search').setValue('inexistente');
    expect(wrapper.text()).toContain('Nenhuma franquia encontrada');
  });
});
