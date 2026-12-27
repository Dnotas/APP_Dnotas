import { ref } from 'vue';

const TETO_DURACAO_PRODUCAO_MS = 120000;

interface Options {
  duracaoMaximaMs?: number;
  criarGravador?: () => MediaRecorder;
  /** Chamado quando o teto de duração é atingido com o gravador ainda
   * ativo (usuário ainda segurando o botão) — carrega o áudio já gravado
   * até ali, pra quem ouve poder enviá-lo em vez de simplesmente perdê-lo. */
  aoAtingirLimite?: (blob: Blob | null) => void;
}

export function useAudioRecorder(options: Options = {}) {
  const duracaoMaximaMs = options.duracaoMaximaMs ?? TETO_DURACAO_PRODUCAO_MS;
  const gravando = ref(false);

  let gravador: MediaRecorder | null = null;
  let stream: MediaStream | null = null;
  let chunks: Blob[] = [];
  let timeoutId: ReturnType<typeof setTimeout> | null = null;

  async function criarGravadorReal(): Promise<MediaRecorder> {
    stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    return new MediaRecorder(stream);
  }

  function pararTracksDoMicrofone() {
    stream?.getTracks().forEach((track) => track.stop());
    stream = null;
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
      parar().then((blob) => options.aoAtingirLimite?.(blob));
    }, duracaoMaximaMs);
  }

  function parar(): Promise<Blob | null> {
    return new Promise((resolve) => {
      if (!gravando.value || !gravador) {
        resolve(null);
        return;
      }

      if (timeoutId) {
        clearTimeout(timeoutId);
        timeoutId = null;
      }

      const gravadorAtual = gravador;
      gravando.value = false;

      // dataavailable (com todo o áudio gravado) dispara antes do evento
      // stop, mas os dois são assíncronos — só dá pra confiar em `chunks`
      // depois que onstop dispara, nunca logo após chamar stop().
      gravadorAtual.onstop = () => {
        pararTracksDoMicrofone();
        resolve(chunks.length > 0 ? new Blob(chunks, { type: gravadorAtual.mimeType || 'audio/webm' }) : null);
      };
      gravadorAtual.stop();
    });
  }

  return { gravando, iniciar, parar };
}
