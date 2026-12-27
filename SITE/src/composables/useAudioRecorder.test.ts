import { describe, it, expect, vi, afterEach } from 'vitest';
import { useAudioRecorder } from './useAudioRecorder';

describe('useAudioRecorder', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('para sozinho depois do teto de duração configurado', async () => {
    const gravadorFalso = { start: () => {}, stop: () => {}, ondataavailable: null as any, state: 'inactive' };
    const { gravando, iniciar } = useAudioRecorder({ duracaoMaximaMs: 10, criarGravador: () => gravadorFalso as any });
    await iniciar();
    expect(gravando.value).toBe(true);
    await new Promise((r) => setTimeout(r, 30));
    expect(gravando.value).toBe(false);
  });

  it('ao atingir o teto de duração sozinho, entrega o áudio gravado até ali via aoAtingirLimite (antes ele se perdia, ninguém escutava o parar() automático)', async () => {
    let aoReceberDados: ((evento: any) => void) | null = null;
    let aoParar: (() => void) | null = null;
    const gravadorFalso: any = {
      mimeType: 'audio/webm',
      state: 'inactive',
      start: () => {},
      stop() {
        setTimeout(() => {
          aoReceberDados?.({ data: new Blob(['ate-o-limite'], { type: 'audio/webm' }) });
          aoParar?.();
        }, 0);
      },
      set ondataavailable(fn: any) {
        aoReceberDados = fn;
      },
      set onstop(fn: any) {
        aoParar = fn;
      },
    };
    const aoAtingirLimite = vi.fn();
    const { iniciar } = useAudioRecorder({ duracaoMaximaMs: 10, criarGravador: () => gravadorFalso, aoAtingirLimite });
    await iniciar();
    await new Promise((r) => setTimeout(r, 30));

    expect(aoAtingirLimite).toHaveBeenCalledTimes(1);
    const blobRecebido = aoAtingirLimite.mock.calls[0][0] as Blob;
    expect(blobRecebido.size).toBeGreaterThan(0);
  });

  it('retorna o blob só depois que o gravador dispara dataavailable e depois stop (ordem real do MediaRecorder)', async () => {
    let aoReceberDados: ((evento: any) => void) | null = null;
    let aoParar: (() => void) | null = null;
    const gravadorFalso: any = {
      mimeType: 'audio/webm',
      state: 'inactive',
      start: () => {},
      stop() {
        // Ordem real do MediaRecorder: dataavailable (com tudo que foi
        // gravado) dispara antes do evento stop, mas os dois são
        // assíncronos (chegam numa tarefa depois do stop() retornar) —
        // por isso o setTimeout aqui, pra reproduzir o bug real.
        setTimeout(() => {
          aoReceberDados?.({ data: new Blob(['conteudo-gravado'], { type: 'audio/webm' }) });
          aoParar?.();
        }, 0);
      },
      set ondataavailable(fn: any) {
        aoReceberDados = fn;
      },
      set onstop(fn: any) {
        aoParar = fn;
      },
    };
    const { iniciar, parar } = useAudioRecorder({ criarGravador: () => gravadorFalso });
    await iniciar();
    const blob = await parar();
    expect(blob).not.toBeNull();
    expect(blob!.size).toBeGreaterThan(0);
  });

  it('encerra os tracks do microfone quando a gravação real termina', async () => {
    const trackFalso = { stop: vi.fn() };
    const streamFalso = { getTracks: () => [trackFalso] };
    const getUserMediaFalso = vi.fn().mockResolvedValue(streamFalso);
    vi.stubGlobal('navigator', { mediaDevices: { getUserMedia: getUserMediaFalso } });

    class GravadorFalso {
      mimeType = 'audio/webm';
      state = 'inactive';
      ondataavailable: ((evento: any) => void) | null = null;
      onstop: (() => void) | null = null;
      start() {}
      stop() {
        setTimeout(() => {
          this.ondataavailable?.({ data: new Blob(['x'], { type: 'audio/webm' }) });
          this.onstop?.();
        }, 0);
      }
    }
    vi.stubGlobal('MediaRecorder', GravadorFalso);

    const { iniciar, parar } = useAudioRecorder();
    await iniciar();
    await parar();

    expect(getUserMediaFalso).toHaveBeenCalledWith({ audio: true });
    expect(trackFalso.stop).toHaveBeenCalled();
  });
});
