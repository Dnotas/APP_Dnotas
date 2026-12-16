import { describe, it, expect, vi, beforeEach } from 'vitest';
import { ref } from 'vue';
import { mount, flushPromises } from '@vue/test-utils';
import ChatComposer from './ChatComposer.vue';

const gravando = ref(false);
let resolverIniciar: (() => void) | null = null;
let rejeitarIniciar: ((erro: Error) => void) | null = null;
const iniciarMock = vi.fn(
  () =>
    new Promise<void>((resolve, reject) => {
      resolverIniciar = () => {
        gravando.value = true;
        resolve();
      };
      rejeitarIniciar = reject;
    }),
);
const pararMock = vi.fn(async () => {
  gravando.value = false;
  return new Blob(['audio']);
});

vi.mock('@/composables/useAudioRecorder', () => ({
  useAudioRecorder: () => ({ gravando, iniciar: iniciarMock, parar: pararMock }),
}));

describe('ChatComposer', () => {
  beforeEach(() => {
    // reseta o estado compartilhado do mock antes de cada teste
    gravando.value = false;
    resolverIniciar = null;
    rejeitarIniciar = null;
    iniciarMock.mockClear();
    pararMock.mockClear();
  });

  it('solta antes do microfone liberar: para assim que a gravação realmente começa, em vez de gravar o teto inteiro', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    const botao = wrapper.find('[title="Segure para gravar áudio"]');

    await botao.trigger('mousedown');
    await botao.trigger('mouseup'); // solta antes do getUserMedia/permissão resolver

    expect(pararMock).not.toHaveBeenCalled(); // ainda não começou de verdade

    resolverIniciar?.();
    await flushPromises();

    expect(pararMock).toHaveBeenCalled();
    expect(wrapper.emitted('enviar')).toBeTruthy();
  });

  it('permissão de microfone negada não quebra o componente nem deixa gravando travado', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    const botao = wrapper.find('[title="Segure para gravar áudio"]');

    await botao.trigger('mousedown');
    rejeitarIniciar?.(new Error('Permissão negada'));
    await flushPromises();

    expect(gravando.value).toBe(false);
    expect(wrapper.emitted('enviar')).toBeFalsy();
  });

  it('não envia texto/anexo duplicado nem limpa o campo antes do pai confirmar sucesso', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    await wrapper.find('textarea').setValue('oi');
    await wrapper.find('form').trigger('submit.prevent');

    expect(wrapper.find('textarea').element.value).toBe('oi'); // ainda não foi confirmado
    const payload = wrapper.emitted('enviar')![0][0] as any;
    expect(typeof payload.aoConcluir).toBe('function');

    payload.aoConcluir(true);
    await flushPromises();
    expect(wrapper.find('textarea').element.value).toBe('');
  });

  it('mantém o texto digitado quando o pai sinaliza falha no envio, pra o usuário poder tentar de novo', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    await wrapper.find('textarea').setValue('oi');
    await wrapper.find('form').trigger('submit.prevent');

    const payload = wrapper.emitted('enviar')![0][0] as any;
    payload.aoConcluir(false);
    await flushPromises();
    expect(wrapper.find('textarea').element.value).toBe('oi');
  });
});
