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
let aoAtingirLimiteCapturado: ((blob: Blob | null) => void) | null = null;

vi.mock('@/composables/useAudioRecorder', () => ({
  useAudioRecorder: (options: { aoAtingirLimite?: (blob: Blob | null) => void }) => {
    aoAtingirLimiteCapturado = options?.aoAtingirLimite ?? null;
    return { gravando, iniciar: iniciarMock, parar: pararMock };
  },
}));

describe('ChatComposer', () => {
  beforeEach(() => {
    // reseta o estado compartilhado do mock antes de cada teste
    gravando.value = false;
    resolverIniciar = null;
    rejeitarIniciar = null;
    aoAtingirLimiteCapturado = null;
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

  it('mostra um cronômetro crescendo enquanto grava, pra dar feedback visual (estilo WhatsApp)', async () => {
    vi.useFakeTimers();
    try {
      const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
      const botao = wrapper.find('[title="Segure para gravar áudio"]');

      await botao.trigger('mousedown');
      resolverIniciar?.();
      await flushPromises();
      await wrapper.vm.$nextTick();
      expect(wrapper.text()).toContain('0:00');

      await vi.advanceTimersByTimeAsync(1000);
      await wrapper.vm.$nextTick();
      expect(wrapper.text()).toContain('0:01');

      await botao.trigger('mouseup');
      await flushPromises();
      expect(wrapper.text()).not.toContain('0:01');
    } finally {
      vi.useRealTimers();
    }
  });

  it('ao atingir o teto de duração (aoAtingirLimite), envia o áudio gravado até ali em vez de perdê-lo', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    const botao = wrapper.find('[title="Segure para gravar áudio"]');
    await botao.trigger('mousedown');
    resolverIniciar?.();
    await flushPromises();

    const blobDoLimite = new Blob(['ate-o-limite']);
    gravando.value = false;
    aoAtingirLimiteCapturado?.(blobDoLimite);
    await flushPromises();

    const payload = wrapper.emitted('enviar')![0][0] as any;
    expect(payload.arquivo).toBe(blobDoLimite);
    expect(payload.tipoConteudo).toBe('audio');
  });

  it('anexo de foto (câmera ou galeria) é marcado como tipoConteudo "imagem", não "arquivo"', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    const cameraInput = wrapper.findAll('input[type="file"]')[1];
    const foto = new File(['conteudo'], 'foto.jpg', { type: 'image/jpeg' });
    Object.defineProperty(cameraInput.element, 'files', { value: [foto] });
    await cameraInput.trigger('change');
    await wrapper.find('form').trigger('submit.prevent');

    const payload = wrapper.emitted('enviar')![0][0] as any;
    expect(payload.tipoConteudo).toBe('imagem');
  });

  it('anexo de documento continua marcado como "arquivo"', async () => {
    const wrapper = mount(ChatComposer, { props: { mensagemRespondida: null } });
    const fileInput = wrapper.findAll('input[type="file"]')[0];
    const doc = new File(['conteudo'], 'relatorio.pdf', { type: 'application/pdf' });
    Object.defineProperty(fileInput.element, 'files', { value: [doc] });
    await fileInput.trigger('change');
    await wrapper.find('form').trigger('submit.prevent');

    const payload = wrapper.emitted('enviar')![0][0] as any;
    expect(payload.tipoConteudo).toBe('arquivo');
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
