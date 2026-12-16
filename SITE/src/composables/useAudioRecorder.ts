import { ref } from 'vue';

const TETO_DURACAO_PRODUCAO_MS = 120000;

interface Options {
  duracaoMaximaMs?: number;
  criarGravador?: () => MediaRecorder;
}

export function useAudioRecorder(options: Options = {}) {
  const duracaoMaximaMs = options.duracaoMaximaMs ?? TETO_DURACAO_PRODUCAO_MS;
  const gravando = ref(false);

  let gravador: MediaRecorder | null = null;
  let chunks: Blob[] = [];
  let timeoutId: ReturnType<typeof setTimeout> | null = null;

  async function criarGravadorReal(): Promise<MediaRecorder> {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    return new MediaRecorder(stream);
  }

  async function iniciar(): Promise<void> {
    chunks = [];
    gravador = options.criarGravador ? options.criarGravador() : await criarGravadorReal();
    gravador.ondataavailable = (evento: BlobEvent) => {
      if (evento.data.size > 0) chunks.push(evento.data);
    };
    gravador.start();
    gravando.value = true;

    timeoutId = setTimeout(() => {
      parar();
    }, duracaoMaximaMs);
  }

  async function parar(): Promise<Blob | null> {
    if (!gravando.value || !gravador) return null;

    if (timeoutId) {
      clearTimeout(timeoutId);
      timeoutId = null;
    }

    gravador.stop();
    gravando.value = false;
    return chunks.length > 0 ? new Blob(chunks, { type: 'audio/webm' }) : null;
  }

  return { gravando, iniciar, parar };
}
